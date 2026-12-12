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
	state.pending_events.append({"id": "crayon_wall", "target": 0})
	var restored := GameState.from_dict(
			JSON.parse_string(JSON.stringify(state.to_dict(), "", true, true)))
	var session := _session(restored)
	assert_eq(session.current_event()["id"], "crayon_wall")
	session.choose(0)
	assert_false(session.has_pending())


func test_pending_targeted_event_keeps_target() -> void:
	var state := generator.create(1, 2000)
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
	DirAccess.remove_absolute(path)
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
