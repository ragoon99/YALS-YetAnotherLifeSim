class_name LifeGenerator
extends RefCounted
## Creates a newborn player: name, gender, inherited potentials, traits and starting stats.

var first_names: Dictionary = {}  # gender -> Array of names
var last_names: Array = []
var traits: Array[Dictionary] = []


func load_data(names_path: String, traits_path: String) -> void:
	var names: Variant = DataLoader.load_json(names_path)
	if typeof(names) == TYPE_DICTIONARY:
		first_names = names.get("first", {})
		last_names = names.get("last", [])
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
	p.gender = options.get("gender", rng.pick(first_names.keys()))
	p.first_name = options.get("first_name", rng.pick(first_names[p.gender]))
	p.last_name = options.get("last_name", rng.pick(last_names))

	# Real parents arrive with the relationships system; until then use random parent genes.
	p.potentials = Attributes.inherit(rng, Attributes.random_potentials(rng), Attributes.random_potentials(rng))
	_assign_traits(state)
	Attributes.init_newborn(p)

	p.set_stat("health", roundi(rng.gauss(85.0, 8.0)))
	p.set_stat("happiness", roundi(rng.gauss(75.0, 10.0)))
	p.set_stat("smarts", roundi(rng.gauss(30.0 + p.potentials["logic"] * 0.4, 12.0)))
	p.set_stat("looks", roundi(rng.gauss(50.0, 18.0)))
	state.log_entry(TextFormat.format(state, "I was born as {name}."))
	return state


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
