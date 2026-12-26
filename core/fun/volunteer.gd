class_name Volunteer
extends RefCounted
## Two Saturdays a year for nothing: a story, an attribute, and a better name for the family (up to
## NAME_MOST in a life, see Dynasty.reputation). Coming back to the same place counts: after
## THANKS_AFTER years the town says thank you. Option ids "help:<place>".

const ID := "volunteer"
const MIN_AGE := 13
const SATURDAYS := 2
const HAPPINESS := 4
const XP := 2.0
## What Saturdays alone can do for the name, so the thank-you still adds to it.
const NAME_SATURDAYS := 7
const NAME_MOST := 10
const THANKS_AFTER := 5
const THANKS := "volunteer_thanks"
const DOG := "shelter_dog"
const DOG_CHANCE := 0.25
const DOG_YEARS := 5
const GIFT_CHANCE := 0.12
const FOUND_CHANCE := 0.3
const FOUND := Vector2i(5, 40)


static func row(state: GameState) -> Dictionary:
	return {"label": TextFormat.line("Volunteer")} if state.player.age >= MIN_AGE else {}


static func saturdays_left(state: GameState) -> int:
	return maxi(SATURDAYS - state.leisure.used_this_year.filter(
			func(u: String) -> bool: return u.begins_with("help:")).size(), 0)


static func years_at(state: GameState, place: String) -> int:
	return int(state.leisure.helped.get(place, 0))


static func options(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for def in state.pastime_data.list("helping"):
		var name := TextFormat.line(String(def["name"]))
		var years := years_at(state, def["id"])
		var option := {"id": "help:" + String(def["id"]), "name": name, "label": name,
				"fact": TextFormat.line(String(def["later" if years > 1 else "fact"])),
				"off": saturdays_left(state) == 0}
		if years > 0:
			option["price"] = TextFormat.line("%d years") % years if years > 1 \
					else TextFormat.line("1 year")
		out.append(option)
	return out


static func help(state: GameState, people: People, place: String) -> String:
	var def := state.pastime_data.find("helping", place)
	if def.is_empty() or saturdays_left(state) == 0:
		return ""
	var leisure := state.leisure
	if "help:" + place not in leisure.used_this_year:
		leisure.helped[place] = years_at(state, place) + 1
		if years_at(state, place) == THANKS_AFTER and not state.seen_events.has(THANKS):
			state.seen_events[THANKS] = 1
			state.pending_events.append({"id": THANKS, "target": 0})
	leisure.used_this_year.append("help:" + place)
	Pastimes.train(state, String(def["xp"]), XP)
	state.player.add_stat("happiness", HAPPINESS)
	add_name(state, 1, NAME_SATURDAYS)
	match place:
		"home":
			return _read_to_someone(state, people, def)
		"park":
			if state.rng.chance(FOUND_CHANCE):
				var found := Countries.scale_money(state,
						state.rng.randi_range(FOUND.x, FOUND.y))
				state.player.money += found
				return TextFormat.line(String(def["found"])) % TextFormat.money(found)
		"shelter":
			_maybe_a_dog(state)
	return TextFormat.line(String(state.rng.pick(def["texts"] as Array)))


## Makes the family's name better, never by more than NAME_MOST in one life.
static func add_name(state: GameState, points: int, most := NAME_MOST) -> void:
	var gained := clampi(points, 0, maxi(most - state.leisure.good_name, 0))
	gained = mini(gained, Dynasty.MAX_REPUTATION - state.dynasty.reputation)
	if gained <= 0:
		return
	state.leisure.good_name += gained
	state.dynasty.reputation += gained
	Pastimes.note(state, TextFormat.line("Family name +%d") % gained)


static func _maybe_a_dog(state: GameState) -> void:
	if state.pet_data == null or not state.pet_data.can_get_pet(state) \
			or state.player.age - int(state.event_last_age.get(DOG, -DOG_YEARS)) < DOG_YEARS \
			or state.pending_events.any(func(p: Dictionary) -> bool: return p["id"] == DOG) \
			or not state.rng.chance(DOG_CHANCE):
		return
	state.event_last_age[DOG] = state.player.age
	state.pending_events.append({"id": DOG, "target": 0})


static func _read_to_someone(state: GameState, people: People, def: Dictionary) -> String:
	var gender := people.random_gender(state.rng)
	var name := people.random_first_name(state.rng, gender, Countries.region(state, state.country))
	var age := state.rng.randi_range(79, 98)
	var gift := _keepsake(state)
	if gift.is_empty():
		return TextFormat.line(String(state.rng.pick(def["texts"] as Array))) % [name, age]
	Pastimes.note(state, gift)
	return TextFormat.line(String(def["gift"])) % [name, age, gift]


# Something from somebody's drawer that nobody else has. Returns its name, "" for nothing.
static func _keepsake(state: GameState) -> String:
	if state.assets == null or not state.assets.valuables.is_ready() \
			or not Collecting.can_collect(state) or not state.rng.chance(GIFT_CHANCE):
		return ""
	var c := state.finances.collection
	var ids: Array = state.pastime_data.texts("keepsakes").filter(
			func(id: String) -> bool: return not c.is_taken(id))
	if ids.is_empty():
		return ""
	var id := String(state.rng.pick(ids))
	Collecting.take(state, state.assets, Collecting.find(c, id), 0, "flea")
	return state.assets.valuables.name_of(id)
