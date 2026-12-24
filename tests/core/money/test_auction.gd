extends GutTest
## The yearly auction: lots, prices, rivals, big jumps, selling and saving in the middle of a lot.

var assets: Assets
var state: GameState
var c: Collection


func before_each() -> void:
	assets = Assets.new()
	assets.load_file("res://tests/fixtures/assets.json")
	assets.valuables.load_file()
	state = GameState.new()
	state.player.age = 30
	state.player.money = 1000000
	state.rng = LifeRng.new(5)
	Collecting.sync(state, assets)
	c = state.finances.collection


func test_four_new_lots_a_year_from_eighteen() -> void:
	for i in 30:
		Collecting.year(state, assets)
		assert_eq(c.lots.size(), Auction.LOTS)
		var seen := {}
		for lot in c.lots:
			seen[lot["id"]] = true
			assert_eq(c.stock_index(lot["id"]), -1, "the dealer has it")
			var who: Array = lot["who"]
			assert_between(who.size(), 2, Auction.SEATS)
			assert_true("quill" in who or "odile" in who or lot["odd"], "someone who can't be bluffed")
		assert_eq(seen.size(), Auction.LOTS)
	state.player.age = 17
	Collecting.year(state, assets)
	assert_eq(c.lots.size(), 0)
	assert_false(Auction.can_bid(state))


func test_few_things_left_to_sell() -> void:
	for def: Dictionary in assets.valuables.pieces.slice(0, -2):
		c.pieces[def["id"]] = _piece({})
	c.stock.clear()
	Auction.fill(state, assets)
	assert_eq(c.lots.size(), 2)


func test_bids_go_up_by_about_a_tenth_at_any_price() -> void:
	var price := 14
	while price < 5000000:
		var next := Auction.above(price)
		assert_between(float(next - price) / price, 0.04, 0.26, str(price))
		assert_eq(Auction.below(next), price if price > 20 else Auction.below(next))
		price = next
	assert_eq(Auction.above(1000), 1100)
	assert_eq(Auction.above(1234), 1300)
	assert_eq(Auction.below(1234), 1200)
	assert_eq(Auction.above(200000), 250000 - 25000)


func test_every_bid_ends_on_my_turn_or_at_the_hammer() -> void:
	for i in 60:
		Collecting.year(state, assets)
		for lot: Dictionary in c.lots.duplicate():
			state.player.money = 1000000
			var before := state.player.money
			var steps := Auction.enter(state, assets, lot["id"])
			assert_eq(steps.size(), 1)
			var bids := 0
			while not c.live.is_empty():
				var last := int(c.live["price"])
				if last > 0:
					assert_ne(c.live["leader"], Auction.ME, "I never have to outbid myself")
				var next := Auction.next_bid(c.live)
				steps = Auction.stop(state, assets) if bids == 6 or next > state.player.money \
						else Auction.bid(state, assets, next)
				bids += 1
				for step in steps:
					assert_gte(int(step["price"]), last, "the price never drops")
					last = int(step["price"])
			assert_eq(int(steps[-1]["call"]), Auction.HAMMER)
			var result: Dictionary = c.lots[c.lot_index(lot["id"])]["result"]
			var won: bool = result["who"] == Auction.ME
			assert_eq(c.has(lot["id"]), won)
			assert_eq(state.player.money, before - (int(result["price"]) if won else 0))
			c.pieces.clear()


func test_what_cant_be_done() -> void:
	var id := _lot("moon_watch", ["quill", "plum"])
	assert_eq(Auction.bid(state, assets, 100000).size(), 0, "not in the room")
	state.player.money = int(c.lots[0]["start"]) - 1
	assert_eq(Auction.enter(state, assets, id).size(), 0, "too dear")
	state.player.money = 1000000
	assert_eq(Auction.enter(state, assets, "pond").size(), 0, "no such lot")
	Auction.enter(state, assets, id)
	assert_eq(Auction.enter(state, assets, id).size(), 0, "already in it")
	var start := int(c.live["start"])
	assert_eq(Auction.bid(state, assets, start - 1).size(), 0)
	assert_eq(Auction.bid(state, assets, 1000001).size(), 0)
	assert_eq(state.player.money, 1000000, "nothing is paid before the hammer")
	Auction.stop(state, assets)
	assert_eq(Auction.enter(state, assets, id).size(), 0, "it's gone")


func test_the_ordinary_next_bid_is_never_a_jump() -> void:
	for price in range(1, 3000):
		var live := {"price": price, "start": 1}
		assert_false(Auction.is_jump(live, Auction.next_bid(live)))
	assert_true(Auction.is_jump({"price": 1000, "start": 500}, 1250))
	assert_false(Auction.is_jump({"price": 1000, "start": 500}, 1249))


func test_a_big_jump_moves_only_those_it_should_and_once() -> void:
	var left := {"theo": 0, "phone": 0}
	for i in 100:
		var id := _lot("dragon_gold", ["theo", "odile", "phone"])
		Auction.enter(state, assets, id)
		var guess := float(c.live["guess"])
		for rival: String in c.live["who"]:
			c.live["limits"][rival] = guess * 3.0
		var steps := Auction.bid(state, assets, ceili(guess))
		assert_true(steps[0].has("slow"))
		var out: Array = steps[0]["out"]
		assert_false("odile" in out)
		for rival: String in left:
			left[rival] += int(rival in out)
		if c.live.is_empty():
			continue
		var before := out.size()
		steps = Auction.bid(state, assets, Auction.next_bid(c.live) * 2)
		assert_eq((steps[0]["out"] as Array).size(), before, "they don't fall for it twice")
	assert_between(left["theo"] as int, 70, 97)
	assert_between(left["phone"] as int, 33, 67)


func test_a_cheap_jump_scares_nobody() -> void:
	for i in 40:
		var id := _lot("dragon_gold", ["theo", "odile", "phone"])
		Auction.enter(state, assets, id)
		c.live["start"] = 10
		var steps := Auction.bid(state, assets, floori(float(c.live["guess"]) * 0.5))
		assert_true(steps[0].has("slow"))
		assert_eq(steps[0]["out"], [])


func test_the_baron_goes_higher_when_insulted() -> void:
	var id := _lot("pond", ["otto", "odile"])
	Auction.enter(state, assets, id)
	var limit := float(c.live["limits"]["otto"])
	var steps := Auction.bid(state, assets, roundi(float(c.live["guess"]) * 0.9))
	assert_true(steps[0]["insulted"])
	if not c.live.is_empty():
		assert_almost_eq(float(c.live["limits"]["otto"]), limit * Auction.OTTO_INSULTED, 0.01)


func test_nothing_is_won_for_less_than_odile_pays() -> void:
	for i in 300:
		var id := _lot(["dragon_gold", "tiara", "pond", "toast"][i % 4], ["odile"])
		state.player.money = 1000000
		Auction.enter(state, assets, id)
		while not c.live.is_empty():
			Auction.bid(state, assets, Auction.next_bid(c.live))
		assert_gte(int(c.pieces[id]["paid"]), Collecting.sell_price(state, assets, id))
		c.pieces.clear()


func test_miss_plum_waits_for_going_twice() -> void:
	var id := _lot("tiara", ["plum", "odile"])
	Auction.enter(state, assets, id)
	c.live["limits"]["odile"] = 0.0
	c.live["limits"]["plum"] = float(c.live["guess"]) * 2.0
	var steps := Auction.bid(state, assets, Auction.next_bid(c.live))
	assert_eq(steps.map(func(step: Dictionary) -> int: return step["call"]), [0, 1, 2, 0])
	assert_eq(steps[-1]["leader"], "plum")


func test_winning_the_fifth_piece_fills_the_set() -> void:
	for id: String in ["dragon_red", "dragon_blue", "dragon_green", "dragon_violet"]:
		c.pieces[id] = _piece({})
	var id := _lot("dragon_gold", ["theo", "odile"])
	assert_true(Auction.lots_view(state, assets)["lots"][0]["fills"])
	assert_string_contains(Auction.note(state, assets), "1 fills my set")
	Auction.enter(state, assets, id)
	Auction.bid(state, assets, 100000)
	assert_true(c.full_sets.has("cards"))
	assert_eq(int(c.pieces[id]["paid"]), 100000)
	assert_string_contains(Auction.log_text(state, assets, id, false), "I won this")


func test_selling_one_piece_a_year() -> void:
	c.pieces["pond"] = _piece({})
	c.pieces["tiara"] = _piece({})
	assert_true(Auction.can_sell(state))
	var steps := Auction.sell(state, assets, "pond", 0)
	assert_eq(int(steps[-1]["call"]), Auction.HAMMER)
	assert_false(c.has("pond"))
	var price := int(c.sale["price"])
	assert_eq(state.player.money, 1000000 + price - roundi(price * 0.1))
	assert_false(Auction.can_sell(state))
	assert_eq(Auction.sell(state, assets, "tiara", 0).size(), 0, "one a year")
	state.player.age += 1
	Auction.sell(state, assets, "tiara", 100000000)
	assert_true(c.has("tiara"), "it came home")
	assert_true(c.sale["home"])
	assert_eq(state.player.money, 1000000 + price - roundi(price * 0.1), "which costs nothing")
	assert_false(Auction.can_sell(state), "but was this year's turn")


func test_a_sale_never_ends_below_what_i_want_and_no_set_bonus_counts() -> void:
	var bids := {}
	for full: bool in [false, true]:
		for id: String in assets.valuables.set_of("cards"):
			if full or id == "dragon_red":
				c.pieces[id] = _piece({})
		bids[full] = Auction._open(c, assets.valuables, "dragon_red", c.pieces["dragon_red"], [])["guess"]
	assert_eq(bids[true], bids[false])
	var sold := 0
	for i in 60:
		c.pieces["pond"] = _piece({})
		c.sale = {}
		var least := Auction.least_view(state, assets, "pond")
		assert_lt(int(least["fair"]), int(least["mine"]) + 1)
		assert_lt(int(least["mine"]), int(least["proud"]) + 1)
		Auction.sell(state, assets, "pond", least["proud"])
		if not c.sale["home"]:
			sold += 1
			assert_gte(int(c.sale["price"]), int(least["proud"]))
	assert_between(sold, 15, 45, "a proud price is about even")


func test_a_saved_lot_goes_on_exactly_as_it_would_have() -> void:
	var id := _lot("dragon_gold", ["theo", "odile", "phone"])
	Auction.enter(state, assets, id)
	c.live["limits"]["odile"] = float(c.live["guess"]) * 2.0
	Auction.bid(state, assets, Auction.next_bid(c.live))
	assert_false(c.live.is_empty())
	# JSON keeps 15 digits, so compare from the first trip on.
	var first: Dictionary = JSON.parse_string(JSON.stringify(c.to_dict()))
	c = Collection.from_dict(first)
	state.finances.collection = c
	var saved: Dictionary = JSON.parse_string(JSON.stringify(c.to_dict()))
	var amount := Auction.next_bid(c.live)
	var here := Auction.bid(state, assets, amount)
	state.finances.collection = Collection.from_dict(saved)
	assert_eq(JSON.stringify(Auction.bid(state, assets, amount)), JSON.stringify(here))


func test_a_v18_save_gets_its_lots() -> void:
	c.pieces["pond"] = _piece({})
	var old: Dictionary = JSON.parse_string(JSON.stringify(state.to_dict()))
	old["version"] = 18
	var saved: Dictionary = old["finances"]["collection"]
	for key: String in ["lots", "lots_age", "live", "sale"]:
		saved.erase(key)
	var migrated: Dictionary = SaveIO.migrate(old)
	assert_eq(int(migrated["version"]), GameState.SAVE_VERSION)
	var back := GameState.from_dict(migrated)
	assert_eq(back.finances.collection.lots.size(), 0)
	Collecting.sync(back, assets)
	assert_eq(back.finances.collection.lots.size(), Auction.LOTS)
	assert_true(back.finances.collection.has("pond"))


func test_a_new_year_clears_what_was_left() -> void:
	Auction.enter(state, assets, c.lots[0]["id"])
	Collecting.year(state, assets)
	assert_true(c.live.is_empty())
	assert_eq(state.player.money, 1000000)
	for lot in c.lots:
		assert_eq(lot["result"], {})


func test_auctions_do_not_disturb_the_rest_of_the_life() -> void:
	var before := str(state.rng.to_dict())
	Auction.enter(state, assets, c.lots[0]["id"])
	Auction.bid(state, assets, Auction.next_bid(c.live) * 2)
	Auction.stop(state, assets)
	assert_eq(str(state.rng.to_dict()), before)


# Puts this up as the only lot.
func _lot(id: String, who: Array) -> String:
	c.pieces.erase(id)
	c.lots.clear()
	c.live = {}
	Auction._add_lot(c, assets.valuables, id, [] as Array[String])
	c.lots[0]["who"] = who
	return id


func _piece(changes: Dictionary) -> Dictionary:
	var piece := {"luck": 1.0, "guess": 1.0, "known": false,
			"condition": Collection.Condition.GOOD, "fake": false, "paid": 100, "got": 20,
			"how": "", "owners": []}
	piece.merge(changes, true)
	return piece
