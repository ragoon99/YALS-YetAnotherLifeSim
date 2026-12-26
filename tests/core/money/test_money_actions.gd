extends GutTest
## Money tab: which actions and options show up, what they do, and the LifeSession wrappers.

var assets: Assets
var careers: Careers
var state: GameState


func before_all() -> void:
	assets = Assets.new()
	assets.load_file("res://tests/fixtures/assets.json")
	careers = Careers.new()
	careers.load_files("res://tests/fixtures/careers.json", "res://tests/fixtures/majors.json")


func before_each() -> void:
	state = GameState.new_life(6, 2000)
	state.assets = assets
	state.player.age = 24


func test_launch_years_hide_newer_assets() -> void:
	var real := Assets.new()
	real.load_file("res://data/assets.json")
	state.assets = real
	state.player.money = 1000000
	state.year = 1990
	assert_false(_offered(real, "buy_car").contains("smug_electric"))
	assert_false(_offered(real, "buy_item").contains("gaming_rig"))
	assert_false(_offered(real, "invest").contains("stocks"), "closed to new money")
	state.year = 2020
	assert_false(_offered(real, "invest").contains("crypto"), "it's on the market now")
	assert_true(_offered(real, "buy_car").contains("smug_electric"))
	assert_true(_offered(real, "buy_item").contains("gaming_rig"))


func test_minors_have_no_actions() -> void:
	state.player.age = 17
	state.player.money = 100000
	assert_eq(_action_ids(), [])
	assert_eq(_option_ids("vacation"), [])


func test_says_why_there_is_nothing_to_do() -> void:
	assert_eq(Money.summary(state, assets)["closed"], "")
	state.legal.imprison(3)
	assert_eq(_action_ids(), [])
	assert_string_contains(Money.summary(state, assets)["closed"], "No banks in here")
	state.legal.release()
	state.player.age = 17
	assert_eq(Money.summary(state, assets)["closed"], "Money stuff starts at 18.")


func test_broke_adult_actions() -> void:
	assert_eq(_action_ids(), ["rent_home", "buy_home", "buy_car", "vacation"])
	_add("mother")
	assert_has(_action_ids(), "write_will")


func test_actions_with_cash_and_assets() -> void:
	state.player.money = 10000
	assert_eq(_action_ids(), ["rent_home", "buy_home", "buy_car", "invest", "vacation"])


func test_rent_options_over_budget_are_greyed_out() -> void:
	state.player.money = 10000
	assert_eq(_option_ids("rent_home").size(), assets.homes.size())
	assert_eq(_within_reach("rent_home"), ["rent:studio"])
	_give_job(50000)  # budget 10000 + 40000
	assert_eq(_within_reach("rent_home").size(), 6)
	state.player.money = 0
	state.job = null
	assert_eq(_within_reach("rent_home"), [])
	assert_string_contains(Money.prompt(state, assets, "rent_home"), "fits my budget")
	assert_string_contains(Money.do_option(state, assets, "rent:studio"), "landlord")
	assert_null(state.home, "no lease")


func test_rent_then_move_back_with_parents() -> void:
	_add("mother")
	state.player.money = 20000
	var text := Money.do_option(state, assets, "rent:studio")
	assert_string_contains(text, "Studio apartment")
	assert_true(state.home.rented)
	assert_eq(_action_ids().slice(0, 3), ["rent_home", "buy_home", "stop_renting"])
	assert_false(_option_ids("rent_home").has("rent:studio"), "already renting it")
	assert_eq(Money.options(state, assets, "stop_renting")[0]["label"],
			"Move back in with my parents")
	text = Money.do_option(state, assets, "stop_renting")
	assert_string_contains(text, "parents")
	assert_null(state.home)
	assert_eq(FinanceSystem.living_situation(state), "parents")


func test_stop_renting_without_parents_means_couch() -> void:
	state.player.money = 20000
	Money.do_option(state, assets, "rent:studio")
	assert_string_contains(Money.do_option(state, assets, "stop_renting"), "couches")
	assert_eq(FinanceSystem.living_situation(state), "couch")


func test_buy_home_options() -> void:
	_give_job(30000)
	state.player.money = 24000
	assert_eq(_option_ids("buy_home@plain"), ["buy:studio:mortgage:plain"])
	state.player.money = 130000
	assert_has(_option_ids("buy_home@plain"), "buy:studio:cash:plain")
	state.finances.credit_score = 500
	assert_eq(_option_ids("buy_home@plain"), ["buy:studio:cash:plain"])
	state.player.money = 0
	assert_string_contains(Money.prompt(state, assets, "buy_home"), "credit score of 500")


func test_buy_home_follows_market_price() -> void:
	state.finances.market["housing"] = 1500
	state.player.money = 180000
	Money.do_option(state, assets, "buy:studio:cash:plain")
	assert_eq(state.home.value, 180000)
	assert_eq(state.player.money, 0)


func test_buy_with_mortgage_then_sell() -> void:
	_give_job(30000)
	state.player.money = 30000
	var text := Money.do_option(state, assets, "buy:studio:mortgage:plain")
	assert_string_contains(text, "mortgage")
	assert_eq(state.player.money, 6000)
	assert_eq(state.home.mortgage, 96000)
	assert_eq(state.home.mortgage_years, 30)
	assert_almost_eq(state.home.mortgage_rate, FinanceSystem.loan_rate(650), 0.0001, "fixed")
	assert_eq(state.home.hood, "plain")
	assert_does_not_have(_action_ids(), "rent_home")
	assert_does_not_have(_option_ids("sheet:home"), "renovate:home", "brand new")
	state.home.value = 130000
	Money.do_option(state, assets, "sell:home")
	assert_null(state.home)
	assert_eq(state.player.money, 6000 + 34000)


func test_renovate() -> void:
	state.player.money = 120000
	Money.do_option(state, assets, "buy:studio:cash:plain")
	state.home.condition = 70
	state.home.value = Home.market_value(120000, 1000, 70)
	assert_eq(Money.renovation_cost(state), 10560)
	assert_eq(_option_ids("renovate"), [], "can't afford it")
	assert_does_not_have(_option_ids("sheet:home"), "renovate:home")
	state.player.money = 20000
	Money.do_option(state, assets, "renovate:home")
	assert_eq(state.home.condition, 100)
	assert_eq(state.home.value, 120000)
	assert_eq(state.player.money, 20000 - 10560)


func test_buy_car_cash_and_loan() -> void:
	state.player.money = 6000
	assert_eq(_option_ids("buy_car"), ["car:used_hatchback:cash", "car:used_hatchback:loan",
			"car:new_hatchback:loan", "car:used_sedan:loan"])
	var happiness := state.player.get_stat("happiness")
	Money.do_option(state, assets, "car:new_hatchback:loan")
	var car := state.cars[0]
	assert_eq(car.loan, 16200)
	assert_eq(car.loan_years, 5)
	assert_eq(car.condition, 100)
	assert_eq(state.player.money, 4200)
	assert_eq(state.player.get_stat("happiness"), happiness + 3)
	Money.do_option(state, assets, "car:used_hatchback:loan")
	assert_eq(state.cars[1].condition, Money.USED_CAR_CONDITION)
	assert_eq(Money.best_car(state, assets), car, "same tier, higher value")
	state.finances.bankrupt_years = 3
	assert_false(_option_ids("buy_car").any(func(id: String) -> bool: return id.ends_with(":loan")))


func test_sell_car() -> void:
	state.player.money = 6000
	Money.do_option(state, assets, "car:used_hatchback:cash")
	state.cars[0].value = 5000
	assert_eq(_option_ids("sell_car"), ["sellcar:0"])
	Money.do_option(state, assets, "sellcar:0")
	assert_true(state.cars.is_empty())
	assert_eq(state.player.money, 5000)


func test_invest_and_withdraw() -> void:
	state.player.money = 15000
	var ids := _option_ids("invest")
	assert_eq(ids.slice(0, 3), [
		"invest:index_fund:1000",
		"invest:index_fund:10000",
		"invest:index_fund:all",
	])
	assert_eq(ids.size(), 9)
	Money.do_option(state, assets, "invest:index_fund:10000")
	Money.do_option(state, assets, "invest:crypto:all")
	assert_eq(state.player.money, 0)
	assert_eq(state.finances.investments, {"index_fund": 10000, "crypto": 5000})
	assert_eq(_option_ids("withdraw"), ["withdraw:crypto:1000", "withdraw:crypto:all",
			"withdraw:index_fund:1000", "withdraw:index_fund:all"])
	Money.do_option(state, assets, "withdraw:crypto:all")
	assert_eq(state.finances.investments, {"index_fund": 10000})
	assert_eq(state.player.money, 5000)


func test_items_and_vacations() -> void:
	state.player.money = 9000
	assert_eq(_option_ids("buy_item"), ["item:designer_watch"])
	assert_gt(_option_ids("vacation").size(), 1)
	assert_eq(_within_reach("vacation"), ["vac:camping"])
	assert_string_contains(Money.do_option(state, assets, "vac:" + _too_dear()), "can't afford")
	assert_eq(state.player.money, 9000, "and it costs nothing")
	var happiness := state.player.get_stat("happiness")
	Money.do_option(state, assets, "item:designer_watch")
	assert_eq(state.finances.items, ["designer_watch"] as Array[String])
	assert_eq(_option_ids("buy_item"), [], "already owned")
	Money.do_option(state, assets, "vac:camping")
	assert_eq(state.player.money, 400)
	assert_eq(state.player.get_stat("happiness"), happiness + 10)
	Money.do_option(state, assets, "sellitem:designer_watch")
	assert_true(state.finances.items.is_empty())
	assert_eq(state.player.money, 4400)


func test_pay_debt() -> void:
	state.debt = 12000
	state.player.money = 15000
	assert_has(_action_ids(), "pay_debt")
	assert_eq(_option_ids("pay_debt"), [
		"paydebt:student:1000",
		"paydebt:student:10000",
		"paydebt:student:all",
	])
	Money.do_option(state, assets, "paydebt:student:10000")
	assert_eq(state.debt, 2000)
	Money.do_option(state, assets, "car:used_hatchback:loan")
	assert_does_not_have(_option_ids("pay_debt"), "paydebt:car0:all", "can't afford it all")
	state.player.money = 10000
	Money.do_option(state, assets, "paydebt:car0:all")
	assert_eq(state.cars[0].loan, 0)
	assert_eq(state.cars[0].loan_years, 0)
	assert_eq(state.player.money, 10000 - 5400)


func test_unavailable_option_is_rejected() -> void:
	assert_eq(Money.do_option(state, assets, "buy:mansion:cash:plain"), "")
	assert_push_error("isn't available")
	assert_eq(Money.do_option(state, assets, "nonsense"), "")
	assert_push_error("isn't available")


func test_summary() -> void:
	state.player.money = 20000
	state.debt = 500
	_add("mother")
	Money.do_option(state, assets, "car:used_hatchback:cash")
	Money.do_option(state, assets, "invest:stocks:1000")
	var summary := Money.summary(state, assets)
	assert_eq(summary["net_worth"], 13000 + 6000 + 1000 - 500)
	var text := "\n".join(summary["lines"])
	assert_string_contains(text, "Cash: $13,000")
	assert_string_contains(text, "Living with my parents")
	assert_string_contains(text, "Used hatchback")
	assert_string_contains(text, "Stocks, $1,000")
	assert_string_contains(text, "Student debt: $500")
	assert_string_contains(text, "Credit score: 650")


func test_session_wrappers() -> void:
	var session := LifeSession.new(state, EventEngine.new(), People.new(), Interactions.new(),
			careers, assets)
	assert_eq(state.assets, assets)
	state.player.money = 1000
	var action_ids := session.money_actions().map(func(a: Dictionary) -> String: return a["id"])
	assert_has(action_ids, "vacation")
	assert_eq(_within_reach("vacation"), ["vac:camping"])
	assert_ne(session.money_prompt("vacation"), "")
	var log_size := state.life_log.size()
	var text := session.do_money_option("vac:camping")
	assert_eq(state.life_log.size(), log_size + 1)
	assert_eq(state.life_log[-1]["text"], text)
	assert_eq(session.net_worth(), 400)
	assert_eq(session.money_summary()["net_worth"], 400)


func _add(kind: String) -> Relationship:
	var c := LifeCharacter.new()
	c.id = state.take_person_id()
	c.first_name = kind.capitalize()
	return state.add_relation(Relationship.create(c, kind, 50, 0))


func _give_job(salary: int) -> void:
	state.job = Job.new()
	state.job.career_id = "clerk"
	state.job.salary = salary


func _action_ids() -> Array:
	return Money.actions(state, assets).map(func(a: Dictionary) -> String: return a["id"])


func _option_ids(action_id: String) -> Array:
	return Money.options(state, assets, action_id).map(
			func(o: Dictionary) -> String: return o["id"])


# The options that aren't greyed out.
func _within_reach(action_id: String) -> Array:
	return Money.options(state, assets, action_id).filter(
			func(o: Dictionary) -> bool: return not o.get("short", false)).map(
			func(o: Dictionary) -> String: return o["id"])


func _too_dear() -> String:
	for o in Money.options(state, assets, "vacation"):
		if o["short"]:
			return String(o["id"]).trim_prefix("vac:")
	return ""


func _offered(real: Assets, action: String) -> String:
	var ids: Array[String] = []
	for o in Money.options(state, real, action):
		ids.append(String(o["id"]))
	return ",".join(ids)
