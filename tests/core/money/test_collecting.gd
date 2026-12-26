extends GutTest
## Valuables: worth and guesses, the dealer, sets, cover, burglars and old saves.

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


func test_data_is_valid() -> void:
	var data := DataLoader.load_dict(Valuables.PATH)
	assert_eq(Valuables.validate(data), [] as Array[String])
	assert_eq(assets.valuables.kinds.size(), 12)
	(data["pieces"] as Array).pop_back()
	assert_eq(Valuables.validate(data).size(), 3,
			"a set of four, and a box and a present that have the fifth")


func test_opens_with_a_past_and_a_full_shop() -> void:
	assert_eq(c.levels("art").size(), Collection.YEARS)
	assert_eq(Collecting.offers(state, assets).size(), Collecting.STOCK)


func test_the_shown_range_always_holds_the_truth() -> void:
	for guess: float in [Collecting.GUESS_MIN, 1.0, Collecting.GUESS_MAX]:
		for def in assets.valuables.pieces:
			var piece := _piece({"guess": guess})
			var ends := Collecting.worth_range(
					Collecting.worth(c, assets.valuables, def["id"], piece), false)
			var truth := Collecting.true_worth(c, assets.valuables, def["id"], piece)
			assert_between(truth, float(ends[0]), float(ends[1]), def["id"])


func test_no_profit_within_a_year() -> void:
	var bad: Array[String] = []
	for def in assets.valuables.pieces:
		for guess: float in [Collecting.GUESS_MIN, 1.0, Collecting.GUESS_MAX]:
			for condition: int in Collection.Condition.values():
				for expert: bool in [true, false]:
					for restores in Collection.Condition.MINT - condition + 1:
						var id := String(def["id"])
						_own_set_except(id)
						c.stock = [_piece({"guess": guess, "condition": condition}).merged({"id": id})]
						state.player.money = 10000000
						Collecting.act(state, assets, "buy", id)
						assert(c.has(id))
						if expert:
							Collecting.act(state, assets, "expert", id)
						for i in restores:
							Collecting.act(state, assets, "restore", id)
						Collecting.act(state, assets, "sell", id)
						if state.player.money >= 10000000:
							bad.append("%s %s %d %s %d" % [id, guess, condition, expert, restores])
	assert_eq(bad, [] as Array[String])


func test_buying_and_the_expert() -> void:
	c.stock = [_piece({"guess": 1.1}).merged({"id": "toast"})]
	var price := int(Collecting.offers(state, assets)[0]["price"])
	assert_string_contains(Collecting.act(state, assets, "buy", "toast"), "Odile")
	assert_eq(state.player.money, 1000000 - price)
	assert_eq(int(c.pieces["toast"]["paid"]), price)
	assert_eq(Collecting.offers(state, assets).size(), 0)
	assert_string_contains(Collecting.row(state, assets, "toast")["value"], "–")
	Collecting.act(state, assets, "expert", "toast")
	var known := Collecting.row(state, assets, "toast")
	assert_false(String(known["value"]).contains("–"), "an exact price now")
	assert_eq(int(known["amount"]), maxi(1, roundi(
			Collecting.true_worth(c, assets.valuables, "toast", c.pieces["toast"]))))
	assert_eq(Collecting.act(state, assets, "expert", "toast"), "", "only once")


func test_cannot_buy_what_i_cannot_pay() -> void:
	c.stock = [_piece({}).merged({"id": "tiara"})]
	state.player.money = 100
	assert_eq(Collecting.act(state, assets, "buy", "tiara"), "")
	assert_gt(int(Collecting.offers(state, assets)[0]["short_by"]), 0)
	assert_eq(state.player.money, 100)
	state.player.money = 1000000
	state.legal.prison_years = 3
	assert_eq(Collecting.act(state, assets, "buy", "tiara"), "", "not from prison")


func test_children_only_get_cheap_kinds() -> void:
	state.player.age = 7
	assert_eq(Collecting.section_view(state, assets), {}, "too young")
	state.player.age = 10
	Collecting.year(state, assets)
	var offers := Collecting.offers(state, assets)
	assert_gt(offers.size(), 0)
	for offer in offers:
		assert_true(assets.valuables.kind_of(offer["id"]).has("young"), offer["id"])
		assert_lte(int(assets.valuables.piece(offer["id"])["value"]), Collecting.YOUNG_MAX_VALUE)


func test_a_full_set_is_worth_half_more_and_pleases_once() -> void:
	_own_set_except("dragon_gold")
	var apart := Collecting.total(state, assets)
	c.stock = [_piece({}).merged({"id": "dragon_gold"})]
	assert_true(Collecting.offers(state, assets)[0]["fills"])
	state.player.stats["happiness"] = 20
	Collecting.act(state, assets, "buy", "dragon_gold")
	assert_gt(int(state.player.stats["happiness"]), 20 + Collecting.SET_HAPPINESS)
	var gold := Collecting.worth_of(state, assets, "dragon_gold")
	assert_almost_eq(Collecting.total(state, assets), roundi((apart + gold) * 1.5), 5)
	assert_eq(Collecting.shelves(state, assets)[0]["title"], "The five dragons")
	Collecting.act(state, assets, "sell", "dragon_gold")
	c.stock = [_piece({}).merged({"id": "dragon_gold"})]
	state.player.stats["happiness"] = 20
	Collecting.act(state, assets, "buy", "dragon_gold")
	assert_lt(int(state.player.stats["happiness"]), 20 + Collecting.SET_HAPPINESS)


func test_shelves_show_gaps_from_three_on() -> void:
	c.pieces["dragon_red"] = _piece({})
	c.pieces["dragon_blue"] = _piece({})
	assert_eq((Collecting.shelves(state, assets)[0]["items"] as Array).size(), 2)
	c.pieces["dragon_green"] = _piece({})
	var items: Array = Collecting.shelves(state, assets)[0]["items"]
	assert_eq(items.size(), 5)
	assert_true((items[3] as Dictionary).has("missing"))


func test_playing_once_a_year() -> void:
	c.pieces["one_eyed_bear"] = _piece({})
	c.pieces["pond"] = _piece({})
	assert_eq(Collecting.act(state, assets, "play", "pond"), "", "not with a painting")
	assert_string_contains(Collecting.act(state, assets, "play", "one_eyed_bear"), "Bear")
	assert_eq(Collecting.act(state, assets, "play", "one_eyed_bear"), "")


func test_burglars_and_what_the_insurance_pays() -> void:
	c.pieces["cursed_ruby"] = _piece({"known": true})
	var amount := Collecting.worth_of(state, assets, "cursed_ruby")
	assert_gt(amount, Collecting.HOME_LIMIT)
	assert_eq(Collecting.payout(state, amount), 0, "no home of my own")
	assert_eq(Collecting.act(state, assets, "cover", "on"), "")
	state.home = Home.new()
	state.home.def_id = "studio"
	state.home.insured = true
	assert_eq(Collecting.payout(state, amount), Collecting.HOME_LIMIT)
	var bills := FinanceSystem.yearly_expenses(state, assets)
	Collecting.act(state, assets, "cover", "on")
	assert_eq(FinanceSystem.yearly_expenses(state, assets) - bills,
			Collecting.cover_quote(state, assets))
	assert_eq(Collecting.payout(state, amount), amount)
	assert_true(Collecting.steal(state, assets))
	assert_eq(state.player.money, 1000000 + amount)
	assert_eq(c.stolen["id"], "cursed_ruby")
	assert_false(c.has("cursed_ruby"))
	assert_false(Collecting.steal(state, assets), "nothing left")


func test_counts_toward_net_worth_and_goes_in_a_bankruptcy() -> void:
	var before := Estate.net_worth(state, assets)
	c.pieces["pond"] = _piece({})
	assert_eq(Estate.net_worth(state, assets) - before, Collecting.total(state, assets))
	FinanceSystem.declare_bankruptcy(state)
	assert_eq(c.pieces.size(), 0)


func test_old_shop_items_become_pieces_worth_the_same() -> void:
	state.finances.items.assign(["designer_watch", "hot_tub", "designer_watch"])
	Collecting.sync(state, assets)
	assert_eq(state.finances.items, ["hot_tub"] as Array[String])
	assert_eq(Collecting.worth_of(state, assets, "diver_watch"), 4000)
	assert_eq(state.player.money, 1004000, "the second one is paid out")
	assert_eq(int(c.pieces["diver_watch"]["paid"]), 8000)


func test_a_v17_save_moves_up_and_a_new_one_reads_back() -> void:
	c.pieces["pond"] = _piece({"guess": 0.9})
	Collecting.steal(state, assets)
	c.pieces["toast"] = _piece({})
	var text := JSON.stringify(state.to_dict())
	var parsed: Dictionary = JSON.parse_string(text)
	var back := GameState.from_dict(parsed).finances.collection
	assert_eq(back.pieces, c.pieces)
	assert_eq(back.stolen, c.stolen)
	assert_eq(back.stock.size(), c.stock.size())
	# JSON keeps 15 digits, so only the second trip is exact.
	var again: Dictionary = JSON.parse_string(JSON.stringify(back.to_dict()))
	assert_eq(JSON.stringify(Collection.from_dict(again).to_dict()), JSON.stringify(back.to_dict()))
	var old: Dictionary = JSON.parse_string(text)
	old["version"] = 17
	(old["finances"] as Dictionary).erase("collection")
	var migrated: Dictionary = SaveIO.migrate(old)
	assert_eq(int(migrated["version"]), GameState.SAVE_VERSION)
	assert_false(GameState.from_dict(migrated).finances.collection.is_open(), "opens on loading")


func test_years_do_not_disturb_the_rest_of_the_life() -> void:
	var before := str(state.rng.to_dict())
	for i in 40:
		Collecting.year(state, assets)
	assert_eq(str(state.rng.to_dict()), before)


func test_collecting_does_not_beat_the_fund() -> void:
	var fund := Companies.new()
	fund.load_file("res://data/companies.json")
	var fund_growth := float(fund.fund["growth"]) + float(fund.fund["dividend"])
	for kind in assets.valuables.kinds:
		assert_lt(float(kind["growth"]), fund_growth, kind["id"])


func _piece(changes: Dictionary) -> Dictionary:
	var piece := {"luck": 1.0, "guess": 1.0, "known": false,
			"condition": Collection.Condition.GOOD, "fake": false, "paid": 100, "got": 20,
			"how": "", "owners": []}
	piece.merge(changes, true)
	return piece


func _own_set_except(id: String) -> void:
	c.pieces.clear()
	for other in assets.valuables.set_of(assets.valuables.piece(id)["kind"]):
		if other != id:
			c.pieces[other] = _piece({})
