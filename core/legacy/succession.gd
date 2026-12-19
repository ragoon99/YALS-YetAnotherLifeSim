class_name Succession
extends RefCounted
## Continuing the family after death: which children can take over, what they inherit, and
## which skill bonuses still apply. LifeGenerator.create_heir builds the heir's life.

## Bonuses that only work at birth (genes, starting stats, birth place); an heir already
## exists, so these are dropped.
const BIRTH_BONUSES: Array[String] = [
	"potential", "start_stat", "prodigy", "trait_slots", "choose_country", "choose_city",
]


## Living children, oldest first: [{"id": int, "name": String, "age": int}].
static func heirs(state: GameState) -> Array[Dictionary]:
	var kids := state.living(["child"])
	kids.sort_custom(func(a: Relationship, b: Relationship) -> bool:
		return a.person.age > b.person.age)
	var out: Array[Dictionary] = []
	for r in kids:
		out.append({
			"id": r.person.id,
			"person": r.person,
			"name": r.person.first_name,
			"full_name": r.person.full_name(),
			"age": r.person.age,
			"inherits": inheritance(state, r.person.id),
		})
	return out


## The heir's share of the estate (will first, then the default split).
static func inheritance(state: GameState, heir_id: int) -> int:
	var total := 0
	for share in Estate.heirs(state, state.assets):
		if int(share["id"]) == heir_id:
			total += int(share["amount"])
	return total


## The profile's bonuses without the ones that only apply at birth.
static func heir_bonuses(bonuses: Dictionary) -> Dictionary:
	var out := bonuses.duplicate(true)
	for key in BIRTH_BONUSES:
		out.erase(key)
	return out
