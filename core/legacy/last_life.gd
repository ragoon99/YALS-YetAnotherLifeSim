class_name LastLife
extends RefCounted
## What a finished life leaves for the next one's Origins skills, kept in the profile: things the stork
## can bring along (Lost Luggage) and the hobby I was best at (Old Soul).
## {"things": [{"kind": "piece", "made" or "keepsake", "name", "icon", "data"}], "hobby": id, "skill": 0-100}.

const MOST := 8
const PIECE := "piece"
const KEEPSAKE := "keepsake"
const MADE := "made"
## The share of the hobby's skill that comes back.
const LEARNED := 0.5
const SOUL := "old_soul"
const SOUL_SKILL := "old_soul_skill"


static func of(state: GameState) -> Dictionary:
	var things: Array[Dictionary] = []
	var c := state.finances.collection
	if state.assets != null and c.is_open():
		var ids: Array = c.pieces.keys()
		ids.sort_custom(func(a: String, b: String) -> bool:
			return Collecting.worth_of(state, state.assets, a) > Collecting.worth_of(state, state.assets, b))
		for id: String in ids.slice(0, MOST / 2):
			var data: Dictionary = (c.pieces[id] as Dictionary).duplicate(true)
			data["id"] = id
			things.append({"kind": PIECE, "name": state.assets.valuables.name_of(id),
					"icon": "valuables/" + id, "data": data})
	var made := state.leisure.made.filter(
			func(thing: Dictionary) -> bool: return String(thing["state"]).is_empty())
	for thing: Dictionary in made.slice(-MOST / 4):
		things.append({"kind": MADE, "name": thing["name"], "icon": thing["icon"],
				"data": thing.duplicate()})
	for kept: Dictionary in state.leisure.keepsakes:
		if things.size() < MOST:
			things.append({"kind": KEEPSAKE, "name": GiftBox.name_of(kept),
					"icon": GiftBox.icon_of(state, kept), "data": kept.duplicate(true)})
	var out := {"things": things, "hobby": "", "skill": 0}
	for id: String in state.leisure.hobbies:
		if int(state.leisure.hobbies[id]) > int(out["skill"]):
			out.merge({"hobby": id, "skill": int(state.leisure.hobbies[id])}, true)
	return out


## The chosen thing is there when I'm born.
static func bring(state: GameState, assets: Assets, thing: Dictionary) -> void:
	var data: Dictionary = (thing["data"] as Dictionary).duplicate(true)
	if thing["kind"] == KEEPSAKE:
		data["from"] = 0  # somebody I don't know in this life
		data["age"] = 0
		state.leisure.keepsakes.append(data)
	elif thing["kind"] == MADE:
		data["id"] = 1
		data["age"] = int(data["age"])
		data["price"] = int(data["price"])
		data["of"] = TextFormat.line("Somebody else")
		state.leisure.made.append(data)
	else:
		var id := String(data["id"])
		if assets.valuables.piece(id).is_empty():
			return  # no longer in the game
		var piece := {"paid": 0, "got": 0, "how": "stork", "owners": []}
		for key: String in ["luck", "guess", "known", "condition", "fake"]:
			piece[key] = data[key]
		piece["condition"] = int(piece["condition"])
		Collecting.open(state, assets, func() -> void:
			state.finances.collection.pieces[id] = piece)
	state.log_with({"art": thing["icon"]}, TextFormat.line(
			"The stork brought me, and one piece of luggage that isn't my parents': %s.") % thing["name"])


## Old Soul: once I'm old enough for it, the hobby is there.
static func remember_hobby(state: GameState, hobbies: Hobbies) -> void:
	var id := String(state.player.flags.get(SOUL, ""))
	if id.is_empty() or state.player.age < int(hobbies.get_def(id).get("min_age", 0)):
		return
	state.player.flags.erase(SOUL)
	if hobbies.get_def(id).is_empty() or state.leisure.hobbies.has(id):
		return
	state.leisure.take_up(id, maxf(Hobbies.START_SKILL,
			float(state.player.flags.get(SOUL_SKILL, 0)) * LEARNED), state.player.age,
			hobbies.has_room(state))
	state.log_entry(TextFormat.line("I tried %s for the first time. My hands already knew how, and nobody can explain it.")
			% hobbies.name_of(id))
