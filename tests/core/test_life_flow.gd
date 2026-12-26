extends GutTest
## Generator, systems, session and summary working together on real data.

var generator: LifeGenerator
var engine: EventEngine
var interactions: Interactions
var careers: Careers


func before_all() -> void:
	generator = LifeGenerator.new()
	generator.load_data("res://data/names.json", "res://data/traits.json")
	engine = EventEngine.new()
	engine.load_dir("res://data/events")
	interactions = Interactions.new()
	interactions.load_file("res://data/interactions.json")
	careers = Careers.new()
	careers.load_files("res://tests/fixtures/careers.json", "res://tests/fixtures/majors.json")


func test_generator_is_reproducible() -> void:
	var a := generator.create(77, 2000)
	var b := generator.create(77, 2000)
	assert_eq(a.to_dict(), b.to_dict())
	assert_ne(a.player.first_name, "")
	assert_between(a.player.traits.size(), 1, 2)
	assert_eq(a.life_log.size(), 1)


func test_generator_options_override() -> void:
	var s := generator.create(1, 1995, {"first_name": "Zed", "gender": "male"})
	assert_eq(s.player.first_name, "Zed")
	assert_eq(s.player.gender, "male")


func test_stork_place_is_kept_without_origins() -> void:
	var g := LifeGenerator.new()
	g.load_data("res://data/names.json", "res://data/traits.json")
	g.load_countries("res://data/countries.json")
	var place := g.pick_birthplace(LifeRng.new(5))
	assert_eq(place.size(), 2)
	var s := g.create(3, 1990, {"stork_place": ["jp", ""]})
	assert_eq(s.country, "jp", "a stork pick made before the form is kept")
	assert_ne(s.city, "", "an unknown city is picked inside the country")
	var named := g.random_name(LifeRng.new(1), "jp", "female")
	var jp_last: Array = DataLoader.load_dict("res://data/names.json")["regions"]["japanese"]["last"]
	assert_has(jp_last, named["last"], "rolled names come from the stork's country")


func test_a_new_date_arrives_with_a_job_and_a_life() -> void:
	var s := generator.create(11, 2000)
	s.player.age = 30
	var session := LifeSession.new(s, engine, generator.people, interactions, careers, Assets.new())
	for r in s.living():
		assert_true(r.life_seeded, "the family has a life from the start")
	for i in 30:
		session.do_activity("date_female")
	var dates := s.living(["partner", "affair"])
	assert_gt(dates.size(), 0, "at least one date went well")
	var employed := 0
	for r in dates:
		assert_true(r.life_seeded)
		assert_false(NpcLife.facts(s, r).is_empty(), "the sheet says what they do")
		if not r.career.is_empty():
			employed += 1
	assert_gt(employed, 0)


func test_custom_life_options_are_cleaned() -> void:
	var s := generator.create(2, 1990, {
		"first_name": "  Ada   May ", "last_name": "Lovelace", "gender": "female",
	})
	assert_eq(s.player.first_name, "Ada May")
	assert_eq(s.player.last_name, "Lovelace")
	assert_eq(s.player.gender, "female")
	assert_eq(s.year, 1990)
	var mother := s.living(["mother"])[0].person
	assert_eq(mother.last_name, "Lovelace", "the family shares the custom last name")


func test_custom_life_blank_name_and_unknown_gender_are_random() -> void:
	var s := generator.create(3, 2000, {"first_name": "   ", "last_name": "", "gender": "robot"})
	assert_ne(s.player.first_name, "")
	assert_ne(s.player.last_name, "")
	assert_has(People.GENDERS, s.player.gender)
	var plain := generator.create(3, 2000)
	assert_eq(s.to_dict(), plain.to_dict(), "blank options play like a random life")


func test_custom_name_and_year_limits() -> void:
	var long_name := "x".repeat(LifeGenerator.MAX_NAME_LENGTH + 10)
	assert_eq(LifeGenerator.clean_name(long_name).length(), LifeGenerator.MAX_NAME_LENGTH)
	assert_eq(LifeGenerator.clean_name(" a  b "), "a b")
	assert_eq(LifeGenerator.clamp_birth_year(1800, 2026), LifeGenerator.MIN_BIRTH_YEAR)
	assert_eq(LifeGenerator.clamp_birth_year(2100, 2026), 2026)
	assert_eq(LifeGenerator.clamp_birth_year(1994, 2026), 1994)


func test_random_name_uses_gender_pool() -> void:
	var rng := LifeRng.new(5)
	for i in 10:
		var n := generator.random_name(rng, "", "male")
		assert_has(generator.people.first_names["male"], n["first"])
		assert_ne(String(n["last"]), "")


func test_modern_events_wait_for_their_year() -> void:
	var s := generator.create(4, 1950)
	s.player.age = 15
	s.education.stage = "secondary"
	var ids := func() -> Array:
		return engine.eligible(s).map(func(ev: Dictionary) -> String: return String(ev["id"]))
	s.year = 1965
	assert_does_not_have(ids.call(), "teen_viral_post")
	assert_does_not_have(ids.call(), "teen_first_phone")
	assert_has(ids.call(), "school_dance", "timeless events still fire")
	s.year = 2015
	assert_has(ids.call(), "teen_viral_post")


func test_generator_creates_family() -> void:
	for seed_value in 30:
		var s := generator.create(seed_value, 2000)
		assert_eq(s.living(["mother"]).size(), 1)
		assert_eq(s.living(["father"]).size(), 1)
		var mother := s.living(["mother"])[0].person
		assert_between(mother.age, 18, 44)
		assert_lte(s.living(["grandmother", "grandfather"]).size(), 4)
		for sib in s.living(["sibling"]):
			assert_between(sib.person.age, 1, mother.age - 18)
			assert_eq(sib.person.last_name, s.player.last_name)
		var ids := {}
		for r in s.relations:
			assert_false(ids.has(r.person.id), "person ids are unique")
			ids[r.person.id] = true
			assert_ne(r.person.id, s.player.id)


func test_player_genes_come_from_parents() -> void:
	# Over many lives, children of high-potential parents should average higher.
	var with_parents := 0.0
	var diffs := 0.0
	for seed_value in 200:
		var s := generator.create(seed_value, 2000)
		var mom := s.living(["mother"])[0].person
		var dad := s.living(["father"])[0].person
		var parent_avg: float = (mom.potentials["logic"] + dad.potentials["logic"]) / 2.0
		with_parents += (parent_avg - 50.0) * (s.player.potentials["logic"] - 50.0)
		diffs += 1
	assert_gt(with_parents / diffs, 0.0, "child and parent potentials are positively correlated")


func test_death_chance_rises_with_age_and_frailty() -> void:
	var p := LifeCharacter.new()
	p.set_stat("health", 80)
	p.age = 30
	var young := AgingSystem.death_chance(p)
	p.age = 85
	var old := AgingSystem.death_chance(p)
	p.set_stat("health", 5)
	var frail := AgingSystem.death_chance(p)
	assert_lt(young, old)
	assert_lt(old, frail)


func test_a_child_never_owes_money_or_gets_grown_up_news() -> void:
	var too_young := {}
	var adult_only: Array[String] = ["npc_wedding_invite", "npc_new_baby", "npc_fired_help",
			"npc_retirement_party"]
	var least := 0
	var played := 0
	for life in 30:
		var session := _session(generator.create(900 + life, 2000))
		var state := session.state
		while state.player.age < 17 and not session.is_over():
			session.age_up()
			while session.has_pending():
				var id := String(session.state.pending_events[0].get("id", ""))
				if id in adult_only:
					too_young[id] = state.player.age
				session.choose(played % maxi((session.current_event()["choices"] as Array).size(), 1))
				played += 1
				least = mini(least, state.player.money)
			least = mini(least, state.player.money)
	assert_gt(played, 100)
	assert_eq(least, 0, "the family pays what a child can't")
	assert_eq(too_young, {}, "nobody asks a child for a wedding present")


func test_an_old_save_forgives_a_childs_debt() -> void:
	var state := generator.create(5, 2000)
	state.player.age = 3
	state.player.money = -150
	var mom := state.living(["mother"])[0]
	state.pending_events.append({"id": "npc_retirement_party", "target": mom.person.id})
	var session := _session(state)
	assert_eq(state.player.money, 0)
	assert_false(session.has_pending(), "a party for grown-ups is dropped")
	state.player.age = 30
	state.player.money = -150
	_session(state)
	assert_eq(state.player.money, -150, "an adult's debt stays")


func test_full_life_ends_in_death() -> void:
	var session := _play_life(3)
	assert_true(session.is_over())
	assert_true(session.state.player.has_flag("death_cause"))
	var summary := LifeSummary.build(session.state)
	assert_eq(summary["age"], session.state.player.age)
	var top: Array = summary["top_attributes"]
	assert_eq(top.size(), 3)


func test_same_seed_same_life() -> void:
	assert_eq(_play_life(11).state.to_dict(), _play_life(11).state.to_dict())


func test_npcs_age_with_player() -> void:
	var session := _session(generator.create(5, 2000))
	var mom := session.state.living(["mother"])[0]
	var start_age := mom.person.age
	for i in 3:
		session.age_up()
		while session.has_pending():
			session.choose(0)
	if mom.is_alive():
		assert_eq(mom.person.age, start_age + 3)


func test_pending_event_survives_save_and_resolves() -> void:
	var state := generator.create(1, 2000)
	state.player.age = 4
	state.pending_events.append({"id": "crayon_wall", "target": 0})
	var restored := GameState.from_dict(
			JSON.parse_string(JSON.stringify(state.to_dict(), "", true, true)))
	var session := _session(restored)
	assert_eq(session.current_event()["id"], "crayon_wall")
	session.choose(0)
	assert_false(session.has_pending())


func test_pending_targeted_event_keeps_target() -> void:
	var state := generator.create(1, 2000)
	state.player.age = 12
	var mom := state.living(["mother"])[0]
	state.pending_events.append({"id": "garage_cleanup", "target": mom.person.id})
	var session := _session(GameState.from_dict(
			JSON.parse_string(JSON.stringify(state.to_dict(), "", true, true))))
	assert_eq(session.current_target().person.id, mom.person.id)


func test_invalid_pending_events_are_dropped() -> void:
	var state := generator.create(1, 2000)
	state.pending_events.append({"id": "removed_event", "target": 0})
	state.pending_events.append({"id": "garage_cleanup", "target": 9999})  # target gone
	assert_false(_session(state).has_pending())


func test_save_and_reload_mid_life_plays_out_identically() -> void:
	var path := "user://test_saves/determinism.json"
	var straight := _session(generator.create(21, 2000))
	_advance(straight, 40)
	var reloaded := _session(generator.create(21, 2000))
	_advance(reloaded, 20)
	assert_eq(SaveIO.save(reloaded.state, path), OK)
	reloaded = _session(SaveIO.load_state(path))
	_advance(reloaded, 20)
	SaveIO.delete(path)
	assert_eq(reloaded.state.to_dict(), straight.state.to_dict())


func _session(state: GameState) -> LifeSession:
	return LifeSession.new(state, engine, generator.people, interactions, careers, Assets.new())


func _play_life(seed_value: int) -> LifeSession:
	var session := _session(generator.create(seed_value, 2000))
	while not session.is_over() and session.state.player.age < 130:
		session.age_up()
		while session.has_pending():
			var choices: Array = session.current_event()["choices"]
			session.choose(session.state.rng.randi_range(0, choices.size() - 1))
	return session


func _advance(session: LifeSession, years: int) -> void:
	for i in years:
		if session.is_over():
			return
		session.age_up()
		while session.has_pending():
			session.choose(0)
