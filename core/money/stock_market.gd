class_name StockMarket
extends RefCounted
## Share prices and what I own of them, saved with Finances. Prices move once a year
## (move_year()), with a random generator of their own, so the rest of a life doesn't change
## with them. Prices are kept exactly; people see, pay and get the rounded one.

const YEARS := 5  # closing prices kept, this year's included
const STORIES := 3
## What a story does to next year's price. It's right more often than not.
const STORY_TRUE := 0.65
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

var region: String = ""  # whose local companies I can buy
var news: Array[Dictionary] = []  # this year's stories: {"id", "good", "text"}
var auto: int = 0  # money that goes into the fund by itself each year
var paid: Dictionary = {}  # company id -> dividends of the last year
var seen_age: int = -1  # my age when the year's new line was last drawn on the Assets tab
var shock: float = 0.0  # a crash or rush in the world news, felt when prices next move
var _rng := LifeRng.new()
## Id -> {"price": float, "past": closing prices, oldest first, this year's last,
## "shares": int, "cost": what those cost, "back": year it returns (0 = trading)}.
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


## Ids on the market here: the world's companies, then the local ones. The fund isn't one.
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
	return happened


func to_dict() -> Dictionary:
	return {
		"region": region,
		"news": news.duplicate(true),
		"auto": auto,
		"paid": paid.duplicate(),
		"seen_age": seen_age,
		"shock": shock,
		"rng": _rng.to_dict(),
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
	m._rng = LifeRng.from_dict(d.get("rng", {}))
	var saved: Dictionary = d.get("companies", {})
	for id: String in saved:
		var c: Dictionary = saved[id]
		var closes: Array = c["past"]
		m._companies[id] = {
			"price": float(c["price"]),
			"past": closes.map(func(v: Variant) -> float: return float(v)),
			"shares": int(c["shares"]),
			"cost": int(c["cost"]),
			"back": int(c["back"]),
		}
	return m


func _add(data: Companies, id: String) -> void:
	if _companies.has(id):
		return
	var start := float(data.get_def(id)["price"])
	_companies[id] = {"price": start, "past": [start], "shares": 0, "cost": 0, "back": 0}


# A company that joins mid-life gets a past too, so its line isn't a dot.
func _add_local(data: Companies) -> void:
	for id in data.local(region):
		if _companies.has(id):
			continue
		_add(data, id)
		if (_companies[Companies.FUND]["past"] as Array).size() < YEARS:
			continue  # the market is only opening; its first years are still to come
		for i in YEARS - 1:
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
				c.merge({"price": start, "past": [start], "back": 0}, true)
			continue
		_move_price(def, shift, mood, bonus, shock)
		if can_fail and id != Companies.FUND and _goes_under(def):
			if shares(id) > 0:
				# What they were worth when I last looked, before the fall.
				var closes := past(id)
				happened.append({"id": id, "event": "bust", "shares": shares(id),
						"lost": shares(id) * closes[-2]})
			c.merge({"shares": 0, "cost": 0, "back": year + BUST_YEARS}, true)
		elif float(c["price"]) >= SPLIT_PRICE:
			if shares(id) > 0:
				happened.append({"id": id, "event": "split", "shares": shares(id), "lost": 0})
			c["price"] = snappedf(float(c["price"]) / 2.0, 0.001)
			c["past"] = (c["past"] as Array).map(
					func(v: float) -> float: return snappedf(v / 2.0, 0.001))
			c["shares"] = shares(id) * 2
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
	# Rounded a little, so a saved price loads back exactly.
	c["price"] = snappedf(maxf(0.5, float(c["price"]) * (1.0 + maxf(move, MIN_MOVE))
			* (1.0 + crash)), 0.001)
	var closes: Array = c["past"]
	closes.append(c["price"])
	while closes.size() > YEARS:
		closes.pop_front()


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
