extends GutTest
## The flea market's box and the attic.

var assets: Assets
var state: GameState
var c: Collection


func before_each() -> void:
	assets = Assets.new()
	assets.load_file("res://tests/fixtures/assets.json")
	assets.valuables.load_file()
	state = GameState.new()
	state.player.age = 30
	state.player.money = 100000
	state.rng = LifeRng.new(5)
	Collecting.sync(state, assets)
	c = state.finances.collection


func test_a_box_a_year_with_nothing_twice() -> void:
	var fake := 0
	for i in 200:
		Collecting.year(state, assets)
		assert_eq(c.box.size(), FleaMarket.THINGS)
		var seen := {}
		for thing in c.box + c.lots + c.stock:
			assert_false(seen.has(thing["id"]), "there's only one of each")
			seen[thing["id"]] = true
		for thing in c.box:
			assert_gte(int(thing["paid"]), FleaMarket.LEAST)
			assert_ne(Valuables.find_line(assets.valuables.flea, thing["id"], "line"), "")
			fake += int(thing["fake"])
	assert_between(fake, 420, 580)


func test_the_price_does_not_tell() -> void:
	var sums := {false: 0.0, true: 0.0}
	var counts := {false: 0, true: 0}
	for i in 600:
		Collecting.year(state, assets)
		for thing in c.box:
			var def := assets.valuables.piece(thing["id"])
			sums[thing["fake"]] += int(thing["paid"]) / float(def["value"]) / c.levels(def["kind"])[-1]
			counts[thing["fake"]] += 1
	assert_almost_eq(float(sums[true]) / int(counts[true]), float(sums[false]) / int(counts[false]),
			0.006)


func test_what_goes_back_is_gone_and_one_thing_comes_home() -> void:
	var first := String(c.box[0]["id"])
	var second := c.box[1]
	assert_eq(FleaMarket.view(state, assets)["id"], first)
	FleaMarket.dig(state)
	var view := FleaMarket.view(state, assets)
	assert_eq(view["id"], second["id"])
	assert_eq(int(view["at"]), 1)
	assert_string_contains(FleaMarket.take(state, assets), "flea market")
	assert_true(c.has(second["id"]))
	assert_false(c.has(first))
	assert_eq(c.pieces[second["id"]]["fake"], second["fake"])
	assert_eq(c.pieces[second["id"]]["how"], "flea")
	assert_eq(state.player.money, 100000 - int(second["paid"]))
	assert_eq(FleaMarket.view(state, assets), {}, "one a year")
	assert_eq(FleaMarket.take(state, assets), "")


func test_putting_everything_back() -> void:
	for i in FleaMarket.THINGS:
		assert_true(FleaMarket.is_open(state))
		FleaMarket.dig(state)
	assert_false(FleaMarket.is_open(state))
	assert_true(c.pieces.is_empty())


func test_who_cannot_take_anything() -> void:
	state.player.money = 1
	assert_eq(FleaMarket.take(state, assets), "")
	state.player.age = 10
	FleaMarket.fill(state, assets)
	for thing in c.box:
		assert_true(assets.valuables.kind_of(thing["id"]).has("young"))
	state.player.age = 5
	FleaMarket.fill(state, assets)
	assert_true(c.box.is_empty())


func test_the_attic_needs_a_home_with_one_and_comes_once() -> void:
	assert_eq(_years(60), 0, "on somebody's couch")
	state.home = Home.new()
	state.home.def_id = "studio"
	assert_eq(_years(60), 0)
	state.home.def_id = "townhouse"
	assert_eq(_years(200), 1)
	assert_false(c.attic["fake"])
	assert_true(Attic.is_valid(state, c.attic["id"]))


func test_keeping_or_selling_what_the_attic_had() -> void:
	for choice in 2:
		c.attic = Collecting.find(c, "late_watch")
		var view := Attic.view(state, assets)
		assert_string_contains(view["text"], "Christmas tree")
		assert_eq((view["choices"] as Array).size(), 2)
		var money := state.player.money
		var result := Attic.resolve(state, assets, choice)
		assert_string_contains(result["text"], "attic")
		assert_eq(c.has("late_watch"), choice == 0)
		assert_eq(state.player.money > money, choice == 1)
		assert_true(c.attic.is_empty())
		c.pieces.clear()


func _years(count: int) -> int:
	var found := 0
	for i in count:
		found += int(not Attic.offer(state, assets).is_empty())
		if found > 0:
			break
	return found
