class_name Wardrobe
extends RefCounted
## The mirror among my things: what there is to wear, which of it is mine, and putting it on.
## Looks only: nothing here changes my life or uses its dice.

## What I wear at my age, up to and including the last age in each row; the same as in
## data/sticker_rooms.json.
const _AGE_TOPS := [[19, "hoodie"], [60, "shirt"], [1000, "roll"]]
const _NOTHING := 0.3  # how often "Surprise me" leaves a part out


static func can_open(state: GameState) -> bool:
	return state.player.alive and state.player.age >= Outfit.MIN_AGE and not state.legal.in_prison()


## {"player", "parts": [{"id", "name", "note", "options": [{"id", "name", "mine", "special", "on"}]}],
## "colours": [{"id", "name", "on"}]}. note: about what I have on there. The first colour, "", is my own.
static func view(state: GameState) -> Dictionary:
	var parts: Array[Dictionary] = []
	var names := {"cut": TextFormat.line("Hair"), "glasses": TextFormat.line("Glasses"),
			"hat": TextFormat.line("Hat"), "top": TextFormat.line("Top"),
			"jewels": TextFormat.line("Jewels")}
	for part: String in names:
		var on := _on(state.player, part)
		var options: Array[Dictionary] = []
		var note := ""
		for def in _defs(part):
			options.append({"id": def["id"], "name": TextFormat.line(String(def["name"])),
					"mine": is_mine(state, def), "special": def.has("needs") or def.has("earn"),
					"on": def["id"] == on})
			if def["id"] == on:
				note = TextFormat.line(String(def["note"]))
		parts.append({"id": part, "name": names[part], "options": options, "note": note})
	var dye := String(Outfit.worn(state.player)["dye"])
	var colours: Array[Dictionary] = [
		{"id": "", "name": TextFormat.line("My own colour"), "on": dye.is_empty()}]
	for def in _dyes(state.player):
		colours.append({"id": def["id"], "name": TextFormat.line(String(def["name"])),
				"on": def["id"] == dye})
	return {"player": state.player, "parts": parts, "colours": colours}


static func is_mine(state: GameState, def: Dictionary) -> bool:
	if def.has("earn"):
		return def["id"] in state.earned_clothes
	return not def.has("needs") or state.finances.collection.has(def["needs"])


## A tap on an option: puts it on, or takes it off if I have it on. part: one of view()'s, or "dye".
## Returns what I think of it.
static func wear(state: GameState, part: String, id: String) -> String:
	if not can_open(state):
		return ""
	var outfit := state.player.outfit
	if part == "dye":
		return _colour(state, id)
	var def: Dictionary = _defs(part).filter(
			func(d: Dictionary) -> bool: return d["id"] == id)[0]
	if not is_mine(state, def):
		return TextFormat.line(String(def["missing"]))
	if id == _on(state.player, part) and part not in ["cut", "top"]:
		_take_off(state.player, part)
		return TextFormat.line("Back on the sheet.")
	if id != _on(state.player, part):
		outfit[part] = id
	return TextFormat.line(String(def["note"]))


## Something else everywhere, out of what I have.
static func surprise(state: GameState) -> String:
	if not can_open(state):
		return ""
	var outfit := state.player.outfit
	for part: String in ["cut"] + Outfit.SLOTS:
		var ids: Array[String] = []
		for def in _defs(part):
			if is_mine(state, def) and def["id"] != _on(state.player, part):
				ids.append(def["id"])
		if ids.is_empty() or part not in ["cut", "top"] and randf() < _NOTHING:
			_take_off(state.player, part)
		else:
			outfit[part] = ids.pick_random()
	var dyes := _dyes(state.player)
	var pick := randi() % (dyes.size() + 1)
	if pick == dyes.size():
		outfit.erase("dye")
	else:
		outfit["dye"] = dyes[pick]["id"]
	return TextFormat.line("I got dressed in the dark. It shows.")


static func _take_off(person: LifeCharacter, part: String) -> void:
	person.outfit.erase(part)
	if not _on(person, part).is_empty():
		person.outfit[part] = ""  # or my age would put it back


static func _colour(state: GameState, id: String) -> String:
	var outfit := state.player.outfit
	if id.is_empty():
		outfit.erase("dye")
		return TextFormat.line("My own colour. We missed each other.")
	outfit["dye"] = id
	if id != "teal":
		return TextFormat.line("The hairdresser says it suits me. The hairdresser says that a lot.")
	return (TextFormat.line("Mum says it's “a phase”. I'm %d.") if not state.living(["mother"]).is_empty()
			else TextFormat.line("People call it “a phase”. I'm %d.")) % state.player.age


# What I have on there, also when I never chose it.
static func _on(person: LifeCharacter, part: String) -> String:
	var id := String(Outfit.worn(person)[part])
	if id.is_empty() and part == "cut":
		return Looks.of(person)["cut"]
	if id.is_empty() and part == "top":
		return default_top(person.age)
	return id


static func default_top(age: int) -> String:
	for row: Array in _AGE_TOPS:
		if age <= int(row[0]):
			return row[1]
	return ""


static func _defs(part: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if part == "cut":
		out.assign(Outfit.data()["cuts"])
	else:
		out.assign((Outfit.data()["pieces"] as Array).filter(
				func(def: Dictionary) -> bool: return def["slot"] == part))
	return out


# My own colour is the first choice already, so it isn't there twice until I turn grey.
static func _dyes(person: LifeCharacter) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.assign((Outfit.data()["dyes"] as Array).filter(func(def: Dictionary) -> bool:
		return def["id"] != Looks.of(person)["hair"] or person.age > Outfit.GLASSES_AGE))
	return out
