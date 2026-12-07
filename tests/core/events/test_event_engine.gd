extends GutTest

var engine: EventEngine
var state: GameState


func before_each():
	engine = EventEngine.new()
	state = GameState.new_life(1, 2000)
	state.player.age = 10


func test_eligible_respects_conditions_and_once():
	engine.add_event({"id": "kid", "when": "age < 12", "text": "a"})
	engine.add_event({"id": "adult", "when": "age >= 18", "text": "b"})
	engine.add_event({"id": "one", "once": true, "text": "c"})
	var ids := engine.eligible(state).map(func(e: Dictionary) -> String: return e["id"])
	assert_eq(ids, ["kid", "one"])
	state.seen_events["one"] = 1
	ids = engine.eligible(state).map(func(e: Dictionary) -> String: return e["id"])
	assert_eq(ids, ["kid"])


func test_roll_picks_distinct_and_marks_seen():
	for i in 5:
		engine.add_event({"id": "e%d" % i, "text": "x"})
	var picked := engine.roll(state, 3)
	assert_eq(picked.size(), 3)
	var ids := {}
	for ev in picked:
		ids[ev["id"]] = true
		assert_eq(state.seen_events[ev["id"]], 1)
	assert_eq(ids.size(), 3)


func test_roll_with_small_pool():
	engine.add_event({"id": "only", "text": "x"})
	assert_eq(engine.roll(state, 3).size(), 1)


func test_apply_auto_logs_and_applies():
	var ev := {"id": "a", "text": "Hi {first_name}", "effects": [{"money": 5}]}
	state.player.first_name = "Ivy"
	assert_eq(engine.apply_auto(state, ev), "Hi Ivy")
	assert_eq(state.player.money, 5)
	assert_eq(state.life_log[-1]["text"], "Hi Ivy")


func test_resolve_plain_choice():
	var ev := {"id": "c", "text": "?", "choices": [
		{"label": "A", "text": "Picked A", "effects": [{"money": 10}]},
	]}
	var r := engine.resolve(state, ev, 0)
	assert_eq(r, {"text": "Picked A", "success": true, "rolled": false})
	assert_eq(state.player.money, 10)


func test_resolve_check_uses_attribute():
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


func test_success_chance_for_fixed_chance():
	assert_eq(EventEngine.success_chance(state, {"chance": 0.3}), 0.3)


func test_cooldown_blocks_repeats():
	engine.add_event({"id": "rep", "text": "x"})
	engine.add_event({"id": "yearly", "text": "y", "cooldown": 1})
	engine.roll(state, 2)
	state.player.age += 1
	var ids := engine.eligible(state).map(func(e: Dictionary) -> String: return e["id"])
	assert_eq(ids, ["yearly"])
	state.player.age += EventEngine.DEFAULT_COOLDOWN
	assert_eq(engine.eligible(state).size(), 2)
