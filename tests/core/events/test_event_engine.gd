extends GutTest

var engine: EventEngine
var state: GameState


func before_each() -> void:
	engine = EventEngine.new()
	state = GameState.new_life(1, 2000)
	state.player.age = 10


func test_eligible_respects_conditions_and_once() -> void:
	engine.add_event({"id": "kid", "when": "age < 12", "text": "a"})
	engine.add_event({"id": "adult", "when": "age >= 18", "text": "b"})
	engine.add_event({"id": "one", "once": true, "text": "c"})
	var ids := engine.eligible(state).map(func(e: Dictionary) -> String: return e["id"])
	assert_eq(ids, ["kid", "one"])
	state.seen_events["one"] = 1
	ids = engine.eligible(state).map(func(e: Dictionary) -> String: return e["id"])
	assert_eq(ids, ["kid"])


func test_roll_picks_distinct_and_marks_seen() -> void:
	for i in 5:
		engine.add_event({"id": "e%d" % i, "text": "x"})
	var picked := engine.roll(state, 3)
	assert_eq(picked.size(), 3)
	var ids := {}
	for p in picked:
		var ev: Dictionary = p["event"]
		ids[ev["id"]] = true
		assert_eq(state.seen_events[ev["id"]], 1)
		assert_null(p["target"])
	assert_eq(ids.size(), 3)


func test_roll_with_small_pool() -> void:
	engine.add_event({"id": "only", "text": "x"})
	assert_eq(engine.roll(state, 3).size(), 1)


func test_roll_once_only_picks_from_once_events() -> void:
	for i in 5:
		engine.add_event({"id": "e%d" % i, "text": "x", "weight": 100})
	engine.add_event({"id": "rite", "once": true, "text": "y", "weight": 1})
	var picked := engine.roll(state, 1, true)
	assert_eq(picked.size(), 1)
	assert_eq(picked[0]["event"]["id"], "rite")
	assert_eq(engine.roll(state, 1, true).size(), 0, "a seen once-event can't come back")


func test_apply_auto_logs_and_applies() -> void:
	var ev := {"id": "a", "text": "Hi {first_name}", "effects": [{"money": 5}]}
	state.player.first_name = "Ivy"
	assert_eq(engine.apply_auto(state, ev), "Hi Ivy")
	assert_eq(state.player.money, 5)
	assert_eq(state.life_log[-1]["text"], "Hi Ivy")


func test_resolve_plain_choice() -> void:
	var ev := {"id": "c", "text": "?", "choices": [
		{"label": "A", "text": "Picked A", "effects": [{"money": 10}]},
	]}
	var r := engine.resolve(state, ev, 0)
	assert_eq(r, {"text": "Picked A", "success": true, "rolled": false})
	assert_eq(state.player.money, 10)


func test_resolve_check_uses_attribute() -> void:
	var ev := {"id": "c", "text": "?", "choices": [{
		"label": "Try", "check": {"attr": "agility", "dc": 50},
		"success": {"text": "won", "effects": [{"money": 1}]},
		"fail": {"text": "lost", "effects": [{"money": -1}]},
	}]}
	state.player.set_attr("agility", 100)  # 95% chance
	var wins := 0
	for i in 200:
		if engine.resolve(state, ev, 0)["success"]:
			wins += 1
	assert_between(wins, 175, 200)
	state.player.set_attr("agility", 0)  # 5% chance
	wins = 0
	for i in 200:
		if engine.resolve(state, ev, 0)["success"]:
			wins += 1
	assert_between(wins, 0, 25)


func test_success_chance_for_fixed_chance() -> void:
	assert_eq(EventEngine.success_chance(state, {"chance": 0.3}), 0.3)


func test_cooldown_blocks_repeats() -> void:
	engine.add_event({"id": "rep", "text": "x"})
	engine.add_event({"id": "yearly", "text": "y", "cooldown": 1})
	engine.roll(state, 2)
	state.player.age += 1
	var ids := engine.eligible(state).map(func(e: Dictionary) -> String: return e["id"])
	assert_eq(ids, ["yearly"])
	state.player.age += EventEngine.DEFAULT_COOLDOWN
	assert_eq(engine.eligible(state).size(), 2)


func test_targeted_event_needs_matching_living_person() -> void:
	engine.add_event({"id": "t", "text": "x", "target": ["mother"]})
	assert_eq(engine.eligible(state).size(), 0)
	var mom := _add_mom()
	assert_eq(engine.eligible(state).size(), 1)
	mom.person.alive = false
	assert_eq(engine.eligible(state).size(), 0)


func test_target_age_filter() -> void:
	engine.add_event({"id": "t", "text": "x", "target": ["mother"], "target_age": [55, 120]})
	var mom := _add_mom(40)
	assert_eq(engine.eligible(state).size(), 0)
	mom.person.age = 60
	assert_eq(engine.eligible(state).size(), 1)


func test_roll_picks_target_and_effects_apply_to_it() -> void:
	engine.add_event({"id": "t", "text": "{target} hugged me.", "target": ["mother"],
			"effects": [{"closeness": 10}]})
	var mom := _add_mom(40, 50)
	var picked := engine.roll(state, 1)
	assert_eq(picked[0]["target"], mom)
	assert_eq(engine.apply_auto(state, picked[0]["event"], mom), "Ruth hugged me.")
	assert_eq(mom.closeness, 60)


func test_closeness_check_uses_target() -> void:
	var mom := _add_mom(40, 100)
	var choice := {"check": {"closeness": true, "dc": 50}}
	assert_almost_eq(EventEngine.success_chance(state, choice, mom), 0.95, 0.001)
	mom.closeness = 0
	assert_almost_eq(EventEngine.success_chance(state, choice, mom), 0.05, 0.001)


func _add_mom(age := 40, closeness := 50) -> Relationship:
	var mom := LifeCharacter.new()
	mom.id = 50
	mom.first_name = "Ruth"
	mom.gender = "female"
	mom.age = age
	return state.add_relation(Relationship.create(mom, "mother", closeness, 0))
