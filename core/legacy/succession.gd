class_name Succession
extends RefCounted
## Continuing the family after death: which children can take over, what they inherit, and
## which skill bonuses still apply. LifeGenerator.create_heir builds the heir's life.

## Bonuses that only work at birth (genes, starting stats, birth place); an heir already
## exists, so these are dropped.
const BIRTH_BONUSES: Array[String] = [
	"potential", "start_stat", "prodigy", "trait_slots", "choose_trait", "choose_country",
	"choose_city", "choose_siblings", "lost_luggage", "old_soul", "three_storks",
]


## Living children, oldest first: [{"id": int, "name": String, "age": int, "inherits": money,
## "things": how many of my pieces}].
static func heirs(state: GameState) -> Array[Dictionary]:
	var kids := state.living(["child"])
	kids.sort_custom(func(a: Relationship, b: Relationship) -> bool:
		return a.person.age > b.person.age)
	var shares := {}
	for share in Estate.heirs(state, state.assets):
		shares[share["id"]] = share
	var out: Array[Dictionary] = []
	for r in kids:
		var share: Dictionary = shares.get(r.person.id, {})
		out.append({
			"id": r.person.id,
			"person": r.person,
			"name": r.person.first_name,
			"full_name": r.person.full_name(),
			"age": r.person.age,
			"inherits": int(share.get("amount", 0)),
			"things": (share.get("things", []) as Array).size(),
		})
	return out


## The heir's share of the money (will first, then the default split).
static func inheritance(state: GameState, heir_id: int) -> int:
	return int(_share(state, heir_id).get("amount", 0))


## The pieces an heir gets.
static func things(state: GameState, heir_id: int) -> Array[String]:
	var out: Array[String] = []
	out.assign(_share(state, heir_id).get("things", []))
	return out


static func _share(state: GameState, heir_id: int) -> Dictionary:
	for share in Estate.heirs(state, state.assets):
		if int(share["id"]) == heir_id:
			return share
	return {}


## The profile's bonuses without the ones that only apply at birth.
static func heir_bonuses(bonuses: Dictionary) -> Dictionary:
	var out := bonuses.duplicate(true)
	for key in BIRTH_BONUSES:
		out.erase(key)
	return out
