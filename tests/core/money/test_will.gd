extends GutTest
## Who gets my money and my things, and what a piece is like in the next life.

var generator: LifeGenerator
var assets: Assets
var state: GameState
var c: Collection


func before_all() -> void:
	generator = LifeGenerator.new()
	generator.load_data("res://data/names.json", "res://data/traits.json")


func before_each() -> void:
	assets = Assets.new()
	assets.load_file("res://tests/fixtures/assets.json")
	assets.valuables.load_file()
	state = GameState.new_life(2, 2000)
	state.assets = assets
	state.year = 2060
	state.player.age = 60
	state.player.gender = "female"
	state.player.money = 100000
	Collecting.sync(state, assets)
	c = state.finances.collection


func test_the_will_names_my_family_even_when_i_am_broke() -> void:
	c.pieces.clear()
	state.relations.clear()
	for money: int in [0, -5000]:
		state.player.money = money
		state.relations.clear()
		_add("mother")
		_add("father")
		assert_string_contains(WillView.family(state, assets)["sub"], "parents")
		_add("child")
		_add("child")
		assert_string_contains(WillView.family(state, assets)["sub"], "2 children, equally")
		assert_eq(WillView.family(state, assets)["value"], "", "there's nothing to get")
		_add("spouse")
		assert_string_contains(WillView.family(state, assets)["sub"], "Half to")
		assert_eq((WillView.family(state, assets)["who"] as Array).size(), 3)


func test_without_a_will_everything_is_sold_as_before() -> void:
	var kids := [_add("child"), _add("child")]
	_own(["pond", "tiara"])
	var heirs := Estate.heirs(state, assets)
	assert_eq(Will.things(state, assets), {})
	assert_eq(heirs.size(), kids.size())
	assert_eq(int(heirs[0]["amount"]) + int(heirs[1]["amount"]), Estate.net_worth(state, assets))


func test_special_gifts_go_first_and_are_not_part_of_the_money() -> void:
	var kid := _add("child")
	var friend := _add("friend")
	_own(["pond", "tiara", "sad_clown"])
	Will.give_piece(state, assets, "pond", friend.person.id)
	Will.give_things(state, str(kid.person.id))
	Will.give_money(state, friend.person.id)
	var heirs := Estate.heirs(state, assets)
	assert_eq(_things(heirs, friend), ["pond"])
	assert_eq(_things(heirs, kid), ["tiara", "sad_clown"])
	assert_eq(_money(heirs, friend), 100000)
	assert_eq(_money(heirs, kid), 0)
	assert_eq(Will.money_mode(state), Will.Mode.ONE)
	friend.person.alive = false
	heirs = Estate.heirs(state, assets)
	assert_eq(_things(heirs, kid), ["tiara", "sad_clown", "pond"], "the dead get nothing")
	assert_eq(_money(heirs, kid), 100000)
	assert_eq(Will.total(state), 0)


func test_shared_fairly_by_worth_and_sets_stay_together() -> void:
	var kids := [_add("child"), _add("child"), _add("child")]
	_own(assets.valuables.set_of("cards"))
	_own(["pond", "sad_clown", "boxed_doll", "cookbook", "toast", "ammonite", "diver_watch"])
	Will.give_things(state, Will.FAIR)
	var things := Will.things(state, assets)
	assert_eq(things.size(), c.pieces.size())
	var sums := {}
	var dearest := 0
	var ids: Array[String] = []
	ids.assign(c.pieces.keys())
	for id in ids:
		var worth := Collecting.worth_in(state, assets, id, ids)
		sums[things[id]] = int(sums.get(things[id], 0)) + worth
		dearest = maxi(dearest, worth)
	for id in assets.valuables.set_of("cards"):
		assert_eq(things[id], things["dragon_red"])
	assert_eq(sums.size(), kids.size())
	var set_worth := 0
	for id in assets.valuables.set_of("cards"):
		set_worth += Collecting.worth_in(state, assets, id, ids)
	assert_lte(int(sums.values().max()) - int(sums.values().min()), maxi(set_worth, dearest))
	assert_eq(Will.things(state, assets), things, "the same every time")


func test_sharing_needs_children() -> void:
	_add("friend")
	_own(["pond"])
	Will.give_things(state, Will.FAIR)
	assert_eq(Will.things(state, assets), {})


func test_a_full_set_goes_as_one_gift() -> void:
	var kid := _add("child")
	_own(assets.valuables.set_of("cards"))
	Will.give_piece(state, assets, "dragon_red", kid.person.id)
	assert_eq(state.finances.gifts.size(), 5)
	Will.give_piece(state, assets, "dragon_blue", 0)
	assert_eq(state.finances.gifts.size(), 0)


func test_a_sold_piece_leaves_the_will() -> void:
	var kid := _add("child")
	_own(["pond"])
	Will.give_piece(state, assets, "pond", kid.person.id)
	Collecting.act(state, assets, "sell", "pond")
	assert_eq(state.finances.gifts, {})


func test_debts_are_paid_before_anyone_gets_a_thing() -> void:
	var kid := _add("child")
	var friend := _add("friend")
	_own(["tiara", "pond", "toast"])
	Will.give_piece(state, assets, "pond", friend.person.id)
	Will.give_things(state, str(kid.person.id))
	state.player.money = -1000
	assert_eq(Will.things(state, assets).keys(), ["pond", "toast"], "the tiara is enough")
	assert_gt(_money(Estate.heirs(state, assets), kid), 0)
	state.player.money = -10000000
	assert_eq(Will.things(state, assets), {})
	assert_eq(Estate.heirs(state, assets), [] as Array[Dictionary])


func test_shares_forget_the_dead() -> void:
	var friend := _add("friend")
	var kid := _add("child")
	Will.set_share(state, friend.person.id, 60)
	friend.person.alive = false
	assert_true(Will.set_share(state, kid.person.id, 95))
	assert_eq(state.finances.will.size(), 1)
	assert_eq(Will.money_mode(state), Will.Mode.SHARES)
	Will.give_money(state, 0)
	assert_eq(Will.money_mode(state), Will.Mode.FAMILY)


func test_the_next_life_begins_with_my_things() -> void:
	var kid := _add("child")
	kid.person.age = 30
	_own(["tiara"] + assets.valuables.set_of("cards"))
	c.pieces["tiara"] = _piece({"known": true, "how": "attic", "got": 35, "condition": 2})
	Will.give_things(state, str(kid.person.id))
	var worth := {}
	for id: String in c.pieces:
		worth[id] = Collecting.worth_of(state, assets, id)
	state.player.alive = false
	var next := generator.create_heir(state, kid.person.id)
	var now := next.finances.collection
	Collecting.sync(next, assets)
	assert_eq(next.player.money, 100000)
	assert_eq(now.pieces.size(), 6)
	for id: String in worth:
		assert_almost_eq(float(Collecting.worth_of(next, assets, id)) / int(worth[id]), 1.1, 0.02)
		assert_eq(now.stock_index(id), -1)
		assert_eq(now.lot_index(id), -1)
	assert_eq(now.stock.size(), Collecting.STOCK)
	assert_true(now.pieces["tiara"]["known"])
	assert_eq(now.left["gender"], "female")
	assert_false(now.left["seen"])
	assert_true(now.full_sets.has("cards"))
	var story := Heirlooms.story(next, assets.valuables, "tiara")
	assert_eq(story.size(), 2)
	assert_eq(story[0]["who"], "Mum")
	assert_eq(story[0]["years"], "2035–2060")
	assert_eq(story[1]["years"], "since 2060")
	assert_eq(int(Collecting.piece_view(next, assets, "tiara")["heirloom"]), 10)
	assert_eq(c.pieces["tiara"]["owners"], [], "the old life is not changed")


func test_a_family_adds_up_to_half_more() -> void:
	var owners: Array = []
	for i in 8:
		assert_almost_eq(Heirlooms.factor(_piece({"owners": owners})), minf(1.5, 1.0 + i * 0.1), 0.001)
		owners = owners + [{}]


func test_heirs_know_how_many_things_they_get() -> void:
	var kid := _add("child")
	_own(["pond", "tiara"])
	Will.give_things(state, Will.FAIR)
	var heirs := Succession.heirs(state)
	assert_eq(int(heirs[0]["things"]), 2)
	assert_eq(int(heirs[0]["inherits"]), 100000)
	assert_eq(Succession.things(state, kid.person.id).size(), 2)


func _add(kind: String) -> Relationship:
	var person := LifeCharacter.new()
	person.id = state.take_person_id()
	person.first_name = kind.capitalize()
	person.last_name = str(person.id)
	person.age = 30
	return state.add_relation(Relationship.create(person, kind, 50, 0))


func _own(ids: Array) -> void:
	for id: String in ids:
		c.pieces[id] = _piece({})


func _piece(changes: Dictionary) -> Dictionary:
	var piece := {"luck": 1.0, "guess": 1.0, "known": false,
			"condition": Collection.Condition.GOOD, "fake": false, "paid": 100, "got": 20,
			"how": "", "owners": []}
	piece.merge(changes, true)
	return piece


func _things(heirs: Array[Dictionary], r: Relationship) -> Array:
	for heir in heirs:
		if heir["id"] == r.person.id:
			return heir["things"]
	return []


func _money(heirs: Array[Dictionary], r: Relationship) -> int:
	for heir in heirs:
		if heir["id"] == r.person.id:
			return heir["amount"]
	return 0
