extends GutTest
## Buying screens (Shop.view): items out of reach, Cash / Loan modes, neighbourhoods and funds.

var assets: Assets
var state: GameState


func before_all() -> void:
	assets = Assets.new()
	assets.load_file("res://tests/fixtures/assets.json")


func before_each() -> void:
	state = GameState.new_life(6, 2000)
	state.assets = assets
	state.player.age = 30
	state.job = Job.new()
	state.job.career_id = "clerk"
	state.job.salary = 60000


func test_car_lot_lists_cars_out_of_reach_with_what_is_missing() -> void:
	state.player.money = 10000
	var shop := Shop.view(state, assets, "buy_car")
	var cash: Array = shop["modes"][0]["items"]
	assert_eq(cash.map(func(i: Dictionary) -> String: return i["thing"]),
			["used_hatchback", "used_sedan", "new_hatchback", "sports_car"], "cheapest first")
	assert_eq(cash[0]["id"], "car:used_hatchback:cash")
	assert_eq(cash[0]["short"], "")
	assert_eq(cash[1]["id"], "", "can't pick one I can't afford")
	assert_eq(cash[1]["short"], TextFormat.money(5000) + " to go")
	assert_almost_eq(float(cash[1]["progress"]), 10000.0 / 15000.0, 0.001)
	assert_eq(int(shop["bank"]), 10000)


func test_every_offered_option_is_on_the_screen() -> void:
	state.player.money = 30000
	for action: String in ["buy_car", "buy_item", "buy_home@plain"]:
		var shown := {}
		for mode: Dictionary in Shop.view(state, assets, action)["modes"]:
			for item: Dictionary in mode["items"]:
				shown[item["id"]] = true
		for o in Money.options(state, assets, action):
			assert_true(shown.has(o["id"]), "%s missing from %s" % [o["id"], action])


func test_loan_mode_shows_the_down_payment_and_skips_what_the_bank_refuses() -> void:
	state.player.money = 3000
	var loan: Array = Shop.view(state, assets, "buy_car")["modes"][1]["items"]
	var first: Dictionary = loan[0]
	assert_string_contains(String(first["note"]), "down, then")
	state.finances.credit_score = 300  # no bank lends
	loan = Shop.view(state, assets, "buy_car")["modes"][1]["items"]
	for item: Dictionary in loan:
		assert_eq(item["id"], "")
		assert_ne(item["short"], "", "only listed when cash is what's missing")


func test_first_mode_is_the_first_with_something_to_pick() -> void:
	state.player.money = 1000
	var shop := Shop.view(state, assets, "buy_car")
	assert_eq(Shop.first_mode(shop), 1, "can't pay cash for any, but a loan works")
	state.player.money = 100000
	assert_eq(Shop.first_mode(Shop.view(state, assets, "buy_car")), 0)


func test_items_show_happiness_and_hide_owned_ones() -> void:
	state.player.money = 10000
	var items: Array = Shop.view(state, assets, "buy_item")["modes"][0]["items"]
	assert_eq(items[0]["thing"], "designer_watch")
	assert_true((items[0]["chips"] as Array).any(
			func(c: Dictionary) -> bool: return c["kind"] == "happy"))
	Money.do_option(state, assets, items[0]["id"])
	items = Shop.view(state, assets, "buy_item")["modes"][0]["items"]
	assert_false(items.any(func(i: Dictionary) -> bool: return i["thing"] == "designer_watch"))


func test_hoods_open_their_homes_and_mark_risky_streets() -> void:
	state.player.money = 200000
	var hoods: Array = Shop.view(state, assets, "buy_home")["items"]
	assert_eq(hoods.size(), 2)
	assert_eq(hoods[0]["open"], "buy_home@plain")
	assert_eq(hoods[0]["price_chip"], "Normal prices")
	assert_eq(hoods[1]["price_chip"], "Homes −50%")
	assert_true(hoods[1]["risky"])
	assert_true(Shop.has_view("buy_home@rough"))
	assert_eq(Shop.view(state, assets, "buy_home@rough")["title"], assets.name_of("hoods", "rough"))


func test_funds_rate_risk_and_offer_amounts() -> void:
	state.player.money = 15000
	var funds: Array = Shop.view(state, assets, "invest")["items"]
	assert_eq(funds.map(func(f: Dictionary) -> int: return f["risk"]), [1, 2, 3])
	var ids: Array = (funds[0]["amounts"] as Array).map(func(a: Dictionary) -> String: return a["id"])
	assert_eq(ids, ["invest:index_fund:1000", "invest:index_fund:10000", "invest:index_fund:all"])
	state.player.money = 0
	funds = Shop.view(state, assets, "invest")["items"]
	assert_true((funds[0]["amounts"] as Array).is_empty(), "nothing to put in")
	assert_string_contains(String(Shop.view(state, assets, "invest")["lede"]), "cash")
