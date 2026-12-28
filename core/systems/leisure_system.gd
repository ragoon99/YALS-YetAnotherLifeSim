class_name LeisureSystem
extends LifeSystem
## Yearly pet and hobby changes: pets age, cost upkeep, cheer the player up when close, get
## sick and eventually die; unpracticed hobbies rust,
## unless one is my job.

var pets: Pets
var hobbies: Hobbies


func _init(pet_data: Pets, hobby_data: Hobbies) -> void:
	pets = pet_data
	hobbies = hobby_data


func on_year(state: GameState) -> void:
	var leisure := state.leisure
	leisure.used_this_year.clear()
	leisure.pet_joy = 0
	leisure.goodbyes.clear()
	leisure.party = {}
	leisure.hand = {}  # the dealer got tired of waiting
	if state.player.age == Pets.MIN_AGE:
		PetMoments.on_grown_up(state)
	for pet: Dictionary in leisure.pets.duplicate():
		_age_pet(state, pet)
	LastLife.remember_hobby(state, hobbies)
	for id: String in leisure.hobbies:
		if state.job != null and state.job.career_id == String(hobbies.get_def(id).get("pro", "")):
			leisure.last_practice[id] = state.player.age
		var last := int(leisure.last_practice.get(id, state.player.age))
		if state.player.age - last > Hobbies.RUST_AFTER:
			leisure.add_skill(id, -Hobbies.RUST)


func money_part() -> String:
	return "pets"


func _age_pet(state: GameState, pet: Dictionary) -> void:
	var leisure := state.leisure
	var p := state.player
	var def := pets.get_kind(pet["kind"])
	pet["age"] = int(pet["age"]) + 1
	leisure.oldest_pet = maxi(leisure.oldest_pet, int(pet["age"]))
	pet["bond"] = maxi(0, int(pet["bond"]) - Pets.BOND_DECAY)
	if pet["parents"] and state.living(PetMoments.PARENTS).is_empty():
		pet["parents"] = false
		state.log_with({"art": Pets.art(pet)},
				TextFormat.line("%s lives with me now. We both know why.") % pet["name"])
	# Parents pay for a kid's pets; family looks after them while the player is in prison.
	var inside: bool = state.legal.in_prison() or pet["parents"]
	if not inside and p.age >= Pets.MIN_AGE:
		p.money -= Countries.scale_money(state, int(def.get("upkeep", 0)))
	if not inside and int(pet["bond"]) >= Pets.GOOD_BOND:
		p.add_stat("happiness", int(def.get("happiness", 0)))
	if state.rng.chance(float(def.get("sick", 0.0))):
		pet["health"] = maxi(0, int(pet["health"]) + Pets.SICK_HEALTH)
		if int(pet["health"]) > 0:
			state.log_with({"art": Pets.art(pet)},
					TextFormat.line("%s is sick and moping around the house.") % pet["name"])
	else:
		pet["health"] = mini(100, int(pet["health"]) + Pets.HEAL_PER_YEAR)
	if int(pet["age"]) < int(pet["lifespan"]) and int(pet["health"]) > 0:
		return
	leisure.remove_pet(int(pet["id"]))
	leisure.pets_lost += 1
	p.add_stat("happiness", -(5 + int(pet["bond"]) / 10))
	PetMoments.on_died(state, pet, int(pet["health"]) <= 0)
	state.log_with({"art": Pets.art(pet)},
			TextFormat.line("My %s %s died at %d. The house is too quiet now.")
			% [pets.kind_name(pet["kind"]), pet["name"], pet["age"]])
