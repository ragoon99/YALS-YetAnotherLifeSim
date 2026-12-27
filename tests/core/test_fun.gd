extends GutTest
## Going out, the walk, the library, kid games and the casino.

var outings: Outings
var assets: Assets
var ailments: Ailments
var people: People
var state: GameState


func before_all() -> void:
	outings = Outings.new()
	outings.load_file("res://data/outings.json")
	assets = Assets.new()
	assets.load_file("res://data/assets.json")
	assets.valuables.load_file()
	ailments = Ailments.new()
	ailments.load_file("res://data/ailments.json")
	var generator := LifeGenerator.new()
	generator.load_data("res://data/names.json", "res://data/traits.json")
	people = generator.people


func before_each() -> void:
	state = GameState.new_life(3, 2000)
	state.outing_data = outings
	state.ailments = ailments
	state.assets = assets
	state.player.age = 30
	state.player.money = 100000
	state.player.stats["happiness"] = 50


func test_data_is_valid() -> void:
	var data := DataLoader.load_dict("res://data/outings.json")
	assert_eq(Outings.validate(data), [] as Array[String])
	assert_ne(Outings.validate({"places": [{"id": "x"}]}), [] as Array[String])


func test_the_closest_person_comes_along_and_tickets_are_double() -> void:
	_person("friend", 40)
	var wife := _person("spouse", 90)
	assert_eq(Outings.company(state, Outings.GO), wife)
	assert_null(Outings.company(state, Outings.WALK), "a walk is alone until I pick somebody")
	var cinema := _option(Outings.GO, "go:cinema")
	assert_eq(cinema["cost"], 36)
	var text := _do("go:cinema")
	assert_false(text.is_empty())
	assert_eq(state.player.money, 100000 - 36)
	assert_eq(wife.closeness, 96)
	assert_eq(state.player.stats["happiness"], 54)
	cinema = _option(Outings.GO, "go:cinema")
	assert_true(cinema["off"])
	assert_false(cinema.has("cost"))
	Outings.pick_company(state, Outings.GO, Outings.ALONE)
	assert_eq(_option(Outings.GO, "go:karaoke")["cost"], 30)


func test_the_sheet_shows_three_people_and_the_list_everybody() -> void:
	for i in 30:
		_person("friend", 20 + i)
	var last := _person("coworker", 16)
	var far := _person("sibling", 95)
	far.away = true
	var near := Outings.nearest(state, Outings.GO)
	assert_eq(near.size(), 3)
	assert_eq(near[0].closeness, 49)
	Outings.pick_company(state, Outings.GO, last.person.id)
	near = Outings.nearest(state, Outings.GO)
	assert_eq(near.size(), 3)
	assert_eq(near[0], last, "whoever came last time is there")
	var everybody := Outings.known(state, Outings.GO)
	assert_eq(everybody.size(), 32)
	assert_eq(everybody[-1], far)
	assert_eq(Outings.reason_not(far, Outings.GO), "Lives far away")
	last.person.alive = false
	assert_ne(Outings.company(state, Outings.GO), last)


func test_my_love_life_comes_first() -> void:
	var mother := _person("mother", 95)
	var best := _person("friend", 90)
	var last := _person("friend", 40)
	var secret := _person("affair", 30)
	assert_eq(Outings.company(state, Outings.GO), secret)
	var wife := _person("spouse", 20)
	_person("ex", 99)
	assert_eq(Outings.company(state, Outings.GO), wife, "in front, and picked")
	assert_null(Outings.company(state, Outings.WALK), "a walk still starts alone")
	_do("go:cinema")
	assert_false(state.leisure.company.has(Outings.GO), "I didn't pick her")
	wife.away = true
	assert_eq(Outings.known(state, Outings.GO)[-1], wife)
	assert_eq(Outings.company(state, Outings.GO), secret)
	wife.away = false
	Outings.pick_company(state, Outings.GO, last.person.id)
	assert_eq(Outings.nearest(state, Outings.GO), [wife, secret, last] as Array[Relationship])
	assert_eq(Outings.company(state, Outings.GO), last, "my pick stays")
	secret.kind = "ex"
	assert_eq(Outings.nearest(state, Outings.GO)[1], last)
	assert_eq(Outings.known(state, Outings.GO).slice(0, 1), [wife] as Array[Relationship])
	assert_gt(mother.closeness, best.closeness)


func test_my_pick_shows_even_with_a_busy_love_life() -> void:
	for i in 4:
		_person("affair", 50 + i)
	var friend := _person("friend", 40)
	Outings.pick_company(state, Outings.GO, friend.person.id)
	var near := Outings.nearest(state, Outings.GO)
	assert_eq(near.size(), 3)
	assert_eq(near[2], friend)
	var third := state.living(["affair"])[0]
	Outings.pick_company(state, Outings.GO, third.person.id)
	assert_has(Outings.nearest(state, Outings.GO), third)


func test_a_child_goes_with_somebody_and_pays_nothing() -> void:
	state.player.age = 8
	assert_false(_ids(outings.activities(state)).has(Outings.GO), "nobody to go with")
	var mother := _person("mother", 80)
	assert_has(_ids(outings.activities(state)), Outings.GO)
	Outings.pick_company(state, Outings.GO, Outings.ALONE)
	assert_eq(Outings.company(state, Outings.GO), mother)
	assert_eq(_option(Outings.GO, "go:cinema")["cost"], 0)
	assert_eq(_ids(outings.options(state, Outings.GO)), ["go:cinema", "go:museum"])
	assert_false(_ids(outings.options(state, Outings.WALK)).has("walk:rough_end"))


func test_one_walk_a_year_and_two_books() -> void:
	assert_eq(outings.walks_left(state), 1)
	assert_false(_do("walk:downtown").is_empty())
	assert_eq(state.player.stats["happiness"], 53)
	assert_true(outings.options(state, Outings.WALK).all(
			func(o: Dictionary) -> bool: return o["off"]))
	assert_false(_do("read:science").is_empty())
	assert_true(_option(Outings.LIBRARY, "read:science")["off"])
	assert_false(_option(Outings.LIBRARY, "read:jokes")["off"])
	_do("read:jokes")
	assert_eq(outings.books_left(state), 0)
	assert_true(_option(Outings.LIBRARY, "read:poetry")["off"])


func test_walks_can_find_things_meet_people_and_lose_a_wallet() -> void:
	Collecting.open(state, assets)
	var found := 0
	var met := 0
	var robbed := 0
	for i in 60:
		for hood: String in ["old_town", "suburbs", "rough_end"]:
			state.leisure.used_this_year.clear()
			state.finances.collection.pieces.clear()
			var friends := state.relations.size()
			var money := state.player.money
			_do("walk:" + hood)
			found += state.finances.collection.pieces.size()
			met += state.relations.size() - friends
			robbed += int(state.player.money < money)
	assert_between(found, 10, 70)
	assert_between(met, 12, 42)
	assert_between(robbed, 5, 35)


func test_drugs_are_only_offered_to_adults_and_never_when_switched_off() -> void:
	state.player.age = 17
	Addiction.maybe_offer(state, 1.0)
	assert_eq(state.pending_events.size(), 0)
	state.player.age = 18
	state.hidden_topics = ["drugs"]
	Addiction.maybe_offer(state, 1.0)
	assert_eq(state.pending_events.size(), 0)
	state.hidden_topics = []
	Addiction.maybe_offer(state, 1.0)
	assert_eq(state.pending_events[0]["id"], "drugs_offer_alone")
	Addiction.maybe_offer(state, 1.0, _person("friend", 60))
	assert_eq(state.pending_events[1]["id"], "drugs_offer")


func test_kid_games_show_only_when_they_fit() -> void:
	for expected: Array in [[3, []], [5, ["playground"]],
			[8, ["playground", "lemonade", "fort"]], [11, ["lemonade", "fort"]], [13, []], [30, []]]:
		state.player.age = expected[0]
		assert_eq(_ids(PlayTime.activities(state)), expected[1], "at %d" % expected[0])
	state.player.age = 8
	var brother := _person("sibling", 60, 9)
	assert_has(_ids(PlayTime.activities(state)), "hide")
	brother.away = true
	assert_does_not_have(_ids(PlayTime.activities(state)), "hide")


func test_two_afternoons_a_year_are_shared() -> void:
	state.player.age = 8
	var brother := _person("sibling", 60, 9)
	for id: String in ["hide:bush", "lemon:luxury"]:
		assert_false(_do(id).is_empty())
	assert_eq(brother.closeness, 63)
	assert_gt(state.player.money, 100000)
	assert_true(PlayTime.activities(state).all(func(a: Dictionary) -> bool: return a["off"]))
	assert_eq(_do("play:slide"), "")
	assert_true(PlayTime.options(state, "playground").all(
			func(o: Dictionary) -> bool: return o["off"]))


func test_the_fort_takes_four_years_then_my_kid_builds_one() -> void:
	state.player.age = 7
	_person("friend", 60, 8)
	for step in 4:
		assert_eq(state.leisure.fort, step)
		_do("fort:build")
		assert_true(PlayTime.options(state, "fort").all(
				func(o: Dictionary) -> bool: return o["id"] != "fort:build" or o["off"]))
		state.leisure.used_this_year.clear()
	assert_eq(_ids(PlayTime.options(state, "fort")), ["fort:meet"])
	state.player.age = 30
	var kid := _person("child", 70, 8)
	var rows := PlayTime.activities(state)
	assert_eq(_ids(rows), ["playground", "fort"])
	assert_eq(rows[0]["group_title"], "With Alex")
	assert_eq(rows[1]["note"], "like mine was")
	_do("fort:build")
	assert_eq(PlayTime.fort_steps(state), 1)
	assert_eq(state.leisure.fort, 4)
	assert_eq(kid.closeness, 75)


func test_a_parent_plays_as_a_parent() -> void:
	var mine: Array[String] = []
	for age: int in [8, 30]:
		state.player.age = age
		_person("friend" if age == 8 else "child", 70, 8)
		state.leisure.fort = 1
		state.leisure.used_this_year.clear()
		var kid := PlayTime.my_kid(state)
		if kid != null:
			state.leisure.kid_forts[str(kid.person.id)] = 1
		var texts: Array[String] = []
		for id: String in ["playground", "fort"]:
			texts.append(PlayTime.prompt(state, id))
			for option in PlayTime.options(state, id):
				texts.append(option["label"])
		texts.append(_do("fort:build"))
		texts.append(_do("fort:meet"))
		texts.append(PlayTime.prompt(state, "playground"))
		if age == 8:
			mine = texts
			continue
		assert_eq(texts.size(), mine.size())
		for text in texts:
			assert_does_not_have(mine, text, "a parent's own words")


func test_the_casino_is_for_adults_where_its_legal() -> void:
	assert_true(Casino.is_open(state))
	state.player.age = 17
	assert_false(Casino.is_open(state))
	state.player.age = 30
	state.hidden_topics = ["gambling"]
	assert_false(Casino.is_open(state))
	state.hidden_topics = []
	Addiction.ban(state, 1)
	assert_true(Casino.activities(state)[0]["off"])
	assert_false(Casino.can_bet(state, 0))


func test_three_bets_a_year_unless_its_a_problem() -> void:
	state.ailments = null
	for i in 3:
		assert_eq(Casino.bets_left(state), 3 - i)
		var money := state.player.money
		var result := Casino.play(state, "red", 1)
		assert_eq(state.player.money - money, result["net"])
		assert_eq(absi(int(result["net"])), 300)
	assert_eq(Casino.play(state, "red", 1), {})
	assert_eq(state.life_log.size(), 3)
	state.ailments = ailments
	state.health.add("gambling", 30, true)
	assert_eq(Casino.bets_left(state), -1)
	assert_eq(Casino.stake(state, 0), 1200)
	var happiness: int = state.player.stats["happiness"]
	for i in 12:
		Casino.play(state, "red", 0)
	assert_eq(state.life_log.size(), 3, "a long night isn't a long log")
	assert_lte(state.player.stats["happiness"], happiness)
	state.player.money = 100
	assert_true(Casino.walk_away(state, 0), "out of money means out of the door")


func test_a_habit_starts_at_the_table() -> void:
	var warned := false
	for i in 200:
		state.leisure.used_this_year.clear()
		var result := Casino.play(state, "red", 0)
		if not String(result["habit"]).is_empty():
			warned = true
			break
	assert_true(warned)
	assert_eq(state.health.stage_of("gambling"), Health.HABIT)


func test_card_counting() -> void:
	assert_eq(Casino.total([0, 12]), 21, "ace and king")
	assert_eq(Casino.total([0, 0, 8]), 21)
	assert_eq(Casino.total([9, 5, 0]), 17, "a hard ace")
	assert_eq(Casino.bust_chance([8, 6]), 62, "16: a six or more")
	assert_eq(Casino.bust_chance([0, 5]), 0)


func test_a_hand_is_paid_at_once_and_survives_a_reload() -> void:
	assert_true(Casino.deal(state, 2))
	assert_eq(state.player.money, 100000 - 1200)
	assert_false(Casino.can_bet(state, 0), "one hand at a time")
	var json := JSON.stringify(state.to_dict(), "", true, true)
	var copy := GameState.from_dict(JSON.parse_string(json))
	assert_eq(copy.leisure.to_dict(), state.leisure.to_dict())
	copy.outing_data = outings
	var result := Casino.stand(copy)
	assert_true(copy.leisure.hand.is_empty())
	assert_gte(Casino.total(result["dealer"]), 17)


func test_the_house_wins_in_the_long_run() -> void:
	state.ailments = null
	var back := {"blackjack": 0.0, "red": 0.0, "slots": 0.0}
	var rounds := 5000
	for game: String in back:
		for i in rounds:
			state.player.money = 100000
			state.leisure.used_this_year.clear()
			if game != "blackjack":
				Casino.play(state, game, 1)
			else:
				# As good as hit and stand get: the dealer's card decides.
				Casino.deal(state, 1)
				while not state.leisure.hand.is_empty():
					var me := Casino.total(state.leisure.hand["me"])
					var shown := Casino.total([state.leisure.hand["dealer"][0]])
					if me < 12 or (me < 17 and shown >= 7):
						Casino.hit(state)
					else:
						Casino.stand(state)
			back[game] += (state.player.money - 100000 + 300) / 300.0
		assert_between(float(back[game]) / rounds, 0.8, 0.985, game)
		state.life_log.clear()


func _person(kind: String, closeness: int, age := 30) -> Relationship:
	var c := LifeCharacter.new()
	c.first_name = "Alex"
	c.age = age
	c.id = state.take_person_id()
	return state.add_relation(Relationship.create(c, kind, closeness, 0))


func _do(option_id: String) -> String:
	return Activities.do_option(state, people, option_id)


func _option(activity_id: String, option_id: String) -> Dictionary:
	for option in Activities.options(state, activity_id):
		if option["id"] == option_id:
			return option
	return {}


func _ids(list: Array[Dictionary]) -> Array:
	return list.map(func(a: Dictionary) -> String: return a["id"])
