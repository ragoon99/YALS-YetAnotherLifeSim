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
## about it, "known": an expert has looked at it, "condition", "fake", "paid", "got": my age then
## (-1 = not known)}.
var pieces: Dictionary = {}
## What the dealer has this year: the same without "got", with "id"; "paid" is the price.
var stock: Array[Dictionary] = []
var covered := false  # insured beyond what the home insurance pays
var played_age: int = -1  # my age when I last played with something
var full_sets: Dictionary = {}  # kind id -> my age when its set was first full
## The last piece a burglar took: {} or {"id", "worth", "paid", "age", "seen"}.
var stolen: Dictionary = {}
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
		var offer := _piece_from(item)
		offer["id"] = String(item["id"])
		c.stock.append(offer)
	c.covered = bool(d.get("covered", false))
	c.played_age = int(d.get("played_age", -1))
	c.full_sets = DataLoader.int_values(d.get("full_sets", {}))
	var lost: Dictionary = d.get("stolen", {})
	if not lost.is_empty():
		c.stolen = {"id": String(lost["id"]), "worth": int(lost["worth"]), "paid": int(lost["paid"]),
				"age": int(lost["age"]), "seen": bool(lost["seen"])}
	return c


static func _piece_from(d: Dictionary) -> Dictionary:
	return {
		"luck": float(d["luck"]),
		"guess": float(d["guess"]),
		"known": bool(d["known"]),
		"condition": int(d["condition"]),
		"fake": bool(d.get("fake", false)),
		"paid": int(d["paid"]),
		"got": int(d.get("got", -1)),
	}
