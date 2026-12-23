class_name StockTips
extends RefCounted
## A coworker or friend has a hunch about a company: a card to buy, ask or pass, and a year later
## how it went. Half the hunches are good ones, which nudges the price; asking (a logic check)
## can tell. Each person's record is kept (Relationship.tips_right and tips_wrong). The hunch
## waiting to be proved is StockMarket.tip.

const ID := "tip"
const CHANCE := 0.25
const YEARS := 4  # between two tips
const MIN_AGE := 18
const FRIEND_CLOSENESS := 40
const COUNT := 20
const BANK_SHARE := 0.1  # shares offered cost at most this much of my bank
const LOGIC := 50
const HAPPINESS := 2
const SHORTEST := 12  # characters of a story's first sentence; "Dr." isn't one


## Somebody's new tip as a pending event, or {}.
static func offer(state: GameState, assets: Assets) -> Dictionary:
	var stocks := state.finances.stocks
	var age := state.player.age
	if not stocks.tip.is_empty() or age - stocks.tip_age < YEARS or age < MIN_AGE:
		return {}
	var people := Crew.coworkers(state)
	for r in state.living(["friend"]):
		if r.closeness >= FRIEND_CLOSENESS and r.person.age >= MIN_AGE:
			people.append(r)
	var ids := stocks.listed(assets.companies).filter(func(id: String) -> bool:
		return Stocks.max_buy(state, assets, id) > 0)
	var sources := assets.companies.tips
	if people.is_empty() or ids.is_empty() or sources.is_empty() or not stocks.chance(CHANCE):
		return {}
	var who: Relationship = stocks.choose(people)
	var id := String(stocks.choose(ids))
	stocks.tip_age = age
	stocks.tip = {"company": id, "who": who.person.id, "age": age, "shares": 0, "asked": "",
			"source": int(stocks.choose(range(sources.size()))), "price": float(stocks.price(id)),
			"solid": stocks.chance(0.5)}
	return {"id": ID, "target": who.person.id, "company": id}


## False once the person or the company is gone, or I can't buy any.
static func is_valid(state: GameState, assets: Assets, id: String) -> bool:
	var tip := state.finances.stocks.tip
	return tip.get("company", "") == id and _who(state) != null and _count(state, assets) > 0


static func view(state: GameState, assets: Assets, id: String) -> Dictionary:
	var tip := state.finances.stocks.tip
	var who := _who(state)
	var count := _count(state, assets)
	var choices: Array[Dictionary] = [{"id": "buy",
			"label": TextFormat.line("Buy %s") % Stocks.shares_text(count) if tip["asked"] == ""
					else TextFormat.line("Buy %s of %s") % [Stocks.shares_text(count),
					assets.companies.name_of(id)],
			"hint": {"text": TextFormat.line("%s each, %s from the bank") % [
					TextFormat.money(state.finances.stocks.price(id)),
					TextFormat.money(Stocks.buy_cost(state, id, count))], "mood": "plain"}}]
	if tip["asked"] == "":
		choices.append({"id": "ask", "label": TextFormat.line("Ask how she knows")
				if who.person.gender == "female" else TextFormat.line("Ask how he knows"),
				"hint": EventEngine.choice_hint(state, _check())})
	choices.append({"id": "pass", "label": TextFormat.line("Say I'll think about it"),
			"hint": {"text": TextFormat.line("I won't"), "mood": "plain"}})
	var text := TextFormat.line("“Buy %s. %s”") % [assets.companies.name_of(id),
			TextFormat.line(String(_source(assets, tip)["says"]))]
	if tip["asked"] != "":
		text = _answer(tip["asked"], who)
	return {
		"id": ID,
		"text": text,
		"choices": choices,
		"card": {
			"company": id,
			"mood": "flat",
			"person": who.person,
			"closeness": who.closeness,
			"kicker": who.person.first_name,
			"relation": "%s · %s" % [who.title(), _record(who, false)],
		},
	}


## Returns EventEngine.resolve's result; "again": the same card comes back with what's left.
static func resolve(state: GameState, assets: Assets, id: String,
		choice_index: int) -> Dictionary:
	var tip := state.finances.stocks.tip
	var who := _who(state)
	var choice: Dictionary = view(state, assets, id)["choices"][choice_index]
	var company := assets.companies.name_of(id)
	match choice["id"]:
		"buy":
			var count := _count(state, assets)
			var cost := Stocks.buy_cost(state, id, count)
			tip["price"] = float(state.finances.stocks.price(id))
			tip["shares"] = count
			Stocks.trade(state, assets, "buy", id, count)
			var bought := TextFormat.line("I bought %s of %s because of %s.") % [
					Stocks.shares_text(count), company,
					TextFormat.line(String(_source(assets, tip)["because"]))]
			state.log_entry(bought)
			return {"text": bought, "success": true, "rolled": false, "card_chips": [
					{"kind": "neutral", "text": "%s −%s" % [TextFormat.line("Bank"),
					TextFormat.money(cost)]}] as Array[Dictionary]}
		"ask":
			var clear := state.rng.chance(EventEngine.success_chance(state, _check()))
			tip["asked"] = "unclear" if not clear else "solid" if tip["solid"] else "shaky"
			return {"text": _answer(tip["asked"], who), "success": clear, "rolled": true,
					"again": true}
	var passed := TextFormat.line("I told %s I'd think about it. We both know what that means.") \
			% who.person.first_name
	state.log_entry(passed)
	return {"text": passed, "success": true, "rolled": false}


## A year later: notes on the person's record how the tip went. One I didn't follow, or whose
## shares I sold, ends here.
static func settle(state: GameState) -> void:
	var stocks := state.finances.stocks
	var tip := stocks.tip
	if tip.is_empty() or tip.has("percent") or state.player.age <= int(tip["age"]):
		return
	var id := String(tip["company"])
	var trading := stocks.is_trading(id)
	var percent := stocks.percent(id) if trading else -100
	var who := _who(state)
	if who != null:
		if percent > 0:
			who.tips_right += 1
		else:
			who.tips_wrong += 1
	var held := mini(int(tip["shares"]), stocks.shares(id))
	if who == null or not trading or held == 0:
		stocks.tip = {}
		return
	tip["percent"] = percent
	tip["shares"] = held
	tip["change"] = roundi(held * (stocks.price(id) - float(tip["price"])))


## The card about how a tip of mine went, as CompanyEvents.pick gives it, or {}.
static func result(state: GameState, assets: Assets) -> Dictionary:
	var stocks := state.finances.stocks
	var tip := stocks.tip
	if not tip.has("percent"):
		return {}
	stocks.tip = {}
	var who := state.find_relation(int(tip["who"]))
	if who == null or not who.is_alive():
		return {}
	var id := String(tip["company"])
	var percent := int(tip["percent"])
	var change := int(tip["change"])
	var good := percent > 0
	var company := assets.companies.name_of(id)
	var chips: Array[Dictionary] = [{"kind": "positive" if good else "negative",
			"text": "%s %s %d%%" % [company, "▲" if good else "▼", absi(percent)]}]
	if change != 0:
		var shares := int(tip["shares"])
		chips.append({"kind": "positive" if change > 0 else "negative", "text": "%s %s%s" % [
				TextFormat.line("My only share") if shares == 1
				else TextFormat.line("My %s") % Stocks.shares_text(shares),
				"+" if change > 0 else "−", TextFormat.money(absi(change))]})
	return {
		"text": "%s %s" % [_story(state, assets, id, good),
				TextFormat.line(String(_source(assets, tip)["right" if good else "wrong"]))],
		"happiness": HAPPINESS if good else -HAPPINESS,
		"card": {
			"company": id,
			"mood": "good" if good else "bad",
			"person": who.person,
			"closeness": who.closeness,
			"kicker": who.person.first_name,
			"relation": _record(who, true),
			"chips": chips,
		},
	}


static func _who(state: GameState) -> Relationship:
	var r := state.find_relation(int(state.finances.stocks.tip.get("who", 0)))
	return r if r != null and r.is_alive() else null


static func _count(state: GameState, assets: Assets) -> int:
	var stocks := state.finances.stocks
	var id := String(stocks.tip["company"])
	var affordable := floori(state.player.money * BANK_SHARE / stocks.price(id))
	return mini(clampi(affordable, 1, COUNT), Stocks.max_buy(state, assets, id))


static func _source(assets: Assets, tip: Dictionary) -> Dictionary:
	var all := assets.companies.tips
	return all[int(tip["source"]) % all.size()]


static func _check() -> Dictionary:
	return {"check": {"attr": "logic", "dc": LOGIC}}


static func _answer(asked: String, who: Relationship) -> String:
	return {
		"solid": TextFormat.line("%s has read every report. Twice, for fun. The tip adds up."),
		"shaky": TextFormat.line("%s heard it in a lift, from a man who got out early."),
		"unclear": TextFormat.line(
				"%s explained it for an hour. I now know a lot about somebody's boat."),
	}[asked] % who.person.first_name


static func _record(who: Relationship, alone: bool) -> String:
	if who.tips_right + who.tips_wrong == 0:
		return TextFormat.line("first tip")
	return (TextFormat.line("Tips: %d right, %d wrong") if alone
			else TextFormat.line("tips: %d right, %d wrong")) % [who.tips_right, who.tips_wrong]


# What the company did that year, in one sentence that isn't in this year's news.
static func _story(state: GameState, assets: Assets, id: String, good: bool) -> String:
	var fitting: Array[String] = []
	var stories: Array = assets.companies.get_def(id)["good" if good else "bad"]
	for story: Dictionary in stories:
		var first := Headlines.first_sentence(TextFormat.line(String(story["text"])))
		if state.year >= int(story.get("min_year", 0)) and first.length() >= SHORTEST \
				and state.finances.stocks.story(id).get("text", "") != story["text"]:
			fitting.append(first)
	if fitting.is_empty():
		return (TextFormat.line("%s had a wonderful year.") if good
				else TextFormat.line("%s had a terrible year.")) % assets.companies.name_of(id)
	return fitting[state.year % fitting.size()]
