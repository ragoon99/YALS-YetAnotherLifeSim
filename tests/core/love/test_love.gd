extends GutTest
## The spark: dates light it, years without them dim it, and it survives saves old and new.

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


func test_a_spark_starts_warm_and_the_same_for_the_same_two() -> void:
	Love.ignite(state, zuri)
	assert_between(zuri.spark, 70, 90)
	var first := zuri.spark
	zuri.spark = Love.NO_SPARK
	Love.ignite(state, zuri)
	assert_eq(zuri.spark, first)
	var friend := LoveLab.add(state, "friend", 30, 60)
	Love.ignite(state, friend)
	assert_eq(friend.spark, Love.NO_SPARK, "only lovers have one")


func test_an_old_save_has_a_healthy_spark() -> void:
	var old := zuri.to_dict()
	for key: String in ["spark", "together_age", "dates", "nights", "dull_years", "love_known",
			"moved_in", "rules", "from_where", "coparent"]:
		old.erase(key)
	var back := Relationship.from_dict(old)
	Love.ignite(state, back)
	assert_gte(back.spark, Love.OLD_SAVE_SPARK)
	assert_false(Love.is_low(back))


func test_two_dates_a_year_and_no_more() -> void:
	state.player.money = 100000
	Love.ignite(state, zuri)
	for i in 2:
		assert_false(session.love("date", _date(), zuri.person.id).is_empty())
	assert_eq(state.love_data.dates_left(zuri), 0)
	assert_true(session.love("date", _date(), zuri.person.id).is_empty())


func test_a_date_costs_what_it_says() -> void:
	var paid: Dictionary = state.love_data.dates(state, zuri).filter(
			func(d: Dictionary) -> bool: return int(d["cost"]) > 0)[0]
	state.player.money = int(paid["cost"])
	session.love("date", paid["id"], zuri.person.id)
	assert_eq(state.player.money, 0)
	assert_true(session.love("date", paid["id"], zuri.person.id).is_empty(), "can't afford it")


func test_the_right_date_tells_what_they_love() -> void:
	state.player.money = 100000
	Love.ignite(state, zuri)
	zuri.spark = 40
	var love := String(state.love_data.love_of(zuri)["id"])
	for year in 12:
		for date in state.love_data.dates(state, zuri):
			var def := state.love_data.date(date["id"])
			if def["love"] == love and not def.has("check") and not zuri.love_known:
				var got := session.love("date", date["id"], zuri.person.id)
				assert_ne(String(got["know"]), "")
				assert_true(zuri.love_known)
				return
		state.player.age += 1
	fail_test("never offered what they love in 12 years")


func test_years_without_a_date_dim_it() -> void:
	Love.ignite(state, zuri)
	var system := LoveSystem.new(session.people)
	zuri.spark = 80
	system.on_year(state)
	assert_eq(zuri.spark, 80 - Love.CLOSE_FADE)
	system.on_year(state)
	system.on_year(state)
	assert_eq(zuri.spark, 80 - Love.CLOSE_FADE * 2 - Love.CLOSE_FADE * 2, "faster after three")
	zuri.dates = 1
	var before := zuri.spark
	system.on_year(state)
	assert_eq(zuri.spark, before, "one date a year keeps it")
	assert_eq(zuri.dates, 0)


func test_excellent_roommates_get_one_card_in_three_years() -> void:
	Love.ignite(state, zuri)
	zuri.spark = 10
	var system := LoveSystem.new(session.people)
	for i in 3:
		zuri.spark = 10
		system.on_year(state)
		state.player.age += 1
	assert_eq(state.pending_events.filter(func(p: Dictionary) -> bool:
		return p["id"] == Love.HANDSHAKE).size(), 1)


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
	zuri.kind = "spouse"
	assert_eq(Love.home_factor(state), Love.HOME_SHARE, "a wedding doesn't raise the rent")


func test_love_life_round_trips() -> void:
	Love.ignite(state, zuri)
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
	assert_eq([same.spark, same.love_known, same.rules], [zuri.spark, true, "only"])


func test_teens_have_their_own_dates_and_nothing_after_dark() -> void:
	state.player.age = 16
	zuri.person.age = 16
	for date in state.love_data.dates(state, zuri):
		assert_true(bool(state.love_data.date(date["id"]).get("teen", false)), date["id"])
	assert_false(Nights.can_stay_in(state, zuri))


func test_a_partner_of_17_is_a_no_everywhere() -> void:
	state.player.age = 18
	zuri.person.age = 17
	state.home = Home.new()
	assert_false(Nights.can_stay_in(state, zuri))
	assert_true(session.love("night", "candles:careful", zuri.person.id).is_empty())
	assert_false(Love.can_move_in(state, zuri))
	zuri.kind = "casual"
	assert_true(session.love("casual", "see", zuri.person.id).is_empty())
	for ev in session.events.events:
		if String(ev.get("topic", "")) == Love.AFTER_DARK and ev.has("target"):
			assert_false(zuri in EventEngine.targets(state, ev), ev["id"])


func test_not_in_prison() -> void:
	state.legal.prison_years = 3
	assert_true(session.love("date", _date(), zuri.person.id).is_empty())
	assert_false(Love.after_dark(state))


func test_time_slots_are_spent() -> void:
	state.player.money = 100000
	state.slots.enabled = true
	state.slots.left = 1
	session.love("date", _date(), zuri.person.id)
	assert_eq(state.slots.left, 0)
	assert_eq(session.love("date", _date(), zuri.person.id)["text"], Slots.out_of_time())
	assert_eq(zuri.dates, 1)


func _date() -> String:
	for date in state.love_data.dates(state, zuri):
		if not date["short"]:
			return date["id"]
	return ""
