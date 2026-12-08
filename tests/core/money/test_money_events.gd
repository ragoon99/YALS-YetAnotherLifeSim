extends GutTest
## Money conditions, effects, their validation and text placeholders.

var assets: Assets
var state: GameState


func before_all() -> void:
	assets = Assets.new()
	assets.load_file("res://tests/fixtures/assets.json")


func before_each() -> void:
	state = GameState.new_life(9, 2000)
	state.assets = assets
	state.player.age = 35


func test_conditions_without_assets() -> void:
	assert_true(_cond("net_worth() == 0"))
	assert_false(_cond(
			"owns_home() or rents() or has_car() or has_investments() or has_mortgage()"))
	assert_true(_cond("car_tier() == 0 and home_tier() == 0"))
	assert_true(_cond("credit_score() == 650"))
	assert_false(_cond("with_parents()"), "35 with no parents: couch surfing")
	state.player.age = 12
	assert_true(_cond("with_parents()"))


func test_conditions_with_assets() -> void:
	_home("townhouse", false, 100000)
	_car("used_hatchback", 5000)
	_car("used_sedan", 4000)
	state.finances.investments = {"crypto": 50}
	state.finances.credit_score = 700
	assert_true(_cond("owns_home() and not rents() and has_mortgage()"))
	assert_true(_cond("home_tier() == 2 and car_tier() == 2"))
	assert_true(_cond("has_car() and has_investments() and credit_score() > 680"))
	assert_true(_cond("net_worth() == 300000 - 100000 + 9000 + 50"))
	_home("studio", true)
	assert_true(_cond("rents() and not owns_home() and home_tier() == 1"))


func test_conditions_validate() -> void:
	for src: String in ["owns_home()", "rents()", "with_parents()", "has_car()", "car_tier() >= 2",
			"home_tier() > 1", "credit_score() < 600", "has_investments()", "has_mortgage()",
			"net_worth() > 100000"]:
		assert_eq(Conditions.validate(src), "", src)


func test_home_condition_effect_updates_value() -> void:
	var home := _home("studio", false)
	Effects.apply(state, {"home_condition": -50})
	assert_eq(home.condition, 50)
	assert_eq(home.value, Home.market_value(120000, 1000, 50))
	Effects.apply(state, {"home_condition": 500})
	assert_eq(home.condition, 100)


func test_car_effects_use_best_car() -> void:
	var cheap := _car("used_hatchback", 5000)
	var best := _car("sports_car", 100000)
	Effects.apply(state, {"car_condition": -30})
	assert_eq(best.condition, 70)
	assert_eq(cheap.condition, 100)
	Effects.apply(state, {"lose_car": true})
	assert_eq(state.cars, [cheap] as Array[Car])


func test_investments_effect() -> void:
	state.finances.investments = {"index_fund": 1000, "crypto": 200}
	Effects.apply(state, {"investments": -0.5})
	assert_eq(state.finances.investments, {"index_fund": 500, "crypto": 100})
	Effects.apply(state, {"investments": -1.0})
	assert_true(state.finances.investments.is_empty())


func test_credit_effect_is_clamped() -> void:
	Effects.apply(state, {"credit": -40})
	assert_eq(state.finances.credit_score, 610)
	Effects.apply(state, {"credit": 1000})
	assert_eq(state.finances.credit_score, 850)
	Effects.apply(state, {"credit": -1000})
	assert_eq(state.finances.credit_score, 300)


func test_asset_effects_need_assets() -> void:
	Effects.apply(state, {"home_condition": -10})
	assert_push_error("doesn't have")
	Effects.apply(state, {"car_condition": -10})
	assert_push_error("doesn't have")
	Effects.apply(state, {"lose_car": true})
	assert_push_error("doesn't have")
	Effects.apply(state, {"investments": 0.1})
	assert_push_error("doesn't have")
	assert_true(state.finances.investments.is_empty())


func test_effect_validation() -> void:
	for effect: Dictionary in [{"home_condition": -5}, {"car_condition": 3}, {"investments": -0.2},
			{"credit": 10}, {"lose_car": true}]:
		assert_eq(Effects.validate(effect), "", str(effect))
	assert_ne(Effects.validate({"credit": "lots"}), "")
	assert_ne(Effects.validate({"lose_car": false}), "")
	assert_true(Effects.needs_home({"home_condition": 1}))
	assert_true(Effects.needs_car({"lose_car": true}))
	assert_true(Effects.needs_investments({"investments": 0.1}))
	assert_false(Effects.needs_car({"credit": 1}))


func test_placeholders() -> void:
	assert_eq(TextFormat.format(state, "[{home}][{car}]"), "[][]")
	_home("loft", true)
	_car("used_hatchback", 5000)
	_car("used_sedan", 1000)
	assert_eq(TextFormat.format(state, "My {home}, my {car}."), "My loft, my used sedan.")


func _cond(src: String) -> bool:
	return Conditions.evaluate(src, state)


func _home(def_id: String, rented: bool, mortgage := 0) -> Home:
	var home := Home.new()
	home.def_id = def_id
	home.rented = rented
	home.value = 0 if rented else 300000
	home.mortgage = mortgage
	state.home = home
	return home


func _car(def_id: String, value: int) -> Car:
	var car := Car.new()
	car.def_id = def_id
	car.value = value
	state.cars.append(car)
	return car
