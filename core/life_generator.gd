class_name LifeGenerator
extends RefCounted
## Creates a newborn player with a family: parents, grandparents and older siblings.
## The player's attribute potentials are inherited from the real parents.

## "prodigy" bonus: one mental attribute gets at least this potential and starts at PRODIGY_START.
const PRODIGY_POTENTIAL := 90
const PRODIGY_START := 50

var people := People.new()
var traits: Array[Dictionary] = []
## Birth country/city and name pools. Without it, lives have no country (default economy).
var countries: Countries = null


func load_data(names_path: String, traits_path: String) -> void:
	people.load_names(names_path)
	var trait_defs: Array = DataLoader.load_dict(traits_path).get("traits", [])
	for tr_def: Dictionary in trait_defs:
		traits.append(tr_def)


func load_countries(path: String) -> void:
	countries = Countries.new()
	countries.load_file(path)


## options may override "first_name", "last_name" and "gender". "country" and "city" are
## used only with the "choose_country" / "choose_city" bonuses (Origins skills); otherwise,
## or when unknown, they are picked at random.
func create(seed_value: int, birth_year: int, options: Dictionary = {}) -> GameState:
	var state := GameState.new_life(seed_value, birth_year)
	var rng := state.rng
	var p := state.player
	p.id = 1
	var bonuses: Dictionary = options.get("bonuses", {})
	var country_id := String(options.get("country", "")) \
			if Bonuses.flag(bonuses, "choose_country") else ""
	var city_id := String(options.get("city", "")) if Bonuses.flag(bonuses, "choose_city") else ""
	_place_birth(state, country_id, city_id)
	var region := Countries.region(state, state.country)
	p.gender = options.get("gender", people.random_gender(rng))
	p.first_name = options.get("first_name", people.random_first_name(rng, p.gender, region))
	p.last_name = options.get("last_name", people.random_last_name(rng, region))

	state.bonuses = bonuses.duplicate(true)
	state.pure_life = bool(options.get("pure_life", false))

	var parents := _add_parents(state)
	p.potentials = Attributes.inherit(rng, parents[0].potentials, parents[1].potentials)
	_assign_traits(state, Bonuses.whole(bonuses, "trait_slots"))
	var prodigy_attr := _apply_potential_bonuses(state)
	Attributes.init_newborn(p)
	if not prodigy_attr.is_empty():
		p.set_attr(prodigy_attr, PRODIGY_START)
	_add_grandparents(state, parents)
	_add_older_siblings(state, parents)

	p.set_stat("health", roundi(rng.gauss(85.0, 8.0)))
	p.set_stat("happiness", roundi(rng.gauss(75.0, 10.0)))
	p.set_stat("smarts", roundi(rng.gauss(30.0 + p.potentials["logic"] * 0.4, 12.0)))
	p.set_stat("looks", roundi(rng.gauss(50.0, 18.0)))
	for stat: String in LifeConst.BASIC_STATS:
		p.add_stat(stat, roundi(Bonuses.nested(bonuses, "start_stat", stat)))
	state.log_entry(TextFormat.format(state, "I was born as {name}."))
	return state


func _place_birth(state: GameState, country_id: String, city_id: String) -> void:
	if countries == null or countries.defs.is_empty():
		return
	state.countries = countries
	if countries.has(country_id):
		state.country = country_id
		var known := not countries.city(country_id, city_id).is_empty()
		state.city = city_id if known else countries.pick_city(state.rng, country_id)
	else:
		var place := countries.pick_birth(state.rng)
		state.country = place[0]
		state.city = place[1]
	state.player.country = state.country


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
		var family_name := state.player.last_name if parent.gender == "male" \
				else people.random_last_name(rng, Countries.region(state, state.country))
		var base_age := parent.age + clampi(roundi(rng.gauss(28.0, 5.0)), 18, 45)
		for gender: String in ["female", "male"]:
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
func _assign_traits(state: GameState, extra_slots: int = 0) -> void:
	var rng := state.rng
	var pool := traits.duplicate()
	var count := (1 if rng.chance(0.6) else 2) + extra_slots
	for i in mini(count, pool.size()):
		var t: Dictionary = pool.pop_at(rng.randi_range(0, pool.size() - 1))
		state.player.traits.append(t["id"])
		var bias: Dictionary = t.get("potential", {})
		for attr: String in bias:
			state.player.potentials[attr] = clampi(
					state.player.potentials[attr] + int(bias[attr]),
					Attributes.POTENTIAL_MIN, Attributes.POTENTIAL_MAX)


# Adds the "potential" bonuses and applies "prodigy". Returns the prodigy attribute, or "".
func _apply_potential_bonuses(state: GameState) -> String:
	var p := state.player
	for attr: String in LifeConst.ATTRIBUTES:
		var bonus := roundi(Bonuses.nested(state.bonuses, "potential", attr))
		p.potentials[attr] = mini(p.potentials[attr] + bonus, Attributes.POTENTIAL_MAX)
	if not Bonuses.flag(state.bonuses, "prodigy"):
		return ""
	var attr: String = state.rng.pick(Attributes.MENTAL)
	p.potentials[attr] = maxi(p.potentials[attr], PRODIGY_POTENTIAL)
	return attr
