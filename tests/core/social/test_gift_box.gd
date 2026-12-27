extends GutTest
## Birthday gifts: what each is good for, once, passing them on, keepsakes, and what's lost by not
## opening them (nothing).

var session: LifeSession
var state: GameState
var zuri: Relationship


func before_each() -> void:
	session = _session()
	state = session.state
	zuri = _add("partner", 30, 80)


func _session() -> LifeSession:
	var s := GameState.new_life(11, 2030)
	s.player.age = 34
	var people := People.new()
	people.load_names("res://data/names.json")
	var interactions := Interactions.new()
	interactions.load_file("res://data/interactions.json")
	s.gift_data = Gifts.new()
	s.gift_data.load_file("res://data/gifts.json")
	return LifeSession.new(s, EventEngine.new(), people, interactions, Careers.new(), Assets.new())


func _add(kind: String, age: int, closeness: int) -> Relationship:
	var person := LifeCharacter.new()
	person.id = state.take_person_id()
	person.first_name = kind.capitalize()
	person.age = age
	return state.add_relation(Relationship.create(person, kind, closeness, 20))


func _got(item: String, from: Relationship, tier := 1) -> Dictionary:
	return {"relation": from, "tier": tier, "item": item, "cash": 0, "like": "music",
			"attr": "creativity"}


func _fill(list: Array[Dictionary]) -> void:
	state.player.set_stat("happiness", 50)
	GiftBox.fill(state, list)


func test_every_item_is_good_for_something() -> void:
	assert_eq(GiftBox.validate(DataLoader.load_dict("res://data/gifts.json")), [] as Array[String])


func test_a_birthday_is_one_line_with_pictures() -> void:
	_fill([_got("concert tickets", zuri), _got("a gym membership, pointedly", zuri, -1)])
	var entry: Dictionary = state.life_log[-1]
	assert_eq(entry["title"], "My 34th birthday")
	assert_eq(entry["note"], "2 gifts, one of them rude")
	assert_eq(entry["icons"], ["ticket", "gym"])
	var back: Dictionary = GameState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict()))
			as Dictionary).life_log[-1]
	assert_eq(back["note"], entry["note"])
	assert_eq(back["icons"], entry["icons"])


func test_tickets_are_for_going_together_once() -> void:
	_fill([_got("concert tickets", zuri)])
	var text := session.do_gift(1, "use")
	assert_string_contains(text, "Partner and I")
	assert_eq(state.player.get_stat("happiness"), 53)
	assert_eq(zuri.closeness, 86)
	for option: String in ["use", "keep", "pass:%d" % zuri.person.id]:
		assert_eq(session.do_gift(1, option), "", "once")
	assert_eq(zuri.closeness, 86)


func test_all_gifts_together_have_a_limit() -> void:
	var list: Array[Dictionary] = []
	for i in 6:
		list.append(_got("concert tickets", _add("friend", 30, 50)))
	_fill(list)
	for i in 6:
		session.do_gift(i + 1, "use")
	assert_eq(state.player.get_stat("happiness"), 50 + GiftBox.MOST_HAPPINESS)


func test_nobody_goes_out_with_the_dead_or_from_prison() -> void:
	_fill([_got("concert tickets", zuri)])
	state.legal.prison_years = 2
	assert_eq(session.do_gift(1, "use"), "")
	state.legal.prison_years = 0
	zuri.person.alive = false
	assert_eq(session.do_gift(1, "use"), "")
	assert_ne(session.do_gift(1, "keep"), "", "but I can keep them")


func test_a_rude_one_goes_back() -> void:
	_fill([_got("a gym membership, pointedly", zuri, -1)])
	var ids := GiftBox.options(state, GiftBox.find(state, 1)).map(
			func(o: Dictionary) -> String: return o["id"])
	assert_eq(ids, ["use", "back", "keep"], "nobody else deserves it")
	session.do_gift(1, "back")
	assert_eq(zuri.closeness, 76)


func test_thanks_count_once_a_person() -> void:
	_fill([_got("concert tickets", zuri), _got("a mixtape", zuri)])
	assert_eq(GiftBox.thank(state), 1)
	assert_eq(zuri.closeness, 82)
	assert_eq(GiftBox.thank(state), 0)
	assert_eq(zuri.closeness, 82)


func test_passing_on_is_a_free_gift_and_sometimes_noticed() -> void:
	var noticed := 0
	var money := state.player.money
	for i in 100:
		zuri.closeness = 80
		var tomas := _add("friend", 30, 40)
		_fill([_got("concert tickets", zuri)])
		assert_does_not_have(session.gift_takers(1), zuri)
		assert_eq(session.do_gift(1, "pass:%d" % zuri.person.id), "", "not to whoever gave it")
		session.do_gift(1, "pass:%d" % tomas.person.id)
		assert_gt(tomas.closeness, 40)
		assert_eq(tomas.interactions_this_year, 1, "it counts like any other gift")
		noticed += int(zuri.closeness == 74)
		state.relations.erase(tomas)
	assert_eq(state.player.money, money)
	assert_between(noticed, 8, 35)


func test_the_shelf_has_twelve_places() -> void:
	for i in GiftBox.ROOM:
		_fill([_got("a mixtape", zuri)])
		assert_ne(session.do_gift(1, "keep"), "")
	_fill([_got("concert tickets", zuri)])
	assert_eq(session.do_gift(1, "keep"), "", "full")
	assert_ne(session.do_gift(1, "keep:3"), "")
	assert_eq(state.leisure.keepsakes.size(), GiftBox.ROOM)
	assert_eq(GiftBox.shelf(state)[-1]["name"], "Concert tickets")


func test_a_box_nobody_opened_goes_without_a_loss() -> void:
	_fill([_got("concert tickets", zuri)])
	var before := session.snapshot()
	state.player.age += 1
	assert_false(GiftBox.is_open(state))
	assert_eq(session.do_gift(1, "use"), "")
	assert_eq(session.snapshot(), before)


func test_what_they_gave_me_softens_the_blow() -> void:
	assert_eq(GiftBox.comfort(state, zuri.person.id), 0)
	_fill([_got("a mixtape", zuri)])
	session.do_gift(1, "keep")
	assert_eq(GiftBox.comfort(state, zuri.person.id), GiftBox.COMFORT)
	zuri.person.alive = false
	zuri.died_at = 41
	assert_string_contains(GiftBox.shelf(state)[0]["note"], "died when I was 41")


func test_keepsakes_go_to_my_heir_with_the_names() -> void:
	_fill([_got("a mixtape", zuri)])
	session.do_gift(1, "keep")
	state.player.age = 60
	var heir := GameState.new_life(12, 2060)
	GiftBox.pass_down(state, heir, "Mom")
	var kept := GiftBox.shelf(heir)
	heir.gift_data = state.gift_data
	assert_eq(kept[0]["who"], "Partner")
	assert_eq(kept[0]["when"], "Mom's")
	assert_string_contains(kept[0]["note"], "26 years")


func test_the_box_survives_a_save() -> void:
	_fill([_got("concert tickets", zuri), _got("a mixtape", zuri)])
	session.do_gift(2, "keep")
	var back := Leisure.from_dict(JSON.parse_string(JSON.stringify(state.leisure.to_dict()))
			as Dictionary)
	assert_eq(back.gifts, state.leisure.gifts)
	assert_eq(back.keepsakes, state.leisure.keepsakes)


func test_an_answered_reaction_deals_with_the_gift() -> void:
	_fill([_got("a road bike", zuri, 2)])
	GiftSystem.on_answer(state, GiftSystem.GENEROUS_EVENT, 0, zuri, "Hug.")
	assert_eq(GiftBox.find(state, 1)["done"], "", "a hug doesn't use it up")
	GiftSystem.on_answer(state, GiftSystem.GENEROUS_EVENT, 2, zuri, "Sold.")
	assert_eq(GiftBox.find(state, 1)["done"], "Sold.")
