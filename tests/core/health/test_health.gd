extends GutTest
## Ailments (onset, treatment, prices), the Clinic actions, the yearly HealthSystem, health
## effects and conditions, and saving the health record.

var ailments: Ailments
var state: GameState


func before_all() -> void:
	ailments = Ailments.new()
	ailments.load_file("res://data/ailments.json")


func before_each() -> void:
	state = GameState.new_life(1, 2000)
	state.ailments = ailments
	state.player.age = 30
	state.player.money = 100000


func test_data_is_valid() -> void:
	var data := DataLoader.load_dict("res://data/ailments.json")
	assert_eq(Ailments.validate(data), [] as Array[String])
	assert_gt(ailments.defs.size(), 10)


func test_validate_reports_bad_data() -> void:
	var data := {"ailments": [{
		"id": "x", "name": "x", "kind": "curse", "onset": "o", "fatal": 0.5, "health": 3,
		"risk": {"nope": 2.0},
		"treatments": [{"id": "t", "name": "T", "cost": 1, "success": 0.0, "result": "heal"}],
	}]}
	var problems := " ".join(Ailments.validate(data))
	for needle: String in ["kind", "death cause", "yearly health", "unknown ailment 'nope'",
			"result", "success", "success_text"]:
		assert_string_contains(problems, needle)


func test_contract_logs_known_ailments_only() -> void:
	assert_true(ailments.contract(state, "flu"))
	assert_true(state.health.has("flu"))
	assert_eq(state.life_log.size(), 1)
	assert_false(ailments.contract(state, "flu"), "no second copy")
	assert_true(ailments.contract(state, "cancer"))
	assert_eq(state.life_log.size(), 1, "hidden ailments start silently")
	assert_eq(state.health.known().size(), 1)
	assert_eq(state.health.history, ["flu", "cancer"] as Array[String])


func test_contract_chance_is_resisted_by_the_attribute() -> void:
	state.player.attributes["willpower"] = 100
	var hooked := 0
	for i in 200:
		state.health = Health.new()
		hooked += int(ailments.contract(state, "alcohol", 0.5))
	# 0.5 * protect_factor(100) = 0.25
	assert_between(hooked, 30, 70)


func test_free_care_works_in_debt() -> void:
	state.player.age = 4
	state.player.money = -150
	ailments.contract(state, "flu")
	assert_string_contains(Clinic.do_option(state, "checkup"), "The")
	assert_has(state.health.used_this_year, "checkup")
	assert_eq(state.player.money, -150)
	var id := String(ailments.treatments("flu")[0]["id"])
	Clinic.treat_now(state, "flu:" + id, 0.0)
	assert_has(state.health.used_this_year, "treat:flu", "free medicine is given")
	state.player.age = 30
	assert_false(state.player.can_pay(1), "but nothing that costs money")


func test_cure_starts_a_sober_streak_for_addictions() -> void:
	state.health.add("alcohol", 30, true)
	ailments.contract(state, "flu")
	ailments.cure(state, "alcohol")
	ailments.cure(state, "flu")
	assert_eq(state.health.ailments.size(), 0)
	assert_eq(state.health.sober, {"alcohol": 0})


func test_onset_chance_modifiers() -> void:
	var def := {"id": "x", "chance": 0.01, "min_age": 20, "per_decade": 2.0}
	state.player.age = 19
	assert_eq(ailments.onset_chance(state, def), 0.0, "too young")
	state.player.age = 40
	assert_almost_eq(ailments.onset_chance(state, def), 0.04, 0.0001)
	def["attr"] = "endurance"
	state.player.attributes["endurance"] = 100
	assert_almost_eq(ailments.onset_chance(state, def), 0.02, 0.0001)
	def.erase("attr")
	def["mood"] = true
	state.player.stats["happiness"] = 0
	assert_almost_eq(ailments.onset_chance(state, def), 0.08, 0.0001)
	state.player.stats["happiness"] = 80
	def["lifestyle"] = true
	state.health.last_workout = 39
	state.health.last_diet = 40
	assert_almost_eq(ailments.onset_chance(state, def), 0.04 * 0.7 * 0.8, 0.0001)
	def["risk"] = {"nicotine": 3.0}
	state.health.add("nicotine", 30, true)
	assert_almost_eq(ailments.onset_chance(state, def), 0.04 * 0.7 * 0.8 * 3.0, 0.0001)


func test_prices() -> void:
	assert_eq(Ailments.price(state, 1000), 1000, "no country data: default economy")
	var countries := Countries.new()
	countries.load_file("res://data/countries.json")
	state.countries = countries
	state.country = "se"
	assert_eq(Ailments.price(state, 1000), roundi(1000 * 1.25 * Ailments.COPAY))
	state.country = "us"
	assert_eq(Ailments.price(state, 1000), 1000)
	state.player.age = 12
	assert_eq(Ailments.price(state, 1000), 0, "parents pay")
	state.player.age = 30
	state.legal.imprison(2)
	assert_eq(Ailments.price(state, 1000), 0, "prison care is free")


func test_checkup_reveals_hidden_ailments_once_a_year() -> void:
	ailments.contract(state, "cancer")
	assert_eq(Clinic.prompt(state, "doctor").contains("healthy"), true)
	var text := Clinic.do_option(state, "health:checkup")
	assert_string_contains(text, "cancer")
	assert_eq(state.health.known().size(), 1)
	assert_eq(state.player.money, 100000 - Clinic.CHECKUP_COST)
	assert_eq(state.health.spent, Clinic.CHECKUP_COST)
	var ids := _option_ids("doctor")
	assert_does_not_have(ids, "health:checkup")
	assert_has(ids, "health:treat:cancer:chemo")


func test_treatment_cures_or_manages() -> void:
	var custom := _custom_ailments()
	state.ailments = custom
	custom.contract(state, "pox")
	custom.contract(state, "ache")
	Clinic.do_option(state, "health:treat:pox:pill")
	assert_false(state.health.has("pox"))
	assert_eq(state.health.cured, ["pox"] as Array[String])
	assert_eq(state.player.money, 100000 - 500)
	Clinic.do_option(state, "health:treat:ache:balm")
	assert_true(state.health.get_ailment("ache")["managed"])
	state.health.used_this_year.clear()
	assert_eq(_option_ids("doctor").filter(func(id: String) -> bool: return "ache" in id),
			[], "nothing left to manage")


func test_treatment_needs_money_and_is_once_a_year() -> void:
	var custom := _custom_ailments()
	state.ailments = custom
	custom.contract(state, "pox")
	state.player.money = 100
	assert_string_contains(Clinic.do_option(state, "health:treat:pox:pill"), "afford")
	assert_true(state.health.has("pox"))
	assert_has(_option_ids("doctor"), "health:treat:pox:pill", "not used up by failing to pay")


func test_treatment_risk_can_cause_an_addiction() -> void:
	var custom := _custom_ailments()
	state.ailments = custom
	custom.contract(state, "ache")
	var text := Clinic.do_option(state, "health:treat:ache:balm")
	assert_eq(state.health.stage_of("hooked"), Health.HABIT)
	assert_string_contains(text, "pills")


func test_prison_infirmary_offers_basic_free_care() -> void:
	ailments.contract(state, "cancer")
	ailments.contract(state, "flu")
	state.health.get_ailment("cancer")["known"] = true
	state.legal.imprison(3)
	var activity_ids := Activities.available(state).map(
			func(a: Dictionary) -> String: return a["id"])
	assert_has(activity_ids, "doctor")
	assert_does_not_have(activity_ids, "fitness")
	var ids := _option_ids("doctor")
	assert_has(ids, "health:treat:cancer:chemo")
	assert_does_not_have(ids, "health:treat:cancer:surgery", "not basic")
	assert_does_not_have(ids, "health:treat:flu:antivirals", "not basic")
	assert_string_contains(Activities.options(state, "doctor")[0]["label"], "free")


func test_activities_by_age() -> void:
	var ids := Activities.available(state).map(func(a: Dictionary) -> String: return a["id"])
	for id: String in ["doctor", "fitness", "surgery"]:
		assert_has(ids, id)
	state.player.age = 8
	ids = Activities.available(state).map(func(a: Dictionary) -> String: return a["id"])
	assert_has(ids, "doctor")
	assert_does_not_have(ids, "fitness")
	assert_does_not_have(ids, "surgery")


func test_fitness_counts_one_workout_year() -> void:
	var p := state.player
	var health_before := p.get_stat("health")
	Activities.do_option(state, People.new(), "health:gym")
	Activities.do_option(state, People.new(), "health:run")
	Activities.do_option(state, People.new(), "health:diet")
	assert_eq(state.health.workout_years, 1)
	assert_eq(state.health.last_workout, 30)
	assert_eq(state.health.last_diet, 30)
	assert_eq(p.get_stat("health"), mini(100, health_before + 5))
	assert_eq(p.money, 100000 - Clinic.GYM_COST)
	assert_eq(Clinic.options(state, "fitness"), [] as Array[Dictionary])
	assert_string_contains(Clinic.prompt(state, "fitness"), "all the healthy things I can this year")
	assert_true(state.health.fit(31))
	assert_false(state.health.fit(32))


func test_surgery_changes_looks_and_counts() -> void:
	var looks := state.player.get_stat("looks")
	Clinic.do_option(state, "health:surgery:touch_up")
	assert_eq(state.health.surgeries, 1)
	assert_eq(state.player.money, 100000 - 4000)
	assert_ne(state.player.get_stat("looks"), looks)
	assert_eq(Clinic.options(state, "surgery"), [] as Array[Dictionary])
	assert_string_contains(Clinic.prompt(state, "surgery"), "One operation a year")


func test_yearly_harm_scaled_when_managed() -> void:
	var system := HealthSystem.new(_custom_ailments())
	state.ailments = system.ailments
	state.player.stats["health"] = 80
	state.player.stats["happiness"] = 80
	state.health.add("ache", 30, true)
	state.health.used_this_year.append("gym")
	system.on_year(state)
	assert_eq(state.player.get_stat("health"), 72)
	assert_eq(state.player.money, 100000 - 400)
	assert_eq(state.health.used_this_year, [] as Array[String])
	state.health.get_ailment("ache")["managed"] = true
	system.on_year(state)
	assert_eq(state.player.get_stat("health"), 70)


func test_fatal_ailment_kills_with_its_cause() -> void:
	var system := HealthSystem.new(_custom_ailments())
	state.health.add("doom", 30, true)
	system.on_year(state)
	assert_false(state.player.alive)
	assert_eq(state.player.flags["death_cause"], "doom itself")


func test_ailments_pass_and_symptoms_reveal() -> void:
	var system := HealthSystem.new(_custom_ailments())
	state.ailments = system.ailments
	state.health.add("pox", 30, true)
	system.on_year(state)
	assert_false(state.health.has("pox"), "recover 1.0")
	assert_string_contains(state.life_log[-1]["text"], "got over")
	state.health.add("ache", 30, false)
	var found := false
	for i in 40:
		system.on_year(state)
		found = found or state.health.get_ailment("ache")["known"]
	assert_true(found, "symptoms show up eventually")


func test_relapse_stops_after_safe_years() -> void:
	var system := HealthSystem.new(ailments)
	state.player.attributes["willpower"] = 0
	state.player.stats["happiness"] = 0
	var relapsed := false
	for i in 30:
		state.health.ailments.clear()
		state.health.sober["alcohol"] = 0
		system.on_year(state)
		relapsed = relapsed or state.health.has("alcohol")
	assert_true(relapsed, "30% a year at worst")
	state.health = Health.new()
	state.health.sober["alcohol"] = Health.SOBER_SAFE_YEARS
	state.player.attributes["willpower"] = 0
	for i in 20:
		system.on_year(state)
	assert_false(state.health.has("alcohol"))
	assert_eq(state.health.sober["alcohol"], Health.SOBER_SAFE_YEARS + 20)


func test_effects_and_conditions() -> void:
	assert_eq(Effects.validate({"ailment": "flu"}), "")
	assert_ne(Effects.validate({"ailment": "flu", "chance": 0}), "")
	assert_ne(Effects.validate({"cure": 3}), "")
	Effects.apply(state, {"ailment": "nicotine"})
	assert_true(Conditions.evaluate("addiction_stage('nicotine') == 1 and not addicted()", state))
	state.player.age += 1
	Effects.apply(state, {"ailment": "nicotine"})
	assert_true(Conditions.evaluate("has_ailment('nicotine') and addicted()", state))
	assert_true(Conditions.evaluate("ailment_count() == 1 and ailments_had() == 1", state))
	Effects.apply(state, {"cure": "nicotine"})
	assert_true(Conditions.evaluate("not addicted() and had_ailment('nicotine')", state))
	assert_true(Conditions.evaluate("sober_years() == 0 and not cured('nicotine')", state))
	state.health.workout_years = 3
	state.health.last_workout = 31
	state.health.surgeries = 2
	assert_true(Conditions.evaluate("workout_years() == 3 and fit() and surgeries() == 2", state))


func test_health_round_trips_and_migrates() -> void:
	ailments.contract(state, "cancer")
	state.health.sober["gambling"] = 3
	state.health.cured.append("flu")
	state.health.workout_years = 4
	state.health.last_workout = 29
	state.health.spent = 1234
	state.health.used_this_year.append("gym")
	var json := JSON.stringify(state.to_dict(), "", true, true)
	var copy := GameState.from_dict(JSON.parse_string(json))
	assert_eq(copy.health.to_dict(), state.health.to_dict())
	var old := state.to_dict()
	old["version"] = 8
	old.erase("health")
	var migrated: Dictionary = SaveIO.migrate(old)
	assert_eq(migrated["version"], GameState.SAVE_VERSION)
	var loaded := GameState.from_dict(migrated)
	assert_eq(loaded.health.ailments.size(), 0)
	assert_eq(loaded.health.last_workout, -1)


func test_session_runs_the_health_system() -> void:
	var session := LifeSession.new(state, EventEngine.new(), People.new(), Interactions.new(),
			Careers.new(), Assets.new(), null, null, ailments)
	assert_eq(state.ailments, ailments)
	state.health.add("flu", 30, true)
	state.health.used_this_year.append("gym")
	session.age_up()
	assert_eq(state.health.used_this_year, [] as Array[String])
	var ids := session.activities().map(func(a: Dictionary) -> String: return a["id"])
	assert_has(ids, "doctor")
	assert_false(session.activity_prompt("doctor").is_empty())


func _option_ids(activity_id: String) -> Array:
	return Activities.options(state, activity_id).map(
			func(o: Dictionary) -> String: return o["id"])


func _custom_ailments() -> Ailments:
	var custom := Ailments.new()
	custom.set_data({"ailments": [
		{"id": "pox", "name": "pox", "kind": "illness", "onset": "Pox!", "recover": 1.0,
			"treatments": [{"id": "pill", "name": "Pill", "cost": 500, "success": 1.0,
				"result": "cure", "success_text": "Cured.", "fail_text": "No."}]},
		{"id": "ache", "name": "an ache", "kind": "injury", "onset": "Ouch.", "health": -8,
			"money": -400,
			"treatments": [{"id": "balm", "name": "Balm", "cost": 0, "success": 1.0,
				"result": "manage", "risk": {"ailment": "hooked", "chance": 1.0},
				"success_text": "Better.", "fail_text": "No."}]},
		{"id": "hooked", "name": "a habit", "kind": "addiction", "onset": "Hooked.",
			"treatments": []},
		{"id": "doom", "name": "doom", "kind": "illness", "onset": "Doom.", "fatal": 1.0,
			"death": "doom itself", "treatments": []},
	]})
	return custom


func test_the_doctor_says_why_nothing_is_left() -> void:
	assert_string_contains(Clinic.prompt(state, "doctor"), "A checkup would know better")
	state.health.used_this_year.append("checkup")
	assert_string_contains(Clinic.prompt(state, "doctor"), "I've had my checkup this year")
	state.health.add("migraine", 30, true)
	assert_false(Clinic.prompt(state, "doctor").contains("all she can"), "a treatment is left")
	state.health.used_this_year.append("treat:migraine")
	var text := Clinic.prompt(state, "doctor")
	assert_string_contains(text, "My chart says")
	assert_string_contains(text, "all she can this year")
