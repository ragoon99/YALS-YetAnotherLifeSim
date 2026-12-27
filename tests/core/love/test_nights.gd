extends GutTest
## After dark: caps, promises, one night and what comes of it, the app, speed dating and flings.

const LoveLab := preload("res://tests/core/love/love_lab.gd")

var session: LifeSession
var state: GameState


func before_each() -> void:
	session = LoveLab.session(5)
	state = session.state
	state.player.money = 1000000


func test_a_night_counts_once_and_happiness_three_times_a_year() -> void:
	var zuri := LoveLab.add(state, "partner", 33, 60)
	state.player.set_stat("happiness", 40)
	for i in 6:
		assert_true(session.love("night", "careful", zuri.person.id)["door"])
	assert_eq(state.player.get_stat("happiness"), 40 + Nights.MOST_GLAD)
	assert_eq(zuri.closeness, 60 + Nights.NIGHT_CLOSENESS)


func test_a_film_counts_once_a_year() -> void:
	var zuri := LoveLab.add(state, "partner", 33, 40)
	for i in 20:
		assert_false(session.love("night", "film", zuri.person.id)["door"])
	assert_eq(zuri.closeness, 40 + int(state.love_data.data["film"]["closeness"]))
	assert_eq(zuri.nights, 0)


func test_not_from_far_away_or_when_we_barely_talk() -> void:
	var zuri := LoveLab.add(state, "partner", 33, 80)
	zuri.away = true
	assert_true(session.love("night", "careful", zuri.person.id).is_empty())
	zuri.away = false
	zuri.closeness = Nights.LEAST_CLOSENESS - 1
	assert_true(session.love("night", "careful", zuri.person.id).is_empty())
	assert_eq(zuri.nights, 0)


func test_careful_never_makes_a_baby() -> void:
	var zuri := LoveLab.add(state, "partner", 25, 80)
	for i in 60:
		session.love("night", "careful", zuri.person.id)
	assert_eq(state.living(["child"]).size(), 0)
	for i in 60:
		if not state.living(["child"]).is_empty():
			break
		session.love("night", "nature", zuri.person.id)
	assert_gt(state.living(["child"]).size(), 0, "even before we live together")


func test_leaving_it_to_chance_has_half_the_odds_of_trying() -> void:
	var zuri := LoveLab.add(state, "spouse", 25, 80)
	var rows: Array = Nights.evening(state, zuri)["rows"]
	var chance := roundi(Family.baby_chance(state, zuri) * 50.0)
	assert_string_contains(rows[1]["hint"], "%d%%" % chance)


func test_trying_for_a_baby_needs_a_home_together() -> void:
	var zuri := LoveLab.add(state, "partner", 30, 80)
	assert_false(_can(zuri, "try_for_baby"))
	zuri.moved_in = true
	assert_true(_can(zuri, "try_for_baby"))
	zuri.away = true
	assert_false(_can(zuri, "try_for_baby"))
	zuri.away = false
	zuri.moved_in = false
	zuri.kind = "spouse"
	assert_true(_can(zuri, "try_for_baby"), "the married live together")
	zuri.person.age = 60
	assert_false(_can(zuri, "try_for_baby"), "only while it's possible")


func test_two_of_a_kind_have_no_accidents() -> void:
	state.player.gender = "female"
	var zuri := LoveLab.add(state, "partner", 25, 80)
	assert_false((Nights.evening(state, zuri)["rows"] as Array).any(
			func(row: Dictionary) -> bool: return row["id"] == "nature"))
	for i in 40:
		_one_night("theirs", false)
	assert_eq(state.love.expecting, 0)


func test_two_nights_out_a_year() -> void:
	for i in Nights.MOST_OUT:
		assert_eq(session.love("out", "bar").get("next", ""), "stranger")
	assert_true(session.love("out", "bar").is_empty())
	state.love.new_year()
	assert_eq(session.love("out", "bar")["next"], "stranger")


func test_everybody_out_there_is_grown_up_and_whom_i_like() -> void:
	state.player.age = 18
	for i in 40:
		state.love.new_year()
		session.love("out", "bar")
		var who := state.love.tonight["person"] as LifeCharacter
		assert_gte(who.age, Love.ADULT)
		assert_eq(who.gender, "female")


func test_a_no_costs_nothing() -> void:
	state.player.set_stat("looks", 0)
	state.player.set_stat("happiness", 50)
	for i in 30:
		state.love.new_year()
		session.love("out", "bar")
		var money := state.player.money
		var got := session.love("stranger", "home")
		if got["next"] != "home":
			assert_eq(state.player.get_stat("happiness"), 50)
			assert_eq(state.player.money, money)
			assert_true(state.love.tonight.is_empty())
			return
	fail_test("nobody ever said no")


func test_a_morning_somewhere_else() -> void:
	for how: String in ["breakfast", "number", "name", "sneak", "thank"]:
		assert_eq(_one_night("theirs", true)["next"], "morning")
		assert_eq((state.love.tonight["morning"]["clues"] as Array).size(), 3)
		assert_eq(Nights.morning_rows(state).size(), 5)
		assert_ne(String(session.love("morning", how)["text"]), "", how)
		assert_true(session.love("morning", how).is_empty(), "only once")


func test_a_night_at_mine_ends_in_a_morning_card() -> void:
	state.home = Home.new()
	assert_eq(_one_night("mine", true)["next"], "")
	assert_true(session.current_event()["id"] in Nights.MORNINGS)
	assert_not_null(session.current_target())
	session.choose(2)
	assert_eq(state.living(["stranger"]).size(), 0, "strangers go their way")


func test_cheating_may_come_out() -> void:
	var zuri := LoveLab.add(state, "spouse", 33, 80)
	assert_eq(Nights.where_rows(_ready_to_go()).size(), 2, "not at our place")
	session.love("one_night", "theirs:careful")
	assert_eq(state.love.secrets.size(), 1)
	assert_eq(state.love.secrets[0]["from"], zuri.person.id)
	var system := LoveSystem.new(session.people)
	for i in 200:
		state.love.secrets.assign([{"from": zuri.person.id, "with": "Sam", "age": state.player.age}])
		zuri.kind = "spouse"
		var before := zuri.closeness
		system.on_year(state)
		if state.love.secrets.is_empty():
			assert_true(zuri.closeness < before or zuri.kind != "spouse")
			return
		zuri.closeness = 80
	fail_test("never came out")


func test_two_lines_and_all_the_ways_from_there() -> void:
	for how in 3:
		before_each()
		state.player.gender = "female"
		state.love.meets = "male"
		_expect_a_baby()
		var ev := session.current_event()
		assert_eq(ev["id"], Nights.TWO_LINES)
		assert_lt(how, (ev["choices"] as Array).size())
		var happy := state.player.get_stat("happiness")
		session.choose(how)
		while session.current_event().get("id", "") == Arrivals.DOCTOR:
			session.choose(2)
		assert_eq(state.love.expecting, 0)
		if state.living(["child"]).is_empty():
			assert_eq(state.player.get_stat("happiness"), happy, "no way is punished")


func test_two_lines_when_it_isnt_me() -> void:
	_expect_a_baby()
	assert_eq(session.current_event()["id"], Nights.TWO_LINES_THEIRS)
	var target := session.current_target()
	session.choose(0)
	if not state.living(["child"]).is_empty():
		assert_true(target.coparent)
		assert_eq(target.kind, "friend")


func test_a_baby_with_somebody_i_am_with_by_now() -> void:
	for gender: String in ["female", "male"]:
		for where: String in ["theirs", "mine"]:
			for kind: String in ["partner", "casual", "affair"]:
				before_each()
				state.player.gender = gender
				state.love.meets = "male" if gender == "female" else "female"
				state.home = Home.new()
				_expect_a_baby(where)
				var target := state.find_relation(state.love.expecting)
				target.kind = kind  # breakfast went well
				var cards := state.pending_events.filter(func(p: Dictionary) -> bool:
					return p["id"] in [Nights.TWO_LINES, Nights.TWO_LINES_THEIRS])
				assert_eq(cards.size(), 1)
				state.pending_events.assign(cards)
				var got := session.choose(0)
				var what := "%s, %s, %s: %s" % [gender, where, kind, got["text"]]
				assert_eq(state.love.expecting, 0, what)
				if kind == "partner":
					assert_eq(target.kind, "partner", what)
					assert_false("aren't a couple" in String(got["text"]), what)
				else:
					assert_true(target.is_lover(), what)


func test_prison_takes_the_card_but_not_the_next_one() -> void:
	_expect_a_baby()
	state.pending_events.clear()
	Nights.tidy(state)
	assert_eq(state.love.expecting, 0)


func test_two_cards_after_dark_a_year() -> void:
	LoveLab.add(state, "partner", 33, 70)
	var seen := 0
	for i in 60:
		for ev in _rolled():
			if String(ev.get("topic", "")) == Love.AFTER_DARK:
				seen += 1
	assert_lte(seen, EventEngine.MOST_AFTER_DARK)
	assert_gt(seen, 0)


func test_somebody_comes_back_once() -> void:
	var sam := LoveLab.person(state, 33)
	state.love.remember({"person": sam.to_dict(), "met": "From the bar", "event": Nights.COMEBACKS[0],
			"then": 34, "due": 36})
	Nights.on_year(state)
	assert_eq(state.pending_events.size(), 0)
	state.player.age = 36
	Nights.on_year(state)
	assert_eq(state.pending_events.size(), 1)
	assert_eq(session.current_target().person.age, 35, "older, like me")
	assert_true(state.love.past.is_empty())
	assert_false("{" in _text(), _text())


func test_every_comeback_reads_well() -> void:
	for id in Nights.COMEBACKS + Nights.MORNINGS:
		state.pending_events.clear()
		var who := Nights.stranger(state, LoveLab.person(state, 33), "From the bar")
		state.pending_events.append({"id": id, "target": who.person.id})
		assert_false("{" in _text(), id)
		var ev := session.current_event()
		for i in (ev["choices"] as Array).size():
			state.pending_events.assign([{"id": id, "target": who.person.id}])
			if state.find_relation(who.person.id) == null:
				state.add_relation(who)
			who.kind = "stranger"
			var text := String(session.choose(i)["text"])
			assert_false("{" in text, "%s: %s" % [id, text])


func test_casual_without_a_farm() -> void:
	var tomas := LoveLab.add(state, "casual", 35, 50)
	for i in 10:
		session.love("casual", "only", tomas.person.id)
		session.love("casual", "open", tomas.person.id)
		session.love("casual", "stay", tomas.person.id)
	assert_lte(tomas.closeness, 50 + 3 + 8)
	session.love("casual", "official", tomas.person.id)
	assert_true(session.love("casual", "official", tomas.person.id).is_empty())


func test_somebody_casual_is_no_affair_until_i_see_them() -> void:
	var tomas := LoveLab.add(state, "casual", 35, 50)
	var zuri := LoveLab.add(state, "friend", 33, 60)
	Love.pair(state, zuri)
	assert_eq([zuri.kind, tomas.kind], ["partner", "casual"])
	assert_true(state.love.secrets.is_empty())
	session.love("casual", "see", tomas.person.id)
	assert_eq(state.love.secrets.size(), 1)


func test_only_us_is_a_promise() -> void:
	var tomas := LoveLab.add(state, "casual", 35, 50)
	assert_null(Love.promised(state))
	session.love("casual", "only", tomas.person.id)
	assert_eq(Love.promised(state), tomas)


func test_the_app() -> void:
	state.year = 2005
	assert_false(MaybeApp.is_on(state))
	state.year = 2030
	var dates := 0
	for year in 30:
		state.love.new_year()
		for i in MaybeApp.MOST:
			var who := MaybeApp.current(state, session.people)
			assert_gte((who["person"] as LifeCharacter).age, Love.ADULT)
			assert_eq((who["tags"] as Array).size(), 3)
			var got := session.love("swipe", "yes" if i % 2 == 0 else "no")
			dates += int(got["next"] == MaybeApp.DATE)
			state.love.tonight = {}
		assert_true(MaybeApp.current(state, session.people).is_empty())
		assert_true(session.love("swipe", "yes").is_empty())
	assert_gt(dates, 0)


func test_speed_dating() -> void:
	assert_eq(session.love("out", "speed")["next"], "speed")
	for i in Nights.SPEED_ROUNDS:
		assert_false(Nights.table(state).is_empty())
		assert_ne(String(session.love("answer", "0")["text"]), "")
	assert_true(Nights.table(state).is_empty())
	assert_eq(Nights.ballot(state).size(), Nights.SPEED_ROUNDS)
	assert_ne(String(session.love("tick", "1")["text"]), "")
	assert_true(state.love.tonight.is_empty())


func test_a_fling_from_start_to_goodbye() -> void:
	for def: Dictionary in state.love_data.data["flings"]:
		for how: String in ["proper", "address", "distance", "stay", "leave"]:
			before_each()
			Flings.start(state, LoveLab.person(state, 30), def["id"])
			var rows: Array = Flings.view(state)["rows"]
			assert_eq(rows.size(), 6)
			for i in Flings.MEMORIES:
				assert_ne(String(session.love("memory", rows[i]["id"])["text"]), "")
			assert_eq(Flings.left(state), 0)
			assert_true(session.love("memory", rows[5]["id"]).is_empty())
			var got := session.love("goodbye", how)
			assert_false("{" in String(got["text"]), "%s: %s" % [how, got["text"]])
			if got["again"]:
				session.love("memory", "")
				session.love("goodbye", "proper")
			assert_true(state.love.fling.is_empty())
			assert_eq(state.living(["fling"]).size(), 0)


func test_a_card_starts_a_fling() -> void:
	for def: Dictionary in state.love_data.data["flings"]:
		before_each()
		var who := Nights.stranger(state, LoveLab.person(state, 30), "Somebody I just met")
		state.pending_events.append({"id": def["event"], "target": who.person.id})
		assert_eq(session.choose(0).get("opens", ""), "fling", def["event"])
		assert_eq(who.kind, "fling")


func test_a_fling_ends_with_the_year() -> void:
	Flings.start(state, LoveLab.person(state, 30), "wedding")
	Flings.on_year(state, session.people)
	assert_true(state.love.fling.is_empty())
	assert_eq(state.living(["fling"]).size(), 0)


func test_switched_off_means_gone() -> void:
	Flings.start(state, LoveLab.person(state, 30), "holiday")
	state.love.remember({"person": {}, "met": "", "event": "back_one", "then": 30, "due": 35})
	var who := Nights.stranger(state, LoveLab.person(state, 33), "From the bar")
	state.pending_events.append({"id": Nights.COMEBACKS[0], "target": who.person.id})
	state.hidden_topics.append(Love.AFTER_DARK)
	session.drop_hidden_events()
	assert_true(state.love.fling.is_empty())
	assert_true(state.love.past.is_empty())
	assert_true(state.pending_events.is_empty())
	assert_eq(state.living(["fling", "stranger"]).size(), 0)
	assert_false(MaybeApp.is_on(state))
	assert_true(session.love("out", "bar").is_empty())
	var zuri := LoveLab.add(state, "spouse", 30, 80)
	assert_false(Nights.can_make_love(state, zuri))
	assert_gt(Family.baby_chance(state, zuri), 0.0, "we can still try for a baby")


# A stranger who said yes.
func _ready_to_go() -> GameState:
	for i in 400:
		state.love.new_year()
		session.love("out", "bar")
		if session.love("stranger", "home")["next"] == "home":
			return state
	fail_test("everybody said no")
	return state


func _one_night(where: String, careful: bool) -> Dictionary:
	_ready_to_go()
	return session.love("one_night", where + (":careful" if careful else ":not"))


func _expect_a_baby(where := "theirs") -> void:
	for i in 60:
		state.pending_events.clear()
		_one_night(where, false)
		if state.love.expecting > 0:
			state.love.tonight = {}
			return
	fail_test("no baby in 60 nights")


func _can(r: Relationship, action: String) -> bool:
	return session.person_actions(r.person.id).any(func(a: Dictionary) -> bool: return a["id"] == action)


func _rolled() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for picked in session.events.roll(state, 4):
		out.append(picked["event"])
	return out


# The card's words, as they are shown.
func _text() -> String:
	return StoryText.format(state, session.current_event()["text"], session.current_target())
