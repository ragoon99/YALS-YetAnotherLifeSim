class_name People
extends RefCounted
## Creates NPCs: names, inherited or random genes, and attributes/stats grown to their age.
## Names come from the region of the country the player lives in (see Countries.region);
## an unknown or empty region uses the default pool.

const GENDERS: Array[String] = ["female", "male"]

var first_names: Dictionary = {}  # gender -> Array of names
var last_names: Array[String] = []
## Region id -> {"first": {gender -> names}, "last": names}.
var regions: Dictionary = {}


func load_names(path: String) -> void:
	var names := DataLoader.load_dict(path)
	first_names = names.get("first", {})
	last_names.assign(names.get("last", []))
	regions = names.get("regions", {})


## False until names are loaded (tests that build sessions without name data).
func is_ready() -> bool:
	return not last_names.is_empty()


func random_gender(rng: LifeRng) -> String:
	return rng.pick(GENDERS)


func random_first_name(rng: LifeRng, gender: String, region: String = "") -> String:
	var pool: Dictionary = first_names
	if regions.has(region):
		var names: Dictionary = regions[region]
		pool = names.get("first", {})
	return rng.pick(pool[gender])


func random_last_name(rng: LifeRng, region: String = "") -> String:
	if not regions.has(region):
		return rng.pick(last_names)
	var names: Dictionary = regions[region]
	return rng.pick(names.get("last", []))


## The name itself, or the next free one in the pool when somebody in the family has it. No dice,
## so a seed still gives the same life.
func free_first_name(first: String, gender: String, region: String,
		taken: Array[String]) -> String:
	if first not in taken:
		return first
	var pool: Dictionary = first_names
	if regions.has(region):
		var names: Dictionary = regions[region]
		pool = names.get("first", {})
	var list: Array = pool[gender]
	var at := list.find(first)
	for i in range(1, list.size()):
		var next := String(list[(at + i) % list.size()])
		if next not in taken:
			return next
	return first


## A new person aged `age`. Empty last_name or potentials are randomized. taken: first names they
## can't have, see Family.names_of.
func make(state: GameState, gender: String, age: int, last_name: String = "",
		potentials: Dictionary = {}, taken: Array[String] = []) -> LifeCharacter:
	var rng := state.rng
	var c := LifeCharacter.new()
	c.id = state.take_person_id()
	c.gender = gender
	var region := Countries.region(state, state.country)
	c.first_name = free_first_name(random_first_name(rng, gender, region), gender, region, taken)
	c.last_name = last_name if not last_name.is_empty() else random_last_name(rng, region)
	c.country = state.country
	c.look = Looks.met(c, c.country)
	c.potentials = potentials.duplicate() if not potentials.is_empty() \
			else Attributes.random_potentials(rng)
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
