extends GutTest
## Copies: the odd lot, its expert, what a copy is worth, Odile, and the buyer who comes back.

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
	state.crimes = Crimes.new()
	state.crimes.load_file("res://data/crimes.json")
	Collecting.sync(state, assets)
	c = state.finances.collection


func test_at_most_one_odd_lot_a_year_and_about_half_are_copies() -> void:
	var odd := 0
	var fake := 0
	for i in 400:
		Collecting.year(state, assets)
		var here := 0
		for lot in c.lots:
			assert_true(lot["odd"] or not lot["fake"], "an ordinary lot is always real")
			here += int(lot["odd"])
			if lot["odd"]:
				fake += int(lot["fake"])
				assert_false("odile" in lot["who"], "she would know")
				assert_gte((lot["who"] as Array).size(), 1)
		assert_lt(here, 2)
		odd += here
		for offer in c.stock:
			assert_false(offer["fake"], "Odile never sells one")
	assert_between(odd, 200, 280)
	assert_between(float(fake) / odd, 0.4, 0.6)


func test_an_odd_lot_starts_cheap_and_goes_cheap_whether_real_or_not() -> void:
	var prices := {}
	for fake: bool in [false, true]:
		var sum := 0.0
		for i in 80:
			var id := _odd_lot(fake)
			assert_eq(Auction.enter(state, assets, id).size(), 1)
			assert_eq(int(c.live["start"]), int(c.lots[0]["start"]))
			Auction.stop(state, assets)
			sum += int(c.lots[0]["result"]["price"])
		prices[fake] = sum / 80.0 / 1100.0
		assert_between(float(prices[fake]), 0.35, 0.72)
	assert_almost_eq(float(prices[true]), float(prices[false]), 0.08, "the bids give nothing away")


func test_nothing_on_the_screens_gives_a_copy_away() -> void:
	var views := {}
	for fake: bool in [false, true]:
		var id := _odd_lot(fake)
		views[fake] = str([Auction.lots_view(state, assets), Copies.odd_view(state, assets, id)])
		_own_set_except("dragon_gold")
		c.pieces["dragon_gold"] = _piece({"fake": fake})
		views[fake] += str([Collecting.section_view(state, assets), Collecting.shelves(state, assets),
				Collecting.piece_view(state, assets, "dragon_gold"),
				Auction.least_view(state, assets, "dragon_gold"),
				Collecting.total(state, assets)])
	assert_eq(views[true], views[false])


func test_the_expert_looks_at_an_odd_lot() -> void:
	var id := _odd_lot(true)
	var fee := int(Copies.odd_view(state, assets, id)["fee"])
	assert_eq(fee, 165)
	assert_string_contains(Collecting.act(state, assets, "check", id), "copy")
	assert_eq(state.player.money, 1000000 - fee)
	assert_eq(Auction.enter(state, assets, id).size(), 0, "a copy is off the table")
	assert_true(Auction.lots_view(state, assets)["lots"][0]["closed"])
	assert_eq(Collecting.act(state, assets, "check", id), "", "once is enough")
	id = _odd_lot(false)
	assert_string_contains(Collecting.act(state, assets, "check", id), "real")
	assert_eq(int(Copies.checked_view(state, assets, id)["worth"]), 1100)
	assert_eq(Auction.enter(state, assets, id).size(), 1)
	_odd_lot(true)
	state.player.money = 100
	assert_eq(Collecting.act(state, assets, "check", id), "", "too dear")


func test_a_copy_i_know_is_worth_little_and_does_not_count() -> void:
	_own_set_except("dragon_gold")
	c.pieces["dragon_gold"] = _piece({"fake": true})
	assert_true(Collecting.is_full(c, assets.valuables, "cards"), "I still think so")
	assert_string_contains(Collecting.act(state, assets, "expert", "dragon_gold"), "a copy")
	assert_false(Collecting.is_full(c, assets.valuables, "cards"))
	assert_eq(Collecting.worth_of(state, assets, "dragon_gold"), 55)
	var view := Collecting.piece_view(state, assets, "dragon_gold")
	assert_true(view["copy"])
	assert_eq(int(view["sell"]), 55)
	assert_eq(int(view["as_real"]), 1100)
	assert_eq(int(view["restore"]), 0)
	assert_string_contains(Collecting.shelves(state, assets)[0]["note"], "4 of 5")
	assert_true(Collecting.expert_view(state, assets, "dragon_gold")["copy"])


func test_odile_knows_one_when_she_sees_it() -> void:
	c.pieces["pond"] = _piece({"fake": true})
	c.pieces["sad_clown"] = _piece({})
	assert_eq(Collecting.act(state, assets, "show", "sad_clown"), "")
	assert_string_contains(Collecting.act(state, assets, "sell", "pond"), "It's a copy")
	assert_true(c.has("pond"))
	assert_eq(state.player.money, 1000000)
	Collecting.act(state, assets, "sell", "pond")
	assert_false(c.has("pond"))
	assert_between(state.player.money, 1000010, 1000150)


func test_the_auction_takes_a_copy_for_a_real_one() -> void:
	for known: bool in [false, true]:
		for i in 40:
			_sell_copy(known)
			if not c.sale["home"]:
				assert_ne(c.sale["who"], "odile")
				assert_gt(int(c.sale["price"]), 300, "not five percent")
				assert_eq(c.returned["lied"], known)
				assert_eq(int(c.returned["back"]), Auction.my_share(c.sale["price"]))
				assert_true(c.is_taken("pond"))


func test_a_buyer_i_did_not_mean_to_cheat_gets_the_money_back() -> void:
	_sell_copy(false)
	var money := state.player.money
	var back := int(c.returned["back"])
	assert_eq(Copies.result(state, assets), {}, "not the same year")
	state.player.age += 1
	assert_false(Auction.can_sell(state), "first this")
	var told := Copies.result(state, assets)
	assert_string_contains(told["card"]["kicker"], "came back")
	assert_eq(state.player.money, money - back)
	assert_true(Copies.is_known(c.pieces["pond"]))
	assert_false(Court.has_case(state))
	assert_true(Auction.can_sell(state))
	assert_eq(Copies.result(state, assets), {})


func test_lying_leads_to_court_about_half_the_time() -> void:
	var caught := 0
	for i in 200:
		_sell_copy(true)
		var money := state.player.money
		var back := int(c.returned["back"])
		state.player.age += 1
		var told := Copies.result(state, assets)
		assert_false(c.has("pond"))
		assert_true(c.returned.is_empty())
		if told.is_empty():
			assert_eq(state.player.money, money)
			continue
		caught += 1
		assert_eq(state.player.money, money - back)
		assert_eq(Court.case_crime(state), Crimes.COPY)
		assert_string_contains(Court.prompt(state), "selling a copy as real")
		state.legal.case = {}
	assert_between(caught, 75, 125)


func test_the_buyer_waits_for_prison_and_other_cases() -> void:
	_sell_copy(true)
	state.player.age += 1
	state.legal.case = {"crime": "burglary"}
	assert_eq(Copies.result(state, assets), {})
	assert_false(c.returned.is_empty())
	state.legal.case = {}
	state.legal.imprison(3)
	assert_eq(Copies.result(state, assets), {})
	assert_false(c.returned.is_empty())


func test_everything_new_survives_a_save() -> void:
	var id := _odd_lot(true)
	Collecting.act(state, assets, "check", id)
	_sell_copy(true)
	c.attic = Collecting.find(c, "late_watch")
	c.attic_age = 30
	c.left = {"ids": ["sum_watch"], "gender": "female", "seen": true}
	c.pieces["sum_watch"] = _piece({"how": "heir",
			"owners": [{"name": "Vera", "gender": "female", "from": 1961, "to": 2027, "how": "attic"}]})
	FleaMarket.dig(state)
	state.pending_events.append({"id": Attic.ID, "target": 0, "piece": "late_watch"})
	# JSON keeps 15 digits, so compare from the first trip on.
	var first: Dictionary = JSON.parse_string(JSON.stringify(state.to_dict()))
	var once := GameState.from_dict(first)
	var twice := GameState.from_dict(JSON.parse_string(JSON.stringify(once.to_dict())) as Dictionary)
	assert_eq(JSON.stringify(twice.to_dict()), JSON.stringify(once.to_dict()))
	var back := once.finances.collection
	for key: String in ["returned", "box_at", "box_age", "attic_age", "left"]:
		assert_eq(JSON.stringify(back.get(key)), JSON.stringify(c.get(key)), key)
	assert_eq(back.lots[0]["asked"], "copy")
	assert_eq(back.box.size(), c.box.size())
	assert_eq(back.attic["id"], "late_watch")
	assert_eq(str(back.pieces["sum_watch"]["owners"]), str(c.pieces["sum_watch"]["owners"]))
	assert_eq(back.pieces["sum_watch"]["how"], "heir")
	assert_eq(once.pending_events, state.pending_events)


func test_a_v19_save_in_the_middle_of_a_lot() -> void:
	c.lots[0]["odd"] = false
	c.pieces["pond"] = _piece({})
	Auction.enter(state, assets, c.lots[0]["id"])
	state.finances.will = {"7": 50, "9": 25}
	var old: Dictionary = JSON.parse_string(JSON.stringify(state.to_dict()))
	old["version"] = 19
	var finances: Dictionary = old["finances"]
	finances.erase("will_things")
	finances.erase("gifts")
	var saved: Dictionary = finances["collection"]
	for key: String in ["returned", "box", "box_at", "box_age", "attic", "attic_age", "left"]:
		saved.erase(key)
	for lot: Dictionary in saved["lots"]:
		for key: String in ["odd", "asked", "how", "owners"]:
			lot.erase(key)
	var pond: Dictionary = saved["pieces"]["pond"]
	for key: String in ["how", "owners"]:
		pond.erase(key)
	var back := GameState.from_dict(SaveIO.migrate(old) as Dictionary)
	Collecting.sync(back, assets)
	var now := back.finances.collection
	assert_eq(back.finances.will, {"7": 50, "9": 25}, "my own shares")
	assert_eq(now.box.size(), FleaMarket.THINGS)
	assert_eq(now.lots.size(), Auction.LOTS)
	assert_gt(Auction.bid(back, assets, Auction.next_bid(now.live)).size(), 0)
	assert_eq((Auction.lots_view(back, assets)["lots"] as Array).size(), Auction.LOTS)


# Midas is the first lot, and odd.
func _odd_lot(fake: bool) -> String:
	c.live = {}
	c.pieces.clear()
	var lot := _piece({"id": "dragon_gold", "fake": fake, "who": ["theo", "otto", "phone"],
			"odd": true, "asked": "", "result": {}, "luck": 1.0 / c.levels("cards")[-1]})
	lot["start"] = Auction.rounded(1100 * Copies.START)
	c.lots[0] = lot
	return "dragon_gold"


func _sell_copy(known: bool) -> void:
	c.sale = {}
	c.returned = {}
	c.pieces["pond"] = _piece({"fake": true, "known": known})
	Auction.sell(state, assets, "pond", 0)


func _piece(changes: Dictionary) -> Dictionary:
	var piece := {"luck": 1.0 / c.levels("cards")[-1], "guess": 1.0, "known": false,
			"condition": Collection.Condition.GOOD, "fake": false, "paid": 100, "got": 20,
			"how": "", "owners": []}
	piece.merge(changes, true)
	return piece


func _own_set_except(id: String) -> void:
	c.pieces.clear()
	for other in assets.valuables.set_of(assets.valuables.piece(id)["kind"]):
		if other != id:
			c.pieces[other] = _piece({})
