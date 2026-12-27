extends GutTest
## Addictions step by step: habit, problem, out of control, the ways out, staying clean, and what
## the settings switch off.

var ailments: Ailments
var system: HealthSystem
var state: GameState


func before_all() -> void:
	ailments = Ailments.new()
	ailments.load_file("res://data/ailments.json")
	system = HealthSystem.new(ailments)


func before_each() -> void:
	state = GameState.new_life(1, 2000)
	state.ailments = ailments
	state.player.age = 30
	state.player.money = 1000000
	state.player.stats["happiness"] = 60
	state.player.stats["health"] = 100


func test_a_habit_comes_first_and_does_no_harm() -> void:
	assert_true(ailments.contract(state, "gambling"))
	assert_eq(state.health.stage_of("gambling"), Health.HABIT)
	assert_false(state.health.has("gambling"))
	assert_false(ailments.contract(state, "gambling"), "not twice in one year")
	_next_year()
	assert_eq(state.player.money, 1000000)
	assert_true(ailments.contract(state, "gambling"))
	assert_eq(state.health.stage_of("gambling"), Health.PROBLEM)
	assert_true(state.health.has("gambling"))
	assert_eq(state.health.habits, {})


func test_a_habit_fades_after_a_year_without() -> void:
	ailments.contract(state, "gambling")
	_next_year()
	assert_eq(state.health.stage_of("gambling"), Health.HABIT)
	ailments.feed(state, "gambling")
	_next_year()
	assert_eq(state.health.stage_of("gambling"), Health.HABIT, "I went again")
	_next_year()
	assert_eq(state.health.stage_of("gambling"), Health.NONE)


func test_a_drinking_habit_goes_one_way_or_the_other() -> void:
	var problems := 0
	for i in 60:
		state.health = Health.new()
		ailments.contract(state, "alcohol")
		for year in 30:
			if state.health.stage_of("alcohol") != Health.HABIT:
				break
			system._habits(state)
			state.player.age += 1
		problems += int(state.health.stage_of("alcohol") == Health.PROBLEM)
		assert_ne(state.health.stage_of("alcohol"), Health.HABIT)
	assert_between(problems, 25, 57)


func test_drugs_need_two_times_in_two_years() -> void:
	assert_false(ailments.contract(state, "drugs"))
	state.player.age += 3
	assert_false(ailments.contract(state, "drugs"), "too long ago")
	state.player.age += 2
	assert_true(ailments.contract(state, "drugs"))
	assert_eq(state.health.stage_of("drugs"), Health.HABIT)


func test_after_a_yes_they_ask_again_until_it_is_long_ago() -> void:
	var system := HealthSystem.new(ailments)
	var asked := 0
	for i in 40:
		state.pending_events.clear()
		system.on_year(state)
		asked += state.pending_events.size()
	assert_eq(asked, 0, "never without a first yes")
	for i in 40:
		state.pending_events.clear()
		state.health.tried["drugs"] = state.player.age - 1
		system.on_year(state)
		asked += state.pending_events.size()
	assert_between(asked, 10, 30)
	asked = 0
	for i in 40:
		state.pending_events.clear()
		state.health.tried["drugs"] = state.player.age - 5
		system.on_year(state)
		asked += state.pending_events.size()
	assert_eq(asked, 0, "they gave up")


func test_after_a_cure_the_first_time_is_a_problem_again() -> void:
	_problem("drugs")
	ailments.cure(state, "drugs")
	assert_eq(state.health.sober, {"drugs": 0})
	assert_true(ailments.contract(state, "drugs"))
	assert_eq(state.health.stage_of("drugs"), Health.PROBLEM)


func test_out_of_control_after_three_years_doubles_the_harm() -> void:
	_problem("gambling")
	var mother := _person("mother")
	var one: int = Addiction.yearly(state, "gambling").filter(
			func(y: Dictionary) -> bool: return y["stat"] == "money")[0]["amount"]
	assert_eq(one, -4000)
	for i in 3:
		assert_eq(state.health.stage_of("gambling"), Health.PROBLEM)
		_next_year(false)
	assert_eq(state.health.stage_of("gambling"), Health.OUT_OF_CONTROL)
	assert_eq(mother.closeness, 50 - 2 * 3)
	var money := state.player.money
	state.job = Job.new()
	state.job.performance = 60
	_next_year(false)
	assert_eq(state.player.money, money - 8000)
	assert_eq(state.job.performance, 60 + HealthSystem.WORK_SLIP)
	assert_eq(Addiction.yearly(state, "gambling")[-1]["stat"], "work")


func test_a_failed_try_helps_only_when_out_of_control() -> void:
	_problem("alcohol")
	state.health.get_ailment("alcohol")["stage"] = Health.OUT_OF_CONTROL
	state.player.attributes["willpower"] = 0
	while state.health.has("alcohol") and state.health.stage_of("alcohol") == Health.OUT_OF_CONTROL:
		state.health.used_this_year.clear()
		Clinic.do_option(state, "health:treat:alcohol:meetings")
	if state.health.has("alcohol"):
		assert_eq(state.health.stage_of("alcohol"), Health.PROBLEM)
		assert_eq(int(state.health.get_ailment("alcohol")["calm"]), state.player.age)
	state.health = Health.new()
	_problem("alcohol")
	for i in 20:
		if state.health.has("alcohol"):
			Clinic.do_option(state, "health:treat:alcohol:meetings")
			assert_ne(state.health.stage_of("alcohol"), Health.HABIT, "never free")


func test_a_helper_counts_once() -> void:
	_problem("gambling")
	var spouse := _person("spouse")
	var group := ailments.get_treatment("gambling", "meetings")
	var alone := Ailments.treatment_chance(state, group, "gambling")
	Effects.apply(state, {"help": true}, spouse)
	assert_eq(Addiction.helper(state, "gambling"), spouse)
	assert_almost_eq(Ailments.treatment_chance(state, group, "gambling"),
			alone + Ailments.HELP_BONUS, 0.001)
	Clinic.do_option(state, "health:treat:gambling:meetings")
	assert_null(Addiction.helper(state, "gambling"))


func test_a_casino_ban_halves_the_losses_and_holds_the_problem() -> void:
	_problem("gambling")
	assert_has(_ids("mind:gambling"), "clean:gambling:ban")
	assert_false(Activities.do_option(state, People.new(), "clean:gambling:ban").is_empty())
	assert_true(Addiction.is_banned(state))
	assert_does_not_have(_ids("mind:gambling"), "clean:gambling:ban")
	var money := state.player.money
	for i in 4:
		_next_year(false)
		assert_eq(state.health.stage_of("gambling"), Health.PROBLEM)
	assert_eq(state.player.money, money - 2000 * 2 - 4000 * 2)


func test_staying_clean_takes_one_choice_a_year() -> void:
	_problem("gambling")
	ailments.cure(state, "gambling")
	var friend := _person("friend")
	var rows := Addiction.activities(state)
	assert_eq(rows[0]["id"], "clean:gambling")
	assert_eq(_ids("clean:gambling"),
			["clean:gambling:group", "clean:gambling:call", "clean:gambling:help"])
	Activities.do_option(state, People.new(), "clean:gambling:call")
	assert_eq(friend.closeness, 53)
	assert_eq(_ids("clean:gambling"), [])
	state.health.sober["gambling"] = 3
	assert_eq(Addiction.clean_text(state, "gambling"), "3 years without a bet")


func test_the_group_halves_the_relapses() -> void:
	var with_group := 0
	var without := 0
	for i in 1500:
		for grouped: bool in [true, false]:
			state.health = Health.new()
			state.health.sober["alcohol"] = 0
			if grouped:
				state.health.used_this_year.append("clean:alcohol:group")
			state.player.stats["happiness"] = 60
			system.on_year(state)
			state.player.alive = true
			if grouped:
				with_group += int(state.health.has("alcohol"))
			else:
				without += int(state.health.has("alcohol"))
	assert_between(float(with_group) / without, 0.3, 0.75)


func test_switched_off_themes_start_nothing_but_can_be_treated() -> void:
	_problem("gambling")
	state.hidden_topics = ["gambling", "drugs"]
	assert_false(ailments.contract(state, "drugs"))
	assert_false(ailments.contract(state, "drugs"))
	assert_eq(state.health.habits, {})
	assert_has(_ids("mind:gambling"), "health:treat:gambling:meetings")
	var engine := EventEngine.new()
	engine.load_dir("res://data/events")
	for ev in engine.eligible(state):
		assert_false(ev.get("topic", "") in state.hidden_topics, "%s is hidden" % ev["id"])
	var crimes := Crimes.new()
	crimes.load_file("res://data/crimes.json")
	assert_false(crimes.available(state).any(
			func(c: Dictionary) -> bool: return c["id"] in ["drug_deal", Crimes.POSSESSION]))
	state.hidden_topics = []
	assert_true(crimes.available(state).any(
			func(c: Dictionary) -> bool: return c["id"] == "drug_deal"))


func test_drugs_can_put_me_in_a_hospital_and_rehab_counts_extra() -> void:
	_problem("drugs")
	state.health.get_ailment("drugs")["stage"] = Health.OUT_OF_CONTROL
	_person("spouse")
	var found := {}
	for i in 40:
		state.player.stats["health"] = 100
		state.player.alive = true
		system.on_year(state)
		if not state.pending_events.is_empty():
			found = state.pending_events[0]
			break
	assert_eq(found.get("id"), "drugs_hospital")
	var engine := EventEngine.new()
	engine.load_dir("res://data/events")
	var result := engine.resolve(state, engine.get_event("drugs_hospital"), 0,
			state.find_relation(int(found["target"])))
	assert_eq(result["success"], not state.health.has("drugs"))
	assert_false(String(result["text"]).is_empty())


func test_steps_are_saved_and_old_saves_have_a_problem() -> void:
	_problem("gambling")
	ailments.contract(state, "alcohol")
	ailments.contract(state, "drugs")
	state.health.helpers["gambling"] = 4
	state.health.casino_ban = 33
	var json := JSON.stringify(state.to_dict(), "", true, true)
	var copy := GameState.from_dict(JSON.parse_string(json))
	assert_eq(copy.health.to_dict(), state.health.to_dict())
	var old := state.to_dict()
	var health: Dictionary = old["health"]
	for key: String in ["habits", "tried", "helpers", "casino_ban"]:
		health.erase(key)
	var saved: Dictionary = health["ailments"][0]
	saved.erase("stage")
	saved.erase("calm")
	var loaded := GameState.from_dict(old)
	assert_eq(loaded.health.stage_of("gambling"), Health.PROBLEM)
	assert_eq(int(loaded.health.get_ailment("gambling")["calm"]), 30, "counts from now")


func _problem(id: String) -> void:
	state.health.add(id, state.player.age, true)


func _person(kind: String) -> Relationship:
	var c := LifeCharacter.new()
	c.first_name = "Grace"
	c.age = 40
	c.id = state.take_person_id()
	return state.add_relation(Relationship.create(c, kind, 50, 0))


# One year of only the health rules, without chance: no onset, no recovery.
func _next_year(with_onsets := true) -> void:
	state.player.age += 1
	if with_onsets:
		system._habits(state)
		return
	for a: Dictionary in state.health.ailments.duplicate():
		var def := ailments.get_def(a["id"]).duplicate()
		def["recover"] = 0.0
		def["fatal"] = 0.0
		var custom := Ailments.new()
		custom.set_data({"ailments": [def]})
		HealthSystem.new(custom)._progress(state, a)


func _ids(activity_id: String) -> Array:
	return Activities.options(state, activity_id).map(
			func(o: Dictionary) -> String: return o["id"])
