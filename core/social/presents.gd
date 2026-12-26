class_name Presents
extends RefCounted
## A real present on my birthday, once in a while: a piece for my collection from somebody I'm
## really close to, instead of their usual gift (see Gifts). What it can be, and what they say with
## it, is in "gifts" in valuables.json. The piece remembers who gave it ("giver").

const CLOSENESS := 80
## The chance with one really close person; each further one adds DECAY times as much.
const CHANCE := 0.1
const DECAY := 0.6
const MOST_GIVERS := 5
const BIG_BIRTHDAYS: Array[int] = [18, 30, 50]
const BIG_TIMES := 2.0
const MAX_VALUE := 1000  # usual worth, so it's never a jackpot
const HAPPINESS := 5
const HOW := "gift"


## Those who could give me something real this year: close, old enough, and somebody who gives me
## birthday gifts at all (not an ex).
static func givers(state: GameState) -> Array[Relationship]:
	return state.living().filter(func(r: Relationship) -> bool:
		return r.closeness >= CLOSENESS and r.person.age > Gifts.HANDMADE_MAX_AGE \
				and float(state.gift_data.givers.get(r.kind, 0.0)) > 0.0)


static func chance(count: int, age: int) -> float:
	var sum := 0.0
	for i in mini(count, MOST_GIVERS):
		sum += CHANCE * pow(DECAY, i)
	return sum * (BIG_TIMES if age in BIG_BIRTHDAYS else 1.0)


## Pieces I could get: not mine, not somewhere for sale, and nothing for grown-ups before I'm one.
static func pool(state: GameState) -> Array[Dictionary]:
	var c := state.finances.collection
	var data := state.assets.valuables
	return data.gifts.filter(func(def: Dictionary) -> bool:
		var id := String(def["piece"])
		return not c.is_taken(id) and (state.player.age >= Collecting.ADULT_AGE
				or data.kind_of(id).has("young")))


## Puts this year's present on my shelf, if there is one. Returns who gave it, or null; note() tells
## the log.
static func maybe(state: GameState) -> Relationship:
	if state.assets == null or state.gift_data == null or not Collecting.can_collect(state):
		return null
	var close := givers(state)
	if close.is_empty() or not state.rng.chance(chance(close.size(), state.player.age)):
		return null
	var list := pool(state)
	if list.is_empty():
		return null
	var r: Relationship = state.rng.pick(close)
	give(state, r, state.rng.pick(list))
	return r


## def: from "gifts" in valuables.json.
static func give(state: GameState, r: Relationship, def: Dictionary) -> void:
	var c := state.finances.collection
	var id := String(def["piece"])
	Collecting.take(state, state.assets, Collecting.find(c, id), 0, HOW)
	var giver := {"id": r.person.id, "name": r.person.first_name}
	c.pieces[id]["giver"] = giver
	c.present = {"id": id, "seen": false}
	r.last_gift = ""
	state.player.add_stat("happiness", HAPPINESS)


## Logs the present r just gave me.
static func note(state: GameState, r: Relationship) -> void:
	var id := String(state.finances.collection.present["id"])
	state.log_with({"person": r.person.id, "art": "valuables/" + id}, Valuables.find_line(
			state.assets.valuables.gifts, id, "log") % r.person.first_name, "present")


## Who gave me a piece: {"name", "person" (null when I've lost touch), "age": mine then}, or {}.
static func giver_view(state: GameState, piece: Dictionary) -> Dictionary:
	if not piece.has("giver"):
		return {}
	var giver: Dictionary = piece["giver"]
	var r := state.find_relation(int(giver["id"]))
	return {"name": giver["name"], "person": r.person if r != null else null, "age": piece["got"]}


## Whether a log entry tells about the present I haven't unwrapped yet.
static func is_secret(state: GameState, entry: Dictionary) -> bool:
	var present := state.finances.collection.present
	return entry.get("kind", "") == "present" and not present.is_empty() and not present["seen"] \
			and int(entry["age"]) == state.player.age and entry["art"] == "valuables/" + present["id"]


## The present I haven't seen yet, for its sheet: a giver's view with "id", "piece" (its name) and
## "says". {} when there's none, or a burglar was faster.
static func view(state: GameState) -> Dictionary:
	var c := state.finances.collection
	if c.present.is_empty() or c.present["seen"] or not c.has(c.present["id"]):
		return {}
	var id := String(c.present["id"])
	var out := giver_view(state, c.pieces[id])
	if out.is_empty():
		return {}
	var data := state.assets.valuables
	out.merge({"id": id, "piece": data.name_of(id),
			"says": Valuables.find_line(data.gifts, id, "says")})
	return out
