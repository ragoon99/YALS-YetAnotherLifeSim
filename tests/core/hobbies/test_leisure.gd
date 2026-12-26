extends GutTest
## Pets and hobbies: data, Activities options, the yearly LeisureSystem, effects, conditions,
## career fit, heirs and saving.

var pets: Pets
var hobbies: Hobbies
var state: GameState


func before_all() -> void:
	pets = Pets.new()
	pets.load_file("res://data/pets.json")
	hobbies = Hobbies.new()
	hobbies.load_file("res://data/hobbies.json")


func before_each() -> void:
	state = GameState.new_life(1, 2000)
	state.pet_data = pets
	state.hobby_data = hobbies
	state.player.age = 30
	state.player.money = 100000


func test_data_is_valid() -> void:
	assert_eq(Pets.validate(DataLoader.load_dict("res://data/pets.json")), [] as Array[String])
	var careers := {}
	for c: Dictionary in DataLoader.load_dict("res://data/careers.json")["careers"]:
		careers[c["id"]] = true
	assert_eq(Hobbies.validate(DataLoader.load_dict("res://data/hobbies.json"), careers),
			[] as Array[String])


func test_validate_reports_bad_data() -> void:
	var pet_problems := " ".join(Pets.validate({"kinds": [
		{"id": "x", "name": "x", "lifespan": [5, 2], "buy": -1, "upkeep": 1, "sick": 2.0,
			"xp": {"luck": 1}},
	]}))
	for needle: String in ["play", "lifespan", "buy", "sick", "luck", "names"]:
		assert_string_contains(pet_problems, needle)
	var hobby_problems := " ".join(Hobbies.validate({"hobbies": [
		{"id": "h", "name": "h", "attrs": ["luck"], "careers": ["wizard"], "win": "no prize",
			"prize": [5, 1], "cost": 0},
	]}, {"chef": true}))
	for needle: String in ["start", "%s", "luck", "wizard", "prize"]:
		assert_string_contains(hobby_problems, needle)


func test_buy_play_vet_rehome() -> void:
	var text := Activities.do_option(state, People.new(), "pets:buy:dog")
	assert_eq(state.leisure.pets.size(), 1)
	var pet := state.leisure.pets[0]
	assert_string_contains(text, String(pet["name"]))
	assert_eq(state.player.money, 100000 - 1500)
	assert_eq(state.leisure.pets_had, 1)
	var id := int(pet["id"])
	Activities.do_option(state, People.new(), "pets:play:%d" % id)
	assert_eq(pet["bond"], Pets.START_BOND + Pets.PLAY_BOND)
	assert_does_not_have(_option_ids("pets"), "pets:play:%d" % id, "once a year")
	assert_does_not_have(_option_ids("pets"), "pets:vet:%d" % id, "healthy pets skip the vet")
	pet["health"] = 30
	Activities.do_option(state, People.new(), "pets:vet:%d" % id)
	assert_eq(pet["health"], 100)
	Activities.do_option(state, People.new(), "pets:rehome:%d" % id)
	assert_eq(state.leisure.pets.size(), 0)


func test_my_parents_pay_the_vet_while_i_am_a_child() -> void:
	Activities.do_option(state, People.new(), "pets:buy:dog")
	var pet := state.leisure.pets[0]
	for at: Array in [[12, 100], [30, 30]]:
		state.player.age = at[0]
		state.player.money = 0
		state.leisure.used_this_year.clear()
		pet["health"] = 30
		Activities.do_option(state, People.new(), "pets:vet:%d" % int(pet["id"]))
		assert_eq(pet["health"], at[1])


func test_adopt_picks_a_shelter_kind_and_respects_the_limit() -> void:
	for i in Pets.MAX_PETS:
		Activities.do_option(state, People.new(), "pets:adopt")
	assert_eq(state.leisure.pets.size(), Pets.MAX_PETS)
	for pet in state.leisure.pets:
		assert_true(pets.get_kind(pet["kind"]).has("adopt"))
	var names := state.leisure.pets.map(func(p: Dictionary) -> String: return p["name"])
	assert_ne(names[0], names[1], "names are not reused")
	assert_false(_option_ids("pets").any(func(id: String) -> bool:
		return id.begins_with("pets:buy") or id == "pets:adopt"))


func test_pets_activity_needs_an_adult_or_a_pet() -> void:
	state.player.age = 10
	assert_does_not_have(_activity_ids(), "pets")
	Effects.apply(state, {"pet": "goldfish"})
	assert_has(_activity_ids(), "pets")
	assert_false(_option_ids("pets").has("pets:adopt"), "kids can't get more pets")


func test_pets_age_cost_upkeep_and_die() -> void:
	var system := LeisureSystem.new(pets, hobbies)
	var pet := state.leisure.add_pet("dog", "Rex", 5, 7, 80)
	var happiness := state.player.get_stat("happiness")
	system.on_year(state)
	assert_eq(pet["age"], 6)
	assert_eq(pet["bond"], 80 - Pets.BOND_DECAY)
	assert_lt(state.player.money, 100000)
	assert_true(state.player.get_stat("happiness") >= happiness, "a close dog cheers me up")
	assert_eq(state.leisure.oldest_pet, 6)
	system.on_year(state)
	assert_eq(state.leisure.pets.size(), 0)
	assert_eq(state.leisure.pets_lost, 1)
	assert_string_contains(state.life_log[-1]["text"], "Rex")


func test_kids_and_prisoners_pay_no_upkeep() -> void:
	var system := LeisureSystem.new(pets, hobbies)
	state.leisure.add_pet("horse", "Clover", 1, 30, 50)
	state.player.age = 12
	system.on_year(state)
	assert_eq(state.player.money, 100000)
	state.player.age = 30
	state.legal.imprison(2)
	system.on_year(state)
	assert_eq(state.player.money, 100000)


func test_coding_waits_for_home_computers() -> void:
	state.year = 1970
	assert_does_not_have(_option_ids("hobbies"), "hobby:start:coding")
	assert_has(_option_ids("hobbies"), "hobby:start:painting")
	state.year = 1990
	assert_has(_option_ids("hobbies"), "hobby:start:coding")


func test_hobby_start_practice_compete() -> void:
	var options := _option_ids("hobbies")
	assert_has(options, "hobby:start:guitar")
	Activities.do_option(state, People.new(), "hobby:start:guitar")
	assert_eq(state.player.money, 100000 - 300)
	assert_gt(state.leisure.skill("guitar"), 0)
	assert_eq(hobbies.practices_left(state), 1)
	Activities.do_option(state, People.new(), "hobby:start:chess")
	assert_eq(hobbies.practices_left(state), 0)
	assert_eq(_option_ids("hobbies"), [], "no practice left and nobody is skilled enough")
	state.leisure.hobbies["guitar"] = 95.0
	assert_has(_option_ids("hobbies"), "hobby:compete:guitar")
	var wins := 0
	for i in 20:
		state.leisure.used_this_year.clear()
		Activities.do_option(state, People.new(), "hobby:compete:guitar")
		wins = state.leisure.wins
	assert_gt(wins, 0)


func test_practice_slows_near_the_top_and_rusts() -> void:
	state.leisure.hobbies["chess"] = 0.0
	hobbies.train(state, "chess")
	var early := state.leisure.hobbies["chess"] as float
	state.leisure.hobbies["chess"] = 90.0
	hobbies.train(state, "chess")
	assert_lt(state.leisure.hobbies["chess"] as float - 90.0, early / 5.0)
	var system := LeisureSystem.new(pets, hobbies)
	state.leisure.last_practice["chess"] = 20
	system.on_year(state)
	assert_lt(state.leisure.hobbies["chess"] as float, 90.0)


func test_hobby_sheet_lists_cards_and_new_hobbies() -> void:
	state.leisure.hobbies = {"guitar": 62.0, "chess": 18.0}
	state.leisure.last_practice = {"guitar": 28, "chess": 30}
	state.leisure.used_this_year.append("practice:chess")
	var sheet := hobbies.sheet(state)
	assert_eq(sheet["left"], 1)
	var owned: Array = sheet["owned"]
	assert_eq(owned.size(), 2)
	var guitar: Dictionary = owned[0]
	assert_eq(guitar["name"], "Guitar")
	assert_eq(guitar["level"], "Skilled")
	assert_true(guitar["rusty"], "two years since practice")
	assert_true(guitar["practice"]["enabled"])
	assert_true(guitar["compete"]["enabled"])
	assert_eq(guitar["compete"]["name"], "Play a gig")
	assert_eq(guitar["compete"]["odds"], 12)
	assert_eq(guitar["practice"]["name"], "Practice", "it stands under Guitar")
	assert_eq(guitar["trains"], ["creativity", "perception"])
	var chess: Dictionary = owned[1]
	assert_eq(chess["level"], "Beginner")
	assert_false(chess["practice"]["enabled"], "already practiced")
	assert_false(chess["rusty"])
	assert_true(chess["practice"]["done"])
	assert_eq(chess["practice"]["name"], "Study chess")
	assert_false(chess["compete"]["enabled"], "skill 18")
	var fresh: Array = sheet["new"]
	assert_eq(fresh.size(), hobbies.defs.size() - 2)
	assert_true(fresh.all(func(h: Dictionary) -> bool: return h["enabled"]))
	state.leisure.used_this_year.append("practice:guitar")
	sheet = hobbies.sheet(state)
	fresh = sheet["new"]
	assert_false(fresh.any(func(h: Dictionary) -> bool: return h["enabled"]),
			"no practices left to start one")


func test_kids_hobbies_are_free_and_age_gated() -> void:
	state.player.age = 6
	var options := _option_ids("hobbies")
	assert_has(options, "hobby:start:piano")
	assert_does_not_have(options, "hobby:start:guitar", "min age 8")
	Activities.do_option(state, People.new(), "hobby:start:piano")
	assert_eq(state.player.money, 100000)


func test_hobby_raises_related_career_fit() -> void:
	var careers := Careers.new()
	careers.load_files("res://data/careers.json", "res://data/majors.json")
	var career := careers.get_career("musician")
	var base := Careers.player_fit(state, career)
	state.leisure.hobbies["guitar"] = 75.0
	assert_eq(Careers.player_fit(state, career), mini(100, base + Hobbies.FIT_BONUS))
	state.leisure.hobbies["guitar"] = 95.0
	assert_eq(Careers.player_fit(state, career), mini(100, base + Hobbies.EXPERT_FIT_BONUS))
	assert_eq(Careers.player_fit(state, careers.get_career("lawyer")),
			Careers.fit(state.player, careers.get_career("lawyer")))


func test_a_hobby_opens_its_career() -> void:
	var careers := Careers.new()
	careers.load_files("res://data/careers.json", "res://data/majors.json")
	state.careers = careers
	for def in hobbies.defs:
		var career := careers.get_career(def["pro"])
		assert_gt(careers.level_count(def["pro"]), 3, def["id"])
		var formal := careers.is_eligible(state, career)
		assert_false(formal and career.get("hobby_only", false), def["id"])
		state.leisure.hobbies = {def["id"]: 69.0}
		assert_eq(careers.is_eligible(state, career), formal, "%s: not good enough" % def["id"])
		state.leisure.hobbies = {def["id"]: 70.0}
		assert_true(careers.is_eligible(state, career), def["id"])
		assert_gt(Careers.apply_chance(state, career), 0.0, def["id"])
	for career: Dictionary in careers.careers.filter(
			func(c: Dictionary) -> bool: return c.get("hobby_only", false)):
		assert_false(career in careers.top_careers(state.player, 99), "nobody else gets it")


func test_going_pro_uses_the_skill() -> void:
	var careers := Careers.new()
	careers.load_files("res://data/careers.json", "res://data/majors.json")
	state.careers = careers
	var coder := careers.get_career("software_engineer")
	for attr: String in state.player.attributes:
		state.player.set_attr(attr, 20)
	state.leisure.hobbies["coding"] = 72.0
	assert_almost_eq(Careers.apply_chance(state, coder), 0.46 * Countries.jobs_factor(state), 0.001)
	assert_eq(Careers.player_fit(state, coder), 20 + Hobbies.FIT_BONUS)
	assert_eq(careers.start_level(state, coder), 1)
	var listing: Dictionary = Work.options(state, careers, "find_job")[0]
	assert_eq(listing["id"], "job:software_engineer", "what my hobbies open comes first")
	assert_eq(listing["stars"], 4)
	assert_eq(listing["skill"], 72)
	assert_eq(Work.options(state, careers, "find_job").filter(func(o: Dictionary) -> bool:
		return o["id"] == "job:software_engineer").size(), 1)
	state.leisure.hobbies["coding"] = 90.0
	var job := careers.hire(state, coder)
	assert_eq(job.level, 2)
	assert_eq(job.salary, Careers.local_salary(state, coder, 2, Careers.player_fit(state, coder)))
	state.job = job
	state.player.age += 9
	LeisureSystem.new(pets, hobbies).on_year(state)
	assert_eq(state.leisure.hobbies["coding"], 90.0, "my job keeps me in practice")


func test_effects_conditions_and_text() -> void:
	assert_eq(Effects.validate({"pet_bond": 5}), "")
	assert_ne(Effects.validate({"hobby_xp": "chess"}), "", "needs an amount")
	assert_true(Effects.needs_pet({"lose_pet": "ran away"}))
	Effects.apply(state, {"pet_bond": 5})
	Effects.apply(state, {"pet": "parrot"})
	Effects.apply(state, {"pet_bond": 30})
	Effects.apply(state, {"hobby": "chess"})
	Effects.apply(state, {"hobby_xp": "chess", "amount": 2.0})
	assert_true(Conditions.evaluate(
			"has_pet() and pet_count() == 1 and has_pet_kind('parrot') and pet_bond() == 80",
			state))
	assert_true(Conditions.evaluate("has_hobby('chess') and hobby_level('chess') > 2", state))
	assert_true(Conditions.evaluate("max_hobby() > 2 and hobbies_at_least(1) == 1", state))
	var pet_name := String(state.leisure.pets[0]["name"])
	assert_eq(StoryText.format(state, "{pet} the {pet_kind}"), pet_name + " the parrot")
	Effects.apply(state, {"lose_pet": "flew away"})
	assert_false(Conditions.evaluate("has_pet()", state))
	assert_eq(StoryText.format(state, "[{pet}]"), "[]")


func test_round_trip_and_migration() -> void:
	pets.give(state, "cat")
	state.leisure.hobbies["piano"] = 33.5
	state.leisure.last_practice["piano"] = 29
	state.leisure.wins = 2
	state.leisure.used_this_year.append("compete")
	var json := JSON.stringify(state.to_dict(), "", true, true)
	var copy := GameState.from_dict(JSON.parse_string(json))
	assert_eq(copy.leisure.to_dict(), state.leisure.to_dict())
	var old := state.to_dict()
	old["version"] = 9
	old.erase("leisure")
	var migrated: Dictionary = SaveIO.migrate(old)
	assert_eq(migrated["version"], GameState.SAVE_VERSION)
	assert_eq(GameState.from_dict(migrated).leisure.pets.size(), 0)


func test_heir_keeps_the_family_pets() -> void:
	var generator := LifeGenerator.new()
	generator.load_data("res://data/names.json", "res://data/traits.json")
	var old := generator.create(3, 2000)
	old.player.age = 60
	var child := generator.people.make(old, "female", 30)
	old.add_relation(Relationship.create(child, "child", 70, 30))
	old.leisure.add_pet("dog", "Rex", 4, 12, 60)
	old.player.alive = false
	var heir := generator.create_heir(old, child.id)
	assert_eq(heir.leisure.pets.size(), 1)
	assert_eq(heir.leisure.pets[0]["name"], "Rex")
	assert_eq(heir.leisure.next_pet_id, old.leisure.next_pet_id)


func test_session_runs_the_leisure_system() -> void:
	var session := LifeSession.new(state, EventEngine.new(), People.new(), Interactions.new(),
			Careers.new(), Assets.new(), null, null, null, pets, hobbies)
	assert_eq(state.pet_data, pets)
	state.leisure.used_this_year.append("compete")
	session.age_up()
	assert_eq(state.leisure.used_this_year, [] as Array[String])
	assert_has(_activity_ids(), "pets")
	assert_has(_activity_ids(), "hobbies")
	assert_false(session.activity_prompt("hobbies").is_empty())


func _activity_ids() -> Array:
	return Activities.available(state).map(func(a: Dictionary) -> String: return a["id"])


func _option_ids(activity_id: String) -> Array:
	return Activities.options(state, activity_id).map(
			func(o: Dictionary) -> String: return o["id"])
