class_name StockMarket
extends RefCounted
## Share prices and what I own of them, saved with Finances. Prices move once a year
## (move_year()), with a random generator of their own, so the rest of a life doesn't change
## with them. Prices are kept exactly; people see, pay and get the rounded one.

const YEARS := 5  # closing prices kept, this year's included
const STORIES := 3
## What a story does to next year's price. It's right more often than not.
const STORY_TRUE := 0.65
const WHISPER_MOVE := 0.04  # the least it moves then
const STORY_MOVE := 0.1
const STORY_WRONG := -0.06
## The whole market's yearly mood, felt by a company through its "sway".
const MOOD_STDEV := 0.11
const MIN_MOVE := -0.9
const SPLIT_PRICE := 150.0
## A company goes under when its price falls to this share of where it started, or, rarely,
## out of the blue. It's back under new owners after some years.
const BUST_SHARE := 0.15
const BUST_LOW_CHANCE := 0.4
const BUST_CHANCE := 0.006
const BUST_YEARS := 4
## A boss's story: this many parts, one a year, then an ending that moves the price by one of
## these, [least, most]. The owners' vote in the last part decides how wild it gets.
const PARTS := 4
const ENDINGS := {
	"for": {true: [0.4, 0.8], false: [-0.55, -0.3]},
	"against": {true: [0.1, 0.25], false: [-0.2, -0.08]},
}
## How much a tip with something to it, or without, moves the price in its year.
const TIP_MOVES := {true: 0.15, false: -0.1}
const LONGEST_YEARS := 30  # no boss waits longer than this for their story to start
const NAMED := -1  # the story of a company's first boss, its own

var region: String = ""  # whose local companies I can buy
var news: Array[Dictionary] = []  # this year's stories: {"id", "good", "text"}
var auto: int = 0  # money that goes into the fund by itself each year
var paid: Dictionary = {}  # company id -> dividends of the last year
var seen_age: int = -1  # my age when the year's new line was last drawn on the Assets tab
var shock: float = 0.0  # a crash or rush in the world news, felt when prices next move
var card_age: int = -1  # my age at the last card about a company (see CompanyEvents)
var _rng := LifeRng.new()
## What a coworker or friend told me to buy (see StockTips), {} for nothing, and when.
var tip: Dictionary = {}
var tip_age: int = -100
var vote_age: int = -100  # my age when I was last asked to vote
## What somebody told me about a company (see InsiderTips): {} or {"company", "who", "name", "age",
## "shares" (bought because of it), "price", "story", and a year later "percent" and "change"}.
var secret: Dictionary = {}
var secret_age := -100  # when I last heard one
## Which wild things may come next (see WildMarket).
var wild: Dictionary = {}
## What Friends in High Places told me about next year: {"company", "good"}, {} for nothing.
var whisper: Dictionary = {}
var _tales: LifeRng  # luck of the stories, tips and jobs, apart from the prices'
## Id -> {"price": float, "past": closing prices, oldest first, this year's last,
## "shares": int, "cost": what those cost, "back": year it returns (0 = trading),
## "high": highest closing price ever. About the shares I hold: "since": my age when I bought the
## first (-1 = not known), "top": what I paid at the highest price ever (0 = I didn't), "fell":
## they lost half since I bought them, "asked_up" and "asked_down": how many times they had
## doubled or halved when I was last asked about it. "sold": my last sale (see last_sale()).
## "boss": see boss(). "recalled": my age when it last called my car back (-100 = never).
## "wild": only for something that comes and goes, see WildMarket}.
var _companies: Dictionary = {}


func is_open() -> bool:
	return not _companies.is_empty()


## Opens the market with a few years behind it.
func open(data: Companies, year: int, home_region: String, seed_value: int) -> void:
	_rng = LifeRng.new(seed_value)
	_add(data, Companies.FUND)
	for id in data.worldwide():
		_add(data, id)
	region = home_region
	_add_local(data)
	for i in YEARS - 1:
		_move_prices(data, 0.0, year, false)
	_tell_news(data, year)


## I live in another part of the world now: its company joins. Shares of the old one stay.
func move_to(data: Companies, new_region: String) -> void:
	if region != new_region:
		region = new_region
		_add_local(data)


## Ids of the companies on the market here: the world's, then the local ones. Without the fund and
## crypto.
func listed(data: Companies) -> Array[String]:
	return (data.worldwide() + data.local(region)).filter(
			func(id: String) -> bool: return is_trading(id))


func is_trading(id: String) -> bool:
	return _companies.has(id) and int(_companies[id]["back"]) == 0


func price(id: String) -> int:
	return maxi(1, roundi(float(_companies[id]["price"]))) if _companies.has(id) else 0


## Closing prices of the last years, oldest first.
func past(id: String) -> Array[int]:
	var out: Array[int] = []
	if _companies.has(id):
		for value: float in _companies[id]["past"]:
			out.append(maxi(1, roundi(value)))
	return out


## This year's change of one share, in money.
func change(id: String) -> int:
	var list := past(id)
	return list[-1] - list[-2] if list.size() > 1 else 0


## The same in whole percent.
func percent(id: String) -> int:
	var list := past(id)
	return roundi(100.0 * change(id) / list[-2]) if list.size() > 1 else 0


func shares(id: String) -> int:
	return int(_companies[id]["shares"]) if _companies.has(id) else 0


## What my shares of a company cost me.
func cost(id: String) -> int:
	return int(_companies[id]["cost"]) if _companies.has(id) else 0


func worth(id: String) -> int:
	return shares(id) * price(id)


## Ids I own shares of, the most valuable first.
func owned() -> Array[String]:
	var ids: Array[String] = []
	for id: String in _companies:
		if shares(id) > 0:
			ids.append(id)
	ids.sort_custom(func(a: String, b: String) -> bool:
		return worth(a) > worth(b) if worth(a) != worth(b) else a < b)
	return ids


func total() -> int:
	var sum := 0
	for id: String in _companies:
		sum += worth(id)
	return sum


## What the shares I own now were worth in each of the last years, oldest first.
func total_past() -> Array[int]:
	var out: Array[int] = []
	out.resize(YEARS)
	out.fill(0)
	for id in owned():
		var list := past(id)
		for i in YEARS:  # a company back from the dead has no older prices: its first stands in
			out[i] += shares(id) * list[maxi(0, i - YEARS + list.size())]
	return out


func add_shares(id: String, count: int, spent: int) -> void:
	_companies[id]["shares"] = shares(id) + count
	_companies[id]["cost"] = cost(id) + spent


## Shares I buy myself, at today's price. A first one starts a new story with the company.
func buy(id: String, count: int, spent: int, age: int) -> void:
	var c: Dictionary = _companies[id]
	if shares(id) == 0:
		c.merge(_nothing_held(), true)
		c["since"] = age
	add_shares(id, count, spent)
	c["sold"] = {}  # no wondering about shares I have again
	if float(c["price"]) >= float(c["high"]):
		c["top"] = maxf(float(c["top"]), float(c["price"]))
	var now := level(id)
	c["asked_up"] = mini(int(c["asked_up"]), maxi(now, 0))
	c["asked_down"] = mini(int(c["asked_down"]), maxi(-now, 0))


## Shares I sell myself. get: what reached the bank. Sales of one year count as one.
func sell(id: String, count: int, get: int, age: int) -> void:
	var c: Dictionary = _companies[id]
	var amount := count * price(id)
	take_shares(id, count)
	var before: Dictionary = c["sold"]
	if not before.is_empty() and int(before["age"]) == age:
		count += int(before["shares"])
		amount += int(before["amount"])
		get += int(before["get"])
	c["sold"] = {"age": age, "shares": count, "amount": amount, "get": get}


## My last sale: {"age", "shares", "amount" (their worth), "get" (what reached the bank)}, or {}
## when there's nothing left to wonder about.
func last_sale(id: String) -> Dictionary:
	return _companies[id]["sold"] if _companies.has(id) else {}


func forget_sale(id: String) -> void:
	_companies[id]["sold"] = {}


## Ids with a sale to wonder about, in a fixed order.
func sold() -> Array[String]:
	var ids: Array[String] = []
	for id: String in _companies:
		if not last_sale(id).is_empty():
			ids.append(id)
	ids.sort()
	return ids


## How many times my shares have doubled (2 = worth four times what they cost), or halved when
## it's below zero.
func level(id: String) -> int:
	var paid_for := cost(id)
	if shares(id) == 0 or paid_for <= 0:
		return 0
	var up := 0
	while worth(id) >= paid_for << (up + 1):
		up += 1
	var down := 0
	while worth(id) << (down + 1) <= paid_for:
		down += 1
	return up - down


## True when they have doubled or halved once more since I was last asked.
func wants_asking(id: String) -> bool:
	var now := level(id)
	return now > int(_companies[id]["asked_up"]) or -now > int(_companies[id]["asked_down"])


func note_asked(id: String) -> void:
	var now := level(id)
	_companies[id]["asked_up" if now > 0 else "asked_down"] = absi(now)


## Next year is soon enough to ask.
func ask_again(id: String) -> void:
	for key: String in ["asked_up", "asked_down"]:
		_companies[id][key] = maxi(0, int(_companies[id][key]) - 1)
	var ways := wild_of(id)
	if not ways.is_empty():
		ways["told"] = 0


## My age when I bought the first of the shares I have; -1 = not known.
func held_since(id: String) -> int:
	return int(_companies[id]["since"])


## What I paid for a share, then its closing prices since.
func held_line(id: String, age: int) -> Array[int]:
	var closes := past(id)
	var years := closes.size() - 1 if held_since(id) < 0 else age - held_since(id)
	var out: Array[int] = [maxi(1, roundi(float(cost(id)) / maxi(1, shares(id))))]
	out.append_array(closes.slice(-clampi(years, 1, maxi(1, closes.size() - 1))))
	return out


## They lost half, I kept them, and now they are worth more than I paid.
func held_through_a_fall(id: String) -> bool:
	return shares(id) > 0 and bool(_companies[id]["fell"]) and worth(id) > cost(id)


## I bought at the highest price ever, and it has lost half since.
func bought_at_the_top(id: String) -> bool:
	return shares(id) > 0 and float(_companies[id]["top"]) >= 2.0 * float(_companies[id]["price"])


## Luck for what companies do in my life; the life's own stays as it is.
func chance(p: float) -> bool:
	return _tales != null and _tales.chance(p)


func choose(items: Array) -> Variant:
	return _tales.pick(items)


## Somewhere between two numbers, [least, most].
func between(limits: Array[float]) -> float:
	return lerpf(limits[0], limits[1], _tales.randf())


## See WildMarket; {} for what's here to stay.
func wild_of(id: String) -> Dictionary:
	var c: Dictionary = _companies.get(id, {})
	return c.get("wild", {})


## Something that comes and goes is on the market, from now on.
func launch(data: Companies, id: String, details: Dictionary) -> void:
	_companies.erase(id)
	_add(data, id)
	_companies[id]["wild"] = details


## Forgets something that has had its time.
func drop(id: String) -> void:
	_companies.erase(id)


## A year's worth of change at once.
func move_by(id: String, times: float) -> void:
	_close(_companies[id], float(_companies[id]["price"]) * times)


func can_recall(id: String, age: int, years: int) -> bool:
	return age - int((_companies[id] as Dictionary).get("recalled", -100)) >= years


func note_recall(id: String, age: int) -> void:
	_companies[id]["recalled"] = age


## Who runs a company, {} while nobody does: {"story": NAMED or one of Companies.next_stories,
## "since": year, "told": [{"year", "percent"}] for every part told so far, "vote": "for",
## "against" or "" (nobody has voted), "good": how it ended, and for a boss who came later
## "first", "last", "gender" and "face": a number for their looks}.
func boss(id: String) -> Dictionary:
	var c: Dictionary = _companies.get(id, {})
	return c.get("boss", {})


## The boss's story has its ending next year, and that decides the price.
func story_ends_next(id: String) -> bool:
	return (boss(id).get("told", []) as Array).size() == PARTS


## The first bosses, on the job for a while already.
func meet_bosses(data: Companies, year: int) -> void:
	if _tales == null:
		_tales = LifeRng.new(hash(str(_rng.to_dict())))
	var ids: Array = _companies.keys()
	ids.sort()
	for id: String in ids:
		var c: Dictionary = _companies[id]
		if not c.has("boss") and data.get_def(id).has("boss"):
			c["boss"] = _new_boss(NAMED, year - _tales.randi_range(2, 14))


## The next part of every story, once prices have moved. A story starts when I own shares.
## Returns the ids of my companies whose story ended.
func tell_stories(data: Companies, year: int, people: People, names: String) -> Array[String]:
	var ended: Array[String] = []
	var ids: Array = _companies.keys()
	ids.sort()
	for id: String in ids:
		var c: Dictionary = _companies[id]
		if not c.has("boss") or not is_trading(id):
			continue
		if boss(id).is_empty() or (boss(id)["told"] as Array).size() > PARTS:
			c["boss"] = _next_boss(data, year, people, names)
		var told: Array = boss(id)["told"]
		if told.is_empty() and shares(id) == 0:
			boss(id)["since"] = maxi(int(boss(id)["since"]), year - LONGEST_YEARS)
			continue
		told.append({"year": year, "percent": percent(id)})
		if told.size() > PARTS and shares(id) > 0:
			ended.append(id)
	return ended


## True while the owners can still vote about the story.
func can_vote(id: String) -> bool:
	return shares(id) > 0 and is_trading(id) and not boss(id).is_empty() \
			and (boss(id)["told"] as Array).size() == PARTS and boss(id)["vote"] == ""


## side: "for", "against", or "" to leave it to the others. Returns what was decided.
func vote(id: String, side: String) -> String:
	if side.is_empty():
		side = String(_tales.pick(["for", "against"]))
	boss(id)["vote"] = side
	return side


## Takes shares away; what's left keeps its part of the cost. Returns what the taken ones cost.
func take_shares(id: String, count: int) -> int:
	var had := shares(id)
	var taken := cost(id) if count >= had else roundi(float(cost(id)) * count / had)
	_companies[id]["shares"] = maxi(0, had - count)
	_companies[id]["cost"] = cost(id) - taken
	return taken


## Changes how many shares I hold by a share of them (-0.25 = a quarter gone), for events that
## happen to my money only.
func scale_shares(amount: float) -> void:
	for id in owned():
		var count := maxi(0, roundi(shares(id) * (1.0 + amount)))
		if count < shares(id):
			take_shares(id, shares(id) - count)
		else:
			_companies[id]["shares"] = count


## This year's story about a company, or {}.
func story(id: String) -> Dictionary:
	for item in news:
		if item["id"] == id:
			return item
	return {}


## What shares pay in a year: a part of the price, for all I own.
func dividend(data: Companies, id: String) -> int:
	return roundi(shares(id) * float(_companies[id]["price"])
			* float(data.get_def(id).get("dividend", 0.0)))


## All dividends of the last year.
func paid_total() -> int:
	var sum := 0
	for id: String in paid:
		sum += int(paid[id])
	return sum


## A year on the market: dividends are noted in `paid`, then prices move and new stories
## come out. shift: what the economy adds; bonus: what my upbringing adds.
## Returns [{"id", "event": "bust" | "split", "shares": mine before, "lost": money}] of what
## happened to shares I own.
func move_year(data: Companies, shift: float, bonus: float, year: int) -> Array[Dictionary]:
	paid = {}
	for id in owned():
		if dividend(data, id) > 0:
			paid[id] = dividend(data, id)
	var happened := _move_prices(data, shift, year, true, bonus)
	shock = 0.0
	_tell_news(data, year)
	WildMarket.update(self, data, year)
	return happened


func to_dict() -> Dictionary:
	return {
		"region": region,
		"news": news.duplicate(true),
		"auto": auto,
		"paid": paid.duplicate(),
		"seen_age": seen_age,
		"shock": shock,
		"card_age": card_age,
		"rng": _rng.to_dict(),
		"tip": tip.duplicate(),
		"tip_age": tip_age,
		"vote_age": vote_age,
		"wild": wild.duplicate(),
		"whisper": whisper.duplicate(),
		"secret": secret.duplicate(),
		"secret_age": secret_age,
		"tales": _tales.to_dict() if _tales != null else {},
		"companies": _companies.duplicate(true),
	}


static func from_dict(d: Dictionary) -> StockMarket:
	var m := StockMarket.new()
	if d.is_empty():
		return m
	m.region = String(d.get("region", ""))
	var saved_news: Array = d.get("news", [])
	for item: Dictionary in saved_news:
		m.news.append({"id": String(item["id"]), "good": bool(item["good"]), "text": String(item["text"])})
	m.auto = int(d.get("auto", 0))
	m.paid = DataLoader.int_values(d.get("paid", {}))
	m.seen_age = int(d.get("seen_age", -1))
	m.shock = float(d.get("shock", 0.0))
	m.card_age = int(d.get("card_age", -1))
	m._rng = LifeRng.from_dict(d.get("rng", {}))
	var tales: Dictionary = d.get("tales", {})
	if not tales.is_empty():
		m._tales = LifeRng.from_dict(tales)
	m.tip_age = int(d.get("tip_age", -100))
	m.vote_age = int(d.get("vote_age", -100))
	m.secret_age = int(d.get("secret_age", -100))
	var saved_secret: Dictionary = d.get("secret", {})
	for key: String in saved_secret:
		m.secret[key] = String(saved_secret[key]) if key in ["company", "name"] \
				else float(saved_secret[key]) if key == "price" else int(saved_secret[key])
	var saved_wild: Dictionary = d.get("wild", {})
	for key: String in saved_wild:
		m.wild[key] = String(saved_wild[key]) if key.begins_with("last") else int(saved_wild[key])
	var heard: Dictionary = d.get("whisper", {})
	if not heard.is_empty():
		m.whisper = {"company": String(heard["company"]), "good": bool(heard["good"])}
	m.tip = _tip_from(d.get("tip", {}))
	var saved: Dictionary = d.get("companies", {})
	for id: String in saved:
		var c: Dictionary = saved[id]
		var closes: Array = c["past"]
		m._companies[id] = {
			"price": snappedf(float(c["price"]), 0.001),
			"past": closes.map(func(v: Variant) -> float: return snappedf(float(v), 0.001)),
			"back": int(c["back"]),
			"high": snappedf(float(c.get("high", closes.max())), 0.001),
			"sold": DataLoader.int_values(c.get("sold", {})),
			"shares": int(c["shares"]),
			"cost": int(c["cost"]),
			"since": int(c.get("since", -1)),
			"top": snappedf(float(c.get("top", 0.0)), 0.001),
			"fell": bool(c.get("fell", false)),
			"asked_up": int(c.get("asked_up", 0)),
			"asked_down": int(c.get("asked_down", 0)),
		}
		if c.has("recalled"):
			m._companies[id]["recalled"] = int(c["recalled"])
		if c.has("wild"):
			m._companies[id]["wild"] = DataLoader.int_values(c["wild"])
		if c.has("boss"):
			m._companies[id]["boss"] = _boss_from(c["boss"])
	return m


static func _tip_from(d: Dictionary) -> Dictionary:
	if d.is_empty():
		return {}
	var out := {"company": String(d["company"]), "solid": bool(d["solid"]),
			"asked": String(d["asked"]), "price": float(d["price"])}
	for key: String in ["who", "source", "age", "shares", "percent", "change"]:
		if d.has(key):
			out[key] = int(d[key])
	return out


static func _boss_from(d: Dictionary) -> Dictionary:
	if d.is_empty():
		return {}
	var b := _new_boss(int(d["story"]), int(d["since"]))
	var told: Array = d["told"]
	for part: Dictionary in told:
		(b["told"] as Array).append(DataLoader.int_values(part))
	b["vote"] = String(d["vote"])
	b["good"] = bool(d["good"])
	if d.has("first"):
		for key: String in ["first", "last", "gender"]:
			b[key] = String(d[key])
		b["face"] = int(d["face"])
	return b


static func _new_boss(story_index: int, since: int) -> Dictionary:
	return {"story": story_index, "since": since, "told": [], "vote": "", "good": false}


# Somebody new, with a story no other company has right now if there is one.
func _next_boss(data: Companies, year: int, people: People, names: String) -> Dictionary:
	var free: Array = range(data.next_stories.size())
	for id: String in _companies:
		free.erase(boss(id).get("story", NAMED))
	if free.is_empty():
		free = range(data.next_stories.size())
	var b := _new_boss(int(_tales.pick(free)), year)
	var known := people != null and people.is_ready()
	b["gender"] = people.random_gender(_tales) if known else "female"
	b["first"] = people.random_first_name(_tales, b["gender"], names) if known else "Pat"
	b["last"] = people.random_last_name(_tales, names) if known else "Smith"
	b["face"] = _tales.randi_range(1, 9999)
	return b


func _add(data: Companies, id: String) -> void:
	if _companies.has(id):
		return
	var start := float(data.get_def(id)["price"])
	var c := {"price": start, "past": [start], "back": 0, "high": start, "sold": {}}
	c.merge(_nothing_held())
	_companies[id] = c


func _nothing_held() -> Dictionary:
	return {"shares": 0, "cost": 0, "since": -1, "top": 0.0, "fell": false,
			"asked_up": 0, "asked_down": 0}


func _add_local(data: Companies) -> void:
	for id in data.local(region):
		if (_companies[Companies.FUND]["past"] as Array).size() < YEARS:
			_add(data, id)  # the market is only opening; its first years are still to come
		else:
			add_late(data, id, YEARS)


## Adds something mid-life, unless it's here already, with a past so its line isn't a dot.
## years: how long it has been around.
func add_late(data: Companies, id: String, years: int) -> void:
	if _companies.has(id):
		return
	_add(data, id)
	for i in mini(years, YEARS - 1):
		_move_price(data.get_def(id), 0.0, _rng.gauss(0.0, MOOD_STDEV), 0.0, 0.0)


func _move_prices(data: Companies, shift: float, year: int, can_fail: bool,
		bonus := 0.0) -> Array[Dictionary]:
	var happened: Array[Dictionary] = []
	var mood := _rng.gauss(0.0, MOOD_STDEV)
	var ids: Array = _companies.keys()
	ids.sort()  # a saved life lists them in another order, and must get the same prices
	for id: String in ids:
		var def := data.get_def(id)
		if def.is_empty():
			continue  # removed from the data since the save; left as is
		var c: Dictionary = _companies[id]
		if int(c["back"]) > 0:
			if year >= int(c["back"]):
				var start := float(def["price"])
				c.merge({"price": start, "past": [start], "back": 0, "high": start, "sold": {}}, true)
			continue
		if c.has("wild"):
			var times := WildMarket.year_of(self, id, year)
			if times == 0.0:
				if shares(id) > 0:
					happened.append({"id": id, "event": "bust", "shares": shares(id), "lost": worth(id)})
				c.merge(_nothing_held(), true)
				c["back"] = WildMarket.NEVER
				c.erase("wild")
				continue
			if times == WildMarket.LIKE_OTHERS:
				_move_price(def, shift, mood, bonus, shock)
			else:
				_close(c, float(c["price"]) * times)
		else:
			_move_price(def, shift, mood, bonus, shock)
		if can_fail and data.list.has(def) \
				and (secret.get("company", "") != id or secret.has("percent")) \
				and not (whisper.get("company", "") == id and whisper["good"]) and _goes_under(def):
			if shares(id) > 0:
				# What they were worth when I last looked, before the fall.
				var closes := past(id)
				happened.append({"id": id, "event": "bust", "shares": shares(id),
						"lost": shares(id) * closes[-2]})
			c.merge(_nothing_held(), true)
			c["back"] = year + BUST_YEARS
			if c.has("boss"):
				c["boss"] = {}
		elif float(c["price"]) >= SPLIT_PRICE and not data.is_coin(id) \
				and not data.is_craze(id):
			if shares(id) > 0:
				happened.append({"id": id, "event": "split", "shares": shares(id), "lost": 0})
			c["price"] = snappedf(float(c["price"]) / 2.0, 0.001)
			c["past"] = (c["past"] as Array).map(
					func(v: float) -> float: return snappedf(v / 2.0, 0.001))
			c["shares"] = shares(id) * 2
			for key: String in ["high", "top"]:
				c[key] = snappedf(float(c[key]) / 2.0, 0.001)
			if tip.get("company", "") == id:
				tip["shares"] = int(tip["shares"]) * 2
				tip["price"] = float(tip["price"]) / 2.0
			if secret.get("company", "") == id:
				secret["shares"] = int(secret["shares"]) * 2
				secret["price"] = float(secret["price"]) / 2.0
			var sale: Dictionary = c["sold"]
			if not sale.is_empty():
				sale["shares"] = int(sale["shares"]) * 2
		if level(id) < 0:
			c["fell"] = true
	return happened


func _move_price(def: Dictionary, shift: float, mood: float, bonus: float,
		crash: float) -> void:
	var c: Dictionary = _companies[def["id"]]
	var move := float(def["growth"]) + (shift + mood) * float(def["sway"]) \
			+ _rng.gauss(0.0, float(def["stdev"])) + bonus
	var told := story(def["id"])
	if not told.is_empty():
		var size := STORY_MOVE if _rng.chance(STORY_TRUE) else STORY_WRONG
		move += size if bool(told["good"]) else -size
	if tip.get("company", "") == def["id"] and not tip.has("percent"):
		move += float(TIP_MOVES[tip["solid"]])
	if story_ends_next(def["id"]):
		move = _ending(def["id"])
	if secret.get("company", "") == def["id"] and not secret.has("percent"):
		move = between(InsiderTips.JUMP) - 1.0
		crash = 0.0
	if def.has("pull"):
		move = exp(move + float(def["pull"]) * log(float(def["price"]) / float(c["price"]))) - 1.0
	if whisper.get("company", "") == def["id"]:
		move = maxf(absf(move), WHISPER_MOVE) * (1.0 if whisper["good"] else -1.0)
		crash = 0.0
	_close(c, float(c["price"]) * (1.0 + maxf(move, MIN_MOVE)) * (1.0 + crash))


## A friend in a high place tells me which way one of my shares goes next year; it does.
func hear(data: Companies) -> void:
	var mine := owned().filter(func(id: String) -> bool:
		return not data.is_coin(id) and not data.is_craze(id) and is_trading(id) \
				and not (_companies[id] as Dictionary).has("wild"))
	whisper = {}
	if not mine.is_empty():
		whisper = {"company": String(choose(mine)), "good": chance(0.5)}


# A new closing price, rounded a little so a saved one loads back exactly.
func _close(c: Dictionary, value: float) -> void:
	c["price"] = snappedf(maxf(0.5, value), 0.001)
	c["high"] = maxf(float(c["high"]), float(c["price"]))
	var closes: Array = c["past"]
	closes.append(c["price"])
	while closes.size() > YEARS:
		closes.pop_front()


# How a story ends, and what that does to the price.
func _ending(id: String) -> float:
	var b := boss(id)
	if b["vote"] == "":
		vote(id, "")
	b["good"] = _tales.chance(0.5)
	var limits: Array = ENDINGS[b["vote"]][b["good"]]
	return lerpf(float(limits[0]), float(limits[1]), _tales.randf())


func _goes_under(def: Dictionary) -> bool:
	var low := float(_companies[def["id"]]["price"]) < float(def["price"]) * BUST_SHARE
	return _rng.chance(BUST_LOW_CHANCE if low else BUST_CHANCE)


# Three companies in the news, one of mine first if I own any. Never the same story twice
# in a row.
func _tell_news(data: Companies, year: int) -> void:
	var before := news.map(func(item: Dictionary) -> String: return item["text"])
	news = []
	var pool := listed(data)
	var mine := pool.filter(func(id: String) -> bool: return shares(id) > 0)
	while news.size() < STORIES and not pool.is_empty():
		var id := String(_rng.pick(mine if news.is_empty() and not mine.is_empty() else pool))
		pool.erase(id)
		var good := _rng.chance(0.5)
		var told: Array = data.get_def(id).get("good" if good else "bad", [])
		var fresh := told.filter(func(s: Dictionary) -> bool:
			return year >= int(s.get("min_year", 0)) and s["text"] not in before)
		if not fresh.is_empty():
			var pick: Dictionary = _rng.pick(fresh)
			news.append({"id": id, "good": good, "text": String(pick["text"])})
