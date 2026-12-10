extends GutTest
## Heist planner: data, plan numbers, crime modifiers, and paying for and rolling a plan.

var heist: Heist
var crimes: Crimes
var state: GameState


func before_all() -> void:
	heist = Heist.new()
	heist.load_file("res://data/heist.json")
	crimes = Crimes.new()
	crimes.load_file("res://data/crimes.json")


func before_each() -> void:
	state = GameState.new_life(21, 2000)
	state.player.age = 30
	state.player.money = 100000
	state.crimes = crimes
	state.heist_data = heist


func _all_first() -> Dictionary:
	var picks := {}
	for s in heist.steps:
		picks[s["id"]] = (s["options"] as Array)[0]["id"]
	return picks


func test_data_is_valid() -> void:
	assert_eq(Heist.validate(DataLoader.load_dict("res://data/heist.json")), [] as Array[String])
	assert_eq(heist.steps.size(), 4)


func test_validate_reports_bad_data() -> void:
	var problems := " ".join(Heist.validate({"steps": [
		{"id": "a", "options": [{"id": "x", "name": "X", "attr": "magic", "zap": 1}]},
	]}))
	for needle: String in ["missing name", "at least 2", "missing text", "unknown attribute",
			"unknown key"]:
		assert_string_contains(problems, needle)


func test_summary_combines_choices() -> void:
	var plan := heist.plan(state, crimes.get_crime("heist"))
	var empty := Heist.summarize(plan, {})
	assert_false(empty["complete"])
	assert_eq(empty["cost"], 0)
	var picks := {"crew": "pros", "entry": "insider", "tools": "drill", "getaway": "car"}
	var full := Heist.summarize(plan, picks)
	assert_true(full["complete"])
	assert_eq(full["cost"], 45000)
	assert_almost_eq(float(full["mods"]["success"]), 0.4, 0.001)
	assert_almost_eq(float(full["mods"]["payout"]), 0.6, 0.001)
	assert_almost_eq(float(full["success"]),
			minf(float(plan["base"]["success"]) + 0.4, Crimes.MAX_SUCCESS), 0.001)
	state.player.money = 1000
	assert_false(Heist.summarize(heist.plan(state, crimes.get_crime("heist")), picks)["affordable"])


func test_attribute_options_use_the_player() -> void:
	state.player.set_attr("agility", 90)
	var plan := heist.plan(state, crimes.get_crime("heist"))
	var vents := Heist.summarize(plan, {"entry": "vents"})
	assert_almost_eq(float(vents["mods"]["success"]), 0.2, 0.001)


func test_empty_mods_match_plain_commit() -> void:
	var a := GameState.new_life(3, 2000)
	var b := GameState.new_life(3, 2000)
	for s: GameState in [a, b]:
		s.player.age = 30
		s.crimes = crimes
	var text_a := crimes.commit(a, "heist")
	var text_b := crimes.commit(b, "heist", {})
	assert_eq(text_a, text_b)
	assert_eq(a.player.money, b.player.money)


func test_mods_change_the_roll() -> void:
	var sure := {"success": 1.0, "murder": -1.0, "payout": 2.0, "heat": -100}
	var wins := 0
	for seed_value in range(1, 11):
		var s := GameState.new_life(seed_value, 2000)
		s.crimes = crimes
		crimes.commit(s, "heist", sure)
		if s.player.money > 0:
			wins += 1
			assert_gte(s.player.money, 50000 * 2, "doubled payout")
			assert_eq(s.legal.heat, 0, "no heat")
	assert_gte(wins, 7, "odds capped at %d%%" % roundi(Crimes.MAX_SUCCESS * 100))


func test_finish_pays_and_rolls_or_calls_off() -> void:
	var ids := Activities.crime_options(state).map(func(o: Dictionary) -> String:
		return o["id"])
	assert_eq(ids[-1], "minigame:heist:heist")
	var plan := Minigames.setup(state, "minigame:heist:heist")
	assert_eq(plan["kind"], "heist")
	var careers := Careers.new()
	var text := Minigames.finish(state, careers, "minigame:heist:heist", plan, {"cancel": true})
	assert_string_contains(text, "called off")
	assert_eq(state.player.money, 100000)
	text = Minigames.finish(state, careers, "minigame:heist:heist", plan, {"picks": _all_first()})
	assert_string_contains(text, "getting ready")
	assert_gt(state.legal.heat, 0, "the crime was rolled")
