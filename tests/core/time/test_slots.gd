extends GutTest
## Time-slot mode: seasons, spending slots, needs and self care, saves and the session.

var state: GameState


func before_each() -> void:
	state = GameState.new_life(4, 2000)
	state.player.age = 20
	state.slots.enabled = true


func test_off_by_default_and_free() -> void:
	var plain := GameState.new_life(4, 2000)
	assert_false(plain.slots.enabled)
	assert_true(Slots.can_act(plain))
	Slots.spend(plain)
	assert_eq(plain.slots.left, Slots.PER_SEASON)
	assert_eq(Slots.status(plain), "")


func test_spending_slots() -> void:
	for i in Slots.PER_SEASON:
		assert_true(Slots.can_act(state))
		Slots.spend(state)
	assert_false(Slots.can_act(state))
	assert_eq(Slots.status(state), "Spring · 0 of %d slots left" % Slots.PER_SEASON)


func test_seasons_turn_into_years() -> void:
	state.player.age = 8  # no needs, so no tiredness
	var out: Array[String] = []
	for i in 3:
		assert_false(Slots.end_season(state, out))
	assert_eq(Slots.season_name(state), "Winter")
	assert_true(Slots.end_season(state, out))
	assert_eq(state.slots.season, 0)
	assert_eq(state.slots.left, Slots.PER_SEASON)


func test_needs_drop_and_neglect_hurts() -> void:
	var out: Array[String] = []
	Slots.end_season(state, out)
	assert_eq(float(state.slots.needs["hunger"]), Slots.START - float(Slots.DROP["hunger"]))
	assert_eq(state.slots.kept_seasons, 1)
	state.slots.needs = {"energy": 10.0, "hunger": 10.0, "hygiene": 10.0}
	var health := state.player.get_stat("health")
	Slots.end_season(state, out)
	assert_eq(state.player.get_stat("health"), health + Slots.HUNGER_HEALTH)
	assert_eq(state.slots.neglected_seasons, 1)
	assert_eq(out.size(), 1)
	assert_eq(state.slots.left, Slots.PER_SEASON - 1, "exhausted: one slot lost")


func test_children_have_no_needs() -> void:
	state.player.age = 8
	var out: Array[String] = []
	Slots.end_season(state, out)
	assert_eq(float(state.slots.needs["hunger"]), Slots.START)


func test_self_care() -> void:
	state.slots.needs = {"energy": 10.0, "hunger": 10.0, "hygiene": 10.0}
	state.player.money = 1000
	var ids := Slots.care_options(state).map(func(o: Dictionary) -> String: return o["id"])
	assert_eq(ids, ["care:rest", "care:eat", "care:wash"])
	Slots.do_care(state, "care:rest")
	Slots.do_care(state, "care:eat")
	Slots.do_care(state, "care:wash")
	for need in Slots.NEEDS:
		assert_eq(float(state.slots.needs[need]), 10.0 + Slots.RESTORE)
	assert_eq(state.player.money, 1000 - Slots.meal_cost(state))
	state.player.money = 0
	state.slots.needs["hunger"] = 0.0
	assert_string_contains(Slots.do_care(state, "care:eat"), "noodles")
	assert_eq(float(state.slots.needs["hunger"]), Slots.RESTORE / 2.0)


func test_round_trip_and_migration() -> void:
	state.slots.season = 2
	state.slots.left = 1
	state.slots.needs["energy"] = 33.0
	var copy := GameState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	assert_true(copy.slots.enabled)
	assert_eq(copy.slots.season, 2)
	assert_eq(copy.slots.left, 1)
	assert_eq(float(copy.slots.needs["energy"]), 33.0)
	var old := state.to_dict()
	old["version"] = 11
	old.erase("slots")
	var migrated: Dictionary = SaveIO.migrate(old)
	assert_eq(int(migrated["version"]), GameState.SAVE_VERSION)
	assert_false(GameState.from_dict(migrated).slots.enabled)


func test_session_charges_slots_and_ticks_by_season() -> void:
	var generator := LifeGenerator.new()
	generator.load_data("res://data/names.json", "res://data/traits.json")
	var events := EventEngine.new()
	var interactions := Interactions.new()
	interactions.load_file("res://data/interactions.json")
	var careers := Careers.new()
	careers.load_files("res://data/careers.json", "res://data/majors.json")
	var life := generator.create(9, 2000, {"slots": true})
	var session := LifeSession.new(life, events, generator.people, interactions, careers,
			Assets.new())
	assert_true(life.slots.enabled)
	assert_has(session.activities().map(func(a: Dictionary) -> String: return a["id"]), "care")
	var age := life.player.age
	for i in 3:
		session.age_up()
	assert_eq(life.player.age, age, "seasons don't age")
	session.age_up()
	assert_eq(life.player.age, age + 1, "the year ticks after Winter")
	while session.has_pending():
		session.choose(0)
	for i in Slots.PER_SEASON:
		session.do_activity("care:rest")
	assert_eq(session.activity_options("care"), [] as Array[Dictionary])
	assert_string_contains(session.activity_prompt("care"), "out of time")
	assert_eq(session.do_activity("care:rest"), Slots.out_of_time())
	assert_eq(session.work_options("find_job"), [] as Array[Dictionary])
