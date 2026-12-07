class_name People
extends RefCounted
## Creates NPCs: names, inherited or random genes, and attributes/stats grown to their age.

const GENDERS: Array[String] = ["female", "male"]

var first_names: Dictionary = {}  # gender -> Array of names
var last_names: Array = []


func load_names(path: String) -> void:
	var names: Variant = DataLoader.load_json(path)
	if typeof(names) == TYPE_DICTIONARY:
		first_names = names.get("first", {})
		last_names = names.get("last", [])


func random_gender(rng: LifeRng) -> String:
	return rng.pick(GENDERS)


func random_first_name(rng: LifeRng, gender: String) -> String:
	return rng.pick(first_names[gender])


func random_last_name(rng: LifeRng) -> String:
	return rng.pick(last_names)


## A new person aged `age`. Empty last_name or potentials are randomized.
func make(state: GameState, gender: String, age: int, last_name: String = "", potentials: Dictionary = {}) -> LifeCharacter:
	var rng := state.rng
	var c := LifeCharacter.new()
	c.id = state.take_person_id()
	c.gender = gender
	c.first_name = random_first_name(rng, gender)
	c.last_name = last_name if not last_name.is_empty() else random_last_name(rng)
	c.potentials = potentials.duplicate() if not potentials.is_empty() else Attributes.random_potentials(rng)
	grow_to_age(c, age, rng)
	c.set_stat("happiness", roundi(rng.gauss(65.0, 12.0)))
	c.set_stat("smarts", roundi(rng.gauss(30.0 + c.potentials["logic"] * 0.4, 12.0)))
	c.set_stat("looks", roundi(rng.gauss(50.0, 18.0)))
	return c


## Simulates a body from birth to `age`, so NPCs follow the same growth and aging rules as
## the player. Adults also get some random training on top of natural growth.
static func grow_to_age(c: LifeCharacter, age: int, rng: LifeRng) -> void:
	c.set_stat("health", roundi(rng.gauss(85.0, 8.0)))
	Attributes.init_newborn(c)
	for a in range(1, age + 1):
		c.age = a
		AgingSystem.age_body(c, rng)
		if a > Attributes.ADULT_AGE:
			Attributes.add_xp(c, rng.pick(LifeConst.ATTRIBUTES), rng.randf() * 3.0)
	c.age = age
	if c.get_stat("health") <= 0:
		c.set_stat("health", 5)
