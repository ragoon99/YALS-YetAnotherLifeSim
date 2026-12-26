extends GutTest
## The people at work: crew, moods, what they remember, raises, races and job offers.

var careers: Careers
var people: People
var office: Office
var events: EventEngine
var interactions: Interactions
var state: GameState


func before_all() -> void:
	careers = Careers.new()
	careers.load_files("res://tests/fixtures/careers.json", "res://tests/fixtures/majors.json")
	people = People.new()
	people.load_names("res://data/names.json")
	office = Office.new()
	office.load_file("res://data/office.json")
	events = EventEngine.new()
	events.load_dir("res://data/events")
	interactions = Interactions.new()
	interactions.load_file("res://data/interactions.json")


func before_each() -> void:
	state = GameState.new_life(11, 2000)
	state.careers = careers
	state.office_data = office
	state.player.age = 30
	for attr: String in LifeConst.ATTRIBUTES:
		state.player.set_attr(attr, 60)


func test_full_time_job_brings_a_boss_and_coworkers() -> void:
	_hire("clerk")
	assert_eq(state.living([Crew.BOSS]).size(), 1)
	assert_eq(Crew.coworkers(state).size(), Crew.COWORKERS)
	var ids := state.relations.map(func(r: Relationship) -> int: return r.person.id)
	Crew.sync(state, people)
	assert_eq(state.relations.map(func(r: Relationship) -> int: return r.person.id), ids,
			"same job, same people")
	for r in state.living(Crew.KINDS):
		assert_ne(Crew.mood_line(state, r)["text"], "")
		assert_ne(Crew.saying(state, r), "")


func test_part_time_job_has_no_crew() -> void:
	_hire("cashier")
	assert_eq(state.living(Crew.KINDS).size(), 0)


func test_leaving_keeps_only_friends() -> void:
	_hire("clerk")
	var friend := Crew.coworkers(state)[0]
	friend.closeness = Crew.FRIEND_CLOSENESS
	for r in state.living(Crew.KINDS):
		if r != friend:
			r.closeness = 20
	state.job = null
	Crew.sync(state, people)
	assert_eq(state.living(Crew.KINDS).size(), 0)
	assert_eq(friend.kind, "friend")
	assert_has(state.relations, friend)


func test_old_save_gets_a_crew_when_loaded() -> void:
	state.job = careers.hire(state, careers.get_career("clerk"))
	var data := state.to_dict()
	var old_job: Dictionary = data["job"]
	for key: String in ["style", "style_years", "started_age", "asked_age", "offer_age", "crew",
			"contender", "leverage", "news", "race", "offer"]:
		old_job.erase(key)
	state = GameState.from_dict(data)
	state.office_data = office
	assert_eq(state.job.style, Job.STEADY)
	var session := _session()
	assert_not_null(Crew.boss(session.state))


func test_crew_and_job_survive_a_save() -> void:
	_hire("clerk")
	Crew.mark(Crew.coworkers(state)[0], Crew.GRUDGE)
	_race()
	state.job.offer = {"company": "X", "level": 2, "salary": 5, "boss": "Y", "gender": "female",
			"mood": "boss_calm"}
	var path := "user://test_saves/office.json"
	assert_eq(SaveIO.save(state, path), OK)
	assert_eq(SaveIO.load_state(path).to_dict(), state.to_dict())
	SaveIO.delete(path)


func test_every_year_the_crew_is_complete() -> void:
	_hire("clerk")
	var names := {}
	for i in 30:
		state.player.age = 30 + i
		Crew.on_year(state, people, false)
		assert_eq(state.living([Crew.BOSS]).size(), 1)
		assert_eq(Crew.coworkers(state).size(), Crew.COWORKERS)
		var jokes := 0
		for r in state.living(Crew.KINDS):
			names[r.person.id] = true
			jokes += int(office.mood(r.mood).get("joke", false))
		assert_lte(jokes, 1, "one joke a year")
	assert_gt(names.size(), Crew.COWORKERS + 1, "people come and go")


func test_moods_dont_repeat() -> void:
	_hire("clerk")
	var r := Crew.coworkers(state)[0]
	for i in 30:
		var before := r.mood
		Crew._set_mood(state, r, false)
		assert_ne(r.mood, before)


func test_contender_needs_good_work_and_a_next_level() -> void:
	_hire("clerk")
	state.job.performance = 40
	Crew.on_year(state, people, true)
	assert_null(Crew.contender(state))
	state.job.performance = 80
	Crew.on_year(state, people, true)
	assert_not_null(Crew.contender(state))
	state.job.level = careers.level_count("clerk")
	Crew.on_year(state, people, true)
	assert_null(Crew.contender(state))


func test_crew_interactions_once_a_year() -> void:
	_hire("clerk")
	var r := Crew.coworkers(state)[0]
	var ids := _ids(r)
	assert_has(ids, "work_lunch")
	assert_does_not_have(ids, "gift", "only what's made for work")
	interactions.perform(state, people, r, "help_work")
	assert_has(r.marks, Crew.OWES_ME)
	assert_eq(_ids(r), [], "that's it for this year")
	assert_string_contains(String(r.history[0]["label"]), "fixed their project")


func test_take_credit_makes_an_enemy_once_a_year() -> void:
	_hire("clerk")
	var performance := state.job.performance
	var a := Crew.coworkers(state)[0]
	interactions.perform(state, people, a, "take_credit")
	assert_eq(state.job.performance, performance + 10)
	assert_has(a.marks, Crew.GRUDGE)
	assert_does_not_have(_ids(Crew.coworkers(state)[1]), "take_credit")


func test_friends_and_exes_can_be_asked_out_when_the_ages_fit() -> void:
	for kind: String in ["friend", "ex", "classmate"]:
		var id: String = {"friend": "ask_out_friend", "ex": "ask_out_ex", "classmate": "ask_out"}[kind]
		for ages: Array in [[30, 45, true], [18, 18, true], [30, 17, false], [17, 18, false],
				[17, 15, true], [17, 14, false], [13, 13, true], [13, 12, false], [12, 13, false]]:
			state.player.age = ages[0]
			var other := LifeCharacter.new()
			other.age = ages[1]
			var r := Relationship.create(other, kind, 80, 10)
			assert_eq(_ids(r).has(id), ages[2], "%s: %d and %d" % [kind, ages[0], ages[1]])
	state.player.age = 30
	var friend := Relationship.create(LifeCharacter.new(), "friend", 100, 10)
	friend.person.age = 30
	friend.partner_name = "Sam"
	assert_does_not_have(_ids(friend), "ask_out_friend", "they're taken")
	friend.partner_name = ""
	friend.person.id = 501
	state.add_relation(friend)
	for i in 40:
		friend.kind = "friend"
		friend.closeness = 100
		friend.interactions_this_year = 0
		interactions.perform(state, people, friend, "ask_out_friend")
		if friend.kind == "partner":
			break
	assert_eq(friend.kind, "partner")
	for kind: String in Relationship.FAMILY:
		var family := Relationship.create(LifeCharacter.new(), kind, 100, 0)
		family.person.age = 30
		assert_eq(_ids(family).filter(func(id: String) -> bool: return id.begins_with("ask_out")), [],
				kind)


func test_ask_out_needs_two_singles() -> void:
	_hire("clerk")
	var r := Crew.coworkers(state)[0]
	r.partner_name = ""
	assert_has(_ids(r), "ask_out_work")
	r.partner_name = "Sam"
	assert_does_not_have(_ids(r), "ask_out_work")


func test_raise_every_three_years_unless_wanted_elsewhere() -> void:
	_hire("clerk")
	assert_false(Advancement.can_ask_raise(state), "not in the first year")
	state.player.age = 33
	assert_true(Advancement.can_ask_raise(state))
	Advancement.ask_raise(state, Crew.boss(state), 0.05)
	assert_false(Advancement.can_ask_raise(state))
	state.job.leverage = true
	assert_true(Advancement.can_ask_raise(state))


func test_raise_odds_and_pay() -> void:
	_hire("clerk")
	var boss := Crew.boss(state)
	boss.mood = "boss_busy"
	boss.closeness = 50
	state.job.performance = 50
	assert_almost_eq(Advancement.raise_chance(state, 0.05), 0.5, 0.001)
	assert_almost_eq(Advancement.raise_chance(state, 0.12), 0.25, 0.001)
	state.job.leverage = true
	assert_almost_eq(Advancement.raise_chance(state, 0.05), 0.7, 0.001)
	state.job.performance = 100
	boss.closeness = 100
	var salary := state.job.salary
	var won := 0
	for i in 40:
		state.job.salary = salary
		var result := Advancement.ask_raise(state, boss, 0.05)
		if result["success"]:
			won += 1
			assert_eq(state.job.salary, roundi(salary * 1.05))
		else:
			assert_eq(state.job.salary, salary)
	assert_gt(won, 20)


func test_asking_what_to_improve_shows_the_boss_value() -> void:
	_hire("clerk")
	var boss := Crew.boss(state)
	assert_false(Crew.chips(state, boss).any(_is_value_chip))
	interactions.perform(state, people, boss, "ask_improve")
	assert_true(Crew.chips(state, boss).any(_is_value_chip))


func test_promotion_becomes_a_race() -> void:
	_hire("clerk")
	state.job.contender = Crew.coworkers(state)[0].person.id
	state.job.performance = 100
	state.job.years_in_level = 4
	CareerSystem.new(careers, people, events).on_year(state)
	assert_eq(state.job.level, 1, "not yet")
	assert_false(state.job.race.is_empty())
	assert_eq(state.pending_events[-1]["id"], Advancement.RACE_EVENT)


func test_winning_and_losing_the_race() -> void:
	var won := 0
	var lost := 0
	for i in 30:
		_hire("clerk")
		var rival := _race()
		var result := Advancement.resolve_event(state, people, "race", 0, rival)
		assert_true(state.job.race.is_empty())
		if result["success"]:
			won += 1
			assert_eq(state.job.level, 2)
			assert_eq(rival.kind, Crew.COWORKER)
		else:
			lost += 1
			assert_eq(state.job.level, 1)
			assert_eq(Crew.boss(state), rival)
	assert_gt(won, 0)
	assert_gt(lost, 0)


func test_sabotage_can_get_me_fired() -> void:
	var fired := 0
	for i in 60:
		_hire("clerk")
		Advancement.resolve_event(state, people, "race", 1, _race())
		fired += int(state.job == null)
	assert_between(fired, 6, 32)


func test_stepping_aside_makes_a_grateful_boss() -> void:
	_hire("clerk")
	var rival := _race()
	Advancement.resolve_event(state, people, "race", 2, rival)
	assert_eq(Crew.boss(state), rival)
	assert_has(rival.marks, Crew.OWES_ME)


func test_job_offer_choices() -> void:
	_hire("clerk")
	var boss := Crew.boss(state)
	var salary := state.job.salary
	_offer()
	assert_eq(Advancement.offer_rows(state).size(), 4)
	for r in Crew.coworkers(state):
		r.closeness = 20
	assert_eq(Advancement.offer_rows(state)[3][3], 0, "nobody close and nobody yet are the same")
	Crew.coworkers(state)[0].closeness = 80
	assert_eq(Advancement.offer_rows(state)[3][3], -1, "leaves a friend behind")
	Crew.coworkers(state)[0].closeness = 20
	Advancement.resolve_event(state, people, "offer", 2, null)
	assert_eq(Crew.boss(state), boss)
	_offer()
	Advancement.resolve_event(state, people, "offer", 1, null)
	assert_true(state.job.leverage)
	_offer()
	var offered := state.job.offer.duplicate()
	assert_gt(int(offered["salary"]), salary)
	Advancement.resolve_event(state, people, "offer", 0, null)
	assert_eq(state.job.salary, int(offered["salary"]))
	assert_eq(Crew.boss(state).person.first_name, offered["boss"])
	assert_ne(Crew.boss(state), boss)
	assert_true(state.job.offer.is_empty())


func test_pending_race_resolves_through_the_session() -> void:
	_hire("clerk")
	_race()
	var session := _session()
	assert_eq(session.current_event()["id"], Advancement.RACE_EVENT)
	var result := session.choose(0)
	assert_ne(String(result["title"]), "")
	assert_false(session.has_pending())


func test_styles_and_burnout() -> void:
	_hire("clerk")
	var system := CareerSystem.new(careers)
	var burned := 0
	for i in 60:
		if state.job == null:
			_hire("clerk")
		state.player.age = 30
		state.job.performance = 60
		state.job.level = 3
		state.job.style = Job.ALL_IN
		state.job.style_years = CareerSystem.SAFE_YEARS
		system.on_year(state)
		burned += int(state.job != null and state.job.style == Job.STEADY)
	assert_between(burned, 8, 36)


func test_coworkers_stay_out_of_wills_and_gifts() -> void:
	_hire("clerk")
	var gifts := Gifts.new()
	gifts.load_file("res://data/gifts.json")
	for r in state.living(Crew.KINDS):
		r.closeness = 100
		assert_eq(gifts.give_chance(state, r), 0.0)


func test_their_news_becomes_a_mood() -> void:
	_hire("clerk")
	var r := Crew.coworkers(state)[0]
	r.partner_name = "Alex"
	Crew.note_life(state, r, "married")
	Crew.on_year(state, people, true)
	assert_string_contains(String(Crew.mood_line(state, r)["text"]), "Alex")


func _is_value_chip(chip: Dictionary) -> bool:
	return String(chip["text"]).begins_with("Values")


func _hire(career: String) -> void:
	state.job = careers.hire(state, careers.get_career(career))
	Crew.sync(state, people)


func _race() -> Relationship:
	var rival := Crew.coworkers(state)[0]
	state.job.contender = rival.person.id
	Advancement.start_race(state)
	return rival


func _offer() -> void:
	state.job.performance = 90
	state.job.started_age = 20
	state.job.offer_age = Job.NEVER
	for i in 500:
		if not state.job.offer.is_empty():
			return
		Advancement.maybe_offer(state, people)
	fail_test("no offer in 500 tries")


func _ids(r: Relationship) -> Array:
	return interactions.available(state, r).map(
			func(i: Dictionary) -> String: return String(i["id"]))


func _session() -> LifeSession:
	return LifeSession.new(state, events, people, interactions, careers, Assets.new())
