extends GutTest
## Generator, aging system, session and summary working together on real data.

var generator: LifeGenerator
var engine: EventEngine


func before_all():
	generator = LifeGenerator.new()
	generator.load_data("res://data/names.json", "res://data/traits.json")
	engine = EventEngine.new()
	engine.load_dir("res://data/events")


func test_generator_is_reproducible():
	var a := generator.create(77, 2000)
	var b := generator.create(77, 2000)
	assert_eq(a.to_dict(), b.to_dict())
	assert_ne(a.player.first_name, "")
	assert_between(a.player.traits.size(), 1, 2)
	assert_eq(a.life_log.size(), 1)


func test_generator_options_override():
	var s := generator.create(1, 1995, {"first_name": "Zed", "gender": "male"})
	assert_eq(s.player.first_name, "Zed")
	assert_eq(s.player.gender, "male")


func test_death_chance_rises_with_age_and_frailty():
	var aging := AgingSystem.new()
	var p := LifeCharacter.new()
	p.set_stat("health", 80)
	p.age = 30
	var young := aging.death_chance(p)
	p.age = 85
	var old := aging.death_chance(p)
	p.set_stat("health", 5)
	var frail := aging.death_chance(p)
	assert_lt(young, old)
	assert_lt(old, frail)


func _play_life(seed_value: int) -> LifeSession:
	var session := LifeSession.new(generator.create(seed_value, 2000), engine)
	while not session.is_over() and session.state.player.age < 130:
		session.age_up()
		while session.has_pending():
			var ev := session.current_event()
			session.choose(session.state.rng.randi_range(0, ev["choices"].size() - 1))
	return session


func test_full_life_ends_in_death():
	var session := _play_life(3)
	assert_true(session.is_over())
	assert_true(session.state.player.has_flag("death_cause"))
	var summary := LifeSummary.build(session.state)
	assert_eq(summary["age"], session.state.player.age)
	assert_eq(summary["top_attributes"].size(), 3)


func test_same_seed_same_life():
	assert_eq(_play_life(11).state.to_dict(), _play_life(11).state.to_dict())


func test_pending_event_survives_save_and_resolves():
	var state := generator.create(1, 2000)
	state.pending_events.append("crayon_wall")
	var restored := GameState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	var session := LifeSession.new(restored, engine)
	assert_eq(session.current_event()["id"], "crayon_wall")
	session.choose(0)
	assert_false(session.has_pending())


func test_unknown_pending_event_is_dropped():
	var state := generator.create(1, 2000)
	state.pending_events.append("removed_event")
	assert_false(LifeSession.new(state, engine).has_pending())
