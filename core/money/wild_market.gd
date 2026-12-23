class_name WildMarket
extends RefCounted
## The market's wild side: crypto, crazes and new companies. Two coins stay for
## good (they move like companies do, see StockMarket), and one risky coin at a time comes and goes: it goes up and down, takes off,
## and in a later year its founder is gone with everything. Never before I could decide to sell,
## and its leaflet tells from the first day.
##
## A craze climbs for one to three years, then loses nine tenths in one, and is forgotten once I
## have none left. A new company has a year that is a hit or a flop, then it's like any other.
## Both start on a card (WildCards).
##
## StockMarket.wild: {"coin_year": when the next risky coin may come, "last_coin": its id,
## "craze_year", "first_year": when the last ones started, "last_craze": its id}.
## On the market a risky coin has "wild": {"born": year, "jumped": year it took off (0 = not yet),
## "told": 1 once I was asked about that}, a craze {"born", "burst": year (0 = not yet)}, and a new
## company {"born", "good": its first year will be a hit, "bought": shares I took on the first
## day, "asked": see WildCards.ASKED}.

const NEVER := 99999  # the year a coin that's gone returns
const FIRST_COIN_YEARS := 3
const COIN_GAP: Array[int] = [2, 5]
## What a year does to a risky coin's price, [least, most] times.
const BEFORE: Array[float] = [0.4, 2.2]
const JUMP: Array[float] = [3.0, 7.0]
const AFTER: Array[float] = [0.6, 1.6]
const JUMP_FROM := 2  # years after it came
const JUMP_BY := 4
const JUMP_CHANCE := 0.6
const GONE_CHANCE := 0.5  # each year after the jump
const GONE_BY := 3
const CRAZE_START := 3.0  # in its first year, before I hear of it
const CRAZE_CLIMB: Array[float] = [1.5, 2.8]
const CRAZE_YEARS := 3
const CRAZE_CHANCE := 0.5  # that it goes on for one more
const BURST := 0.1
const FORGOTTEN: Array[float] = [0.9, 1.1]
const FORGET_YEARS := 3
const FIRST_COUNT := 10  # shares one person gets on the first day
const HIT: Array[float] = [1.4, 2.6]
const FLOP: Array[float] = [0.3, 0.75]
const LIKE_OTHERS := -1.0


## What's new on the market this year: called when it opens and after prices moved.
static func update(market: StockMarket, data: Companies, year: int) -> void:
	for def in data.coins:
		if not is_risky(def) and year >= int(def["from_year"]):
			market.add_late(data, def["id"], year - int(def["from_year"]))
	var wild := market.wild
	if not wild.has("coin_year"):
		wild["coin_year"] = year + int(market.choose(range(FIRST_COIN_YEARS)))
		wild["last_coin"] = ""
	for def in data.crazes:
		var burst := int(market.wild_of(def["id"]).get("burst", 0))
		if burst > 0 and year - burst >= FORGET_YEARS and market.shares(def["id"]) == 0:
			market.drop(def["id"])
	if risky_coin(market, data).is_empty() and year >= int(wild["coin_year"]):
		var ids: Array[String] = []
		for def in data.coins:
			if is_risky(def) and year >= int(def["from_year"]) and def["id"] != wild["last_coin"]:
				ids.append(String(def["id"]))
		if not ids.is_empty():
			wild["last_coin"] = String(market.choose(ids))
			market.launch(data, wild["last_coin"], {"born": year, "jumped": 0, "told": 0})


static func is_risky(def: Dictionary) -> bool:
	return def.has("leaflet")


## The risky coin on the market, or "".
static func risky_coin(market: StockMarket, data: Companies) -> String:
	for def in data.coins:
		if is_risky(def) and market.is_trading(def["id"]):
			return def["id"]
	return ""


## Ids of the coins on the market, the lasting ones first.
static func coins(market: StockMarket, data: Companies) -> Array[String]:
	var ids: Array[String] = []
	for def in data.coins:
		if market.is_trading(def["id"]):
			ids.append(String(def["id"]))
	return ids


## Ids of the crazes on the market: still going, or over.
static func crazes(market: StockMarket, data: Companies, over: bool) -> Array[String]:
	var ids: Array[String] = []
	for def in data.crazes:
		if market.is_trading(def["id"]) and is_over(market, def["id"]) == over:
			ids.append(String(def["id"]))
	return ids


static func is_over(market: StockMarket, id: String) -> bool:
	return int(market.wild_of(id).get("burst", 0)) > 0


## What's in the news about a craze, from its second year until it bursts.
static func craze_news(market: StockMarket, data: Companies, id: String, year: int) -> String:
	var lines: Array = data.get_def(id).get("news", [])
	var years := year - int(market.wild_of(id).get("born", year))
	if years < 1 or lines.is_empty() or is_over(market, id):
		return ""
	return TextFormat.line(String(lines[(years - 1) % lines.size()]))


## A year of something wild: what its price is multiplied by, 0 when it's gone for good, or
## LIKE_OTHERS.
static func year_of(market: StockMarket, id: String, year: int) -> float:
	var wild := market.wild_of(id)
	if wild.has("good"):
		return LIKE_OTHERS if year - int(wild["born"]) > 1 \
				else market.between(HIT if int(wild["good"]) == 1 else FLOP)
	if wild.has("burst"):
		if int(wild["burst"]) > 0:
			return market.between(FORGOTTEN)
		if year - int(wild["born"]) < CRAZE_YEARS and market.chance(CRAZE_CHANCE):
			return market.between(CRAZE_CLIMB)
		wild["burst"] = year
		return BURST
	var jumped := int(wild["jumped"])
	if jumped > 0:
		if must_ask(market, id):  # another card took that year's place
			return market.between(AFTER)
		if year - jumped >= GONE_BY or market.chance(GONE_CHANCE):
			market.wild["coin_year"] = year + int(market.choose(range(COIN_GAP[0], COIN_GAP[1] + 1)))
			return 0.0
		return market.between(AFTER)
	var years := year - int(wild["born"])
	if years >= JUMP_BY or (years >= JUMP_FROM and market.chance(JUMP_CHANCE)):
		wild["jumped"] = year
		return market.between(JUMP)
	return market.between(BEFORE)


## It took off, I'm ahead with it, and nobody has asked me yet whether I sell.
static func must_ask(market: StockMarket, id: String) -> bool:
	return has_jumped(market, id) and int(market.wild_of(id)["told"]) == 0 and market.level(id) > 0


static func has_jumped(market: StockMarket, id: String) -> bool:
	return int(market.wild_of(id).get("jumped", 0)) > 0


## A risky coin's leaflet with my notes: {"title", "claims": [{"says", "note"}]}, or {}.
static func leaflet(market: StockMarket, data: Companies, id: String, year: int) -> Dictionary:
	var def := data.get_def(id)
	if not is_risky(def):
		return {}
	var paper: Dictionary = def["leaflet"]
	var claims: Array[Dictionary] = [_about_the_price(market, id, year)]
	for claim: Dictionary in paper["claims"]:
		claims.append({"says": TextFormat.line(String(claim["says"])),
				"note": TextFormat.line(String(claim["note"]))})
	return {"title": TextFormat.line(String(paper["title"])), "claims": claims}


static func age_of(market: StockMarket, def: Dictionary, year: int) -> int:
	return year - int(market.wild_of(def["id"]).get("born", def["from_year"])) + 1


# What it says about the price has to be true, technically.
static func _about_the_price(market: StockMarket, id: String, year: int) -> Dictionary:
	var closes := market.past(id)
	var fell := false
	for i in range(1, closes.size()):
		fell = fell or closes[i] < closes[i - 1]
	if market.percent(id) < 0:
		return {"says": TextFormat.line("It's on sale!"),
				"note": TextFormat.line("It fell %d%%. That's not a sale.") % -market.percent(id)}
	if fell:
		return {"says": TextFormat.line("It always comes back!"),
				"note": TextFormat.line("Always is a big word.")}
	var years := year - int(market.wild_of(id)["born"]) + 1
	return {"says": TextFormat.line("It has never gone down!"),
			"note": TextFormat.line("It came out this year.") if years == 1
			else TextFormat.line("It's %d years old.") % years}
