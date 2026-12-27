class_name PetMoments
extends RefCounted
## The big moments with a pet: my parents letting me have one, who takes it when I'm grown up, one
## more good year, and the goodbye. The two that ask me something wait as events (see Pastimes.queue):
## GOODBYE with the pet's id, and GROWN_UP. Texts are in pets.json.

const GOODBYE := "pet_goodbye"
const GROWN_UP := "pet_grown_up"
const PARENTS: Array[String] = ["mother", "father"]
const ASK_MIN_AGE := 5
const ASK_JOY := 8
const NO_JOY := -2
## Parents this close say yes as often as "ask" in pets.json.
const USUAL_CLOSENESS := 80
const GOOD_GRADES := 75
const GRADES_BONUS := 5
const CLOSE := 50  # how close a pet must be for a goodbye of its own
const GOOD_YEAR_JOY := 4
const TREE_JOY := 5
const TRIP_COST := 120
const TREAT_COST := 40
const COMES_CHANCE := 0.5
const KEEPSAKES: Array[String] = ["collar", "tag"]


## "Mom and Dad", "Mom" or "Dad"; "my parents" when neither lives.
static func parents_text(state: GameState) -> String:
	var names: Array[String] = []
	for r in state.living(PARENTS):
		names.append(r.title())
	if names.is_empty():
		return TextFormat.line("my parents")
	return names[0] if names.size() == 1 else TextFormat.line("%s and %s") % [names[0], names[1]]


# Asking my parents -------------------------------------------------------------------------------

## Whether a child without a pet has somebody to ask, this year or another.
static func has_asker(state: GameState) -> bool:
	return state.player.age >= ASK_MIN_AGE and state.player.age < Pets.MIN_AGE \
			and state.leisure.pets.is_empty() and not state.living(PARENTS).is_empty() \
			and not state.legal.in_prison()


static func has_asked(state: GameState) -> bool:
	return "pet_ask" in state.leisure.used_this_year


static func ask_options(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not has_asker(state) or has_asked(state):
		return out
	var kinds := state.pet_data.kinds.filter(func(def: Dictionary) -> bool: return def.has("ask"))
	kinds.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["ask"]) > int(b["ask"]))
	for def: Dictionary in kinds:
		var name := TextFormat.upper_first(state.pet_data.kind_name(def["id"]))
		out.append({"id": "pets:ask:" + String(def["id"]), "name": name,
				"label": TextFormat.line("Ask for a pet: %s") % name, "picture": def["id"],
				"odds": ask_odds(state, def)})
	return out


## Being close to them helps, and so do good grades. Nothing helps with a horse.
static func ask_odds(state: GameState, def: Dictionary) -> int:
	var odds := int(def["ask"])
	if odds <= 1:
		return odds
	var parents := state.living(PARENTS)
	var sum := 0
	for r in parents:
		sum += r.closeness
	var close := float(sum) / maxi(parents.size(), 1)
	if state.education.grades >= GOOD_GRADES:
		odds += GRADES_BONUS
	return clampi(roundi(odds + (close - USUAL_CLOSENESS) * 0.4), 3, 95)


static func ask(state: GameState, kind_id: String) -> String:
	var def := state.pet_data.get_kind(kind_id)
	if not has_asker(state) or has_asked(state) or not def.has("ask"):
		return ""
	state.leisure.used_this_year.append("pet_ask")
	var texts := state.pet_data.texts
	if not state.rng.chance(ask_odds(state, def) / 100.0):
		state.player.add_stat("happiness", NO_JOY)
		return TextFormat.line(String(state.rng.pick(
				texts["ask_horse_no" if int(def["ask"]) <= 1 else "ask_no"] as Array)))
	state.pet_data.give(state, kind_id, 0)["new"] = true
	state.player.add_stat("happiness", ASK_JOY)
	return TextFormat.line("They said yes to a %s!") % state.pet_data.kind_name(kind_id) + " " \
			+ TextFormat.line(String(state.rng.pick(texts["ask_yes"] as Array)))


# Growing up --------------------------------------------------------------------------------------

## I turned 18: the family pets stay with my parents until I say something else.
static func on_grown_up(state: GameState) -> void:
	if state.living(PARENTS).is_empty() or state.leisure.pets.is_empty() \
			or state.pastime_data == null or state.legal.in_prison():
		return
	for pet in state.leisure.pets:
		pet["parents"] = true
	Pastimes.queue(state, GROWN_UP)


static func _at_parents(state: GameState) -> Array[Dictionary]:
	return state.leisure.pets.filter(func(p: Dictionary) -> bool: return p["parents"])


static func _names(pets: Array[Dictionary]) -> String:
	var out := String(pets[0]["name"])
	for i in range(1, pets.size()):
		out = (TextFormat.line("%s and %s") if i == pets.size() - 1 else "%s, %s") \
				% [out, pets[i]["name"]]
	return out


# The goodbye -------------------------------------------------------------------------------------

## A pet died this year. One I was close to gets a card.
static func on_died(state: GameState, pet: Dictionary, ill: bool) -> void:
	if int(pet["bond"]) < CLOSE or state.pastime_data == null or state.legal.in_prison():
		return
	var age := int(pet["age"])
	state.leisure.goodbyes.append({"id": pet["id"], "kind": pet["kind"], "name": pet["name"],
			"age": age, "ill": ill, "from": state.year - age, "to": state.year})
	Pastimes.queue(state, "%s:%d" % [GOODBYE, pet["id"]])


static func _goodbye(state: GameState, what: String) -> Dictionary:
	for gone in state.leisure.goodbyes:
		if int(gone["id"]) == int(what.get_slice(":", 1)):
			return gone
	return {}


## "2056 – 2069".
static func years_text(gone: Dictionary) -> String:
	return "%d – %d" % [int(gone["from"]), int(gone["to"])]


## What's left of a pet: "Biscuit's collar".
static func keepsake_name(gone: Dictionary, pets: Pets) -> String:
	var line := TextFormat.line("%s's collar") if _keeps(gone, pets) == "collar" \
			else TextFormat.line("%s's name tag")
	return line % gone["name"]


static func keepsake_art(gone: Dictionary, pets: Pets) -> String:
	return "pet_" + _keeps(gone, pets)


static func _keeps(gone: Dictionary, pets: Pets) -> String:
	return String(pets.get_kind(gone["kind"]).get("keep", KEEPSAKES[0]))


# As events ---------------------------------------------------------------------------------------

static func is_valid(state: GameState, what: String) -> bool:
	if state.pet_data == null:
		return false
	return not _at_parents(state).is_empty() and not state.living(PARENTS).is_empty() \
			if what == GROWN_UP else not _goodbye(state, what).is_empty()


## As LifeSession.current_event() gives it: "card" is what EventCard needs.
static func view(state: GameState, what: String) -> Dictionary:
	return _grown_up_view(state) if what == GROWN_UP else _goodbye_view(state, _goodbye(state, what))


static func _grown_up_view(state: GameState) -> Dictionary:
	var pets := _at_parents(state)
	var one := pets.size() == 1
	var names := _names(pets)
	var parents := parents_text(state)
	var cost := 0
	for pet in pets:
		cost += int(state.pet_data.get_kind(pet["kind"]).get("upkeep", 0))
	var text := TextFormat.line("I'm a grown-up now, on paper. %s is sitting on my suitcase, on purpose.") \
			if one else TextFormat.line(
			"I'm a grown-up now, on paper. %s are sitting on my suitcase, on purpose.")
	return {
		"id": "pastime_pet_grown_up", "text": text % names,
		"card": {"kicker": names, "art": Pets.art(pets[0]), "relation": _about(state, pets[0])
				if one else TextFormat.line("The family pets")},
		"choices": [
			_choice(TextFormat.line("%s comes with me" if one else "%s come with me") % names,
					TextFormat.line("%s a year from now on")
					% TextFormat.money(Countries.scale_money(state, cost))),
			_choice(TextFormat.line("%s stays with %s" if one else "%s stay with %s") % [names, parents],
					TextFormat.line("Free · they send me photos")),
			_choice(TextFormat.line("Let %s choose") % names,
					TextFormat.line("Chance · decided by cheese")),
		],
	}


# "Dog, 9".
static func _about(state: GameState, pet: Dictionary) -> String:
	return "%s, %d" % [TextFormat.upper_first(state.pet_data.kind_name(pet["kind"])), int(pet["age"])]


static func _goodbye_view(state: GameState, gone: Dictionary) -> Dictionary:
	var lines: Array = state.pet_data.texts["goodbyes_ill" if gone["ill"] else "goodbyes"]
	var years := TextFormat.line("One year.") if int(gone["age"]) == 1 \
			else TextFormat.line("%d years.") % int(gone["age"])
	var collar := _keeps(gone, state.pet_data) == "collar"
	return {
		"id": "pastime_pet_goodbye",
		"text": TextFormat.line(String(lines[int(gone["id"]) % lines.size()])).format(
				{"name": gone["name"], "years": years}),
		"card": {"kicker": gone["name"], "relation": years_text(gone), "photo": gone["kind"]},
		"choices": [
			_choice(TextFormat.line("Keep the collar") if collar else TextFormat.line("Keep the name tag"),
					TextFormat.line("In My things, for good"), keepsake_art(gone, state.pet_data)),
			_choice(TextFormat.line("Plant a tree"), TextFormat.line("Happiness +%d") % TREE_JOY, "tree"),
		],
	}


static func _choice(label: String, hint: String, icon := "") -> Dictionary:
	var out := {"label": label, "hint": {"text": hint, "mood": "plain"}}
	if not icon.is_empty():
		out["icon"] = icon
	return out


static func resolve(state: GameState, what: String, choice_index: int) -> Dictionary:
	return _say_goodbye(state, what, choice_index) if what != GROWN_UP else _move(state, choice_index)


static func _move(state: GameState, choice_index: int) -> Dictionary:
	var pets := _at_parents(state)
	var names := _names(pets)
	var parents := parents_text(state)
	var comes := choice_index == 0 or (choice_index == 2 and state.rng.chance(COMES_CHANCE))
	for pet in pets:
		pet["parents"] = not comes
	if choice_index == 2:
		if comes:
			return {"text": TextFormat.line(
					"I held out some cheese, and so did %s. Mine was better. We're leaving together.")
					% parents}
		return {"text": TextFormat.line(
				"I held out some cheese, and so did %s. Theirs was bigger. I understand.") % parents}
	if comes:
		return {"text": TextFormat.line("%s moved out with me, and took more things than I did.")
				% names}
	return {"text": TextFormat.line("%s: staying. I get a photo every Sunday. My old bed is taken.")
			% names}


static func _say_goodbye(state: GameState, what: String, choice_index: int) -> Dictionary:
	var gone := _goodbye(state, what)
	state.leisure.goodbyes.erase(gone)
	if choice_index == 0:
		state.leisure.collars.append(gone)
		return {"text": TextFormat.line("I kept %s. It's very small in my hand.")
				% keepsake_name(gone, state.pet_data)}
	state.player.add_stat("happiness", TREE_JOY)
	return {"text": TextFormat.line("I planted a tree for %s. It leans a little, toward the kitchen.")
			% gone["name"]}


# One more good year ------------------------------------------------------------------------------

## After the vet's warning, once.
static func good_year_options(state: GameState, pet: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not pet["warned"] or pet["good_year"] or pet["parents"]:
		return out
	var def := state.pet_data.get_kind(pet["kind"])
	for way: Array in [["trip", TextFormat.line(String(def["trip"])), _cost(state, TRIP_COST), "parasol",
				TextFormat.line("just the two of us")],
			["treat", TextFormat.line(String(def["treat"])), _cost(state, TREAT_COST), "dinner",
				TextFormat.line("for %s, not for me") % pet["name"]],
			["home", TextFormat.line("Just stay home together"), 0, "home",
				TextFormat.line("on the good sofa")]]:
		out.append({"id": "pets:good:%d:%s" % [pet["id"], way[0]], "name": way[1], "label": way[1],
				"cost": way[2], "picture": way[3], "note": way[4]})
	return out


# My parents pay while I'm a child.
static func _cost(state: GameState, base: int) -> int:
	return 0 if state.player.age < Attributes.ADULT_AGE else Countries.scale_money(state, base)


static func good_year(state: GameState, id: int, way: String) -> String:
	var pet := state.leisure.get_pet(id)
	for option in ([] as Array[Dictionary] if pet.is_empty() else good_year_options(state, pet)):
		if not String(option["id"]).ends_with(":" + way):
			continue
		if not state.player.can_pay(int(option["cost"])):
			return TextFormat.line("I can't pay for that. We looked at the pictures instead.")
		state.player.money -= int(option["cost"])
		pet["good_year"] = true
		state.player.add_stat("happiness", GOOD_YEAR_JOY)
		var texts: Array = state.pet_data.texts[{"trip": "trips", "treat": "treats", "home": "stays"}[way]]
		return TextFormat.line(String(state.rng.pick(texts))).format({"name": pet["name"]})
	return ""
