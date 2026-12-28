extends GutTest
## Shares: the market's year, buying and selling, and what old saves turn into.

var data: Companies
var assets: Assets
var state: GameState


func before_each() -> void:
	data = Companies.new()
	data.load_file("res://data/companies.json")
	assets = Assets.new()
	assets.load_file("res://tests/fixtures/assets.json")
	assets.companies = data
	state = GameState.new()
	state.player = LifeCharacter.new()
	state.player.age = 30
	state.player.money = 10000
	state.year = 2020
	Stocks.sync(state, assets)


# Fixed prices, so sums can be checked by hand.
func _set_price(id: String, price: float, was: float = price) -> void:
	var c: Dictionary = state.finances.stocks._companies[id]
	c["price"] = price
	c["past"] = [was, was, was, was, price]


func test_companies_data_is_valid() -> void:
	assert_eq(Companies.validate(DataLoader.load_dict("res://data/companies.json")), [] as Array[String])


func test_every_country_has_a_local_company() -> void:
	var countries := Countries.new()
	countries.load_file("res://data/countries.json")
	var file := DataLoader.load_dict("res://data/countries.json")
	var defs: Array = file["countries"]
	for c: Dictionary in defs:
		var region := data.region_of(c["id"], String(c.get("names", "")))
		assert_eq(data.local(region).size(), 1, String(c["name"]))
	assert_eq(data.region_of("ru", "slavic"), "eastern_europe")
	assert_eq(data.region_of("us", ""), "north_america")
	assert_eq(data.region_of("ht", "french"), "latin_america", "the country comes before its names")


func test_market_opens_with_five_years_and_three_stories() -> void:
	var m := state.finances.stocks
	assert_eq(m.listed(data).size(), 7)
	for id: String in m.listed(data) + [Companies.FUND]:
		assert_eq(m.past(id).size(), StockMarket.YEARS, id)
		assert_eq(m.past(id)[-1], m.price(id), id)
	assert_eq(m.news.size(), StockMarket.STORIES)


func test_market_does_not_touch_the_lifes_own_luck() -> void:
	var before := state.rng.to_dict()
	state.finances.stocks.move_year(data, 0.0, 0.0, 2021)
	assert_eq(state.rng.to_dict(), before)


func test_same_seed_same_prices_also_after_a_save() -> void:
	var m := state.finances.stocks
	var saved: Dictionary = JSON.parse_string(JSON.stringify(m.to_dict()))
	var copy := StockMarket.from_dict(saved)
	for i in 10:
		m.move_year(data, 0.0, 0.0, 2021 + i)
		copy.move_year(data, 0.0, 0.0, 2021 + i)
	assert_true(copy.to_dict() == m.to_dict(), "to the last digit")


func test_buy_costs_a_one_percent_fee() -> void:
	_set_price("blorp", 64.0)
	assert_eq(Stocks.buy_cost(state, "blorp", 12), 776)
	assert_ne(Stocks.trade(state, assets, "buy", "blorp", 12), "")
	assert_eq(state.player.money, 10000 - 776)
	assert_eq(state.finances.stocks.shares("blorp"), 12)
	assert_eq(state.finances.stocks.cost("blorp"), 768)


func test_sell_takes_the_fee_and_tax_on_the_gain_only() -> void:
	_set_price("beige", 23.0)
	state.finances.stocks.add_shares("beige", 40, 40 * 19)
	var rate := Countries.tax_rate(state)
	var quote := Stocks.sell_quote(state, "beige", 40)
	assert_eq(quote["amount"], 920)
	assert_eq(quote["gain"], 160)
	assert_eq(quote["get"], 920 - 9 - roundi(160 * rate))
	Stocks.trade(state, assets, "sell", "beige", 10)
	assert_eq(state.finances.stocks.shares("beige"), 30)
	assert_eq(state.finances.stocks.cost("beige"), 30 * 19, "what's left keeps its price")
	_set_price("beige", 10.0)
	assert_eq(Stocks.sell_quote(state, "beige", 30)["taken"], 3, "no tax on a loss")


func test_max_buy_is_all_i_can_pay_with_the_fee() -> void:
	for price: float in [1.0, 7.0, 64.0, 149.0]:
		_set_price("blorp", price)
		for money: int in [0, 1, 63, 65, 1000, 123456, 98765432]:
			state.player.money = money
			var most := Stocks.max_buy(state, assets, "blorp")
			assert_true(most == 0 or Stocks.buy_cost(state, "blorp", most) <= money,
					"%d at %d" % [money, price])
			assert_gt(Stocks.buy_cost(state, "blorp", most + 1), money, "%d at %d" % [money, price])


func test_trades_that_cannot_happen_change_nothing() -> void:
	_set_price("blorp", 64.0)
	var before := state.to_dict()
	for t: Array in [["buy", "blorp", 0], ["buy", "blorp", -5], ["buy", "blorp", 1000],
			["sell", "blorp", 1], ["buy", "noodle", 1], ["hold", "blorp", 1], ["buy", "nope", 1]]:
		assert_eq(Stocks.trade(state, assets, t[0], t[1], t[2]), "", str(t))
	state.player.age = 17
	assert_eq(Stocks.trade(state, assets, "buy", "blorp", 1), "", "too young")
	state.player.age = 30
	assert_eq(state.to_dict(), before)


func test_dividends_come_as_money() -> void:
	_set_price("drip", 40.0)
	state.finances.stocks.add_shares("drip", 100, 4000)
	Stocks.year(state, assets)
	assert_eq(state.finances.stocks.paid, {"drip": 200})
	assert_eq(state.player.money, 10200)


func test_split_doubles_shares_and_keeps_their_worth() -> void:
	var m := state.finances.stocks
	_set_price("pill", 400.0)
	m.add_shares("pill", 10, 1000)
	var happened := m.move_year(data, 0.0, 0.0, 2021)
	assert_true(happened.any(func(h: Dictionary) -> bool: return h["event"] == "split"))
	assert_eq(m.shares("pill"), 20)
	assert_eq(m.cost("pill"), 1000)
	assert_eq(m.past("pill")[-2], 200, "the line is halved too")
	assert_eq(m.past("pill")[-1], m.price("pill"))


func test_bust_takes_the_shares_and_the_company_returns() -> void:
	var m := state.finances.stocks
	var gone: Array[Dictionary] = []
	var year := 2020
	while gone.is_empty():
		year += 1
		if not m.is_trading("bagsy"):
			m._companies["bagsy"]["back"] = 0
		_set_price("bagsy", 1.0)
		m.take_shares("bagsy", m.shares("bagsy"))
		m.add_shares("bagsy", 20, 240)
		for h in m.move_year(data, 0.0, 0.0, year):
			if h["id"] == "bagsy" and h["event"] == "bust":
				gone.append(h)
	assert_eq(gone[0]["shares"], 20)
	assert_eq(gone[0]["lost"], 20)
	assert_eq(m.shares("bagsy"), 0)
	assert_does_not_have(m.listed(data), "bagsy")
	assert_eq(Stocks.company_view(state, assets, "bagsy"), {})
	assert_false(m.news.any(func(n: Dictionary) -> bool: return n["id"] == "bagsy"))
	for i in StockMarket.BUST_YEARS:
		m.move_year(data, 0.0, 0.0, year + 1 + i)
	assert_has(m.listed(data), "bagsy", "new owners")
	assert_eq(m.price("bagsy"), 18)
	assert_eq(m.change("bagsy"), 0)


func test_a_crash_hits_every_price_when_it_next_moves() -> void:
	var calm := StockMarket.from_dict(state.finances.stocks.to_dict())
	state.finances.stocks.shock = -0.3
	calm.move_year(data, 0.0, 0.0, 2021)
	state.finances.stocks.move_year(data, 0.0, 0.0, 2021)
	assert_eq(state.finances.stocks.shock, 0.0, "only once")
	for id in data.worldwide():
		assert_almost_eq(float(state.finances.stocks._companies[id]["price"]),
				float(calm._companies[id]["price"]) * 0.7, 0.01, id)


func test_event_effects_change_how_many_shares_i_hold() -> void:
	state.finances.stocks.add_shares("blorp", 40, 400)
	assert_true(state.finances.has_investments())
	var price := state.finances.stocks.price("blorp")
	Effects.apply(state, {"investments": -0.25})
	assert_eq(state.finances.stocks.shares("blorp"), 30)
	assert_eq(state.finances.stocks.price("blorp"), price)
	Effects.apply(state, {"investments": -1.0})
	assert_false(state.finances.has_investments())


func test_yearly_buying_of_the_fund() -> void:
	_set_price(Companies.FUND, 88.0)
	Stocks.set_auto(state, 500)
	Stocks.invest_yearly(state, assets)
	assert_eq(state.finances.stocks.shares(Companies.FUND), 5)
	assert_eq(state.player.money, 10000 - 444)
	state.player.money = Stocks.AUTO_FLOOR - 1
	Stocks.invest_yearly(state, assets)
	assert_eq(state.finances.stocks.shares(Companies.FUND), 5, "skips a poor year")
	Stocks.set_auto(state, 123)
	assert_eq(state.finances.stocks.auto, 500, "only the amounts offered")


func test_moving_abroad_swaps_the_local_company_but_keeps_my_shares() -> void:
	var m := state.finances.stocks
	var old := data.local(m.region)[0]
	m.add_shares(old, 5, 50)
	m.move_to(data, "oceania")
	assert_has(m.listed(data), "sheep")
	assert_does_not_have(m.listed(data), old)
	assert_eq(m.past("sheep").size(), StockMarket.YEARS)
	assert_eq(Stocks.max_buy(state, assets, old), 0)
	assert_false(bool(Stocks.company_view(state, assets, old)["can_buy"]))
	assert_ne(Stocks.trade(state, assets, "sell", old, 5), "")


func test_an_old_index_fund_becomes_shares_and_change() -> void:
	_set_price(Companies.FUND, 60.0)
	var f := state.finances
	f.investments = {"index_fund": 1000, "stocks": 700}
	f.put_in = {"index_fund": 500, "stocks": 600}
	f.last_investments = {"index_fund": 900}
	Stocks.sync(state, assets)
	assert_eq(f.stocks.shares(Companies.FUND), 16)
	assert_eq(f.stocks.cost(Companies.FUND), 480, "still remembers the gain")
	assert_eq(state.player.money, 10040)
	assert_eq(f.investments, {"stocks": 700})
	assert_false(f.last_investments.has("index_fund"))
	f.investments = {"index_fund": 59}
	Stocks.sync(state, assets)
	assert_eq(f.stocks.shares(Companies.FUND), 16, "less than one share is just money")
	assert_eq(state.player.money, 10099)


func test_a_version_14_save_opens_the_market() -> void:
	var old := state.to_dict()
	old["version"] = 14
	(old["finances"] as Dictionary).erase("stocks")
	(old["finances"] as Dictionary)["investments"] = {"index_fund": 6000}
	var loaded := GameState.from_dict(SaveIO.migrate(old))
	assert_false(loaded.finances.stocks.is_open())
	Stocks.sync(loaded, assets)
	assert_true(loaded.finances.stocks.is_open())
	assert_gt(loaded.finances.stocks.shares(Companies.FUND), 0)


func test_views_show_what_i_own() -> void:
	assert_eq(Stocks.shares_view(state, assets), {})
	_set_price("beige", 23.0, 20.0)
	state.finances.stocks.add_shares("beige", 40, 760)
	var mine := Stocks.shares_view(state, assets)
	var listed := Stocks.listed_count(state, assets)
	assert_eq(mine["total"], 920)
	assert_eq(mine["gain"], 120)
	assert_eq(mine["past"], [800, 800, 800, 800, 920])
	assert_eq(mine["ages"], [26, 27, 28, 29, 30])
	assert_eq(mine["payers"], "", "nothing paid yet")
	Stocks.year(state, assets)
	assert_string_starts_with(String(Stocks.shares_view(state, assets)["payers"]), "Beige Foods ")
	_set_price("beige", 23.0, 20.0)
	var coins := WildMarket.coins(state.finances.stocks, data).size()
	assert_eq(listed, 8 + coins)
	var sheet := Stocks.company_view(state, assets, "beige")
	assert_eq(sheet["percent"], 15)
	assert_eq(sheet["mood"], "good")
	assert_eq(sheet["bad"], "Barely notices")
	assert_string_contains(sheet["owned"], "40 shares")
	var market := Stocks.market_view(state, assets)
	assert_eq((market["moves"] as Array).size(), 8 + coins)
	assert_eq((market["sections"] as Array).size(), 4, "with crypto")
	assert_eq((market["news"] as Array).size(), 3)
