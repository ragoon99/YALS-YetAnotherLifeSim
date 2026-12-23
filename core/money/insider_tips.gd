class_name InsiderTips
extends RefCounted
## Somebody from work or a close friend tells me what a company will do next: true every time, and
## a crime to use. The card says so, and I can forget it or report them. A year later the price
## has jumped, and the market police either come for my profit and take me to court (Court), or
## only grow more curious (heat). What I was told is StockMarket.secret.

const ID := "insider"
const CRIME := Crimes.INSIDER
const CHANCE := 0.06
const YEARS := 10  # between two secrets
const MIN_AGE := 18
const FRIEND_CLOSENESS := 60
const COUNT := 40
const BANK_SHARE := 0.1  # they cost at most this much of my bank
const JUMP: Array[float] = [1.4, 1.9]
const CAUGHT := 0.35
const HEAT := 15


## Somebody's secret as a pending event, or {}.
static func offer(state: GameState, assets: Assets) -> Dictionary:
	var stocks := state.finances.stocks
	var age := state.player.age
	if not stocks.secret.is_empty() or age - stocks.secret_age < YEARS or age < MIN_AGE:
		return {}
	var people := Crew.coworkers(state)
	for r in state.living(["friend"]):
		if r.closeness >= FRIEND_CLOSENESS and r.person.age >= MIN_AGE:
			people.append(r)
	var ids := stocks.listed(assets.companies).filter(func(id: String) -> bool:
		return Stocks.max_buy(state, assets, id) > 0 and stocks.tip.get("company", "") != id \
				and not stocks.story_ends_next(id))
	var stories := assets.companies.secrets
	if people.is_empty() or ids.is_empty() or stories.is_empty() or not stocks.chance(CHANCE):
		return {}
	var who: Relationship = stocks.choose(people)
	var id := String(stocks.choose(ids))
	stocks.secret_age = age
	stocks.secret = {"company": id, "who": who.person.id, "name": who.person.first_name,
			"age": age, "shares": 0, "price": float(stocks.price(id)),
			"story": int(stocks.choose(range(stories.size())))}
	return {"id": ID, "target": who.person.id, "company": id}


## False once the person is gone, or I can't buy any.
static func is_valid(state: GameState, id: String) -> bool:
	var stocks := state.finances.stocks
	return stocks.secret.get("company", "") == id and int(stocks.secret["shares"]) == 0 \
			and _who(state) != null and stocks.is_trading(id) and _count(state) > 0


static func view(state: GameState, assets: Assets, id: String) -> Dictionary:
	var who := _who(state)
	var count := _count(state)
	var cost := TextFormat.money(Stocks.buy_cost(state, id, count))
	var is_friend := who.kind == "friend"
	return {
		"id": ID,
		"text": "“%s”" % (TextFormat.line(String(_story(state, assets)["says"]))
				% assets.companies.name_of(id)),
		"choices": [
			_choice("buy", TextFormat.line("Buy %s") % Stocks.shares_text(count),
					TextFormat.line("%s. It's a crime, with prison if I'm caught") % cost, "bad"),
			_choice("forget", TextFormat.line("Forget I heard it"),
					TextFormat.line("No risk. I'm very good at forgetting"), "good"),
			_choice("report", TextFormat.line("Report her") if who.person.gender == "female"
					else TextFormat.line("Report him"),
					TextFormat.line("Safe for me. The end of us as friends") if is_friend
					else TextFormat.line("Safe for me. The end of our lunches"), "plain"),
		],
		"card": {
			"company": id,
			"mood": "flat",
			"person": who.person,
			"closeness": who.closeness,
			"kicker": who.person.first_name,
			"relation": TextFormat.line("%s · whispering") % who.title(),
		},
	}


static func resolve(state: GameState, assets: Assets, id: String,
		choice_index: int) -> Dictionary:
	var secret := state.finances.stocks.secret
	var who := _who(state)
	var choice: Dictionary = view(state, assets, id)["choices"][choice_index]
	var chips: Array[Dictionary] = []
	var text := ""
	match choice["id"]:
		"buy":
			var count := _count(state)
			chips.append({"kind": "neutral", "text": "%s −%s" % [TextFormat.line("Bank"),
					TextFormat.money(Stocks.buy_cost(state, id, count))]})
			Stocks.buy_now(state, id, count)
			secret["shares"] = count
			text = TextFormat.line("I bought %s of %s for no reason at all.") % [
					Stocks.shares_text(count), assets.companies.name_of(id)]
		"forget":
			text = TextFormat.line("I forgot it so well that I had to ask %s what we'd talked about.") \
					% who.person.first_name
		_:
			who.closeness = 0
			text = TextFormat.line("I reported %s. The market police sent me a mug.") \
					% who.person.first_name
	state.log_entry(text)
	return {"text": text, "success": true, "rolled": false, "card_chips": chips}


## A year later: notes what it did to my shares. One I didn't use ends here.
static func settle(state: GameState) -> void:
	var stocks := state.finances.stocks
	var secret := stocks.secret
	if secret.is_empty() or secret.has("percent") or state.player.age <= int(secret["age"]):
		return
	var id := String(secret["company"])
	var held := mini(int(secret["shares"]), stocks.shares(id)) if stocks.is_trading(id) else 0
	if held == 0:
		stocks.secret = {}
		return
	secret["shares"] = held
	secret["percent"] = stocks.percent(id)
	secret["change"] = maxi(0, roundi(held * (stocks.price(id) - float(secret["price"]))))


## Whether I got away with it, as CompanyEvents.pick gives it, or {}.
static func result(state: GameState, assets: Assets) -> Dictionary:
	var stocks := state.finances.stocks
	var secret := stocks.secret
	if not secret.has("percent") or Court.has_case(state) or state.crimes == null:
		return {}
	var id := String(secret["company"])
	var shares := Stocks.shares_text(secret["shares"])
	var change := int(secret["change"])
	var story := TextFormat.line(String(_story(state, assets)["away"])) % secret["name"]
	stocks.secret = {}
	if stocks.chance(CAUGHT + state.legal.heat / Crimes.HEAT_CAUGHT_DIVISOR):
		return _caught(state, assets, id, shares, change)
	state.legal.add_heat(HEAT)
	var percent := int(secret["percent"])
	var chips: Array[Dictionary] = []
	if change > 0:
		chips.append({"kind": "positive", "text": "%s +%s" % [
				CompanyEvents.mine(secret["shares"]), TextFormat.money(change)]})
	chips.append({"kind": "negative", "text": TextFormat.line("Heat +%d") % HEAT})
	return {
		"text": story,
		"happiness": 0,
		"card": {
			"company": id,
			"mood": "good",
			"kicker": assets.companies.name_of(id),
			"trend": ["%s %d%%" % ["▲" if percent > 0 else "▼", absi(percent)], signi(percent)],
			"relation": "",
			"line": [roundi(float(secret["price"])), roundi(float(secret["price"])
					+ float(change) / int(secret["shares"]))] as Array[int],
			"chips": chips,
		},
	}


# The profit goes, the shares stay, and a case opens: the card leads to it.
static func _caught(state: GameState, assets: Assets, id: String, shares: String,
		change: int) -> Dictionary:
	state.player.money -= change
	state.crimes.open_case(state, CRIME)
	var chips: Array[Dictionary] = [{"kind": "negative",
			"text": TextFormat.line("Charged with %s") % state.crimes.charge_of(CRIME)}]
	if change > 0:
		chips.append({"kind": "negative",
				"text": TextFormat.line("Profit −%s") % TextFormat.money(change)})
	return {
		"text": TextFormat.line("They asked why I bought %s. I said I love %s.") % [shares,
				TextFormat.line(String(assets.companies.get_def(id)["love"]))],
		"happiness": Crimes.ARREST_HAPPINESS,
		"card": {
			"icon": "search",
			"kicker": TextFormat.line("The market police"),
			"relation": "",
			"chips": chips,
			"button": TextFormat.line("Go to court"),
			"court": true,
		},
	}


static func _choice(id: String, label: String, hint: String, mood: String) -> Dictionary:
	return {"id": id, "label": label, "hint": {"text": hint, "mood": mood}}


static func _who(state: GameState) -> Relationship:
	var r := state.find_relation(int(state.finances.stocks.secret.get("who", 0)))
	return r if r != null and r.is_alive() else null


static func _count(state: GameState) -> int:
	var price := state.finances.stocks.price(String(state.finances.stocks.secret["company"]))
	var affordable := floori(state.player.money * BANK_SHARE / price)
	var count := clampi(affordable, 1, COUNT)
	return count if Stocks.buy_cost(state, String(state.finances.stocks.secret["company"]),
			count) <= state.player.money else 0


static func _story(state: GameState, assets: Assets) -> Dictionary:
	var all := assets.companies.secrets
	return all[int(state.finances.stocks.secret["story"]) % all.size()]
