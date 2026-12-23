extends GutTest
## A secret about a company: use it, forget it or report it, and the market police.

var assets: Assets
var state: GameState
var market: StockMarket
var session: LifeSession
var who: Relationship


func before_each() -> void:
	assets = Assets.new()
	assets.load_file("res://tests/fixtures/assets.json")
	assets.companies.load_file("res://data/companies.json")
	state = GameState.new()
	state.player.age = 30
	state.player.money = 100000
	state.year = 2020
	state.crimes = Crimes.new()
	state.crimes.load_file("res://data/crimes.json")
	session = LifeSession.new(state, EventEngine.new(), People.new(), Interactions.new(),
			Careers.new(), assets, null, state.crimes)
	market = state.finances.stocks
	for key: String in ["craze_year", "first_year"]:
		market.wild[key] = 3000
	who = Relationship.create(state.player, "friend", 80, 20)
	who = Relationship.from_dict(who.to_dict())  # a person of their own
	who.person.id = state.take_person_id()
	who.person.first_name = "Timur"
	who.person.age = 32
	state.relations.append(who)
	market.secret = {"company": "beige", "who": who.person.id, "name": "Timur", "age": 30,
			"shares": 0, "price": float(market.price("beige")), "story": 0}


func _pending() -> Dictionary:
	return {"id": "insider", "target": who.person.id, "company": "beige"}


func _year() -> void:
	state.year += 1
	state.player.age += 1
	Stocks.year(state, assets)


# A year after I bought: the market police find out, or don't.
func _result(caught: bool) -> Dictionary:
	CompanyEvents.resolve(state, assets, _pending(), 0)
	_year()
	InsiderTips.settle(state)
	var secret := market.secret
	var before := state.player.money
	for i in 200:
		market.secret = secret
		state.player.money = before
		state.player.stats["happiness"] = 50
		state.legal.case = {}
		state.legal.heat = 0
		var found := InsiderTips.result(state, assets)
		if Court.has_case(state) == caught:
			return found
	return {}


func test_a_secret_comes_from_a_close_friend_at_most_every_ten_years() -> void:
	market.secret = {}
	var ages: Array[int] = []
	for i in 400:
		if not InsiderTips.offer(state, assets).is_empty():
			ages.append(state.player.age)
			market.secret = {}
		state.player.age += 1
	assert_gt(ages.size(), 2)
	for i in range(1, ages.size()):
		assert_gte(ages[i] - ages[i - 1], InsiderTips.YEARS)
	who.closeness = 50
	market.secret_age = -100
	for i in 100:
		assert_eq(InsiderTips.offer(state, assets), {}, "not that close")


func test_the_card_calls_it_a_crime() -> void:
	var view := CompanyEvents.view(state, assets, _pending())
	assert_eq(view["text"], "“Beige Foods gets sold next week. I saw the papers.”")
	assert_string_contains(view["choices"][0]["hint"]["text"], "It's a crime, with prison if I'm caught")
	assert_eq(view["choices"][0]["hint"]["mood"], "bad")
	assert_string_ends_with(view["card"]["relation"], "whispering")


func test_i_cannot_buy_it_elsewhere_that_year() -> void:
	assert_eq(Stocks.max_buy(state, assets, "beige"), 0)
	assert_eq(Stocks.trade(state, assets, "buy", "beige", 1), "")
	assert_string_contains(Stocks.cant_buy_note(state, assets, "beige"), "too much")
	CompanyEvents.resolve(state, assets, _pending(), 1)
	assert_eq(Stocks.max_buy(state, assets, "beige"), 0, "forgetting doesn't count")
	_year()
	assert_gt(Stocks.max_buy(state, assets, "beige"), 0)


func test_forgetting_is_safe_and_reporting_ends_the_friendship() -> void:
	CompanyEvents.resolve(state, assets, _pending(), 1)
	assert_eq(who.closeness, 80)
	CompanyEvents.resolve(state, assets, _pending(), 2)
	assert_eq(who.closeness, 0)
	var price := market.price("beige")
	_year()
	assert_gte(market.price("beige"), roundi(price * 1.35), "it was true")
	CompanyEvents.pick(state, assets)
	assert_eq(state.legal.heat, 0)
	assert_eq(market.secret, {})
	assert_false(Court.has_case(state))


func test_getting_away_with_it_raises_the_heat() -> void:
	var found := _result(false)
	assert_eq(state.legal.heat, InsiderTips.HEAT)
	assert_eq(found["text"], "They were sold, just like Timur said. I acted surprised for a week.")
	var chips: Array = found["card"]["chips"]
	assert_string_starts_with(chips[0]["text"], "My 40 shares +")
	assert_eq(chips[1]["text"], "Heat +15")


func test_getting_caught_costs_the_profit_and_leads_to_court() -> void:
	var found := _result(true)
	assert_true(Court.has_case(state))
	assert_string_contains(Court.prompt(state), "charged with insider trading")
	assert_eq(found["card"]["button"], "Go to court")
	assert_eq(found["text"], "They asked why I bought 40 shares. I said I love beige.")
	assert_eq(found["happiness"], -8)
	var profit := 40 * (market.price("beige") - market.past("beige")[-2])
	var spent := market.cost("beige") + Stocks.fee(market.cost("beige"))
	assert_eq(state.player.money, 100000 - spent + market.paid_total() - profit)
	assert_eq(market.shares("beige"), 40, "the shares stay mine")
	session.notices.append({"text": "Before"})
	session.call("_tell", found)
	assert_true((session.notices[0]["card"] as Dictionary).has("court"), "before the case itself")
	Court.resolve(state, "court:guilty")
	assert_eq(state.legal.record[0]["crime"], "insider")


func test_an_open_case_makes_the_market_police_wait() -> void:
	CompanyEvents.resolve(state, assets, _pending(), 0)
	_year()
	state.legal.case = {"crime": "shoplift"}
	InsiderTips.settle(state)
	assert_eq(InsiderTips.result(state, assets), {})
	assert_true(market.secret.has("percent"), "later")
	assert_eq(state.legal.case, {"crime": "shoplift"})


func test_a_secret_survives_a_save() -> void:
	CompanyEvents.resolve(state, assets, _pending(), 0)
	var copy := StockMarket.from_dict(JSON.parse_string(JSON.stringify(market.to_dict())))
	assert_eq(copy.secret, market.secret)
	copy.move_year(assets.companies, 0.0, 0.0, 2021)
	market.move_year(assets.companies, 0.0, 0.0, 2021)
	assert_eq(copy.price("beige"), market.price("beige"))


func test_it_is_no_crime_to_pick_from_the_list() -> void:
	assert_false(state.crimes.available(state).any(
			func(def: Dictionary) -> bool: return def.get("id", "") == Crimes.INSIDER))
	assert_eq(state.crimes.sentence_range(Crimes.INSIDER), [0, 3] as Array[int])
	assert_false(state.crimes.is_violent(Crimes.INSIDER))


func test_a_split_that_year_keeps_the_profit_right() -> void:
	for caught: bool in [false, true]:
		before_each()
		(market._companies["beige"] as Dictionary).merge({"price": 120.0, "past": [120.0, 120.0], "high": 120.0}, true)
		market.secret["price"] = 120.0
		var found := _result(caught)
		assert_eq(market.shares("beige"), 80, "split in two")
		var gain := 80 * (market.price("beige") - 60)
		assert_gt(gain, 0)
		var chips: Array = found["card"]["chips"]
		assert_eq(chips[1 if caught else 0]["text"], ("Profit −%s" if caught else "My 80 shares +%s")
				% TextFormat.money(gain))


func test_a_company_with_a_secret_does_not_go_under_that_year() -> void:
	for i in 40:
		before_each()
		(market._companies["beige"] as Dictionary).merge({"price": 1.0, "high": 500.0}, true)
		market._rng = LifeRng.new(i)
		_year()
		assert_true(market.is_trading("beige"))


func test_no_secret_about_a_company_whose_story_is_about_to_end() -> void:
	market.secret = {}
	for id in market.listed(assets.companies):
		var told: Array = market.boss(id)["told"]
		while told.size() < StockMarket.PARTS:
			told.append({"year": 2020, "percent": 1})
	for i in 200:
		assert_eq(InsiderTips.offer(state, assets), {})
