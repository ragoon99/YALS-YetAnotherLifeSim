extends GutTest
## Life with a pet: tricks, shows, the vet's warning, old age, my parents and goodbyes.

var pets: Pets
var state: GameState


func before_all() -> void:
	pets = Pets.new()
	pets.load_file("res://data/pets.json")


func before_each() -> void:
	state = GameState.new_life(1, 2000)
	state.pet_data = pets
	state.pastime_data = Pastimes.new()
	state.pastime_data.load_file()
	state.player.age = 30
	state.player.money = 100000
	state.player.stats["happiness"] = 20


func test_every_kind_has_its_own_things_and_a_grey_picture() -> void:
	var things := {}
	for def in pets.kinds:
		things[def["do"]] = true
		for art: String in [String(def["id"]), "old/" + String(def["id"]), "pet_" + String(def["keep"]),
				String(def["icon"])]:
			assert_true(ResourceLoader.exists("res://assets/icons/art/%s.svg" % art), art)
	assert_eq(things.size(), pets.kinds.size())


func test_a_year_is_one_time_together_and_one_trick() -> void:
	var pet := _dog(4, 13, 72)
	var view := pets.view(state, pet["id"])
	assert_eq([view["left"], view["times"], view["mood"]], [2, 2, "Happy"])
	pets.do_option(state, "pets:play:1")
	assert_eq(pet["bond"], 87)
	assert_eq(pets.do_option(state, "pets:play:1"), "", "once a year")
	assert_eq(pet["bond"], 87)
	assert_eq(pets.lessons(state, 1).size(), 5)
	assert_ne(pets.do_option(state, "pets:trick:1:sit"), "")
	assert_eq(pets.lessons(state, 1), [] as Array[Dictionary])
	assert_eq(pets.do_option(state, "pets:trick:1:paw"), "", "one trick a year")
	assert_eq(pets.view(state, 1)["left"], 0)


func test_closeness_and_youth_help_with_tricks() -> void:
	var roll := {"easy": 75}
	assert_eq(Pets.trick_odds({"age": 4, "lifespan": 13, "bond": 72}, roll), 78)
	assert_gt(Pets.trick_odds({"age": 1, "lifespan": 13, "bond": 72}, roll),
			Pets.trick_odds({"age": 9, "lifespan": 13, "bond": 72}, roll))
	assert_gt(Pets.trick_odds({"age": 4, "lifespan": 13, "bond": 90}, roll),
			Pets.trick_odds({"age": 4, "lifespan": 13, "bond": 40}, roll))


func test_a_trick_is_learned_for_good_and_a_failed_one_still_brings_us_closer() -> void:
	var learned := 0
	var failed := 0
	for i in 60:
		state.leisure = Leisure.new()
		var pet := _dog(2, 13, 50)
		pets.do_option(state, "pets:trick:1:dead")
		if (pet["tricks"] as Array).is_empty():
			failed += 1
			assert_eq(pet["bond"], 50 + Pets.FAIL_BOND)
		else:
			learned += 1
			assert_eq([pet["tricks"], pet["bond"]], [["dead"], 50 + Pets.TRICK_BOND])
			assert_eq(state.leisure.extra["chips"][0]["text"], "New trick: Play dead")
	assert_gt(learned, 0)
	assert_gt(failed, 0)


func test_happiness_from_all_pets_has_one_limit() -> void:
	for i in 3:
		_dog(3, 13, 60)
	for i in 3:
		pets.do_option(state, "pets:play:%d" % (i + 1))
		pets.do_option(state, "pets:trick:%d:sit" % (i + 1))
	assert_eq(state.player.get_stat("happiness"), 20 + Pets.JOY)
	assert_eq(state.leisure.pet_joy, Pets.JOY)
	LeisureSystem.new(pets, Hobbies.new()).on_year(state)
	assert_eq(state.leisure.pet_joy, 0)


func test_the_show_takes_three_tricks_and_one_try_a_year() -> void:
	var pet := _dog(4, 13, 92)
	assert_false(Pets.can_show(state, pet))
	pet["tricks"] = ["sit", "paw", "roll"]
	assert_true(Pets.can_show(state, pet))
	assert_eq(Pets.show_odds(pet), 46)
	var other := _dog(4, 13, 92)
	other["tricks"] = ["sit", "paw", "roll"]
	pets.do_option(state, "pets:show:1")
	var won := int(pet["ribbons"]) == 1
	assert_eq(state.player.money, 100000 - Pets.SHOW_COST + (Pets.SHOW_PRIZE if won else 0))
	assert_false(Pets.can_show(state, other), "one show a year, whoever goes")
	assert_eq(pets.do_option(state, "pets:show:2"), "")


func test_an_old_pet_slows_down() -> void:
	for ages: Array in [[2, 1], [3, 2], [13, 10], [65, 52]]:
		assert_true(Pets.is_old({"age": ages[1], "lifespan": ages[0]}), str(ages))
		assert_false(Pets.is_old({"age": ages[1] - 1, "lifespan": ages[0]}), str(ages))
	var pet := _dog(12, 14, 90)
	pet["tricks"] = ["sit", "paw", "roll"]
	var view := pets.view(state, 1)
	assert_eq([view["times"], view["art"], view["mood"]], [1, "old/dog", "Old and happy"])
	assert_eq(view["cards"][0]["name"], "A slow walk")
	assert_true(view["cards"][1]["off"], "no new tricks")
	assert_true(view["cards"][3]["off"], "no shows")
	assert_eq(pets.do_option(state, "pets:trick:1:dead"), "")


func test_the_vet_warns_a_year_before_and_then_there_is_one_good_year() -> void:
	var pet := _dog(12, 13, 90)
	assert_false(pets.view(state, 1)["cards"][2]["off"], "an old pet can always go for a check-up")
	assert_string_contains(pets.do_option(state, "pets:vet:1"), "cherish the time")
	var card: Dictionary = pets.view(state, 1)["cards"][2]
	assert_eq(card["open"], "good")
	var ways := PetMoments.good_year_options(state, pet)
	assert_eq(ways.map(func(o: Dictionary) -> int: return o["cost"]), [120, 40, 0])
	var money := state.player.money
	assert_ne(pets.do_option(state, "pets:good:1:treat"), "")
	assert_eq(state.player.money, money - PetMoments.TREAT_COST)
	assert_eq(state.player.get_stat("happiness"), 20 + PetMoments.GOOD_YEAR_JOY)
	assert_eq(pets.do_option(state, "pets:good:1:home"), "", "once")


func test_a_healthy_old_pet_in_its_middle_years_gets_no_warning() -> void:
	var pet := _dog(11, 14, 90)
	pets.do_option(state, "pets:vet:1")
	assert_false(pet["warned"])


func test_a_close_pet_gets_a_goodbye_and_leaves_a_collar() -> void:
	_dog(12, 13, 90)
	LeisureSystem.new(pets, Hobbies.new()).on_year(state)
	assert_eq(state.leisure.pets.size(), 0)
	var what := String(state.pending_events[0]["pastime"])
	assert_true(Pastimes.is_valid(state, what))
	var view := Pastimes.view(state, what)
	assert_eq(view["card"]["relation"], "%d – %d" % [state.year - 13, state.year])
	assert_string_contains(view["text"], "13 years.")
	state = GameState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())) as Dictionary)
	state.pet_data = pets
	state.pastime_data = Pastimes.new()
	assert_eq(Pastimes.view(state, String(state.pending_events[0]["pastime"]))["text"], view["text"],
			"the same after loading")
	assert_string_contains(Pastimes.resolve(state, what, 0)["text"], "Rex's collar")
	assert_eq(PetMoments.keepsake_name(state.leisure.collars[0], pets), "Rex's collar")
	assert_false(Pastimes.is_valid(state, what))


func test_a_tree_makes_me_happier_and_two_goodbyes_both_wait() -> void:
	_dog(12, 13, 90)
	_dog(12, 13, 90)
	LeisureSystem.new(pets, Hobbies.new()).on_year(state)
	assert_eq(state.pending_events.size(), 2)
	var happy := state.player.get_stat("happiness")
	Pastimes.resolve(state, state.pending_events[0]["pastime"], 1)
	assert_eq(state.player.get_stat("happiness"), happy + PetMoments.TREE_JOY)
	assert_true(Pastimes.is_valid(state, state.pending_events[1]["pastime"]))


func test_a_pet_i_never_saw_only_gets_a_line() -> void:
	_dog(12, 13, 30)
	LeisureSystem.new(pets, Hobbies.new()).on_year(state)
	assert_eq(state.pending_events.size(), 0)
	assert_eq(state.leisure.pets.size(), 0)


func test_a_child_asks_once_a_year() -> void:
	state.player.age = 8
	assert_false(PetMoments.has_asker(state), "nobody to ask")
	var mother := _parent("mother", 80)
	assert_true(PetMoments.has_asker(state))
	var odds := {}
	for option in PetMoments.ask_options(state):
		odds[String(option["id"]).get_slice(":", 2)] = option["odds"]
	assert_eq(odds, {"dog": 35, "cat": 45, "rabbit": 55, "hamster": 70, "goldfish": 85, "horse": 1})
	mother.closeness = 40
	assert_lt(PetMoments.ask_odds(state, pets.get_kind("dog")), 35)
	mother.closeness = 80
	state.education.grades = 90
	assert_gt(PetMoments.ask_odds(state, pets.get_kind("dog")), 35)
	assert_eq(PetMoments.ask_odds(state, pets.get_kind("horse")), 1)
	assert_ne(pets.do_option(state, "pets:ask:goldfish"), "")
	assert_eq(PetMoments.ask_options(state), [] as Array[Dictionary])
	assert_eq(pets.do_option(state, "pets:ask:goldfish"), "")


func test_at_eighteen_the_family_pet_waits_for_my_answer() -> void:
	_parent("mother", 80)
	var pet := _dog(8, 13, 70)
	state.player.age = 18
	var money := state.player.money
	LeisureSystem.new(pets, Hobbies.new()).on_year(state)
	assert_eq(state.player.money, money, "free until I decide")
	assert_true(pet["parents"])
	assert_eq(state.leisure.mine().size(), 0)
	assert_eq(state.pending_events[0]["pastime"], PetMoments.GROWN_UP)
	var view := Pastimes.view(state, PetMoments.GROWN_UP)
	assert_eq(view["choices"][1]["label"], "Rex stays with Mom")
	assert_eq(view["card"]["relation"], "Dog, 9")
	Pastimes.resolve(state, PetMoments.GROWN_UP, 0)
	assert_false(pet["parents"])
	assert_eq(state.leisure.mine().size(), 1)


func test_a_pet_at_my_parents_can_be_visited_and_comes_to_me_without_them() -> void:
	var mother := _parent("mother", 80)
	var pet := _dog(5, 13, 70)
	pet["parents"] = true
	var view := pets.view(state, 1)
	assert_eq([(view["cards"] as Array).size(), view["mood"]], [1, "Lives with Mom"])
	assert_false(Pets.can_rehome(state, pet))
	assert_eq(pets.costs(state)["total"], 0)
	assert_false(Conditions.evaluate("has_pet()", state), "its events happen at their place")
	mother.person.alive = false
	LeisureSystem.new(pets, Hobbies.new()).on_year(state)
	assert_false(pet["parents"])


func test_nothing_to_do_with_pets_in_prison() -> void:
	_dog(4, 13, 70)
	state.legal.prison_years = 3
	var view := pets.view(state, 1)
	assert_eq(view["left"], 0)
	for card: Dictionary in view["cards"]:
		assert_true(card["off"], card["name"])
	assert_eq(pets.options(state), [] as Array[Dictionary])
	assert_eq(pets.do_option(state, "pets:play:1"), "")


func test_names_are_clean_and_kept() -> void:
	var pet := pets.give(state, "dog")
	pet["new"] = true
	assert_eq(pets.some_names(state, pet).size(), 3)
	assert_eq(pets.some_names(state, pet)[0], pet["name"])
	pets.name_pet(state, pet["id"], "  {target} 100% [b]  Rover the Very Long Name ")
	assert_eq(pet["name"], "target 100 b Rov")
	assert_false(pet["new"])
	assert_string_contains(state.life_log[-1]["text"], "target 100 b Rov")
	pets.name_pet(state, pet["id"], "%{}")
	assert_eq(pet["name"], "target 100 b Rov", "an empty name changes nothing")


func test_no_pet_arrives_old() -> void:
	for def in pets.kinds:
		for i in 30:
			assert_false(Pets.is_old(pets.give(state, def["id"], 5)), def["id"])


func test_everything_about_a_pet_is_saved_and_older_saves_open() -> void:
	var pet := _dog(4, 13, 70)
	pet.merge({"tricks": ["sit"], "ribbons": 2, "new": true, "warned": true, "good_year": true,
			"parents": true}, true)
	state.leisure.pet_joy = 4
	state.leisure.collars.append({"id": 9, "kind": "cat", "name": "Olive", "age": 15, "ill": false,
			"from": 1980, "to": 1995})
	var saved := JSON.parse_string(JSON.stringify(state.leisure.to_dict())) as Dictionary
	var loaded := Leisure.from_dict(saved)
	assert_eq(loaded.pets, state.leisure.pets)
	assert_eq(loaded.collars, state.leisure.collars)
	assert_eq(loaded.pet_joy, 4)
	var old := Leisure.from_dict({"pets": [{"id": 1, "kind": "dog", "name": "Rex", "age": 4,
			"lifespan": 13, "bond": 70, "health": 100}]})
	assert_eq(old.pets[0]["tricks"], [])
	assert_false(old.pets[0]["parents"])


func _dog(age: int, lifespan: int, bond: int) -> Dictionary:
	return state.leisure.add_pet("dog", "Rex", age, lifespan, bond)


func _parent(kind: String, closeness: int) -> Relationship:
	var person := LifeCharacter.new()
	person.id = state.take_person_id()
	person.first_name = "Ann"
	person.gender = "female"
	person.age = 50
	var r := Relationship.new()
	r.person = person
	r.kind = kind
	r.closeness = closeness
	state.relations.append(r)
	return r
