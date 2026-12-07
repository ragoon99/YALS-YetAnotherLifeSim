class_name LifeGenerator
extends RefCounted
## Creates a newborn player with a family: parents, grandparents and older siblings.
## The player's attribute potentials are inherited from the real parents.

var people := People.new()
var traits: Array[Dictionary] = []


func load_data(names_path: String, traits_path: String) -> void:
	people.load_names(names_path)
	var t: Variant = DataLoader.load_json(traits_path)
	if typeof(t) == TYPE_DICTIONARY:
		for tr_def: Dictionary in t.get("traits", []):
			traits.append(tr_def)


## options may override "first_name", "last_name", "gender".
func create(seed_value: int, birth_year: int, options: Dictionary = {}) -> GameState:
	var state := GameState.new_life(seed_value, birth_year)
	var rng := state.rng
	var p := state.player
	p.id = 1
	p.gender = options.get("gender", people.random_gender(rng))
	p.first_name = options.get("first_name", people.random_first_name(rng, p.gender))
	p.last_name = options.get("last_name", people.random_last_name(rng))

	var parents := _add_parents(state)
	p.potentials = Attributes.inherit(rng, parents[0].potentials, parents[1].potentials)
	_assign_traits(state)
	Attributes.init_newborn(p)
	_add_grandparents(state, parents)
	_add_older_siblings(state, parents)

	p.set_stat("health", roundi(rng.gauss(85.0, 8.0)))
	p.set_stat("happiness", roundi(rng.gauss(75.0, 10.0)))
	p.set_stat("smarts", roundi(rng.gauss(30.0 + p.potentials["logic"] * 0.4, 12.0)))
	p.set_stat("looks", roundi(rng.gauss(50.0, 18.0)))
	state.log_entry(TextFormat.format(state, "I was born as {name}."))
	return state


## Returns [mother, father].
func _add_parents(state: GameState) -> Array[LifeCharacter]:
	var rng := state.rng
	var mother_age := clampi(roundi(rng.gauss(29.0, 5.0)), 18, 44)
	var father_age := clampi(mother_age + roundi(rng.gauss(2.0, 4.0)), 18, 55)
	var mother := people.make(state, "female", mother_age, state.player.last_name)
	var father := people.make(state, "male", father_age, state.player.last_name)
	state.add_relation(Relationship.create(mother, "mother", rng.randi_range(65, 85), 0))
	state.add_relation(Relationship.create(father, "father", rng.randi_range(60, 85), 0))
	return [mother, father]


## Each parent's own parents; older grandparents are less likely to still be alive.
func _add_grandparents(state: GameState, parents: Array[LifeCharacter]) -> void:
	var rng := state.rng
	for parent in parents:
		# The father's side shares the family name; the mother's side has her maiden name.
		var family_name := state.player.last_name if parent.gender == "male" else people.random_last_name(rng)
		var base_age := parent.age + clampi(roundi(rng.gauss(28.0, 5.0)), 18, 45)
		for gender in ["female", "male"]:
			var age := base_age + rng.randi_range(-3, 3)
			if age > rng.gauss(80.0, 8.0):
				continue
			var gp := people.make(state, gender, age, family_name)
			var kind := "grandmother" if gender == "female" else "grandfather"
			state.add_relation(Relationship.create(gp, kind, rng.randi_range(45, 75), 0))


func _add_older_siblings(state: GameState, parents: Array[LifeCharacter]) -> void:
	var rng := state.rng
	var mother := parents[0]
	var max_age := mother.age - 18
	var count := rng.weighted_index([50, 35, 15])
	var age := 0
	for i in count:
		age += rng.randi_range(1, 5)
		if age > max_age:
			break
		var genes := Attributes.inherit(rng, mother.potentials, parents[1].potentials)
		var sib := people.make(state, people.random_gender(rng), age, state.player.last_name, genes)
		state.add_relation(Relationship.create(sib, "sibling", rng.randi_range(45, 70), 0))


# 1–2 distinct traits; each nudges attribute potentials.
func _assign_traits(state: GameState) -> void:
	var rng := state.rng
	var pool := traits.duplicate()
	var count := 1 if rng.chance(0.6) else 2
	for i in mini(count, pool.size()):
		var t: Dictionary = pool.pop_at(rng.randi_range(0, pool.size() - 1))
		state.player.traits.append(t["id"])
		var bias: Dictionary = t.get("potential", {})
		for attr: String in bias:
			state.player.potentials[attr] = clampi(
					state.player.potentials[attr] + int(bias[attr]),
					Attributes.POTENTIAL_MIN, Attributes.POTENTIAL_MAX)
