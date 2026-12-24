class_name Will
extends RefCounted
## My will, and who gets what in the end. Special gifts (Finances.gifts) go first, then the rest of
## my things (Finances.will_things: sold, shared out fairly or all to one person), then the money
## (Finances.will: percentages; the rest goes to my family as usual, see Estate.default_shares).
## Debts come before gifts: things are sold until they're paid. Whoever has died gets nothing.

const FAIR := "fair"
const STEP := 5  # percent, for my own shares

enum Mode { FAMILY, ONE, SHARES }


# --- who gets what

## Who gets my pieces: piece id -> person id. The others are sold.
static func things(state: GameState, assets: Assets) -> Dictionary:
	var c := state.finances.collection
	var out := {}
	if assets == null or c.pieces.is_empty():
		return out
	for id: String in c.pieces:
		var to := int(state.finances.gifts.get(id, 0))
		if to != 0 and person(state, to) != null:
			out[id] = to
	var gifts := out.keys()
	var mode := state.finances.will_things
	if mode == FAIR:
		out.merge(_shared(state, assets, out))
	elif not mode.is_empty() and person(state, mode.to_int()) != null:
		for id: String in c.pieces:
			if not out.has(id):
				out[id] = mode.to_int()
	_pay_debts(state, assets, out, gifts)
	return out


## Who can be in my will: everybody I know but the people from work.
static func people(state: GameState) -> Array[Relationship]:
	return state.living().filter(func(r: Relationship) -> bool: return not r.kind in Crew.KINDS)


## Somebody in my will who is still alive, or null.
static func person(state: GameState, person_id: int) -> Relationship:
	var r := state.find_relation(person_id)
	return r if r != null and r.is_alive() else null


## Living relations with a share of the money: [{"relation": Relationship, "percent": int}].
static func entries(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for key: String in state.finances.will:
		var r := person(state, key.to_int())
		if r != null and int(state.finances.will[key]) > 0:
			out.append({"relation": r, "percent": int(state.finances.will[key])})
	return out


## Percent of my money given away; the dead don't count.
static func total(state: GameState) -> int:
	var sum := 0
	for entry in entries(state):
		sum += int(entry["percent"])
	return sum


static func money_mode(state: GameState) -> Mode:
	var given := entries(state)
	return Mode.FAMILY if given.is_empty() \
			else Mode.ONE if given.size() == 1 and int(given[0]["percent"]) == 100 \
			else Mode.SHARES


# --- writing it

## Sets a person's share of the money (0 removes them). False if the total would pass 100%.
static func set_share(state: GameState, person_id: int, percent: int) -> bool:
	var will := state.finances.will
	var key := str(person_id)
	for other: String in will.keys():
		if person(state, other.to_int()) == null:
			will.erase(other)
	var others := total(state) - int(will.get(key, 0))
	if percent < 0 or others + percent > 100 or person(state, person_id) == null:
		return false
	if percent == 0:
		will.erase(key)
	else:
		will[key] = percent
	return true


## All my money to one person, or (0) to my family as usual.
static func give_money(state: GameState, person_id: int) -> void:
	state.finances.will.clear()
	if person_id != 0:
		set_share(state, person_id, 100)


## mode: "" (sell them), FAIR or a person's id.
static func give_things(state: GameState, mode: String) -> void:
	state.finances.will_things = mode


## Leaves a piece to somebody (0 = takes it back), with its whole set when that's full.
static func give_piece(state: GameState, assets: Assets, id: String, person_id: int) -> void:
	for one in goes_with(state, assets, id):
		if person_id == 0:
			state.finances.gifts.erase(one)
		elif person(state, person_id) != null:
			state.finances.gifts[one] = person_id


## The pieces that stay together with this one: its set when it's full, else only itself.
static func goes_with(state: GameState, assets: Assets, id: String) -> Array[String]:
	var c := state.finances.collection
	var kind_id := String(assets.valuables.piece(id)["kind"])
	if Collecting.is_full(c, assets.valuables, kind_id):
		return assets.valuables.set_of(kind_id)
	return [id] as Array[String]


# --- the sums

# Shares out what isn't given away yet: the dearest first, each to the child who has the least.
# taken: piece id -> person id. A full set counts as one thing.
static func _shared(state: GameState, assets: Assets, taken: Dictionary) -> Dictionary:
	var kids := state.living(["child"])
	var out := {}
	if kids.is_empty():
		return out
	kids.sort_custom(func(a: Relationship, b: Relationship) -> bool:
		return (a.person.age > b.person.age if a.person.age != b.person.age
				else a.person.id < b.person.id))
	var ids: Array[String] = []
	for id: String in state.finances.collection.pieces:
		if not taken.has(id):
			ids.append(id)
	ids.sort()
	var lots: Array[Dictionary] = []
	var seen := {}
	for id in ids:
		if seen.has(id):
			continue
		var group := goes_with(state, assets, id)
		if not group.all(func(one: String) -> bool: return one in ids):
			group = [id]
		var worth := 0
		for one in group:
			seen[one] = true
			worth += Collecting.worth_in(state, assets, one, ids)
		lots.append({"ids": group, "worth": worth})
	lots.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["worth"] > b["worth"] if a["worth"] != b["worth"] else a["ids"][0] < b["ids"][0])
	var has: Array[int] = []
	has.resize(kids.size())
	has.fill(0)
	for lot in lots:
		var least := has.find(has.min())
		has[least] += int(lot["worth"])
		for id: String in lot["ids"]:
			out[id] = kids[least].person.id
	return out


# Takes back things, the dearest first and special gifts last, until what's left isn't debt.
static func _pay_debts(state: GameState, assets: Assets, out: Dictionary, gifts: Array) -> void:
	if out.is_empty() or Estate.net_worth(state, assets, out) >= 0:
		return
	var order := out.keys()
	order.sort_custom(func(a: String, b: String) -> bool:
		if (a in gifts) != (b in gifts):
			return b in gifts
		var first := Collecting.worth_of(state, assets, a)
		var second := Collecting.worth_of(state, assets, b)
		return first > second if first != second else a < b)
	for id: String in order:
		out.erase(id)
		if Estate.net_worth(state, assets, out) >= 0:
			return
