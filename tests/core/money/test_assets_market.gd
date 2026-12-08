extends GutTest
## AssetSystem: housing market, home wear, car depreciation and crashes, investment returns.
## Also the Assets catalog and its validation.

var assets: Assets
var state: GameState
var system: AssetSystem


func before_all() -> void:
	assets = Assets.new()
	assets.load_file("res://tests/fixtures/assets.json")
	system = AssetSystem.new(assets)


func before_each() -> void:
	state = GameState.new_life(11, 2000)
	state.assets = assets
	state.player.age = 30


func test_catalog_loads() -> void:
	assert_eq(assets.homes.size(), 8)
	assert_eq(assets.investments.size(), 3)
	assert_eq(assets.name_of("homes", "studio"), "Studio apartment")
	assert_eq(assets.name_of("cars", "missing"), "missing")
	assert_eq(int(assets.item("yacht")["price"]), 500000)


func test_fixture_is_valid() -> void:
	var data := DataLoader.load_dict("res://tests/fixtures/assets.json")
	assert_eq(Assets.validate(data), [] as Array[String])


func test_validation_reports_problems() -> void:
	var data := DataLoader.load_dict("res://tests/fixtures/assets.json")
	var homes: Array = data["homes"]
	homes[1]["id"] = "studio"
	homes[2]["tier"] = 5
	var house: Dictionary = homes[3]
	house.erase("rent")
	var investments: Array = data["investments"]
	investments[2]["id"] = "beanie_babies"
	data.erase("vacations")
	var errors := "\n".join(Assets.validate(data))
	assert_string_contains(errors, "homes:studio: duplicate id")
	assert_string_contains(errors, "homes:townhouse: tier must be 1–4")
	assert_string_contains(errors, "homes:suburban_house: rent must be a number")
	assert_string_contains(errors, "investments: ids must be exactly")
	assert_string_contains(errors, "vacations: missing or empty list")


func test_market_moves_deterministically() -> void:
	var other := GameState.new_life(11, 2000)
	for i in 20:
		AssetSystem.move_market(state)
		AssetSystem.move_market(other)
	assert_eq(state.finances.housing_index(), other.finances.housing_index())
	assert_ne(state.finances.housing_index(), 1000)


func test_market_factor_is_clamped() -> void:
	for i in 200:
		var before := state.finances.housing_index()
		AssetSystem.move_market(state)
		var factor := float(state.finances.housing_index()) / before
		assert_between(factor, 0.49, 1.51)
		state.finances.market["housing"] = 1000


func test_home_value_formula() -> void:
	assert_eq(Home.market_value(120000, 1000, 100), 120000)
	assert_eq(Home.market_value(120000, 1100, 50), 105600)
	assert_eq(Home.market_value(100000, 500, 0), 30000)


func test_owned_home_wears_and_follows_market() -> void:
	var home := Home.new()
	home.def_id = "studio"
	home.value = 120000
	state.home = home
	system.on_year(state)
	assert_eq(home.condition, 97)
	assert_eq(home.years_owned, 1)
	assert_eq(home.value, Home.market_value(120000, state.finances.housing_index(), 97))


func test_rented_home_does_not_wear() -> void:
	var home := Home.new()
	home.def_id = "studio"
	home.rented = true
	state.home = home
	system.on_year(state)
	assert_eq(home.condition, 100)
	assert_eq(home.value, 0)


func test_car_depreciation() -> void:
	var new_car := _car("new_hatchback", 18000)
	var used_car := _car("used_hatchback", 6000)
	state.player.set_stat("health", 100)
	system._age_cars(state)
	assert_eq(new_car.value, 14400, "new cars lose 20% the first year")
	assert_eq(used_car.value, 5100)
	assert_eq(new_car.condition, 92)
	system._age_cars(state)
	assert_eq(new_car.value, 12240, "then 15% a year")


func test_crash_chance() -> void:
	var car := Car.new()
	var base := AssetSystem.CRASH_CHANCE
	assert_almost_eq(AssetSystem.crash_chance(car), base, 0.0001)
	car.condition = 50
	assert_almost_eq(AssetSystem.crash_chance(car), base * 2.0, 0.0001)
	car.condition = 0
	assert_almost_eq(AssetSystem.crash_chance(car), base * 3.0, 0.0001)


func test_crashes_hurt_and_damage_the_car() -> void:
	var crashes := 0
	for seed_value in 1000:
		state = GameState.new_life(seed_value, 2000)
		state.player.age = 30
		state.player.set_stat("health", 100)
		var car := _car("used_sedan", 15000)
		car.condition = 0
		system._roll_crash(state)
		if state.life_log.is_empty():
			continue
		crashes += 1
		assert_lt(state.player.get_stat("health"), 101 - AssetSystem.CRASH_HEALTH_MIN)
		assert_string_contains(state.life_log[-1]["text"], "I crashed my Used sedan")
		if not state.player.alive:
			assert_eq(state.player.flags["death_cause"], "a car crash")
	assert_between(crashes, 10, 60, "about 3% of 1000 tries")


func test_investment_returns_are_deterministic() -> void:
	var other := GameState.new_life(11, 2000)
	for s: GameState in [state, other]:
		s.finances.investments = {"stocks": 10000, "index_fund": 50000}
	for i in 10:
		AssetSystem.grow_investments(state, assets)
		AssetSystem.grow_investments(other, assets)
	assert_eq(state.finances.investments, other.finances.investments)
	assert_ne(state.finances.investments.get("index_fund", 0), 50000)


func test_investments_floor_at_zero_and_unknown_ids_stay() -> void:
	var doomed := Assets.new()
	doomed.add("investments", {"id": "crypto", "name": "Crypto", "mean": -5.0, "stdev": 0.0})
	state.finances.investments = {"crypto": 1000, "gone": 500}
	AssetSystem.grow_investments(state, doomed)
	assert_eq(state.finances.investments, {"gone": 500})


func _car(def_id: String, value: int) -> Car:
	var car := Car.new()
	car.def_id = def_id
	car.value = value
	state.cars.append(car)
	return car
