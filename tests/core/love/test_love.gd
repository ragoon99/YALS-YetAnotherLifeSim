extends GutTest
## Dates and what comes of them, big steps, years without a date, and saves old and new.

const LoveLab := preload("res://tests/core/love/love_lab.gd")
const LOVE_FILES: Array[String] = ["res://data/love.json", "res://data/after_dark.json"]

var session: LifeSession
var state: GameState
var zuri: Relationship


func before_each() -> void:
	session = LoveLab.session(3)
	state = session.state
	zuri = LoveLab.add(state, "partner", 33, 70)


func test_the_data_is_sound() -> void:
	var love := DataLoader.load_dict(LOVE_FILES[0])
	assert_eq(Love.validate(love), [] as Array[String])
	var all := love.duplicate()
	all.merge(DataLoader.load_dict(LOVE_FILES[1]))
	assert_eq(Nights.validate(all), [] as Array[String])
	assert_eq((all["profiles"] as Array).size(), 60)
	assert_gte((all["doors"] as Array).size(), 40)


func test_a_save_from_when_there_was_a_spark() -> void:
	var old := zuri.to_dict()
	old["spark"] = 12
	old["dull_years"] = 5
	old["history"] = [{"age": 33, "id": "love:bath", "label": "A bath with candles", "delta": 3, "text": ""}]
	var back := Relationship.from_dict(JSON.parse_string(JSON.stringify(old)) as Dictionary)
	assert_eq(back.dull_years, 5)
	assert_false(back.to_dict().has("spark"))
	assert_eq(state.love_data.icon_of("love:bath"), "")
	for key: String in ["spark", "together_age", "dates", "nights", "dull_years", "love_known",
			"moved_in", "rules", "from_where", "coparent"]:
		old.erase(key)
	back = Relationship.from_dict(old)
	assert_eq(back.together_age, back.met_age)
	assert_eq(back.dull_years, 0)


func test_two_dates_a_year_then_a_quiet_evening() -> void:
	state.player.money = 100000
	assert_true(session.love("date", "", zuri.person.id).is_empty(), "not before the dates are done")
	for i in Love.MOST_DATES:
		assert_false(session.love("date", _date() + ":0", zuri.person.id).is_empty())
	assert_eq(state.love_data.dates_left(zuri), 0)
	assert_true(session.love("date", _date() + ":0", zuri.person.id).is_empty())
	zuri.closeness = 50
	for i in 10:
		assert_ne(String(session.love("date", "", zuri.person.id)["text"]), "")
	assert_eq(zuri.closeness, 53, "the first ones count a little")


func test_a_date_costs_what_it_says() -> void:
	var paid := _paid_date()
	state.player.money = int(paid["cost"])
	assert_false(session.love("date", paid["id"] + ":2", zuri.person.id).is_empty())
	assert_eq(state.player.money, 0)


func test_no_date_without_the_money_or_an_answer() -> void:
	var paid := _paid_date()
	state.player.money = int(paid["cost"]) - 1
	assert_true(session.love("date", paid["id"] + ":0", zuri.person.id).is_empty(), "can't afford it")
	for option: String in [_date(), _date() + ":3", _date() + ":-1", "nothing:0"]:
		assert_true(session.love("date", option, zuri.person.id).is_empty(), option)
	assert_eq(zuri.dates, 0)


func test_the_same_ideas_until_something_happens() -> void:
	state.player.money = 100000
	var ideas := _ids()
	assert_eq(_ids(), ideas)
	session.love("date", ideas[0] + ":2", zuri.person.id)
	assert_does_not_have(_ids(), ideas[0], "not the same date again")


func test_everybody_always_has_something_free_to_do() -> void:
	state.player.money = 0
	for life: String in ["plain", "teen", "far", "affair", "kids", "old", "early"]:
		before_each()
		state.player.money = 0
		match life:
			"teen":
				state.player.age = 15
				zuri.person.age = 15
			"far":
				zuri.away = true
			"affair":
				zuri.kind = "affair"
			"kids":
				zuri.kind = "spouse"
				LoveLab.add(state, "child", 6, 80)
			"old":
				state.player.age = 70
				zuri.person.age = 70
			"early":
				state.year = 1975
		for year in 25:
			var ideas := state.love_data.dates(state, zuri)
			assert_eq(ideas.size(), Love.OFFERED, life)
			var free := ideas.filter(func(d: Dictionary) -> bool: return not d["off"])
			assert_gt(free.size(), 0, life)
			for idea in ideas:
				var def := state.love_data.date(idea["id"])
				assert_eq(bool(def.get("teen", false)), life == "teen", idea["id"])
				if life == "affair":
					assert_ne(String(def.get("at", "")), Love.HOME)
				if life != "teen":
					assert_eq(String(def.get("at", "")) == Love.FAR, life == "far", idea["id"])
			if not free.is_empty():
				session.love("date", free[year % free.size()]["id"] + ":0", zuri.person.id)
			zuri.dates = 0
			if life != "teen":
				state.player.age += 1


func test_a_date_from_our_life_needs_it() -> void:
	for year in 40:
		state.player.age = 30 + year % 20
		for id in _ids():
			var needs: Array = state.love_data.date(id).get("needs", [])
			assert_false("kids" in needs or "job" in needs or "pet" in needs, id)


func test_what_fits_and_what_they_love_brings_us_closer() -> void:
	state.player.money = 100000
	var love := String(state.love_data.love_of(zuri)["id"])
	var gains := {}
	for def: Dictionary in state.love_data.data["dates"]:
		for i in 3:
			var answer: Dictionary = def["answers"][i]
			if answer.has("check") or not def["id"] in _ids():
				continue
			var mood := ""
			for idea in state.love_data.dates(state, zuri):
				if idea["id"] == def["id"]:
					mood = idea["mood"]
			zuri.closeness = 40
			zuri.love_known = false
			var got := session.love("date", "%s:%d" % [def["id"], i], zuri.person.id)
			var loved: bool = answer.get("love", "") == love
			assert_eq(String(got["know"]).is_empty(), not loved, def["id"])
			assert_eq(zuri.love_known, loved)
			gains[[answer.get("safe", false), loved, mood]] = zuri.closeness - 40
			state.love.told.clear()
			zuri.dates = 0
	for key: Array in gains:
		var fit: int = {"good": Love.SUITS, "risky": -Love.SUITS}.get(key[2], 0)
		assert_eq(gains[key], Love.SAFE if key[0] else Love.CLOSER + fit + (Love.LOVED if key[1] else 0),
				str(key))
	assert_gt(gains.size(), 1)


func test_every_date_reads_well() -> void:
	zuri.career = "nurse"
	for def: Dictionary in state.love_data.data["dates"]:
		var scene := state.love_data.scene(state, zuri, def["id"])
		var words := "%s %s" % [scene["label"], scene["text"]]
		for answer: Dictionary in scene["answers"]:
			words += " %s %s" % [answer["label"], answer["hint"]]
		for answer: Dictionary in def["answers"]:
			for key: String in ["text", "fail"]:
				words += " " + StoryText.format(state, answer.get(key, ""), zuri)
		assert_false("{" in words, words)


func test_i_see_what_they_love_once_i_know() -> void:
	zuri.love_known = true
	var love := String(state.love_data.love_of(zuri)["id"])
	for def: Dictionary in state.love_data.data["dates"]:
		var answers: Array = state.love_data.scene(state, zuri, def["id"])["answers"]
		for i in answers.size():
			assert_eq(String(answers[i]["hint"]).begins_with("Just what she loves"),
					(def["answers"][i] as Dictionary).get("love", "") == love, def["id"])


func test_three_years_without_a_date_end_in_a_handshake() -> void:
	var system := LoveSystem.new(session.people)
	for i in Love.HANDSHAKE_YEARS:
		assert_eq(_handshakes(), 0)
		zuri.nights = 1  # nights don't count, only dates do
		system.on_year(state)
	assert_eq(_handshakes(), 1)
	system.on_year(state)
	assert_eq(_handshakes(), 1, "not every year")
	zuri.dull_years = Love.HANDSHAKE_YEARS - 1
	zuri.dates = 1
	system.on_year(state)
	assert_eq([_handshakes(), zuri.dull_years, zuri.dates], [1, 0, 0])


func test_the_handshake_does_not_come_back_soon() -> void:
	var system := LoveSystem.new(session.people)
	var ages: Array[int] = []
	for i in Love.HANDSHAKE_GAP + Love.HANDSHAKE_YEARS:
		var before := _handshakes()
		system.on_year(state)
		if _handshakes() > before:
			ages.append(state.player.age)
		state.player.age += 1
	assert_eq(ages.size(), 2)
	assert_eq(ages[1] - ages[0], Love.HANDSHAKE_GAP)


func test_nobody_shakes_hands_over_prison() -> void:
	var system := LoveSystem.new(session.people)
	state.legal.prison_years = 9
	for i in 5:
		system.on_year(state)
	assert_eq([_handshakes(), zuri.dull_years], [0, 0])


func test_a_date_is_how_we_spend_time() -> void:
	assert_false(_can("spend_time"))
	state.legal.prison_years = 3
	assert_true(_can("spend_time"), "a visit")
	state.legal.prison_years = 0
	zuri.kind = "friend"
	assert_true(_can("spend_time"))


func test_moving_in_makes_the_home_cheaper() -> void:
	state.home = Home.new()
	zuri.closeness = 100
	assert_true(Love.can_move_in(state, zuri))
	assert_eq(Love.home_factor(state), 1.0)
	for i in 20:
		session.love("move_in", "", zuri.person.id)
		if zuri.moved_in:
			break
		assert_false(Love.can_move_in(state, zuri), "asked once a year")
		state.player.age += 1
	assert_true(zuri.moved_in)
	assert_eq(Love.home_factor(state), Love.HOME_SHARE)
	zuri.moved_in = false
	zuri.kind = "spouse"
	assert_eq(Love.home_factor(state), Love.HOME_SHARE, "the married live together")


func test_love_life_round_trips() -> void:
	zuri.love_known = true
	zuri.rules = "only"
	state.love.meets = "both"
	state.love.outings = 1
	state.love.told = {"doors": [3, 4] as Array[int]}
	state.love.secrets.append({"from": zuri.person.id, "with": "Sam", "age": 34})
	Flings.start(state, LoveLab.person(state, 30), "holiday")
	var text := JSON.stringify(state.to_dict())
	var back := GameState.from_dict(JSON.parse_string(text) as Dictionary)
	assert_eq(JSON.stringify(back.love.to_dict()), JSON.stringify(state.love.to_dict()))
	var same := back.find_relation(zuri.person.id)
	assert_eq([same.love_known, same.rules], [true, "only"])


func test_teens_have_their_own_dates_and_nothing_after_dark() -> void:
	state.player.age = 16
	zuri.person.age = 16
	for id in _ids():
		assert_true(bool(state.love_data.date(id).get("teen", false)), id)
	assert_false(Nights.can_make_love(state, zuri))


func test_a_partner_of_17_is_a_no_everywhere() -> void:
	state.player.age = 18
	zuri.person.age = 17
	state.home = Home.new()
	assert_false(Nights.can_make_love(state, zuri))
	assert_true(session.love("night", "careful", zuri.person.id).is_empty())
	assert_false(Love.can_move_in(state, zuri))
	zuri.kind = "casual"
	assert_true(session.love("casual", "see", zuri.person.id).is_empty())
	for ev in session.events.events:
		if String(ev.get("topic", "")) == Love.AFTER_DARK and ev.has("target"):
			assert_false(zuri in EventEngine.targets(state, ev), ev["id"])


func test_not_in_prison() -> void:
	state.legal.prison_years = 3
	assert_true(session.love("date", _date() + ":0", zuri.person.id).is_empty())
	assert_false(Love.after_dark(state))


func test_time_slots_are_spent() -> void:
	state.player.money = 100000
	state.slots.enabled = true
	state.slots.left = 1
	session.love("date", _date() + ":0", zuri.person.id)
	assert_eq(state.slots.left, 0)
	assert_eq(session.love("date", _date() + ":0", zuri.person.id)["text"], Slots.out_of_time())
	assert_eq(zuri.dates, 1)


# Something we can afford.
func _date() -> String:
	for date in state.love_data.dates(state, zuri):
		if not date["off"]:
			return date["id"]
	return ""


func _ids() -> Array[String]:
	var out: Array[String] = []
	for date in state.love_data.dates(state, zuri):
		out.append(date["id"])
	return out


func _paid_date() -> Dictionary:
	for i in 40:
		for date in state.love_data.dates(state, zuri):
			if int(date["cost"]) > 0:
				return date
		state.player.age += 1
	fail_test("everything is free")
	return {}


func _handshakes() -> int:
	return state.pending_events.filter(func(p: Dictionary) -> bool:
		return p["id"] == Love.HANDSHAKE).size()


func _can(action: String) -> bool:
	return session.person_actions(zuri.person.id).any(func(a: Dictionary) -> bool: return a["id"] == action)
