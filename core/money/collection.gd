class_name Collection
extends RefCounted
## What I collect, saved with Finances: how each kind is doing, my pieces and what the dealer has
## this year. It has a random generator of its own, so the rest of a life doesn't change with it.
## The rules are in Collecting, the pieces themselves in Valuables.

enum Condition { WORN, GOOD, MINT }

const YEARS := 5  # levels kept per kind, this year's included
const LEVEL_MIN := 0.25
const LEVEL_MAX := 8.0

## Piece id -> {"luck": how its real worth differs from the usual, "guess": how wrong people are
## about it, "known": an expert has looked at it, "condition", "fake": it's a copy (see Copies),
## "paid", "got": my age then (-1 = not known), "how": where from ("dealer", "auction", "flea",
## "attic", "gift", "heir" or ""), "owners": who had it before me, oldest first (see Heirlooms)}, and
## "giver": {"id", "name"} if it was a present (see Presents).
var pieces: Dictionary = {}
## What the dealer has this year: the same without "got", with "id"; "paid" is the price.
var stock: Array[Dictionary] = []
var covered := false  # insured beyond what the home insurance pays
var played_age: int = -1  # my age when I last played with something
var full_sets: Dictionary = {}  # kind id -> my age when its set was first full
## The last piece a burglar took: {} or {"id", "worth", "paid", "age", "seen"}.
var stolen: Dictionary = {}
## This year's lots at the auction (see Auction): like stock, with "start", "who" (the rivals'
## ids) and "result": {} until the hammer falls, then {"who": "me", a rival or "", "price", "last": my
## last bid}. "odd": something is wrong with it, "asked": what an expert said then ("", "real" or
## "copy").
var lots: Array[Dictionary] = []
var lots_age: int = -1  # my age when they came in
## The lot I'm bidding on, {} for none (see Auction.enter). Saved, so leaving the game doesn't
## undo a bid.
var live: Dictionary = {}
## The last piece of mine that was in a sale: {} or {"id", "price", "who", "home" (it didn't
## sell), "floor", "paid", "age"}.
var sale: Dictionary = {}
## A copy I sold as a real one, until next year: {} or {"id", "piece", "back" (what I'd pay back),
## "lied": I knew, "age"} (see Copies.result).
var returned: Dictionary = {}
## This year's box at the flea market: like stock, "paid" is the price. box_at: the one I'm
## looking at; behind the last one the box is gone.
var box: Array[Dictionary] = []
var box_at: int = 0
var box_age: int = -1  # my age when it came in
## What I found in the attic, until I decide: {} or like stock. attic_age: my age then, -1 = never.
var attic: Dictionary = {}
var attic_age: int = -1
## What was left to me when this life began: {} or {"ids", "gender" (of who left it), "seen"}.
var left: Dictionary = {}
## The last real birthday present: {} or {"id", "seen"} (see Presents).
var present: Dictionary = {}
## Pieces of mine, or of my family, in a time capsule: like pieces.
var buried: Dictionary = {}
var _levels: Dictionary = {}  # kind id -> how much it's worth against the start, last years'
var _rng := LifeRng.new()


func is_open() -> bool:
	return not _levels.is_empty()


## Starts with a few years behind it.
func open(data: Valuables, seed_value: int) -> void:
	_rng = LifeRng.new(seed_value)
	for kind in data.kinds:
		_levels[kind["id"]] = [1.0]
	for i in YEARS - 1:
		move_levels(data)


## A year goes by for every kind, each on its own.
func move_levels(data: Valuables) -> void:
	for kind in data.kinds:
		var list: Array = _levels.get(kind["id"], [1.0])
		var move := clampf(1.0 + _rng.gauss(float(kind["growth"]), float(kind["stdev"])), 0.5, 1.6)
		list.append(clampf(float(list[-1]) * move, LEVEL_MIN, LEVEL_MAX))
		_levels[kind["id"]] = list.slice(-YEARS)


## Levels of the last years, oldest first.
func levels(kind_id: String) -> Array[float]:
	var out: Array[float] = []
	out.assign(_levels.get(kind_id, [1.0]))
	return out


func chance(p: float) -> bool:
	return _rng.chance(p)


func choose(list: Array) -> Variant:
	return _rng.pick(list)


func between(from: float, to: float) -> float:
	return lerpf(from, to, _rng.randf())


func has(id: String) -> bool:
	return pieces.has(id)


## Mine, for sale somewhere or on its way back: there's only one of each piece.
func is_taken(id: String) -> bool:
	return has(id) or buried.has(id) or stock_index(id) >= 0 or lot_index(id) >= 0 or returned.get("id", "") == id \
			or attic.get("id", "") == id or box.any(func(b: Dictionary) -> bool: return b["id"] == id)


## Where among this year's lots a piece is, -1 if it isn't.
func lot_index(id: String) -> int:
	for i in lots.size():
		if lots[i]["id"] == id:
			return i
	return -1


## Where in the dealer's stock a piece is, -1 if it isn't.
func stock_index(id: String) -> int:
	for i in stock.size():
		if stock[i]["id"] == id:
			return i
	return -1


func clear() -> void:
	pieces.clear()
	covered = false


func to_dict() -> Dictionary:
	return {
		"pieces": pieces.duplicate(true),
		"stock": stock.duplicate(true),
		"covered": covered,
		"played_age": played_age,
		"full_sets": full_sets.duplicate(),
		"stolen": stolen.duplicate(),
		"lots": lots.duplicate(true),
		"lots_age": lots_age,
		"live": live.duplicate(true),
		"sale": sale.duplicate(),
		"returned": returned.duplicate(true),
		"box": box.duplicate(true),
		"box_at": box_at,
		"box_age": box_age,
		"attic": attic.duplicate(true),
		"attic_age": attic_age,
		"left": left.duplicate(true),
		"present": present.duplicate(),
		"buried": buried.duplicate(true),
		"levels": _levels.duplicate(true),
		"rng": _rng.to_dict(),
	}


static func from_dict(d: Dictionary) -> Collection:
	var c := Collection.new()
	var saved_levels: Dictionary = d.get("levels", {})
	if saved_levels.is_empty():
		return c
	for id: String in saved_levels:
		c._levels[id] = (saved_levels[id] as Array).map(func(v: Variant) -> float: return float(v))
	c._rng = LifeRng.from_dict(d.get("rng", {}))
	var saved_pieces: Dictionary = d.get("pieces", {})
	for id: String in saved_pieces:
		c.pieces[id] = _piece_from(saved_pieces[id])
	var saved_stock: Array = d.get("stock", [])
	for item: Dictionary in saved_stock:
		c.stock.append(_find_from(item))
	var in_ground: Dictionary = d.get("buried", {})
	for id: String in in_ground:
		c.buried[id] = _piece_from(in_ground[id])
	c.covered = bool(d.get("covered", false))
	c.played_age = int(d.get("played_age", -1))
	c.full_sets = DataLoader.int_values(d.get("full_sets", {}))
	var lost: Dictionary = d.get("stolen", {})
	if not lost.is_empty():
		c.stolen = {"id": String(lost["id"]), "worth": int(lost["worth"]), "paid": int(lost["paid"]),
				"age": int(lost["age"]), "seen": bool(lost["seen"])}
	c._read_auction(d)
	c._read_finds(d)
	return c


func _read_auction(d: Dictionary) -> void:
	lots_age = int(d.get("lots_age", -1))
	var saved_lots: Array = d.get("lots", [])
	for item: Dictionary in saved_lots:
		var lot := _piece_from(item)
		var result: Dictionary = item["result"]
		lot.merge({"id": String(item["id"]), "start": int(item["start"]), "who": item["who"],
				"odd": bool(item.get("odd", false)), "asked": String(item.get("asked", "")),
				"result": {} if result.is_empty()
				else {"who": String(result["who"]), "price": int(result["price"]),
				"last": int(result["last"])}})
		lots.append(lot)
	var bidding: Dictionary = d.get("live", {})
	if not bidding.is_empty():
		live = bidding.duplicate(true)
		for key: String in ["price", "last", "floor"]:
			live[key] = int(bidding[key])
	var sold: Dictionary = d.get("sale", {})
	if not sold.is_empty():
		sale = {"id": String(sold["id"]), "price": int(sold["price"]), "who": String(sold["who"]),
				"home": bool(sold["home"]), "floor": int(sold["floor"]), "paid": int(sold["paid"]),
				"age": int(sold["age"])}


func _read_finds(d: Dictionary) -> void:
	var sold: Dictionary = d.get("returned", {})
	if not sold.is_empty():
		returned = {"id": String(sold["id"]), "piece": _piece_from(sold["piece"]),
				"back": int(sold["back"]), "lied": bool(sold["lied"]), "age": int(sold["age"])}
	var saved_box: Array = d.get("box", [])
	for item: Dictionary in saved_box:
		box.append(_find_from(item))
	box_at = int(d.get("box_at", 0))
	box_age = int(d.get("box_age", -1))
	var found: Dictionary = d.get("attic", {})
	if not found.is_empty():
		attic = _find_from(found)
	attic_age = int(d.get("attic_age", -1))
	var got: Dictionary = d.get("present", {})
	if not got.is_empty():
		present = {"id": String(got["id"]), "seen": bool(got["seen"])}
	var inherited: Dictionary = d.get("left", {})
	if not inherited.is_empty():
		left = {"ids": inherited["ids"], "gender": String(inherited["gender"]),
				"seen": bool(inherited["seen"])}


static func _find_from(d: Dictionary) -> Dictionary:
	var piece := _piece_from(d)
	piece["id"] = String(d["id"])
	return piece


static func _piece_from(d: Dictionary) -> Dictionary:
	var owners: Array = d.get("owners", [])
	var piece := {
		"luck": float(d["luck"]),
		"guess": float(d["guess"]),
		"known": bool(d["known"]),
		"condition": int(d["condition"]),
		"fake": bool(d.get("fake", false)),
		"paid": int(d["paid"]),
		"got": int(d.get("got", -1)),
		"how": String(d.get("how", "")),
		"owners": owners.map(func(o: Dictionary) -> Dictionary:
			return {"name": String(o["name"]), "gender": String(o["gender"]), "from": int(o["from"]),
					"to": int(o["to"]), "how": String(o["how"])}),
	}
	if d.has("giver"):
		var giver: Dictionary = d["giver"]
		piece["giver"] = {"id": int(giver["id"]), "name": String(giver["name"])}
	return piece
