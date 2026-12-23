extends GutTest
## Cards about companies: hold or sell, what if, and the milestones about shares.

var assets: Assets
var state: GameState
var market: StockMarket
var session: LifeSession


func before_each() -> void:
	assets = Assets.new()
	assets.load_file("res://tests/fixtures/assets.json")
	assets.companies.load_file("res://data/companies.json")
	state = GameState.new()
	state.player.age = 30
	state.player.money = 10000
	state.year = 2020
	session = _session(state)
	market = state.finances.stocks
	for key: String in ["craze_year", "first_year"]:  # no new ones in the way
		market.wild[key] = 3000


func _session(of: GameState) -> LifeSession:
	return LifeSession.new(of, EventEngine.new(), People.new(), Interactions.new(), Careers.new(),
			assets)


# Sets this year's price; the years before keep the price it had.
func _price(id: String, now: float) -> void:
	var c: Dictionary = market._companies[id]
	var was: float = c["price"]
	c["past"] = [was, was, was, was, now]
	c["price"] = now


# Bought at 31 at age 30, and a year has gone by.
func _own(id: String, count: int, paid: float, now: float) -> void:
	_price(id, paid)
	market._companies[id]["high"] = 1000.0
	Stocks.trade(state, assets, "buy", id, count)
	state.player.age += 1
	_price(id, now)
	if market.level(id) < 0:
		market._companies[id]["fell"] = true


func _ask() -> void:
	var found := CompanyEvents.pick(state, assets)
	assert_true(found.has("company"), str(found))
	state.pending_events.append(found)


func _ids() -> Array:
	return (session.current_event()["choices"] as Array).map(
			func(c: Dictionary) -> String: return c["id"])


func test_doubled_shares_ask_and_sell_for_the_price_on_the_button() -> void:
	_own("blorp", 12, 31.0, 64.0)
	_ask()
	var event := session.current_event()
	assert_string_starts_with(event["text"], "My 12 shares have doubled.")
	assert_eq(event["card"]["trend"], ["▲ 106%", 1])
	assert_eq(event["card"]["relation"], "since I was 30")
	assert_eq(event["card"]["line"], [31, 64])
	assert_eq(_ids(), ["keep", "half", "all"])
	var quote := Stocks.sell_quote(state, "blorp", 12)
	var money := state.player.money
	assert_eq(event["choices"][2]["hint"]["text"], "I get %s after tax" % TextFormat.money(quote["get"]))
	var result := session.choose(2)
	assert_eq(state.player.money, money + int(quote["get"]))
	assert_eq(market.shares("blorp"), 0)
	assert_eq(result["card_chips"][1]["text"], "Profit %s" % TextFormat.money(int(quote["get"]) - 372))
	assert_eq(state.life_log[-1]["text"], result["text"])
	assert_false(session.has_pending())


func test_selling_half_keeps_the_other_half() -> void:
	_own("blorp", 13, 31.0, 64.0)
	_ask()
	session.choose(1)
	assert_eq(market.shares("blorp"), 7)
	assert_eq(int(market.last_sale("blorp")["shares"]), 6)


func test_halved_shares_offer_more_only_when_i_can_pay() -> void:
	_own("bagsy", 20, 22.0, 11.0)
	_ask()
	assert_eq(session.current_event()["text"], "I lost half. Bagsy says the bag is still half full.")
	assert_eq(_ids(), ["keep", "more", "all"])
	state.player.money = 25
	assert_eq(session.current_event()["choices"][1]["label"], "Buy 2 more while it's cheap")
	state.player.money = 5
	assert_eq(_ids(), ["keep", "all"])
	state.player.money = 1000
	session.choose(1)
	assert_eq(market.shares("bagsy"), 30)
	assert_eq(state.player.money, 1000 - 111)


func test_one_share_is_spoken_of_as_one() -> void:
	_own("blorp", 1, 31.0, 64.0)
	_ask()
	assert_string_starts_with(session.current_event()["text"], "My only share has doubled.")
	assert_eq(_ids(), ["keep", "all"])
	assert_eq(session.current_event()["choices"][1]["label"], "Sell it")


func test_asks_once_for_every_doubling() -> void:
	_own("blorp", 12, 31.0, 64.0)
	_ask()
	session.choose(0)
	assert_eq(CompanyEvents.pick(state, assets), {}, "one card a year")
	state.player.age += 1
	assert_eq(CompanyEvents.pick(state, assets), {}, "nothing new")
	state.player.age += 1
	_price("blorp", 130.0)
	_ask()
	assert_string_starts_with(session.current_event()["text"], "My 12 shares are worth 4 times")


func test_the_fund_never_asks() -> void:
	_own(Companies.FUND, 5, 60.0, 200.0)
	assert_eq(CompanyEvents.pick(state, assets), {})


func test_a_waiting_card_goes_when_the_shares_do() -> void:
	_own("blorp", 12, 31.0, 64.0)
	_ask()
	session.trade("sell", "blorp", 4)
	assert_true(session.has_pending())
	assert_string_starts_with(session.current_event()["text"], "My 8 shares")
	session.trade("sell", "blorp", 8)
	assert_false(session.has_pending())


func test_no_card_in_prison() -> void:
	_own("blorp", 12, 31.0, 64.0)
	state.legal.prison_years = 3
	assert_eq(CompanyEvents.pick(state, assets), {})
	state.legal.prison_years = 0
	_ask()
	state.legal.prison_years = 3
	session = _session(state)
	assert_false(session.has_pending(), "dropped when I'm sent there with it waiting")


func test_a_waiting_card_survives_a_save() -> void:
	_own("blorp", 12, 31.0, 64.0)
	_ask()
	var text: String = session.current_event()["text"]
	var saved: Dictionary = JSON.parse_string(JSON.stringify(state.to_dict()))
	var loaded := GameState.from_dict(saved)
	assert_true(loaded.finances.stocks.to_dict() == market.to_dict())
	var again := _session(loaded)
	assert_eq(again.current_event()["text"], text)
	again.choose(2)
	assert_eq(loaded.finances.stocks.shares("blorp"), 0)


func test_what_if_i_had_kept_them() -> void:
	_own("blorp", 12, 31.0, 64.0)
	session.trade("sell", "blorp", 12)
	var got := int(market.last_sale("blorp")["get"])
	assert_eq(CompanyEvents.pick(state, assets), {}, "not in the same year")
	state.player.age += 1
	_price("blorp", 97.0)
	var found := CompanyEvents.pick(state, assets)
	assert_eq(found["text"], "Kept, they'd be worth %s now. I'm fine. This is my fine face."
			% TextFormat.money(1164))
	assert_eq(found["happiness"], -2)
	assert_eq(found["card"]["relation"], "I sold Blorp at 31")
	assert_eq(found["card"]["chips"][0]["text"], "Missed %s" % TextFormat.money(1164 - got))
	assert_eq(found["card"]["chart"]["values"], [768, 768, 768, 1164])
	state.player.age += 1
	assert_eq(CompanyEvents.pick(state, assets), {}, "only once")


func test_what_if_after_a_fall_a_split_and_a_bankruptcy() -> void:
	for how: String in ["fall", "split", "bust"]:
		before_each()
		_own("blorp", 12, 31.0, 64.0)
		session.trade("sell", "blorp", 12)
		state.player.age += 1
		if how == "split":
			_price("blorp", 400.0)
			market.move_year(assets.companies, 0.0, 0.0, 2021)
			assert_eq(int(market.last_sale("blorp")["shares"]), 24)
			market._companies["blorp"]["price"] = 14.0
		else:
			_price("blorp", 29.0)
		if how == "bust":
			market._companies["blorp"]["back"] = 2025
		var found := CompanyEvents.pick(state, assets)
		assert_eq(found["happiness"], 2, how)
		assert_string_starts_with(found["text"],
				"It went under" if how == "bust" else "It lost half", how)
		assert_eq((found["card"]["chart"]["values"] as Array)[-1], {"fall": 348, "split": 336, "bust": 0}[how], how)


func test_small_moves_and_old_sales_are_forgotten() -> void:
	_own("blorp", 12, 31.0, 64.0)
	session.trade("sell", "blorp", 12)
	state.player.age += 1
	_price("blorp", 70.0)
	assert_eq(CompanyEvents.pick(state, assets), {})
	assert_false(market.last_sale("blorp").is_empty())
	state.player.age += 1
	assert_eq(CompanyEvents.pick(state, assets), {})
	assert_true(market.last_sale("blorp").is_empty())


func test_buying_back_ends_the_wondering() -> void:
	_own("blorp", 12, 31.0, 64.0)
	session.trade("sell", "blorp", 12)
	session.trade("buy", "blorp", 1)
	assert_true(market.last_sale("blorp").is_empty())
	assert_eq(market.held_since("blorp"), 31)


func test_diamond_hands_needs_the_fall_first() -> void:
	_own("bagsy", 20, 22.0, 30.0)
	assert_eq(CompanyEvents.milestone_company(state, "diamond_hands"), "")
	_price("bagsy", 11.0)
	market._companies["bagsy"]["fell"] = true
	assert_eq(CompanyEvents.milestone_company(state, "diamond_hands"), "")
	_price("bagsy", 27.0)
	assert_eq(CompanyEvents.milestone_company(state, "diamond_hands"), "bagsy")
	session.trade("sell", "bagsy", 20)
	session.trade("buy", "bagsy", 1)
	_price("bagsy", 40.0)
	assert_eq(CompanyEvents.milestone_company(state, "diamond_hands"), "", "new shares")


func test_a_year_on_the_market_notes_a_fall() -> void:
	_own("bagsy", 20, 22.0, 22.0)
	market.shock = -0.8
	while market.shares("bagsy") > 0 and not market._companies["bagsy"]["fell"]:
		market.move_year(assets.companies, 0.0, 0.0, 2021)
		market.shock = -0.8
	assert_true(market.shares("bagsy") == 0 or bool(market._companies["bagsy"]["fell"]))


func test_bought_the_top() -> void:
	_price("pill", 46.0)
	market._companies["pill"]["high"] = 50.0
	session.trade("buy", "pill", 10)
	_price("pill", 22.0)
	assert_eq(CompanyEvents.milestone_company(state, "bought_the_top"), "", "not at the top")
	session.trade("sell", "pill", 10)
	_price("pill", 50.0)
	session.trade("buy", "pill", 10)
	_price("pill", 26.0)
	assert_eq(CompanyEvents.milestone_company(state, "bought_the_top"), "")
	_price("pill", 25.0)
	assert_eq(CompanyEvents.milestone_company(state, "bought_the_top"), "pill")


func test_a_milestone_takes_the_place_of_this_years_question() -> void:
	_own("bagsy", 20, 22.0, 11.0)
	market._companies["bagsy"]["top"] = 22.0
	_ask()
	state.log_entry("Milestone: Bought the Top (+1 PP)", "milestone")
	session.tell_milestone({"id": "bought_the_top", "name": "Bought the Top"}, "+1 Prestige Point")
	assert_false(session.has_pending())
	assert_eq(session.notices[0]["card"]["kicker"], "Bought the Top")
	assert_eq(session.notices[0]["card"]["chips"][1]["text"],
			"My 20 shares %s" % TextFormat.money(220))
	assert_eq(state.life_log.size(), 1, "only the award itself")
	state.player.age += 1
	_ask()


func test_other_milestones_get_no_card() -> void:
	session.tell_milestone({"id": "starter_home", "name": "Starter Home"}, "+2 Prestige Points")
	assert_eq(session.notices.size(), 0)


func test_a_version_15_save_fills_in_what_it_never_knew() -> void:
	_own("blorp", 12, 31.0, 64.0)
	var old: Dictionary = JSON.parse_string(JSON.stringify(state.to_dict()))
	old["version"] = 15
	var stocks: Dictionary = old["finances"]["stocks"]
	stocks.erase("card_age")
	for c: Dictionary in (stocks["companies"] as Dictionary).values():
		for key: String in ["high", "since", "top", "fell", "asked_up", "asked_down", "sold"]:
			c.erase(key)
	var loaded := GameState.from_dict(SaveIO.migrate(old))
	loaded.pending_events.append(CompanyEvents.pick(loaded, assets))
	var event := _session(loaded).current_event()
	assert_eq(event["card"]["relation"], "since I bought")
	assert_eq(event["card"]["trend"][0], "▲ 106%")
