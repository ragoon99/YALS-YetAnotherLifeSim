class_name Pets
extends RefCounted
## Pet kinds (pets.json) and the Pets activity: adopt from the shelter, buy from a breeder,
## play, see the vet or rehome. Option ids start with "pets:". Yearly aging is in
## LeisureSystem.
##
## Kind: {"id", "name" (lower case), "lifespan": [min, max] years, "adopt"? (shelter fee; absent
## = not at shelters), "buy" (breeder price), "upkeep" (yearly), "happiness" (yearly while the
## bond is good), "xp"? ({attribute: amount} when played with), "sick" (yearly chance),
## "play" (text, {name} = pet name)}. Prices are in the default economy.
## Top level "names": pet names picked at random.

const MAX_PETS := 3
const MIN_AGE := 18
const START_BOND := 50
const PLAY_BOND := 15
const BOND_DECAY := 5
const GOOD_BOND := 50
const VET_COST := 250
const SICK_HEALTH := -40
const HEAL_PER_YEAR := 10

var kinds: Array[Dictionary] = []
var names: Array[String] = []

var _by_id: Dictionary = {}


## A missing or malformed file leaves the lists empty (DataLoader reports the error).
func load_file(path: String) -> void:
	set_data(DataLoader.load_dict(path))


func set_data(data: Dictionary) -> void:
	kinds.clear()
	names.clear()
	_by_id.clear()
	var list: Array = data.get("kinds", [])
	for def: Dictionary in list:
		kinds.append(def)
		_by_id[def["id"]] = def
	var name_list: Array = data.get("names", [])
	for n: Variant in name_list:
		names.append(String(n))


func get_kind(id: String) -> Dictionary:
	return _by_id.get(id, {})


func kind_name(id: String) -> String:
	return TextFormat.line(String(get_kind(id).get("name", id)))


func shelter_kinds() -> Array[Dictionary]:
	return kinds.filter(func(k: Dictionary) -> bool: return k.has("adopt"))


## Adds a pet of this kind at age 0–2 (or the given age) with a random name. Returns it.
func give(state: GameState, kind_id: String, age: int = -1) -> Dictionary:
	var def := get_kind(kind_id)
	var rng := state.rng
	var span: Array = def.get("lifespan", [10, 12])
	var lifespan := rng.randi_range(int(span[0]), int(span[1]))
	if age < 0:
		age = rng.randi_range(0, 2)
	return state.leisure.add_pet(kind_id, _pick_name(state), age, lifespan, START_BOND)


func can_get_pet(state: GameState) -> bool:
	return state.player.age >= MIN_AGE and state.leisure.pets.size() < MAX_PETS


## [{"id", "label"}] options for the Pets activity.
func options(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var leisure := state.leisure
	for pet in leisure.pets:
		var id := int(pet["id"])
		var pet_name := String(pet["name"])
		var group := {
			"group": TextFormat.line("%s the %s") % [pet_name, kind_name(pet["kind"])],
			"group_note": TextFormat.line("Age %d · bond %d") % [pet["age"], pet["bond"]],
		}
		var first := out.size()
		if "play:%d" % id not in leisure.used_this_year:
			out.append({"id": "pets:play:%d" % id,
				"label": TextFormat.line("Play with %s") % pet_name,
				"name": TextFormat.line("Play"), "cost": 0})
		if int(pet["health"]) < 100 and "vet:%d" % id not in leisure.used_this_year:
			out.append({"id": "pets:vet:%d" % id, "label": "%s (%s)" % [
				TextFormat.line("Take %s to the vet") % pet_name, _price_text(state, _vet_cost(state))],
				"name": TextFormat.line("See the vet"),
				"cost": Countries.scale_money(state, _vet_cost(state))})
		out.append({"id": "pets:rehome:%d" % id,
			"label": TextFormat.line("Find %s a new home") % pet_name,
			"name": TextFormat.line("Find a new home")})
		for option: Dictionary in out.slice(first):
			option.merge(group)
	var more := {} if leisure.pets.is_empty() else {"group": TextFormat.line("Get another pet")}
	var first_new := out.size()
	if can_get_pet(state):
		if not shelter_kinds().is_empty():
			out.append({"id": "pets:adopt", "label": "%s (%s)" % [
				TextFormat.line("Adopt from the shelter"), _price_text(state, _shelter_fee())],
				"name": TextFormat.line("Adopt from the shelter"),
				"fact": TextFormat.line("Whoever is waiting there"),
				"cost": Countries.scale_money(state, _shelter_fee())})
		for def in kinds:
			out.append({"id": "pets:buy:" + String(def["id"]), "label": "%s (%s)" % [
				TextFormat.line("Buy a %s") % kind_name(def["id"]),
				_price_text(state, int(def.get("buy", 0)))],
				"name": TextFormat.upper_first(kind_name(def["id"])),
				"cost": Countries.scale_money(state, int(def.get("buy", 0)))})
	for option: Dictionary in out.slice(first_new):
		option.merge(more)
	return out


func prompt(state: GameState) -> String:
	var pets := state.leisure.pets
	if pets.is_empty():
		if state.player.age < MIN_AGE:
			return TextFormat.line("My parents say a pet is a big responsibility. So is begging.")
		return TextFormat.line("No pets. The house is clean and very quiet.")
	return TextFormat.line("%s is looking at me like it's dinner time.") % pets[0]["name"]


func do_option(state: GameState, option_id: String) -> String:
	var parts := option_id.trim_prefix("pets:").split(":")
	match parts[0]:
		"adopt":
			return _adopt(state)
		"buy":
			return _buy(state, parts[1])
		"play":
			return _play(state, int(parts[1]))
		"vet":
			return _vet(state, int(parts[1]))
		"rehome":
			return _rehome(state, int(parts[1]))
	push_error("Pets: unknown option " + option_id)
	return ""


## Problems in pets.json data, for the content linter.
static func validate(data: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	var ids := {}
	var list: Array = data.get("kinds", [])
	if list.is_empty():
		problems.append("no pet kinds")
	for def: Dictionary in list:
		var id := String(def.get("id", ""))
		if id.is_empty() or ids.has(id):
			problems.append("missing or duplicate pet kind '%s'" % id)
		ids[id] = true
		for key: String in ["name", "play"]:
			if String(def.get(key, "")).is_empty():
				problems.append("%s: missing %s" % [id, key])
		var span: Variant = def.get("lifespan")
		if typeof(span) != TYPE_ARRAY or (span as Array).size() != 2 \
				or int(span[0]) < 1 or int(span[0]) > int(span[1]):
			problems.append("%s: lifespan must be [min, max] with 1 <= min <= max" % id)
		for key: String in ["buy", "upkeep"]:
			if int(def.get(key, -1)) < 0:
				problems.append("%s: %s must be >= 0" % [id, key])
		var sick := float(def.get("sick", -1.0))
		if sick < 0.0 or sick > 1.0:
			problems.append("%s: sick must be 0–1" % id)
		var xp: Dictionary = def.get("xp", {})
		for attr: String in xp:
			if attr not in LifeConst.ATTRIBUTES:
				problems.append("%s: unknown attribute '%s'" % [id, attr])
	var name_list: Array = data.get("names", [])
	if name_list.size() < 10:
		problems.append("need at least 10 pet names")
	return problems


func _pick_name(state: GameState) -> String:
	if names.is_empty():
		return TextFormat.line("Pet")
	var taken := state.leisure.pets.map(func(p: Dictionary) -> String: return p["name"])
	var free := names.filter(func(n: String) -> bool: return n not in taken)
	return String(state.rng.pick(free if not free.is_empty() else names))


func _shelter_fee() -> int:
	var fees := shelter_kinds().map(func(k: Dictionary) -> int: return int(k["adopt"]))
	return int(fees.max()) if not fees.is_empty() else 0


func _price_text(state: GameState, base: int) -> String:
	var amount := Countries.scale_money(state, base)
	return TextFormat.line("free") if amount <= 0 else TextFormat.money(amount)


func _pay(state: GameState, base: int) -> bool:
	var amount := Countries.scale_money(state, base)
	if not state.player.can_pay(amount):
		return false
	state.player.money -= amount
	return true


func _adopt(state: GameState) -> String:
	if not _pay(state, _shelter_fee()):
		return TextFormat.line("Even the shelter has fees, and I can't cover them.")
	var def: Dictionary = state.rng.pick(shelter_kinds())
	var pet := give(state, def["id"], state.rng.randi_range(1, 5))
	state.player.add_stat("happiness", 8)
	return TextFormat.line("I went to the shelter for a pet and came home with %s, a %s. "
			+ "I think %s picked me.") % [pet["name"], kind_name(pet["kind"]), pet["name"]]


func _buy(state: GameState, kind_id: String) -> String:
	var def := get_kind(kind_id)
	if def.is_empty() or not _pay(state, int(def.get("buy", 0))):
		return TextFormat.line("The breeder looked at my bank balance and hid the puppies.")
	var pet := give(state, kind_id, 0)
	state.player.add_stat("happiness", 8)
	return TextFormat.line("Meet %s, my new %s. I already have 200 photos.") \
			% [pet["name"], kind_name(kind_id)]


func _play(state: GameState, id: int) -> String:
	var leisure := state.leisure
	var pet := leisure.get_pet(id)
	leisure.used_this_year.append("play:%d" % id)
	pet["bond"] = mini(100, int(pet["bond"]) + PLAY_BOND)
	var p := state.player
	p.add_stat("happiness", 2)
	var def := get_kind(pet["kind"])
	var xp: Dictionary = def.get("xp", {})
	for attr: String in xp:
		Attributes.add_xp(p, attr, float(xp[attr]) * Bonuses.xp_multiplier(state.bonuses))
	return TextFormat.line(String(def.get("play", ""))).format({"name": pet["name"]})


## My parents pay for my pets while I'm a child, as they do for my doctor.
static func _vet_cost(state: GameState) -> int:
	return 0 if state.player.age < Attributes.ADULT_AGE else VET_COST


func _vet(state: GameState, id: int) -> String:
	var leisure := state.leisure
	var pet := leisure.get_pet(id)
	if not _pay(state, _vet_cost(state)):
		return TextFormat.line("I can't afford the vet. %s gave me a look of pure betrayal.") \
				% pet["name"]
	leisure.used_this_year.append("vet:%d" % id)
	pet["health"] = 100
	if int(pet["age"]) >= int(pet["lifespan"]) - 1:
		return TextFormat.line(
				"The vet patched %s up, then said to cherish the time we have left.") \
				% pet["name"]
	return TextFormat.line("The vet fixed %s up and gave us both a treat.") % pet["name"]


func _rehome(state: GameState, id: int) -> String:
	var pet := state.leisure.get_pet(id)
	state.leisure.remove_pet(id)
	state.player.add_stat("happiness", -(3 + int(pet["bond"]) / 10))
	return TextFormat.line("I found %s a new home with a nice family. I miss the little weirdo.") \
			% pet["name"]
