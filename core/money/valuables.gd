class_name Valuables
extends RefCounted
## The things to collect (valuables.json): kinds, with five pieces each that make a set.
##
## Kind: {"id", "name", "one" (what one piece is), "set" (what all five are called), "growth" and
## "stdev" (yearly, 0.05 = 5%), "play"? (%s: the piece; for kinds one can play with), "young"?
## (true = sold to children too), "copy": {"hint" and "doubt" (what's odd about one, short and
## long), "real" and "fake" (what the expert says then), "back" (the buyer returns it), "caught"
## (the buyer had it checked)}}.
## Piece: {"id", "kind", "name", "value" (in good condition, when the market opens), "story",
## "was"?: {"item", "price", "resale"} (the shop item it was before v18)}.
## "hello" and "offers": what the dealer says. "experts": what an expert says about a worn, a good
## and a mint piece.
## "auction": what is said at the auction: "hello", "over" and "won" (lists), "none" (a lot nobody
## wants), "unmoved" (nobody minds a big jump) and "odd" (one per lot: that one is odd).
## "flea": {"piece", "line"}: what can be in the box at the flea market. "gifts":
## {"piece", "says", "log"}: what can be a birthday present (see Presents). "zoya": what its owner says.
## "attic": {"piece", "text"}: what can be in the attic.
## "owners": where a piece came from -> what the family says about whoever had it ("heir": it was
## left to them, "me": it was left to me). "notes": what lay beside the things left to me.
## Rival: {"id", "name" (short), "full", "kinds" (they always come for these), "wants", "habit",
## "jump" (what they do about a big one), "bids" (%s: the price), "scared"? and "keener"?: how they
## take a big jump, "got": they won a lot, "sold" and "took": they bought mine}.

const PATH := "res://data/valuables.json"
const SET_SIZE := 5

var kinds: Array[Dictionary] = []
var pieces: Array[Dictionary] = []
var hello: Array[String] = []
var offers: Array[String] = []
var experts: Array[String] = []
var rivals: Array[Dictionary] = []
var flea: Array[Dictionary] = []
var attic: Array[Dictionary] = []
var gifts: Array[Dictionary] = []
var zoya: Array[String] = []
var notes: Array[String] = []

var _owners := {}
var _says := {}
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
	rivals.assign(data.get("rivals", []))
	flea.assign(data.get("flea", []))
	attic.assign(data.get("attic", []))
	gifts.assign(data.get("gifts", []))
	zoya.assign(data.get("zoya", []))
	notes.assign(data.get("notes", []))
	_owners = data.get("owners", {})
	_says = data.get("auction", {})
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


func rival(id: String) -> Dictionary:
	for def in rivals:
		if def["id"] == id:
			return def
	return {}


## A line about the auction; pick chooses one where there are several.
func auction_line(key: String, pick := 0) -> String:
	var found: Variant = _says.get(key, "")
	if typeof(found) == TYPE_ARRAY:
		var list: Array = found
		found = list[pick % list.size()] if not list.is_empty() else ""
	return TextFormat.line(String(found)) if not String(found).is_empty() else ""


## What is said about a copy of this kind (see "copy" above).
func copy_line(piece_id: String, key: String) -> String:
	var lines: Dictionary = kind_of(piece_id)["copy"]
	return TextFormat.line(String(lines[key]))


## What the family says about somebody who had a piece. how: where they got it.
func owner_line(how: String, pick: int) -> String:
	var lines: Array = _owners.get(how, _owners["heir"])
	return TextFormat.line(String(lines[pick % lines.size()]))


## The "line" or "text" of a piece in a list of finds.
static func find_line(list: Array[Dictionary], piece_id: String, key: String) -> String:
	for def in list:
		if def["piece"] == piece_id:
			return TextFormat.line(String(def[key]))
	return ""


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
		var copy: Dictionary = def.get("copy", {})
		_need_texts(errors, where, copy, ["hint", "doubt", "real", "fake", "back", "caught"])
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
	for key: String in ["kinds", "hello", "offers", "zoya", "notes"]:
		if _list(data, key).is_empty():
			errors.append("%s: missing or empty list" % key)
	if _list(data, "experts").size() != Collection.Condition.size():
		errors.append("experts: needs a line per condition")
	_auction_problems(errors, data, count)
	_find_problems(errors, data, seen)
	return errors


static func _find_problems(errors: Array[String], data: Dictionary, piece_ids: Dictionary) -> void:
	for list: Array in [["flea", "line"], ["attic", "text"]]:
		if _list(data, list[0]).size() < FleaMarket.THINGS:
			errors.append("%s: too few" % list[0])
		for value: Variant in _list(data, list[0]):
			var def: Dictionary = value
			_need_texts(errors, list[0], def, ["piece", list[1]] as Array[String])
			if not piece_ids.has(def.get("piece")):
				errors.append("%s: unknown piece '%s'" % [list[0], def.get("piece")])
	var values := {}
	for def: Dictionary in _list(data, "pieces"):
		values[def.get("id")] = int(def.get("value", 0))
	for def: Dictionary in _list(data, "gifts"):
		_need_texts(errors, "gifts", def, ["piece", "says", "log"] as Array[String])
		if int(values.get(def.get("piece"), Presents.MAX_VALUE + 1)) > Presents.MAX_VALUE:
			errors.append("gifts: unknown or too dear '%s'" % def.get("piece"))
		if String(def.get("log", "")).count("%s") != 1:
			errors.append("gifts: log must name the giver once (%s)")
	var owners: Dictionary = data.get("owners", {})
	for key: String in ["dealer", "auction", "flea", "attic", "gift", "heir", "me"]:
		if _list(owners, key).is_empty():
			errors.append("owners: missing or empty %s" % key)


static func _auction_problems(errors: Array[String], data: Dictionary, kind_ids: Dictionary) -> void:
	var says: Dictionary = data.get("auction", {})
	for key: String in ["hello", "over", "won"]:
		if _list(says, key).is_empty():
			errors.append("auction: missing or empty %s" % key)
	_need_texts(errors, "auction", says, ["none", "unmoved"])
	if _list(says, "odd").size() != Auction.LOTS:
		errors.append("auction: needs an odd line per lot")
	var ids: Array[String] = []
	for value: Variant in _list(data, "rivals"):
		var def: Dictionary = value
		var where := String(def.get("id", "?"))
		ids.append(where)
		_need_texts(errors, where, def, ["id", "name", "full", "wants", "habit", "jump", "bids", "got",
				"sold", "took"])
		if String(def.get("bids", "")).count("%s") != 1:
			errors.append(where + ": bids must name the price once (%s)")
		for kind_id: Variant in _list(def, "kinds"):
			if not kind_ids.has(kind_id):
				errors.append("%s: unknown kind '%s'" % [where, kind_id])
	ids.sort()
	var known := Auction.RIVALS.duplicate()
	known.sort()
	if ids != known:
		errors.append("%s: must be %s" % ["rivals", ", ".join(known)])


static func _list(data: Dictionary, key: String) -> Array:
	return data[key] if typeof(data.get(key)) == TYPE_ARRAY else []


static func _need_texts(errors: Array[String], where: String, def: Dictionary,
		keys: Array[String]) -> void:
	for key in keys:
		if typeof(def.get(key)) != TYPE_STRING or String(def[key]).is_empty():
			errors.append("%s: missing %s" % [where, key])
