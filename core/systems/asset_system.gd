class_name AssetSystem
extends LifeSystem
## Yearly asset changes: the housing market, home wear and value, car depreciation and
## crashes, and investment returns. Runs before FinanceSystem.

const HOUSING_GROWTH_MEAN := 0.03
const HOUSING_GROWTH_DEVIATION := 0.08
const MARKET_MIN_FACTOR := 0.5
const MARKET_MAX_FACTOR := 1.5
const HOME_WEAR := 3
const CAR_DEPRECIATION := 0.15
const NEW_CAR_DEPRECIATION := 0.2  # first year of a car bought new
const CAR_WEAR := 8
const CRASH_CHANCE := 0.01
const CRASH_FATAL_CHANCE := 0.02
const CRASH_CONDITION := -40
const CRASH_HEALTH_MIN := 5
const CRASH_HEALTH_MAX := 15

var assets: Assets


func _init(asset_data: Assets) -> void:
	assets = asset_data


func on_year(state: GameState) -> void:
	move_market(state)
	_age_home(state)
	_age_cars(state)
	_roll_crash(state)
	if not state.player.alive:
		return
	grow_investments(state, assets)


## Housing index × (1 + gauss(3%, 8%)), the factor clamped to 0.5–1.5.
static func move_market(state: GameState) -> void:
	var f := state.finances
	var mean := HOUSING_GROWTH_MEAN + World.housing_shift(state)
	var factor := clampf(1.0 + state.rng.gauss(mean, HOUSING_GROWTH_DEVIATION),
			MARKET_MIN_FACTOR, MARKET_MAX_FACTOR)
	f.market["housing"] = maxi(1, roundi(f.housing_index() * factor))


## Each holding × (1 + gauss(mean, stdev)), floored at 0. Empty holdings are dropped.
static func grow_investments(state: GameState, asset_data: Assets) -> void:
	var f := state.finances
	for id in f.investment_ids():
		var def := asset_data.investment(id)
		if def.is_empty():
			continue  # removed from the data since the save; left as is
		var mean := float(def.get("mean", 0.0)) + Bonuses.number(state.bonuses, "investment_return") \
				+ World.investment_shift(state)
		var growth := state.rng.gauss(mean, float(def.get("stdev", 0.0)))
		var value := maxi(0, roundi(int(f.investments[id]) * (1.0 + growth)))
		if value > 0:
			f.investments[id] = value
		else:
			f.investments.erase(id)


## Market value of an owned home at its current condition (current value if its def is gone).
static func home_value(state: GameState, asset_data: Assets) -> int:
	var home := state.home
	var def := asset_data.home(home.def_id)
	if def.is_empty():
		return home.value
	var price := roundi(int(def.get("price", 0)) * Countries.factor(state, "housing"))
	return Home.market_value(price, state.finances.housing_index(), home.condition)


## Yearly crash chance for a car: 3% × (1 + (100 - condition) / 50).
static func crash_chance(car: Car) -> float:
	return CRASH_CHANCE * (1.0 + (100 - car.condition) / 50.0)


func _age_home(state: GameState) -> void:
	var home := state.home
	if home == null:
		return
	home.years_owned += 1
	if home.rented:
		return
	home.add_condition(-HOME_WEAR)
	home.value = home_value(state, assets)


func _age_cars(state: GameState) -> void:
	for car in state.cars:
		var bought_new: bool = car.years_owned == 0 \
				and assets.car(car.def_id).get("new", false) == true
		var depreciation := NEW_CAR_DEPRECIATION if bought_new else CAR_DEPRECIATION
		car.value = roundi(car.value * (1.0 - depreciation))
		car.add_condition(-CAR_WEAR)
		car.years_owned += 1


func _roll_crash(state: GameState) -> void:
	var car := Money.best_car(state, assets)
	if car == null or not state.rng.chance(crash_chance(car)):
		return
	var p := state.player
	var name := assets.name_of("cars", car.def_id)
	car.add_condition(CRASH_CONDITION)
	p.add_stat("health", -state.rng.randi_range(CRASH_HEALTH_MIN, CRASH_HEALTH_MAX))
	if state.rng.chance(CRASH_FATAL_CHANCE):
		p.alive = false
		p.flags["death_cause"] = "a car crash"
		state.log_entry(
				TextFormat.line("I crashed my %s. I didn't walk away from this one.") % name)
		return
	p.add_stat("happiness", -5)
	state.log_entry(
			TextFormat.line("I crashed my %s. The airbag and I are now close friends.") % name)
