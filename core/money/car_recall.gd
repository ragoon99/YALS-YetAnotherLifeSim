class_name CarRecall
extends RefCounted
## The maker of my car (assets.json "maker") calls it back after a bad year: a card about the
## company, see CompanyEvents.

const ID := "recall"
const YEARS := 8  # between two recalls by the same maker
const FIXED := 15
const LUCK := 0.6
const FUN := 3
const CRASH := {"condition": -25, "health": -6, "happiness": -3}


static func pick(state: GameState, assets: Assets) -> Dictionary:
	var stocks := state.finances.stocks
	for car in state.cars:
		var id := _maker(assets, car)
		if id.is_empty() or not stocks.is_trading(id) or _recalls(assets, id).is_empty() \
				or Stocks.row(state, assets, id)["mood"] != "bad" \
				or not stocks.can_recall(id, state.player.age, YEARS):
			continue
		stocks.note_recall(id, state.player.age)
		return {"id": ID, "target": 0, "company": id}
	return {}


## False once the car is gone.
static func is_valid(state: GameState, assets: Assets, id: String) -> bool:
	return _car(state, assets, id) >= 0


static func view(state: GameState, assets: Assets, id: String) -> Dictionary:
	var recall := _recall(state, assets, id)
	var car := state.cars[_car(state, assets, id)]
	var shares := state.finances.stocks.shares(id)
	var relation := TextFormat.line("Made my car")
	if shares > 0:
		relation = TextFormat.line("%s · I own %s") % [relation, Stocks.shares_text(shares)]
	var choices: Array[Dictionary] = [
		{"id": "shop", "label": TextFormat.line("Take it back to the shop"), "hint": {
				"text": TextFormat.line("Free. My car's condition +%d")
				% mini(FIXED, 100 - car.condition), "mood": "good"}},
		{"id": "keep", "label": TextFormat.line(String(recall["keep"])), "hint": {
				"text": TextFormat.line(String(recall["risk"])), "mood": "risky"}},
	]
	var get := car.value - car.loan
	if get >= 0:
		var hint := TextFormat.line("I get %s, less than last year") if car.value < car.last_value \
				else TextFormat.line("I get %s")
		choices.append({"id": "sell", "label": TextFormat.line("Sell the car"),
				"hint": {"text": hint % TextFormat.money(get), "mood": "plain"}})
	return {
		"id": ID,
		"text": TextFormat.line(String(recall["text"])),
		"choices": choices,
		"card": {
			"company": id,
			"mood": "bad",
			"kicker": assets.companies.name_of(id),
			"relation": relation,
		},
	}


static func resolve(state: GameState, assets: Assets, id: String, choice_index: int) -> Dictionary:
	var index := _car(state, assets, id)
	var car := state.cars[index]
	var text := ""
	var success := true
	var rolled := false
	var chips: Array[Dictionary] = []
	match choice_index:
		0:
			chips.append(_condition_chip(car, FIXED))
			text = TextFormat.line("They fixed my car and gave me a pen. The pen works better.")
		1:
			rolled = true
			success = state.rng.chance(LUCK)
			if success:
				chips.append(_stat_chip(state, "happiness", FUN))
				text = TextFormat.line("Nothing happened. I've decided that I fixed it.")
			else:
				chips.append(_condition_chip(car, CRASH["condition"]))
				for stat: String in ["health", "happiness"]:
					chips.append(_stat_chip(state, stat, CRASH[stat]))
				text = TextFormat.line("The car and I met a wall. The wall had right of way.")
		_:
			var get := car.value - car.loan
			chips.append({"kind": "positive", "text": "%s +%s" % [TextFormat.line("Bank"),
					TextFormat.money(get)]})
			text = Money.do_option(state, assets, "sellcar:%d" % index)
	state.log_entry(text)
	return {"text": text, "success": success, "rolled": rolled, "card_chips": chips}


static func _condition_chip(car: Car, by: int) -> Dictionary:
	var was := car.condition
	car.add_condition(by)
	return _chip(TextFormat.line("Car's condition"), car.condition - was)


static func _stat_chip(state: GameState, stat: String, by: int) -> Dictionary:
	var was := state.player.get_stat(stat)
	state.player.add_stat(stat, by)
	return _chip(TextFormat.line(stat.capitalize()), state.player.get_stat(stat) - was)


static func _chip(name: String, change: int) -> Dictionary:
	return {"kind": "negative" if change < 0 else "positive" if change > 0 else "neutral",
			"text": "%s %s%d" % [name, "−" if change < 0 else "+", absi(change)]}


# Index of my first car by this maker, or -1.
static func _car(state: GameState, assets: Assets, id: String) -> int:
	for i in state.cars.size():
		if _maker(assets, state.cars[i]) == id:
			return i
	return -1


static func _maker(assets: Assets, car: Car) -> String:
	return String(assets.car(car.def_id).get("maker", ""))


static func _recalls(assets: Assets, id: String) -> Array:
	return assets.companies.get_def(id).get("recalls", [])


# The same one all year, however often the card is shown.
static func _recall(state: GameState, assets: Assets, id: String) -> Dictionary:
	var all := _recalls(assets, id)
	return all[state.year % all.size()]
