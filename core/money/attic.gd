class_name Attic
extends RefCounted
## Once in a life there's something in the attic, always real: keep it, or sell it to Odile. A
## pending event with "piece"; what I found is Collection.attic.

const ID := "attic"
const HOMES: Array[String] = ["townhouse", "suburban_house", "mansion"]
const CHANCE := 0.06
const HAPPINESS := 3


## This year's find as a pending event, or {}.
static func offer(state: GameState, assets: Assets) -> Dictionary:
	var c := state.finances.collection
	c.attic = {}
	if c.attic_age >= 0 or state.player.age < Collecting.ADULT_AGE \
			or not Collecting.can_collect(state) or not _has_attic(state) or not c.chance(CHANCE):
		return {}
	var ids: Array[String] = []
	for def in assets.valuables.attic:
		if not c.is_taken(def["piece"]):
			ids.append(String(def["piece"]))
	if ids.is_empty():
		return {}
	c.attic = Collecting.find(c, c.choose(ids))
	c.attic_age = state.player.age
	return {"id": ID, "target": 0, "piece": c.attic["id"]}


static func is_valid(state: GameState, piece_id: String) -> bool:
	return state.finances.collection.attic.get("id", "") == piece_id and Collecting.can_collect(state)


## As LifeSession.current_event() gives it (see CompanyEvents.view).
static func view(state: GameState, assets: Assets) -> Dictionary:
	var c := state.finances.collection
	var id := String(c.attic["id"])
	var guess := Collecting.worth(c, assets.valuables, id, c.attic)
	return {
		"id": ID,
		"text": Valuables.find_line(assets.valuables.attic, id, "text"),
		"choices": [
			{"id": "keep", "label": TextFormat.line("Keep it"), "hint": {"mood": "good",
					"text": TextFormat.line("Worth %s") % Collecting.range_text(guess, false)}},
			{"id": "sell", "label": TextFormat.line("Sell it to Odile"), "hint": {"mood": "plain",
					"text": TextFormat.line("%s today") % TextFormat.money(_price(guess))}},
		],
		"card": {"icon": "valuables/" + id, "scene": ID, "kicker": TextFormat.line("The attic"),
				"relation": ""},
	}


## Returns EventEngine.resolve's result, plus "card_chips".
static func resolve(state: GameState, assets: Assets, choice_index: int) -> Dictionary:
	var c := state.finances.collection
	var found := c.attic
	var id := String(found["id"])
	var name := assets.valuables.name_of(id)
	c.attic = {}
	var chips: Array[Dictionary] = []
	var text := ""
	if choice_index == 0:
		Collecting.take(state, assets, found, 0, "attic")
		state.player.add_stat("happiness", HAPPINESS)
		text = TextFormat.line("I found this in the attic, and it's staying with me: %s.") % name
	else:
		var price := _price(Collecting.worth(c, assets.valuables, id, found))
		state.player.money += price
		chips.append({"kind": "positive",
				"text": "%s +%s" % [TextFormat.line("Bank"), TextFormat.money(price)]})
		text = TextFormat.line("I found this in the attic and sold it to Odile: %s.") % name
	state.log_entry(text)
	return {"text": text, "success": true, "rolled": false, "card_chips": chips}


static func _price(guess: int) -> int:
	return maxi(1, floori(guess * Collecting.DEALER_PAYS))


# My own home's or my parents'.
static func _has_attic(state: GameState) -> bool:
	return state.home.def_id in HOMES if state.home != null \
			else FinanceSystem.living_situation(state) == "parents"
