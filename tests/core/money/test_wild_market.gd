extends GutTest
## Crypto on the market: lasting coins, risky ones that take off and vanish, and old money in it.

var assets: Assets
var state: GameState
var market: StockMarket
var session: LifeSession


func before_each() -> void:
	assets = Assets.new()
	assets.load_file("res://tests/fixtures/assets.json")
	assets.companies.load_file("res://data/companies.json")
	_start(2020)


func _start(year: int) -> void:
	var people := People.new()
	people.load_names("res://data/names.json")
	state = GameState.new()
	state.player.age = 30
	state.player.money = 100000
	state.year = year
	session = LifeSession.new(state, EventEngine.new(), people, Interactions.new(), Careers.new(), assets)
	market = state.finances.stocks


func _year() -> Array[Dictionary]:
	state.year += 1
	state.player.age += 1
	return Stocks.year(state, assets)


# A risky coin that came this year.
func _coin(id := "honk") -> void:
	for def in assets.companies.coins:
		if WildMarket.is_risky(def):
			market._companies.erase(def["id"])
	market.wild["last_coin"] = id
	market.launch(assets.companies, id, {"born": state.year, "jumped": 0, "told": 0})


func _jump(id := "honk") -> void:
	market.wild_of(id)["born"] = state.year - WildMarket.JUMP_BY
	_year()


func test_coins_join_when_they_are_invented() -> void:
	_start(1995)
	assert_eq(WildMarket.coins(market, assets.companies), [] as Array[String])
	var sections: Array = Stocks.market_view(state, assets)["sections"]
	assert_true(sections.all(
			func(s: Dictionary) -> bool: return s["title"] != "Crypto"))
	state.year = 2012
	_year()
	assert_true(market.is_trading("moon"))
	assert_false(market.is_trading("nap"))
	assert_eq(market.past("moon").size(), 1, "brand new")


func test_a_risky_coin_takes_off_and_only_then_vanishes() -> void:
	for run in 60:
		_coin(["honk", "soup", "trust"][run % 3])
		var id := WildMarket.risky_coin(market, assets.companies)
		var born := state.year
		var jump := 0
		var before := 0
		while market.is_trading(id):
			before = market.price(id)
			_year()
			if jump == 0 and market.is_trading(id):
				jump = int(market.wild_of(id)["jumped"])
				if jump > 0:
					assert_gt(market.price(id), before)
		assert_gt(jump, born + 1)
		assert_gt(state.year, jump, "at least a year to sell")
		assert_lte(state.year, jump + WildMarket.GONE_BY)
		assert_gt(int(market.wild["coin_year"]), state.year)


func test_one_risky_coin_at_a_time_and_never_the_same_twice_running() -> void:
	var seen: Array[String] = []
	for i in 80:
		_year()
		var trading := assets.companies.coins.filter(func(def: Dictionary) -> bool:
			return WildMarket.is_risky(def) and market.is_trading(def["id"]))
		assert_lt(trading.size(), 2)
		if not trading.is_empty() and (seen.is_empty() or seen[-1] != trading[0]["id"]):
			seen.append(String(trading[0]["id"]))
	assert_gt(seen.size(), 4)


func test_the_year_it_takes_off_i_get_to_sell() -> void:
	_coin()
	Stocks.trade(state, assets, "buy", "honk", 100)
	_jump()
	var pending := CompanyEvents.pick(state, assets)
	assert_eq(pending, {"id": "doubled", "target": 0, "company": "honk"})
	var view := CompanyEvents.view(state, assets, pending)
	assert_eq(view["text"], "My 100 coins are worth %s. Gerald has bought a plane."
			% TextFormat.money(market.worth("honk")))
	assert_eq(view["choices"][0]["hint"]["text"], "Gerald can leave whenever he likes")
	assert_eq((view["choices"] as Array).size(), 3)
	var money := state.player.money
	CompanyEvents.resolve(state, assets, pending, 2)
	assert_gt(state.player.money, money)
	assert_eq(market.shares("honk"), 0)


func test_the_founder_waits_when_another_card_takes_that_years_place() -> void:
	_coin()
	Stocks.trade(state, assets, "buy", "honk", 100)
	_jump()
	market.card_age = state.player.age  # a bankruptcy, say
	assert_eq(CompanyEvents.pick(state, assets), {})
	market.wild_of("honk")["jumped"] = state.year - WildMarket.GONE_BY
	market._companies["honk"]["price"] = 50.0
	_year()
	assert_true(market.is_trading("honk"))
	assert_eq(CompanyEvents.pick(state, assets)["company"], "honk")
	market.ask_again("honk")  # a milestone took the card's place
	assert_true(WildMarket.must_ask(market, "honk"))


func test_kept_coins_are_worth_nothing_once_the_founder_is_gone() -> void:
	_coin()
	Stocks.trade(state, assets, "buy", "honk", 100)
	_jump()
	CompanyEvents.pick(state, assets)
	market.wild_of("honk")["jumped"] = state.year - WildMarket.GONE_BY
	var worth := market.worth("honk")
	var gone := _year()
	assert_eq(gone, [{"id": "honk", "event": "bust", "shares": 100, "lost": worth}])
	assert_eq(market.shares("honk"), 0)
	assert_false(market.is_trading("honk"))
	state.player.stats["happiness"] = 50
	session.call("_tell_bust", gone[0])
	var card: Dictionary = session.notices[-1]["card"]
	assert_eq(card["relation"], "Worth nothing now")
	assert_eq(card["chips"][0]["text"], "My 100 coins −%s" % TextFormat.money(worth))
	assert_eq(state.player.stats["happiness"], 44)


func test_nobody_can_have_more_than_the_limit() -> void:
	_coin()
	state.player.money = 10000000
	assert_eq(Stocks.max_buy(state, assets, "honk"), 300)
	Stocks.trade(state, assets, "buy", "honk", 290)
	assert_eq(Stocks.max_buy(state, assets, "honk"), 10)
	assert_eq(Stocks.trade(state, assets, "buy", "honk", 11), "")


func test_the_leaflet_only_says_true_things_about_the_price() -> void:
	_coin()
	var first := func() -> Dictionary:
		return Stocks.company_view(state, assets, "honk")["leaflet"]["claims"][0]
	assert_eq(first.call(), {"says": "It has never gone down!", "note": "It came out this year."})
	market._companies["honk"]["past"] = [1.0, 3.0]
	market.wild_of("honk")["born"] = state.year - 1
	assert_eq(first.call(), {"says": "It has never gone down!", "note": "It's 2 years old."})
	market._companies["honk"]["past"] = [10.0, 5.0]
	assert_eq(first.call(), {"says": "It's on sale!", "note": "It fell 50%. That's not a sale."})
	market._companies["honk"]["past"] = [10.0, 5.0, 8.0]
	assert_eq(first.call()["says"], "It always comes back!")


func test_a_lasting_coin_tells_facts() -> void:
	var view := Stocks.company_view(state, assets, "nap")
	assert_eq(view["sub"], "Crypto · 6 years old")
	assert_eq(view["leaflet"], {})
	assert_eq((view["facts"] as Array).size(), 3)
	assert_true(view["can_buy"])


func test_the_calm_coin_stays_calm_and_the_wild_one_does_not_die() -> void:
	var low := 1000
	for i in 80:
		_year()
		assert_lt(absi(market.percent("nap")), 25)
		assert_true(market.is_trading("moon"))
		low = mini(low, market.price("moon"))
	assert_gt(low, 0)


func test_old_mooncoin_money_becomes_coins() -> void:
	var worth := Estate.net_worth(state, assets)
	market._companies["moon"]["price"] = 30.0
	state.finances.investments = {"crypto": 1000}
	state.finances.put_in = {"crypto": 660}
	Stocks.sync(state, assets)
	assert_eq(market.shares("moon"), 33)
	assert_eq(market.cost("moon"), 653, "the part of what I put in")
	assert_false(state.finances.investments.has("crypto"))
	assert_eq(Estate.net_worth(state, assets), worth + 1000)


func test_a_market_from_before_crypto_gets_its_coins() -> void:
	var saved: Dictionary = JSON.parse_string(JSON.stringify(market.to_dict()))
	saved.erase("wild")
	for def in assets.companies.coins:
		(saved["companies"] as Dictionary).erase(def["id"])
	state.finances.stocks = StockMarket.from_dict(saved)
	Stocks.sync(state, assets)
	assert_true(state.finances.stocks.is_trading("moon"))
	assert_true(state.finances.stocks.is_trading("nap"))
	assert_false(state.finances.stocks.wild.is_empty())


func test_a_saved_risky_coin_goes_on_the_same() -> void:
	_coin()
	_year()
	var copy := StockMarket.from_dict(JSON.parse_string(JSON.stringify(market.to_dict())))
	for i in 12:
		market.move_year(assets.companies, 0.0, 0.0, 2022 + i)
		copy.move_year(assets.companies, 0.0, 0.0, 2022 + i)
	assert_true(copy.to_dict() == market.to_dict(), "to the last digit")


func test_a_saved_life_from_version_16_keeps_its_worth() -> void:
	state.finances.investments = {"crypto": 5000}
	var worth := Estate.net_worth(state, assets)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(state.to_dict()))
	saved["version"] = 16
	var old_market: Dictionary = saved["finances"]["stocks"]
	old_market.erase("wild")
	for def in assets.companies.coins:
		(old_market["companies"] as Dictionary).erase(def["id"])
	var path := "user://test_v16.json"
	SaveIO.write_json(saved, path)
	state = SaveIO.load_state(path)
	SaveIO.delete(path)
	assert_not_null(state)
	var people := People.new()
	people.load_names("res://data/names.json")
	LifeSession.new(state, EventEngine.new(), people, Interactions.new(), Careers.new(), assets)
	assert_eq(Estate.net_worth(state, assets), worth)
	assert_gt(state.finances.stocks.shares("moon"), 0)
