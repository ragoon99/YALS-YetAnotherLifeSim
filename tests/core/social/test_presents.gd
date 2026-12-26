extends GutTest
## Real birthday presents: how often, who gives them, what they can be, and what the piece keeps.

var state: GameState


func before_each() -> void:
	state = GameState.new_life(5, 2020)
	state.player.age = 34
	state.assets = Assets.new()
	state.assets.load_file("res://data/assets.json")
	state.assets.valuables.load_file()
	state.gift_data = Gifts.new()
	state.gift_data.load_file("res://data/gifts.json")
	Collecting.sync(state, state.assets)


func test_chance_grows_with_close_people_and_on_big_birthdays() -> void:
	assert_eq(Presents.chance(0, 34), 0.0)
	assert_almost_eq(Presents.chance(1, 34), 0.1, 0.001)
	assert_almost_eq(Presents.chance(2, 34), 0.16, 0.001)
	assert_almost_eq(Presents.chance(3, 34), 0.196, 0.001)
	assert_almost_eq(Presents.chance(5, 34), 0.2306, 0.001)
	assert_eq(Presents.chance(20, 34), Presents.chance(5, 34))
	assert_almost_eq(Presents.chance(1, 30), 0.2, 0.001)


func test_only_really_close_people_give_one() -> void:
	_add("friend", 79)
	_add("child", 95, 9)
	_add("ex", 95)
	assert_eq(Presents.givers(state).size(), 0, "not close enough, too small, or an ex")
	for i in 200:
		assert_null(Presents.maybe(state))
	var friend := _add("friend", 80)
	assert_eq(Presents.givers(state), [friend] as Array[Relationship])


func test_comes_about_every_five_years_with_three_close_people() -> void:
	for i in 3:
		_add("friend", 90)
	var c := state.finances.collection
	var came := 0
	for i in 2000:
		c.pieces.clear()
		if Presents.maybe(state) != null:
			came += 1
			assert_eq(c.pieces.size(), 1, "one a year")
	assert_between(came, 330, 460)


func test_pieces_suit_my_age_and_are_never_mine_already() -> void:
	var c := state.finances.collection
	state.player.age = 12
	for def in Presents.pool(state):
		assert_has(["cards", "toys", "sneakers"],
				state.assets.valuables.piece(def["piece"])["kind"])
	state.player.age = 40
	assert_gt(Presents.pool(state).size(), 8)
	for def in state.assets.valuables.gifts:
		c.pieces[def["piece"]] = Collecting.find(c, def["piece"])
	assert_eq(Presents.pool(state), [] as Array[Dictionary])
	_add("friend", 100)
	for i in 50:
		assert_null(Presents.maybe(state), "nothing left to give")


func test_the_piece_is_real_free_and_remembers_who_gave_it() -> void:
	var friend := _add("friend", 90)
	var def := Presents.pool(state)[0]
	var id := String(def["piece"])
	var money := state.player.money
	Presents.give(state, friend, def)
	var piece: Dictionary = state.finances.collection.pieces[id]
	assert_false(piece["fake"])
	assert_eq(state.player.money, money)
	Presents.note(state, friend)
	assert_eq(state.life_log[-1]["kind"], "present")
	assert_eq(state.life_log[-1]["art"], "valuables/" + id)
	assert_eq(int(state.life_log[-1]["person"]), friend.person.id)
	var view := Presents.view(state)
	assert_eq(view["name"], "Yonas")
	assert_eq(int(view["age"]), 34)
	assert_ne(view["says"], "")
	assert_eq(int(Collecting.piece_view(state, state.assets, id)["giver"]["age"]), 34)
	friend.person.alive = false
	assert_not_null(Presents.view(state)["person"], "also when they've died")
	state.relations.clear()
	assert_null(Presents.view(state)["person"])
	assert_eq(Presents.view(state)["name"], "Yonas", "also when I've lost touch")


func test_presents_survive_saving_and_leave_with_an_heir() -> void:
	var friend := _add("friend", 90)
	var def := Presents.pool(state)[0]
	Presents.give(state, friend, def)
	Presents.note(state, friend)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(state.to_dict()))
	var back := GameState.from_dict(saved)
	var c := back.finances.collection
	assert_eq(c.pieces[def["piece"]]["giver"], {"id": friend.person.id, "name": "Yonas"})
	assert_eq(c.present, {"id": def["piece"], "seen": false})
	assert_eq(back.life_log[-1], state.life_log[-1])
	var left := Heirlooms.pass_on(state, state.finances.collection.pieces[def["piece"]], 20)
	assert_false(left.has("giver"))
	assert_eq(left["owners"][-1]["how"], "gift")


func test_a_burglar_can_be_faster() -> void:
	Presents.give(state, _add("friend", 90), Presents.pool(state)[0])
	state.finances.collection.pieces.clear()
	assert_eq(Presents.view(state), {})


func test_small_gifts_share_a_line() -> void:
	for i in 6:
		_add("spouse", 70)
	var gifts := state.gift_data
	var seen_also := false
	for i in 40:
		var before := state.life_log.size()
		var got := gifts.birthday(state)
		if got.is_empty():
			continue
		assert_eq(state.life_log.size() - before, 1)
		seen_also = seen_also or String(state.life_log[-1]["text"]).contains(" Also ")
	assert_true(seen_also)


func _add(kind: String, closeness: int, age := 40) -> Relationship:
	var person := LifeCharacter.new()
	person.first_name = "Yonas"
	person.last_name = "Bekele"
	person.gender = "male"
	person.age = age
	person.id = state.take_person_id()
	return state.add_relation(Relationship.create(person, kind, closeness, 0))
