class_name StickerSets
extends RefCounted
## What stands in the sticker room at each stage of life, from data/sticker_rooms.json: colours,
## furniture behind and in front of me, my size and clothes, and the things stuck on. The menu
## draws a room too, so the drawings are data instead of more script to load.

const PATH := "res://data/sticker_rooms.json"
## What I own or went through: RoomScene.show_room's info keys. They come after the stage's own.
const MINE: Array[String] = ["degree", "wedding", "car", "cat"]

static var _data: Dictionary = {}


static func stage_data(stage: String) -> Dictionary:
	return (_all()["stages"] as Dictionary)[stage]


static func thing_data(thing: String) -> Dictionary:
	return (_all()["things"] as Dictionary)[thing]


## The things there now, the furthest first. Some stage things make room for one of mine.
static func things(stage: String, info: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if stage == "elder" and info.get("memory") != null:
		out.append("memory")
	for thing: String in stage_data(stage)["things"]:
		if not info.get(thing_data(thing).get("gives_way_to", ""), false):
			out.append(thing)
	if stage_data(stage).has("bare"):
		return out
	for thing in MINE:
		if info[thing]:
			out.append(thing)
	return out


## The drawing "behind" or "in_front" of the people. "night" has other colours for some at night.
static func steps(of: Dictionary, part: String, dark: bool) -> Array:
	var drawing: Array = of[part]
	var night: Dictionary = of.get("night", {})
	if not dark or night.is_empty():
		return drawing
	return drawing.map(func(step: Array) -> Array:
		if step.size() < 3 or not night.has(step[2]):
			return step
		var changed := step.duplicate()
		changed[2] = night[step[2]]
		return changed)


## Where this thing is, with room for its edge.
static func area(thing: String, stage: String) -> Rect2:
	var place: Array = thing_data(thing)["area"]
	var rect := Rect2(place[0], place[1], place[2], place[3])
	if thing != "wedding":
		return rect
	var spot := wedding_spot(stage)
	return Rect2(rect.position * spot.z + Vector2(spot.x, spot.y), rect.size * spot.z)


## How far the wedding photo hangs from its first place, and its size as z.
static func wedding_spot(stage: String) -> Vector3:
	var spot: Array = stage_data(stage).get("wedding", [0, 0, 1])
	return Vector3(spot[0], spot[1], spot[2])


static func _all() -> Dictionary:
	if _data.is_empty():
		_data = JsonFile.read_json(PATH)
	return _data
