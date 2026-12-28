class_name AssetSystem
extends LifeSystem
## Yearly asset changes: the housing market, home wear and value, car depreciation and
## crashes, fires and break-ins (paid by insurance when insured), tenants in rental properties,
## and investment returns. Runs before FinanceSystem.

const HOUSING_GROWTH_MEAN := 0.03
const HOUSING_GROWTH_DEVIATION := 0.08
const MARKET_MIN_FACTOR := 0.5
const MARKET_MAX_FACTOR := 1.5
const HOME_WEAR := 3
const CAR_DEPRECIATION := 0.15
const NEW_CAR_DEPRECIATION := 0.2  # first year of a car bought new
const CAR_WEAR := 8
const SERVICED_CAR_WEAR := 4
const CRASH_CHANCE := 0.01
const CRASH_FATAL_CHANCE := 0.02
const CRASH_CONDITION := -40
const CRASH_HEALTH_MIN := 5
const CRASH_HEALTH_MAX := 15
## Fire, flood or burst pipe, per owned home and year.
const DAMAGE_CHANCE := 0.02
const DAMAGE_CONDITION := -30
const BREAKIN_CASH_SHARE := 0.05
## Rental properties: an empty one finds tenants with this chance a year. Tenants with tenants
## move out, damage the place or pay late, each rarely.
const TENANT_FIND_CHANCE := 0.6
const TENANT_LEAVE_CHANCE := 0.03
const TENANT_DAMAGE_CHANCE := 0.03
const TENANT_LATE_CHANCE := 0.04
const TENANT_DAMAGE := -20

var assets: Assets
## Companies of mine that went bankrupt this year (see StockMarket.move_year).
var busts: Array[Dictionary] = []
var people: People  # for tenants' names; null in tests without name data


func _init(asset_data: Assets, people_data: People = null) -> void:
	assets = asset_data
	people = people_data


func on_year(state: GameState) -> void:
	busts = []
	remember_values(state, assets)
	move_market(state)
	_age_homes(state)
	_age_cars(state)
	_roll_crash(state)
	if not state.player.alive:
		return
	_roll_damage(state)
	_roll_breakin(state)
	_roll_tenants(state)
	Ledger.settle(state, "stolen")
	grow_investments(state, assets)
	Stocks.sync(state, assets)
	Ledger.settle(state, "shares")
	busts = Stocks.year(state, assets, people)
	Collecting.sync(state, assets)
	Collecting.year(state, assets)


func money_part() -> String:
	return "things"


## Values at the start of the year, for the changes shown on the Assets tab.
static func remember_values(state: GameState, asset_data: Assets) -> void:
	var f := state.finances
	f.last_net_worth = Estate.net_worth(state, asset_data)
	f.knows_last_net_worth = true
	f.last_investments = f.investments.duplicate()
	for home in FinanceSystem.owned_homes(state):
		home.last_value = home.value
	for car in state.cars:
		car.last_value = car.value


## Housing index × (1 + gauss(3%, 8%)), the factor clamped to 0.5–1.5.
static func move_market(state: GameState) -> void:
	var f := state.finances
	var mean := HOUSING_GROWTH_MEAN + World.housing_shift(state)
	var factor := clampf(1.0 + state.rng.gauss(mean, HOUSING_GROWTH_DEVIATION),
			MARKET_MIN_FACTOR, MARKET_MAX_FACTOR)
	f.market["housing"] = maxi(1, roundi(f.housing_index() * factor))


## Each holding × (1 + gauss(mean, stdev)), floored at 0. Empty holdings are dropped.
## Each year's return is kept (Finances.returns) for the fund sheet.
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
		f.add_return(id, roundi(maxf(growth, -1.0) * 10000.0))
		if value > 0:
			f.investments[id] = value
		else:
			f.investments.erase(id)


## Market value of the player's owned home at its current condition.
static func home_value(state: GameState, asset_data: Assets) -> int:
	return value_of(state, asset_data, state.home)


## Market value of an owned home: its def's price in this country and neighbourhood, with the
## neighbourhood's drift, at today's market and its condition (current value if its def is gone).
static func value_of(state: GameState, asset_data: Assets, home: Home) -> int:
	var def := asset_data.home(home.def_id)
	if def.is_empty():
		return home.value
	var price := Money.base_price(state, asset_data, def, home.hood) * home.drift / 1000.0
	return Home.market_value(roundi(price), state.finances.housing_index(), home.condition)


## Yearly crash chance for a car: 3% × (1 + (100 - condition) / 50).
static func crash_chance(car: Car) -> float:
	return CRASH_CHANCE * (1.0 + (100 - car.condition) / 50.0)


func _age_homes(state: GameState) -> void:
	if state.home != null:
		state.home.years_owned += 1
	for home in FinanceSystem.owned_homes(state):
		var hood := assets.hood(home.hood)
		home.add_condition(-HOME_WEAR - int(hood.get("wear", 0)))
		home.drift = maxi(1, roundi(home.drift * (1.0 + float(hood.get("growth", 0.0)))))
		home.value = value_of(state, assets, home)


func _age_cars(state: GameState) -> void:
	for car in state.cars:
		var bought_new: bool = car.years_owned == 0 \
				and assets.car(car.def_id).get("new", false) == true
		var depreciation := NEW_CAR_DEPRECIATION if bought_new else CAR_DEPRECIATION
		car.value = roundi(car.value * (1.0 - depreciation))
		car.add_condition(-(SERVICED_CAR_WEAR if car.serviced else CAR_WEAR))
		car.years_owned += 1


func _roll_crash(state: GameState) -> void:
	var car := Money.best_car(state, assets)
	if car == null or not state.rng.chance(crash_chance(car)):
		return
	var p := state.player
	var name := assets.name_of("cars", car.def_id)
	if not car.insured:
		car.add_condition(CRASH_CONDITION)
	p.add_stat("health", -state.rng.randi_range(CRASH_HEALTH_MIN, CRASH_HEALTH_MAX))
	if state.rng.chance(CRASH_FATAL_CHANCE) and Perks.die(state, "a car crash"):
		state.log_entry(
				TextFormat.line("I crashed my %s. I didn't walk away from this one.") % name)
		return
	p.add_stat("happiness", -5)
	if car.insured:
		state.log_entry(TextFormat.line(
				"I crashed my %s. Insurance paid for the repairs, then raised its eyebrows.") % name)
		return
	state.log_entry(
			TextFormat.line("I crashed my %s. The airbag and I are now close friends.") % name)


# Fire, flood or a burst pipe in an owned home. Insurance pays for the repairs.
func _roll_damage(state: GameState) -> void:
	for home in FinanceSystem.owned_homes(state):
		if not state.rng.chance(DAMAGE_CHANCE):
			continue
		var what := String(state.rng.pick([
			TextFormat.line("A pipe burst in my %s."),
			TextFormat.line("A kitchen fire scorched my %s."),
			TextFormat.line("A flood soaked my %s."),
		])) % _home_name(home)
		if home.insured:
			state.log_entry(what + " " + TextFormat.line("Insurance paid for the repairs."))
			continue
		home.add_condition(DAMAGE_CONDITION)
		home.value = value_of(state, assets, home)
		if home == state.home:
			state.player.add_stat("happiness", -3)
		state.log_entry(what + " " + TextFormat.line("No insurance, so it stays that way for now."))


# Burglars, by the neighbourhood's odds, in the home the player owns and lives in. Without
# insurance they take something fancy, or some cash. A collection goes first, insured or not.
func _roll_breakin(state: GameState) -> void:
	var home := state.home
	if home == null or not home.is_owned() or home.hood.is_empty():
		return
	if not state.rng.chance(float(assets.hood(home.hood).get("breakin", 0.0))):
		return
	var p := state.player
	p.add_stat("happiness", Collecting.THEFT_HAPPINESS)
	if Collecting.steal(state, assets):
		return
	if home.insured:
		state.log_entry(TextFormat.line(
				"Someone broke into my home. Insurance replaced everything they took."))
		return
	var f := state.finances
	if not f.items.is_empty():
		var id := String(state.rng.pick(f.items))
		f.items.erase(id)
		state.log_entry(TextFormat.line("Someone broke into my home and took my %s.")
				% assets.name_of("items", id))
		return
	var taken := maxi(0, roundi(p.money * BREAKIN_CASH_SHARE))
	p.money -= taken
	state.log_entry(TextFormat.line("Someone broke into my home and took %s in cash.")
			% TextFormat.money(taken))


func _roll_tenants(state: GameState) -> void:
	for home in state.properties:
		var name := _home_name(home)
		if home.tenant.is_empty():
			if state.rng.chance(TENANT_FIND_CHANCE):
				home.tenant = tenant_name(state, people)
				state.log_entry(TextFormat.line("New tenants moved into my %s: the %s family.")
						% [name, home.tenant])
			continue
		if Perks.has(state, "born_landlord"):
			continue
		var roll := state.rng.randf()
		if roll < TENANT_LEAVE_CHANCE:
			state.log_entry(TextFormat.line("The %s family moved out of my %s. It's empty for now.")
					% [home.tenant, name])
			home.tenant = ""
		elif roll < TENANT_LEAVE_CHANCE + TENANT_DAMAGE_CHANCE:
			home.add_condition(TENANT_DAMAGE)
			home.value = value_of(state, assets, home)
			state.log_entry(TextFormat.line(
					"The %s family threw a party in my %s. The walls have new holes.")
					% [home.tenant, name])
		elif roll < TENANT_LEAVE_CHANCE + TENANT_DAMAGE_CHANCE + TENANT_LATE_CHANCE:
			var lost := FinanceSystem.property_rent(state, assets, home) / 2
			state.player.money -= lost
			state.log_entry(TextFormat.line(
					"The %s family paid half a year's rent late, then not at all. I lost %s.")
					% [home.tenant, TextFormat.money(lost)])


## A family name for new tenants, from the country's name pool.
static func tenant_name(state: GameState, people_data: People) -> String:
	if people_data == null or not people_data.is_ready():
		return TextFormat.line("Smith")
	return people_data.random_last_name(state.rng, Countries.region(state, state.country))


# "studio apartment", as in "my studio apartment".
func _home_name(home: Home) -> String:
	var name := assets.name_of("homes", home.def_id)
	return name.left(1).to_lower() + name.substr(1)
