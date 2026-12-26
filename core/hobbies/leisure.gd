class_name Leisure
extends RefCounted
## The player's pets, hobbies and free time. Saved inside GameState. Rules live in Pets, Hobbies,
## Outings, PlayTime, Casino and LeisureSystem.

## Pets: {"id": int, "kind": String, "name": String, "age": int, "lifespan": int,
## "bond": int (0–100), "health": int (0–100)}.
var pets: Array[Dictionary] = []
var next_pet_id: int = 1
## Hobby id -> skill (0–100, fractional while learning).
var hobbies: Dictionary = {}
## Hobby id -> age when last practiced.
var last_practice: Dictionary = {}
## Competitions and performances won in this life.
var wins: int = 0
## Pets ever owned, pets that died, and the oldest age a pet reached.
var pets_had: int = 0
var pets_lost: int = 0
var oldest_pet: int = 0
## Who comes along: activity id ("goout", "explore") -> person id, 0 for nobody (see Outings).
var company: Dictionary = {}
## Steps built of my tree fort, and of my children's: person id (text) -> steps (see PlayTime).
var fort: int = 0
var kid_forts: Dictionary = {}
## The hand of blackjack I'm in: {"bet", "me": cards, "dealer": cards}, {} for none (see Casino).
var hand: Dictionary = {}
## What I did this year ("play:3", "practice:guitar", "go:cinema", "bet"…), reset yearly.
var used_this_year: Array[String] = []


func get_pet(id: int) -> Dictionary:
	for pet in pets:
		if int(pet["id"]) == id:
			return pet
	return {}


## The pet with the highest bond (events about "my pet" are about this one); {} without pets.
func favorite() -> Dictionary:
	var best: Dictionary = {}
	for pet in pets:
		if best.is_empty() or int(pet["bond"]) > int(best["bond"]):
			best = pet
	return best


func add_pet(kind: String, pet_name: String, age: int, lifespan: int, bond: int) -> Dictionary:
	var pet := {
		"id": next_pet_id, "kind": kind, "name": pet_name, "age": age, "lifespan": lifespan,
		"bond": bond, "health": 100,
	}
	next_pet_id += 1
	pets.append(pet)
	pets_had += 1
	return pet


func remove_pet(id: int) -> void:
	pets.assign(pets.filter(func(p: Dictionary) -> bool: return int(p["id"]) != id))


func skill(hobby_id: String) -> int:
	return floori(float(hobbies.get(hobby_id, 0.0)))


func add_skill(hobby_id: String, amount: float) -> void:
	hobbies[hobby_id] = clampf(float(hobbies.get(hobby_id, 0.0)) + amount, 0.0, 100.0)


func max_skill() -> int:
	var best := 0
	for id: String in hobbies:
		best = maxi(best, skill(id))
	return best


func to_dict() -> Dictionary:
	return {
		"pets": pets.duplicate(true),
		"next_pet_id": next_pet_id,
		"hobbies": hobbies.duplicate(),
		"last_practice": last_practice.duplicate(),
		"wins": wins,
		"pets_had": pets_had,
		"pets_lost": pets_lost,
		"oldest_pet": oldest_pet,
		"company": company.duplicate(),
		"fort": fort,
		"kid_forts": kid_forts.duplicate(),
		"hand": hand.duplicate(true),
		"used_this_year": used_this_year.duplicate(),
	}


static func from_dict(d: Dictionary) -> Leisure:
	var l := Leisure.new()
	var saved_pets: Array = d.get("pets", [])
	for p: Dictionary in saved_pets:
		l.pets.append({
			"id": int(p.get("id", 0)),
			"kind": String(p.get("kind", "")),
			"name": String(p.get("name", "")),
			"age": int(p.get("age", 0)),
			"lifespan": int(p.get("lifespan", 10)),
			"bond": int(p.get("bond", 50)),
			"health": int(p.get("health", 100)),
		})
	l.next_pet_id = int(d.get("next_pet_id", 1))
	var saved_hobbies: Dictionary = d.get("hobbies", {})
	for id: String in saved_hobbies:
		l.hobbies[id] = float(saved_hobbies[id])
	l.last_practice = DataLoader.int_values(d.get("last_practice", {}))
	l.wins = int(d.get("wins", 0))
	l.pets_had = int(d.get("pets_had", 0))
	l.pets_lost = int(d.get("pets_lost", 0))
	l.oldest_pet = int(d.get("oldest_pet", 0))
	l.company = DataLoader.int_values(d.get("company", {}))
	l.fort = int(d.get("fort", 0))
	l.kid_forts = DataLoader.int_values(d.get("kid_forts", {}))
	var saved_hand: Dictionary = d.get("hand", {})
	if not saved_hand.is_empty():
		l.hand = {"bet": int(saved_hand["bet"]), "me": _ints(saved_hand["me"]),
				"dealer": _ints(saved_hand["dealer"])}
	var saved_used: Array = d.get("used_this_year", [])
	for u: Variant in saved_used:
		l.used_this_year.append(String(u))
	return l


static func _ints(list: Array) -> Array:
	return list.map(func(v: Variant) -> int: return int(v))
