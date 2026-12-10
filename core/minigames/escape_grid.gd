class_name EscapeGrid
extends RefCounted
## Prison escape minigame: a SIZE×SIZE yard at night. The player starts at the bottom and
## must reach the gap in the top wall. Guards walk fixed back-and-forth routes and see
## their own tile plus VISION tiles ahead (walls block sight). Each turn the player moves
## one tile or waits, then the guards step. Agility adds spare moves, Perception previews
## where guards go next. Every yard is checked to be solvable within its move budget.
##
## Yard: {"size", "start": Vector2i, "gap": Vector2i, "walls": Array[Vector2i],
## "guards": [{"route": Array[Vector2i], "offset": int}], "moves": int, "preview": int}.
## Row 0 is the outer wall: only the gap can be entered.

const SIZE := 7
const VISION := 2
const WALLS := 6
## Guards patrol these rows; the player starts below them.
const GUARD_ROWS: Array[int] = [1, 3, 5]
const MIN_ROUTE := 3
## Spare moves over the shortest escape: base plus one per AGILITY_PER_MOVE agility.
const SPARE_MOVES := 1
const AGILITY_PER_MOVE := 25
## Guard steps previewed: one per PERCEPTION_PER_STEP perception, at most MAX_PREVIEW.
const PERCEPTION_PER_STEP := 35
const MAX_PREVIEW := 2
const MAX_TRIES := 50
const DIRS: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]


## A solvable yard built with the life's RNG.
static func build(state: GameState) -> Dictionary:
	var rng := state.rng
	var p := state.player
	var yard := {}
	for i in MAX_TRIES:
		yard = _random_yard(rng)
		var shortest := shortest_escape(yard)
		if shortest > 0:
			yard["moves"] = shortest + SPARE_MOVES + p.get_attr("agility") / AGILITY_PER_MOVE
			break
		yard = {}
	if yard.is_empty():
		# Practically unreachable; an empty yard is always solvable.
		yard = {"size": SIZE, "start": Vector2i(SIZE / 2, SIZE - 1), "gap": Vector2i(SIZE / 2, 0),
				"walls": [] as Array[Vector2i], "guards": []}
		yard["moves"] = shortest_escape(yard) + SPARE_MOVES
	yard["preview"] = mini(p.get_attr("perception") / PERCEPTION_PER_STEP, MAX_PREVIEW)
	return yard


## Where a guard stands at turn t (back and forth along its route).
static func guard_at(guard: Dictionary, t: int) -> Vector2i:
	var route: Array = guard["route"]
	if route.size() == 1:
		return route[0]
	var period := 2 * (route.size() - 1)
	var i := (t + int(guard.get("offset", 0))) % period
	return route[i if i < route.size() else period - i]


## The direction a guard faces at turn t: where it walks next.
static func facing(guard: Dictionary, t: int) -> Vector2i:
	return guard_at(guard, t + 1) - guard_at(guard, t)


## Tiles any guard sees at turn t.
static func seen_tiles(yard: Dictionary, t: int) -> Dictionary:
	var out := {}
	var walls: Array = yard["walls"]
	var guards: Array = yard["guards"]
	for g: Dictionary in guards:
		var pos := guard_at(g, t)
		var dir := facing(g, t)
		out[pos] = true
		for k in range(1, VISION + 1):
			var tile := pos + dir * k
			if not in_yard(tile) or tile in walls:
				break
			out[tile] = true
	return out


static func in_yard(tile: Vector2i) -> bool:
	return tile.x >= 0 and tile.y >= 0 and tile.x < SIZE and tile.y < SIZE


## Whether the player may move from `from` by dir (Vector2i.ZERO waits).
static func can_move(yard: Dictionary, from: Vector2i, dir: Vector2i) -> bool:
	var to := from + dir
	if not in_yard(to) or (to.y == 0 and to != yard["gap"]):
		return false
	return to not in (yard["walls"] as Array)


## Replays moves (directions). Returns {"outcome": "escaped" | "caught" | "dawn" | "playing",
## "pos": Vector2i, "turn": int}. Bad moves count as waiting.
static func play(yard: Dictionary, moves: Array) -> Dictionary:
	var pos: Vector2i = yard["start"]
	var t := 0
	for m: Variant in moves:
		if t >= int(yard["moves"]):
			break
		var dir: Vector2i = m if m is Vector2i else Vector2i.ZERO
		if dir.length_squared() > 1 or not can_move(yard, pos, dir):
			dir = Vector2i.ZERO
		pos += dir
		t += 1
		if pos == yard["gap"]:
			return {"outcome": "escaped", "pos": pos, "turn": t}
		if seen_tiles(yard, t).has(pos):
			return {"outcome": "caught", "pos": pos, "turn": t}
	var outcome := "dawn" if t >= int(yard["moves"]) else "playing"
	return {"outcome": outcome, "pos": pos, "turn": t}


## Fewest turns to reach the gap unseen (waiting allowed), or -1.
static func shortest_escape(yard: Dictionary, limit: int = 40) -> int:
	var path := solve(yard, limit)
	return path.size() if not path.is_empty() else -1


## A shortest list of moves that escapes, or [] if none within limit turns. Breadth-first
## over (tile, turn); guard routes repeat, so a long enough limit is exhaustive.
static func solve(yard: Dictionary, limit: int = 40) -> Array[Vector2i]:
	var start: Vector2i = yard["start"]
	var none: Array[Vector2i] = []
	if seen_tiles(yard, 0).has(start):
		return none
	# Per turn: tile -> [previous tile, move].
	var steps: Array[Dictionary] = [{start: []}]
	for t in range(1, limit + 1):
		var seen := seen_tiles(yard, t)
		var next := {}
		for pos: Vector2i in steps[t - 1]:
			for dir: Vector2i in DIRS + [Vector2i.ZERO]:
				var to := pos + dir
				if not can_move(yard, pos, dir) or next.has(to):
					continue
				if to == yard["gap"]:
					next[to] = [pos, dir]
					steps.append(next)
					return _path(steps, to)
				if not seen.has(to):
					next[to] = [pos, dir]
		if next.is_empty():
			return none
		steps.append(next)
	return none


static func _path(steps: Array[Dictionary], end: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var at := end
	for t in range(steps.size() - 1, 0, -1):
		var link: Array = steps[t][at]
		out.push_front(link[1])
		at = link[0]
	return out


static func _random_yard(rng: LifeRng) -> Dictionary:
	var start := Vector2i(rng.randi_range(0, SIZE - 1), SIZE - 1)
	var gap := Vector2i(rng.randi_range(0, SIZE - 1), 0)
	var guards: Array[Dictionary] = []
	for row in GUARD_ROWS:
		var length := rng.randi_range(MIN_ROUTE, SIZE)
		var left := rng.randi_range(0, SIZE - length)
		var route: Array[Vector2i] = []
		for x in range(left, left + length):
			route.append(Vector2i(x, row))
		if rng.chance(0.5):
			route.reverse()
		var period := 2 * (length - 1)
		guards.append({"route": route, "offset": rng.randi_range(0, period - 1)})
	var walls: Array[Vector2i] = []
	while walls.size() < WALLS:
		var tile := Vector2i(rng.randi_range(0, SIZE - 1), rng.randi_range(1, SIZE - 1))
		if tile == start or tile.y in GUARD_ROWS or tile in walls:
			continue
		walls.append(tile)
	return {"size": SIZE, "start": start, "gap": gap, "walls": walls, "guards": guards}
