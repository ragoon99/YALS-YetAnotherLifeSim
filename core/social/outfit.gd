class_name Outfit
extends RefCounted
## What I picked at the mirror: {"cut", "dye", "glasses", "hat", "top", "jewels"}, ids from
## data/outfits.json. A part I never touched isn't there and follows my age; "" is nothing at all.
## My look (see Looks) stays as I was born, for my children. Choosing is in Wardrobe. Kept light:
## the menu shows me before the game has loaded.

const PATH := "res://data/outfits.json"
const MIN_AGE := 13
## From then on I wear glasses, unless I decided otherwise.
const GLASSES_AGE := 35
const SLOTS: Array[String] = ["glasses", "hat", "top", "jewels"]
## Hair that would stick out of a hat, and what it becomes under one.
const UNDER_HAT := {"bun": "bob", "curls": "short", "afro": "short", "puffs": "braids"}

static var _data := {}
static var _pieces := {}


## All parts as they are on me. "cut", "dye" and "top" are "" where I look as I always do.
static func worn(person: LifeCharacter) -> Dictionary:
	var out := {"cut": "", "dye": "", "glasses": "round" if person.age > GLASSES_AGE else "",
			"hat": "", "top": "", "jewels": ""}
	if person.age >= MIN_AGE:
		out.merge(person.outfit, true)
	return out


## What outfits.json says about a piece, {} for "".
static func piece(id: String) -> Dictionary:
	if id.is_empty():
		return {}
	data()
	return _pieces.get(id, {})


## Its drawing steps, see StickerArt.draw.
static func drawing(id: String) -> Array:
	return piece(id).get("drawing", [])


static func under_hat(cut: String) -> String:
	return UNDER_HAT.get(cut, cut)


## Takes off what needs that valuable, or everything that needs one ("" = all of them are gone).
static func lose(person: LifeCharacter, valuable := "") -> void:
	for slot: String in SLOTS:
		var needs := String(piece(person.outfit.get(slot, "")).get("needs", ""))
		if not needs.is_empty() and (valuable.is_empty() or needs == valuable):
			person.outfit.erase(slot)


## An outfit read from a save, without what doesn't exist.
static func from_dict(d: Dictionary) -> Dictionary:
	var out := {}
	for key: String in d:
		var id := String(d[key])
		if key in SLOTS and (id.is_empty() and key != "top" or piece(id).get("slot", "") == key) \
				or key == "cut" and has("cuts", id) or key == "dye" and has("dyes", id):
			out[key] = id
	return out


## list: "cuts" or "dyes".
static func has(list: String, id: String) -> bool:
	return (data()[list] as Array).any(func(def: Dictionary) -> bool: return def["id"] == id)


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JsonFile.read_json(PATH)
		for def: Dictionary in _data["pieces"]:
			_pieces[def["id"]] = def
	return _data
