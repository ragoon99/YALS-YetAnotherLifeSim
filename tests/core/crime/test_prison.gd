extends GutTest
## Prison actions, the yearly CrimeSystem, prison-only events and effects, saving the legal
## state, and the session's court flow.

var crimes: Crimes
var state: GameState
var system: CrimeSystem


func before_all() -> void:
	crimes = Crimes.new()
	crimes.load_file("res://data/crimes.json")


func before_each() -> void:
	state = _new_state(1)
	system = CrimeSystem.new(crimes)


func test_prison_actions_once_a_year() -> void:
	state.legal.imprison(4)
	var ids := _action_ids()
	assert_has(ids, "prison:behave")
	assert_has(ids, "prison:escape")
	assert_does_not_have(ids, "prison:parole", "not before half the sentence")
	Prison.act(state, "behave")
	assert_eq(state.legal.behavior, Legal.START_BEHAVIOR + Prison.BEHAVE)
	assert_does_not_have(_action_ids(), "prison:behave")
	system.on_year(state)
	assert_has(_action_ids(), "prison:behave", "reset each year")


func test_activities_show_prison_actions_inside() -> void:
	state.legal.imprison(2)
	assert_eq(Activities.available(state), Prison.available(state))
	assert_eq(Work.actions(state, Careers.new()), [] as Array[Dictionary])
	assert_eq(Money.actions(state, Assets.new()), [] as Array[Dictionary])
	state.legal.release()
	var ids := Activities.available(state).map(func(a: Dictionary) -> String: return a["id"])
	assert_has(ids, "crime")


func test_parole_after_half_the_sentence() -> void:
	state.legal.imprison(4)
	state.legal.served = 2
	state.legal.prison_years = 2
	assert_true(Prison.can_ask_parole(state))
	state.legal.behavior = 100
	assert_almost_eq(Prison.parole_chance(state), Prison.PAROLE_MAX, 0.001)
	state.legal.gang = true
	assert_lt(Prison.parole_chance(state), Prison.PAROLE_MAX)


func test_escape_success_makes_a_fugitive() -> void:
	var escaped := false
	var caught := false
	for seed_value in 40:
		var s := _new_state(seed_value)
		s.player.attributes["fitness"] = 80
		s.player.attributes["logic"] = 80
		s.legal.imprison(5)
		Prison.act(s, "escape")
		if s.legal.fugitive:
			escaped = true
			assert_false(s.legal.in_prison())
			assert_eq(s.legal.escapes, 1)
			assert_eq(s.legal.heat, Legal.MAX_HEAT)
			assert_eq(s.legal.sentence, 5, "years left are kept for a recapture")
		elif s.player.alive:
			caught = true
			assert_eq(s.legal.prison_years, 5 + Prison.ESCAPE_FAIL_YEARS)
	assert_true(escaped)
	assert_true(caught)


func test_fugitive_gets_recaptured() -> void:
	state.legal.fugitive = true
	state.legal.sentence = 3
	state.legal.heat = 100
	state.job = Job.new()
	for i in 30:
		system.on_year(state)
		if state.legal.in_prison():
			break
	assert_true(state.legal.in_prison())
	assert_false(state.legal.fugitive)
	assert_eq(state.legal.prison_years, 3 + CrimeSystem.RECAPTURE_YEARS)
	assert_null(state.job)


func test_serving_time_and_release() -> void:
	state.legal.imprison(2)
	state.legal.heat = 40
	system.on_year(state)
	assert_eq(state.legal.prison_years, 1)
	assert_eq(state.legal.served, 1)
	system.on_year(state)
	assert_false(state.legal.in_prison())
	assert_eq(state.legal.heat, 0)
	assert_string_contains(state.life_log[-1]["text"], "released after 2 years")


func test_heat_fades_and_unsolved_crimes_lead_to_arrests() -> void:
	state.legal.heat = 50
	system.on_year(state)
	assert_eq(state.legal.heat, 35, "no unsolved crimes, no arrest")
	assert_false(Court.has_case(state))
	var arrested := 0
	for seed_value in 60:
		var s := _new_state(seed_value)
		s.legal.heat = 100
		s.legal.unsolved.assign(["shoplift", "fraud"])
		system.on_year(s)
		if Court.has_case(s):
			arrested += 1
			assert_eq(Court.case_crime(s), "fraud", "charged with the worst one")
			assert_eq(s.legal.unsolved, ["shoplift"] as Array[String])
	assert_between(arrested, 10, 30, "about heat / 300 a year")


func test_death_row_ends_in_appeal_or_execution() -> void:
	var executed := 0
	for seed_value in 30:
		var s := _new_state(seed_value)
		s.legal.death_row = true
		for year in 10:
			system.on_year(s)
		if not s.player.alive:
			executed += 1
			assert_eq(s.player.flags["death_cause"], "execution")
	assert_gt(executed, 5)
	state.legal.death_row = true
	assert_eq(_action_ids(), ["prison:appeal"])


func test_prison_events_only_fire_inside() -> void:
	var engine := EventEngine.new()
	engine.add_event({"id": "outside", "text": "a"})
	engine.add_event({"id": "inside", "text": "b", "prison": true})
	var ids := engine.eligible(state).map(func(e: Dictionary) -> String: return e["id"])
	assert_eq(ids, ["outside"])
	state.legal.imprison(3)
	ids = engine.eligible(state).map(func(e: Dictionary) -> String: return e["id"])
	assert_eq(ids, ["inside"])


func test_crime_effects() -> void:
	Effects.apply(state, {"heat": 30})
	assert_eq(state.legal.heat, 30)
	Effects.apply(state, {"arrest": true})
	assert_false(Court.has_case(state), "nothing unsolved")
	state.legal.unsolved.append("burglary")
	Effects.apply(state, {"arrest": true})
	assert_eq(Court.case_crime(state), "burglary")
	state.legal.imprison(3)
	Effects.apply(state, {"behavior": -20})
	Effects.apply(state, {"prison_time": 2})
	Effects.apply(state, {"gang": true})
	assert_eq(state.legal.behavior, Legal.START_BEHAVIOR - 20)
	assert_eq(state.legal.prison_years, 5)
	assert_true(state.legal.gang)
	Effects.apply(state, {"prison_time": -10})
	assert_eq(state.legal.prison_years, 1, "never drops below a year")


func test_prison_effects_need_prison() -> void:
	Effects.apply(state, {"behavior": 5})
	assert_push_error("needs the player in prison")
	assert_eq(Effects.validate({"gang": 1}), "gang must be true or false")


func test_no_lifestyle_costs_in_prison() -> void:
	var outside := FinanceSystem.yearly_expenses(state, null)
	state.legal.imprison(2)
	assert_lt(FinanceSystem.yearly_expenses(state, null), outside)
	assert_eq(FinanceSystem.yearly_expenses(state, null), 0)


func test_legal_state_round_trips_and_migrates() -> void:
	state.legal.heat = 42
	state.legal.unsolved.assign(["fraud"])
	state.legal.record.append({"crime": "burglary", "age": 25, "years": 3})
	state.legal.case = {"crime": "fraud"}
	state.legal.imprison(3)
	state.legal.gang = true
	state.legal.escapes = 1
	state.legal.used_this_year.append("behave")
	var json := JSON.stringify(state.to_dict(), "", true, true)
	var copy := GameState.from_dict(JSON.parse_string(json))
	assert_eq(copy.legal.to_dict(), state.legal.to_dict())
	var old := state.to_dict()
	old["version"] = 6
	old.erase("legal")
	var migrated: Dictionary = SaveIO.migrate(old)
	assert_eq(migrated["version"], GameState.SAVE_VERSION)
	var loaded := GameState.from_dict(migrated)
	assert_false(loaded.legal.has_record())
	assert_eq(loaded.legal.heat, 0)


func test_session_blocks_age_up_until_court_is_done() -> void:
	var session := LifeSession.new(state, EventEngine.new(), People.new(), Interactions.new(),
			Careers.new(), Assets.new(), null, crimes)
	assert_eq(state.crimes, crimes)
	state.legal.case = {"crime": "burglary"}
	assert_true(session.in_court())
	assert_string_contains(session.court_prompt(), "burglary")
	var ids := session.court_options().map(func(o: Dictionary) -> String: return o["id"])
	assert_has(ids, "court:guilty")
	session.do_court_option("court:guilty")
	assert_false(session.in_court())
	assert_true(state.legal.has_record())
	assert_true(state.legal.in_prison())


func test_a_sentence_and_who_leaves_because_of_it_get_cards() -> void:
	var seen := {}
	for seed_value in 60:
		var s := _new_state(seed_value)
		var session := _session(s)
		s.relations.clear()
		s.player.money = 1000
		s.job = Job.new()
		BigMoments.tell(s, "ill", "I was ill this year.")
		var spouse := _add(s, "spouse")
		var affair := _add(s, "affair")
		s.legal.case = {"crime": "burglary"}
		session.do_court_option("court:guilty")
		if not s.legal.in_prison():
			continue
		var ids: Array = s.pending_events.map(func(p: Dictionary) -> String: return p["id"])
		assert_eq(ids[0], "moment_sentenced", "the biggest first")
		assert_does_not_have(ids, "moment_ill", "that one had its card at my birthday")
		assert_eq("moment_divorced" in ids, spouse.kind == "ex")
		assert_eq("moment_gave_up" in ids, affair.kind == "ex")
		var cell := session.current_event()
		assert_eq((cell["card"]["cost"] as Array).map(func(c: Dictionary) -> String: return c["text"]),
				["My job is gone"])
		var texts: Array = s.life_log.map(func(e: Dictionary) -> String: return e["text"])
		var verdict := _index_of(texts, "Guilty.")
		assert_lt(verdict, _index_of(texts, "The door closed behind me."))
		if spouse.kind == "ex":
			seen["divorced"] = true
			assert_lt(verdict, _index_of(texts, "filed for divorce"))
			assert_eq(int(session.after_verdict["money"]), 1000, "the divorce card says what it cost")
			assert_eq(s.player.money, 500)
			var at := ids.find("moment_divorced")
			var card: Dictionary = s.moment_data.view(s, s.pending_events[at])["card"]
			assert_string_starts_with(card["relation"], spouse_title(s))
			assert_true((card["cost"] as Array).any(func(c: Dictionary) -> bool:
				return String(c["text"]).begins_with("Half my money")))
		if affair.kind == "ex":
			seen["gave_up"] = true
		while session.has_pending():
			session.choose(0)
	assert_eq(seen.size(), 2, "both happened")


func test_death_row_tells_who_left_too() -> void:
	var left := false
	for seed_value in 30:
		var s := _new_state(seed_value)
		var session := _session(s)
		s.relations.clear()
		var spouse := _add(s, "spouse")
		s.legal.death_row = true
		var none: Array[Dictionary] = []
		Court.go_inside(s, none)
		assert_eq(s.moments[0]["kind"], "death_row")
		assert_eq(s.moments.size(), 2 if spouse.kind == "ex" else 1)
		assert_not_null(session)
		left = left or spouse.kind == "ex"
	assert_true(left)


func test_a_fine_has_no_card() -> void:
	for seed_value in 20:
		var s := _new_state(seed_value)
		var session := _session(s)
		s.legal.case = {"crime": "shoplift"}
		session.do_court_option("court:guilty")
		assert_eq(session.has_pending(), s.legal.in_prison())


func test_conditions_see_legal_state() -> void:
	state.legal.heat = 70
	state.legal.escapes = 2
	state.legal.record.append({"crime": "fraud", "age": 25, "years": 2})
	assert_true(Conditions.evaluate("heat() >= 70 and escapes() == 2 and has_record()", state))
	assert_true(Conditions.evaluate("convictions() == 1 and not in_prison()", state))
	state.legal.imprison(2)
	assert_true(Conditions.evaluate("in_prison() and behavior() == 50 and not in_gang()", state))


func _action_ids() -> Array:
	return Prison.available(state).map(func(a: Dictionary) -> String: return a["id"])


func _new_state(seed_value: int) -> GameState:
	var s := GameState.new_life(seed_value, 2000)
	s.crimes = crimes
	s.player.age = 30
	s.player.money = 50000
	return s


func spouse_title(s: GameState) -> String:
	return Relationship.create(LifeCharacter.new(), "spouse", 50, s.player.age).title()


func _session(s: GameState) -> LifeSession:
	s.moment_data = BigMoments.new()
	s.moment_data.load_file()
	var session := LifeSession.new(s, EventEngine.new(), People.new(), Interactions.new(),
			Careers.new(), Assets.new(), null, crimes)
	return session


func _add(s: GameState, kind: String) -> Relationship:
	var c := LifeCharacter.new()
	c.id = s.take_person_id()
	c.first_name = "Zuri"
	c.age = 30
	return s.add_relation(Relationship.create(c, kind, 60, 20))


func _index_of(texts: Array, part: String) -> int:
	for i in texts.size():
		if part in String(texts[i]):
			return i
	return -1
