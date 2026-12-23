class_name Valuables
extends RefCounted
## The things to collect (valuables.json): kinds, with five pieces each that make a set.
##
## Kind: {"id", "name", "one" (what one piece is), "set" (what all five are called), "growth" and
## "stdev" (yearly, 0.05 = 5%), "play"? (%s: the piece; for kinds one can play with), "young"?
## (true = sold to children too)}.
## Piece: {"id", "kind", "name", "value" (in good condition, when the market opens), "story",
## "was"?: {"item", "price", "resale"} (the shop item it was before v18)}.
## "hello" and "offers": what the dealer says. "experts": what an expert says about a worn, a good
## and a mint piece.

const PATH := "res://data/valuables.json"
const SET_SIZE := 5

var kinds: Array[Dictionary] = []
var pieces: Array[Dictionary] = []
var hello: Array[String] = []
var offers: Array[String] = []
var experts: Array[String] = []

var _kinds := {}  # id -> def
var _pieces := {}


func load_file(path: String = PATH) -> void:
	set_data(DataLoader.load_dict(path))


func set_data(data: Dictionary) -> void:
	kinds.assign(data.get("kinds", []))
	pieces.assign(data.get("pieces", []))
	hello.assign(data.get("hello", []))
	offers.assign(data.get("offers", []))
	experts.assign(data.get("experts", []))
	_kinds.clear()
	_pieces.clear()
	for def in kinds:
		_kinds[def["id"]] = def
	for def in pieces:
		_pieces[def["id"]] = def


func is_ready() -> bool:
	return not pieces.is_empty()


func kind(id: String) -> Dictionary:
	return _kinds.get(id, {})


func piece(id: String) -> Dictionary:
	return _pieces.get(id, {})


func kind_of(piece_id: String) -> Dictionary:
	return kind(String(piece(piece_id).get("kind", "")))


func name_of(piece_id: String) -> String:
	return TextFormat.line(String(piece(piece_id).get("name", piece_id)))


## Ids of a kind's pieces, in the order they stand on the shelf.
func set_of(kind_id: String) -> Array[String]:
	var out: Array[String] = []
	for def in pieces:
		if def["kind"] == kind_id:
			out.append(String(def["id"]))
	return out


## Problems in valuables.json data, as "<id>: <problem>" lines. Used by the linter.
static func validate(data: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var count := {}
	for value: Variant in _list(data, "kinds"):
		var def: Dictionary = value
		var where := String(def.get("id", "?"))
		if count.has(where):
			errors.append(where + ": duplicate id")
		count[where] = 0
		_need_texts(errors, where, def, ["id", "name", "one", "set"])
		for key: String in ["growth", "stdev"]:
			if typeof(def.get(key)) not in [TYPE_INT, TYPE_FLOAT]:
				errors.append("%s: %s must be a number" % [where, key])
		if def.has("play") and String(def["play"]).count("%s") != 1:
			errors.append(where + ": play must name the piece once (%s)")
	var seen := {}
	for value: Variant in _list(data, "pieces"):
		var def: Dictionary = value
		var where := String(def.get("id", "?"))
		if seen.has(where):
			errors.append(where + ": duplicate id")
		seen[where] = true
		_need_texts(errors, where, def, ["id", "kind", "name", "story"])
		if typeof(def.get("value")) not in [TYPE_INT, TYPE_FLOAT] or float(def["value"]) <= 0.0:
			errors.append(where + ": value must be positive")
		if not count.has(def.get("kind")):
			errors.append("%s: unknown kind '%s'" % [where, def.get("kind")])
		else:
			count[def["kind"]] += 1
	for id: String in count:
		if count[id] != SET_SIZE:
			errors.append("%s: has %d pieces, not %d" % [id, count[id], SET_SIZE])
	for key: String in ["kinds", "hello", "offers"]:
		if _list(data, key).is_empty():
			errors.append("%s: missing or empty list" % key)
	if _list(data, "experts").size() != Collection.Condition.size():
		errors.append("experts: needs a line per condition")
	return errors


static func _list(data: Dictionary, key: String) -> Array:
	return data[key] if typeof(data.get(key)) == TYPE_ARRAY else []


static func _need_texts(errors: Array[String], where: String, def: Dictionary,
		keys: Array[String]) -> void:
	for key in keys:
		if typeof(def.get(key)) != TYPE_STRING or String(def[key]).is_empty():
			errors.append("%s: missing %s" % [where, key])
