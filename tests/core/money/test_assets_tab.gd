extends GutTest
## Assets tab expansion: neighbourhoods, rental properties and tenants, insurance, car service
## plans and mods, refinancing, personal loans, grouped rows, sheets and the v14 migration.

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


func test_buy_home_asks_where_first() -> void:
	state.player.money = 200000
	var hoods := Money.options(state, assets, "buy_home")
	assert_eq(hoods.map(func(o: Dictionary) -> String: return o["id"]),
			["hood:plain", "hood:rough"])
	assert_eq(hoods[0]["open"], "buy_home@plain")
	assert_eq(hoods[1]["tone"], "bad", "risky street")
	assert_string_contains(Money.prompt(state, assets, "buy_home"), "Where should I live")
	var rough := Money.options(state, assets, "buy_home@rough")
	assert_has(rough.map(func(o: Dictionary) -> String: return o["id"]), "buy:studio:cash:rough")
	Money.do_option(state, assets, "buy:studio:cash:rough")
	assert_eq(state.home.hood, "rough")
	assert_eq(state.home.value, 60000, "half price on the rough end")


func test_second_home_becomes_a_rental() -> void:
	state.player.money = 400000
	Money.do_option(state, assets, "buy:studio:cash:plain")
	assert_string_contains(Money.prompt(state, assets, "buy_home"), "gets tenants")
	var text := Money.do_option(state, assets, "buy:studio:cash:plain")
	assert_string_contains(text, "renting out")
	assert_eq(state.properties.size(), 1)
	assert_eq(state.properties[0].tenant, "", "tenants come later")
	assert_eq(FinanceSystem.rental_income(state, assets), 0)
	state.properties[0].tenant = "Petrov"
	assert_eq(FinanceSystem.rental_income(state, assets), 9600)
	assert_eq(Estate.net_worth(state, assets), state.player.money + 240000)


func test_tenants_move_in_and_pay() -> void:
	state.player.money = 400000
	Money.do_option(state, assets, "buy:studio:cash:plain")
	Money.do_option(state, assets, "buy:studio:cash:plain")
	var system := AssetSystem.new(assets)
	for i in 20:
		if not state.properties[0].tenant.is_empty():
			break
		system.on_year(state)
	assert_ne(state.properties[0].tenant, "", "found within 20 years")
	assert_true(state.life_log.any(func(e: Dictionary) -> bool:
		return String(e["text"]).contains("New tenants moved into")))


func test_raise_rent_and_move_in() -> void:
	state.player.money = 400000
	Money.do_option(state, assets, "buy:studio:cash:plain")
	Money.do_option(state, assets, "buy:studio:cash:plain")
	var rental := state.properties[0]
	rental.tenant = "Petrov"
	var ids := _ids("sheet:prop:0")
	assert_has(ids, "raise:prop:0")
	assert_does_not_have(ids, "movein:prop:0", "I already live in a home I own")
	Money.do_option(state, assets, "raise:prop:0")
	assert_eq(rental.rent_raise, Money.RENT_RAISE)
	Money.do_option(state, assets, "sell:home")
	assert_null(state.home)
	assert_has(_ids("sheet:prop:0"), "movein:prop:0")
	Money.do_option(state, assets, "movein:prop:0")
	assert_eq(state.home, rental)
	assert_eq(rental.tenant, "")
	assert_true(state.properties.is_empty())


func test_rent_out_my_home() -> void:
	state.player.money = 200000
	Money.do_option(state, assets, "buy:studio:cash:plain")
	Money.do_option(state, assets, "rentout:home")
	assert_null(state.home)
	assert_eq(state.properties.size(), 1)
	assert_eq(FinanceSystem.living_situation(state), "couch")


func test_insurance_costs_and_breakins() -> void:
	state.player.money = 200000
	Money.do_option(state, assets, "buy:studio:cash:rough")
	state.finances.items.append("designer_watch")
	var before := FinanceSystem.yearly_expenses(state, assets)
	Money.do_option(state, assets, "insure:home")
	assert_true(state.home.insured)
	assert_eq(FinanceSystem.yearly_expenses(state, assets) - before,
			roundi(60000 * FinanceSystem.HOME_INSURANCE_SHARE * 2.0), "rough end: double premium")
	AssetSystem.new(assets).on_year(state)
	assert_has(state.finances.items, "designer_watch", "insured: nothing lost")
	Money.do_option(state, assets, "uninsure:home")
	AssetSystem.new(assets).on_year(state)
	assert_does_not_have(state.finances.items, "designer_watch", "burglars took it")


func test_car_plan_service_insurance_and_mods() -> void:
	state.player.money = 10000
	Money.do_option(state, assets, "car:used_hatchback:cash")
	var car := state.cars[0]
	Money.do_option(state, assets, "plan:car:0")
	Money.do_option(state, assets, "insure:car:0")
	assert_true(car.serviced and car.insured)
	assert_eq(FinanceSystem.ownership_cost(state, assets),
			FinanceSystem.service_plan_quote(state, car) + FinanceSystem.car_insurance_quote(state, car))
	var condition := car.condition
	AssetSystem.new(assets).on_year(state)
	assert_eq(car.condition, condition - AssetSystem.SERVICED_CAR_WEAR)
	assert_has(_ids("sheet:car:0"), "service:car:0")
	Money.do_option(state, assets, "service:car:0")
	assert_eq(car.condition, condition - AssetSystem.SERVICED_CAR_WEAR + Money.SERVICE_CONDITION)
	var value := car.value
	assert_has(_ids("sheet:car:0"), "mod@0")
	Money.do_option(state, assets, "mod:0:spoiler")
	assert_eq(car.mods, ["spoiler"] as Array[String])
	assert_eq(car.value, value, "mods don't add value")
	assert_does_not_have(_ids("sheet:car:0"), "mod@0", "no mods left")


func test_refinance_when_credit_improves() -> void:
	state.player.money = 100000
	state.finances.credit_score = 600
	Money.do_option(state, assets, "buy:studio:mortgage:plain")
	var old_rate := state.home.mortgage_rate
	assert_does_not_have(_ids("sheet:home"), "refinance:home")
	state.finances.credit_score = 800
	var option: Dictionary = Money.options(state, assets, "sheet:home").filter(
			func(o: Dictionary) -> bool: return o["id"] == "refinance:home")[0]
	assert_true(option.has("confirm"))
	var money := state.player.money
	var fee := FinanceSystem.refinance_fee(state.home)
	Money.do_option(state, assets, "refinance:home")
	assert_lt(state.home.mortgage_rate, old_rate)
	assert_eq(state.player.money, money - fee)


func test_personal_loan() -> void:
	state.player.money = 0
	state.job.salary = 80000  # the biggest loan's payments need a good income
	assert_has(Money.actions(state, assets).map(func(a: Dictionary) -> String: return a["id"]),
			"borrow")
	assert_eq(_ids("borrow"), ["borrow:0", "borrow:1", "borrow:2"])
	Money.do_option(state, assets, "borrow:1")
	assert_eq(state.player.money, 20000)
	assert_eq(state.finances.loan, 20000)
	assert_eq(state.finances.loan_years, 5)
	assert_eq(_ids("borrow"), [], "one at a time")
	assert_has(_ids("pay_debt"), "paydebt:personal:10000")
	assert_eq(FinanceSystem.loan_payments_due(state),
			FinanceSystem.annuity(20000, state.finances.loan_rate, 5))
	assert_eq(Estate.net_worth(state, assets), 0)


func test_groups_and_sheets() -> void:
	state.player.money = 300000
	Money.do_option(state, assets, "buy:studio:cash:plain")
	Money.do_option(state, assets, "buy:studio:cash:plain")
	Money.do_option(state, assets, "car:used_hatchback:cash")
	Money.do_option(state, assets, "invest:index_fund:10000")
	Money.do_option(state, assets, "item:designer_watch")
	AssetSystem.new(assets).on_year(state)
	var groups: Array = Money.summary(state, assets)["groups"]
	assert_eq(groups.map(func(g: Dictionary) -> String: return g.get("title", g.keys()[0])),
			["Home", "Properties", "Vehicles", "things", "Investments"])
	assert_eq((groups[3]["things"] as Dictionary)["own"], "1 big thing")
	var home_row: Dictionary = (groups[0]["rows"] as Array)[0]
	assert_eq(home_row["id"], "home")
	assert_string_contains(home_row["sub"], "Plain street")
	var fund_row: Dictionary = (groups[4]["rows"] as Array)[0]
	assert_eq(fund_row["id"], "inv:index_fund")
	assert_string_contains(fund_row["sub"], "Put in $10,000")
	assert_ne(fund_row["change"], "", "a year of returns")
	var sheet := Money.sheet(state, assets, "inv:index_fund")
	assert_eq((sheet["returns"] as Array).size(), 1)
	assert_eq((sheet["actions"] as Array).map(func(o: Dictionary) -> String: return o["id"]),
			["invest@index_fund", "withdraw@index_fund"])
	assert_has(_ids("withdraw@index_fund"), "withdraw:index_fund:all")
	assert_true(_ids("withdraw@index_fund").all(func(id: String) -> bool:
		return id.begins_with("withdraw:index_fund:")), "only this fund")
	var car_sheet := Money.sheet(state, assets, "car:0")
	assert_eq(car_sheet["trend"], -1, "cars lose value")
	assert_gt(int(car_sheet["condition"]), 0)
	assert_eq(Money.sheet(state, assets, "car:5"), {})


func test_save_round_trip_and_v14_migration() -> void:
	state.player.money = 400000
	Money.do_option(state, assets, "buy:studio:mortgage:plain")
	Money.do_option(state, assets, "buy:studio:cash:rough")
	state.properties[0].tenant = "Petrov"
	var back := GameState.from_dict(state.to_dict())
	assert_eq(back.properties.size(), 1)
	assert_eq(back.properties[0].tenant, "Petrov")
	assert_eq(back.properties[0].hood, "rough")
	assert_almost_eq(back.home.mortgage_rate, state.home.mortgage_rate, 0.0001)
	var d := state.to_dict()
	d.erase("properties")
	(d["home"] as Dictionary).erase("mortgage_rate")
	d["version"] = 13
	var migrated := GameState.from_dict(SaveIO.migrate(d))
	assert_true(migrated.properties.is_empty())
	assert_almost_eq(migrated.home.mortgage_rate, FinanceSystem.loan_rate(650), 0.0001)


func test_net_worth_change_waits_for_a_recorded_year() -> void:
	state.player.money = 5000
	var d := state.finances.to_dict()
	d.erase("last_net_worth")
	d.erase("knows_last_net_worth")
	state.finances = Finances.from_dict(d)  # as loaded from an old save
	assert_eq(int(Money.summary(state, assets)["change"]), 0, "no change before a year passes")
	AssetSystem.remember_values(state, assets)
	state.player.money += 300
	assert_eq(int(Money.summary(state, assets)["change"]), 300)
	var back := GameState.from_dict(state.to_dict())
	assert_eq(int(Money.summary(back, assets)["change"]), 300, "kept through a save")


func _ids(action_id: String) -> Array:
	return Money.options(state, assets, action_id).map(
			func(o: Dictionary) -> String: return o["id"])


func test_buying_and_topping_up_show_no_change_this_year() -> void:
	state.player.money = 100000
	Money.do_option(state, assets, _ids("buy_car")[0])
	Money.do_option(state, assets, "invest:index_fund:1000")
	AssetSystem.remember_values(state, assets)
	Money.do_option(state, assets, "invest:index_fund:1000")
	var groups: Array = Money.summary(state, assets)["groups"]
	for group: Dictionary in groups:
		for row: Dictionary in group["rows"]:
			if String(row["id"]).begins_with("car:"):
				assert_eq(int(row["trend"]), 0, "a car bought this year shows no change")
		if String(group["title"]) == "Investments":
			assert_false(String(group["note"]).contains("1,000"), "top-up isn't growth")
