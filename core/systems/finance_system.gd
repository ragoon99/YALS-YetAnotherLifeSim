class_name FinanceSystem
extends LifeSystem
## Yearly money flow: income after a flat tax, rent from tenants, living and housing costs,
## insurance and car service plans, student debt, mortgage, car and personal loan payments,
## missed payments (repossession, foreclosure, bankruptcy) and the credit score. Also holds the
## loan and living-situation rules the Money tab uses.

const TAX_RATE := 0.2
const TAX_FREE_YEARS := 10  # with Creative Accountant
const OLD_MONEY_HOME := "tiny_house"
const OLD_MONEY_HOOD := "old_town"
const ADULT_AGE := 18
const LIFESTYLE_BASE := 4000
const LIFESTYLE_SHARE := 0.4
## Yearly cost per minor child: a share of net income, with a floor.
const CHILD_COST_MIN := 1500
const CHILD_COST_SHARE := 0.1
const CHILD_AGE := 18
const DEBT_REPAYMENT_SHARE := 0.1
## Student debt is repaid only from net salary above this (scaled by the country's salaries).
const DEBT_REPAYMENT_THRESHOLD := 20000
## Yearly support for adults without a job (not students, retirees or prisoners), scaled by
## the country's cost of living. Covers the basic lifestyle cost.
const UNEMPLOYMENT_BENEFIT := 4000
const PENSION_SHARE := 0.4
## Without a home, adults can stay with a living parent until this age.
const PARENTS_MAX_AGE := 30
const PARENTS_UNHAPPY_AGE := 25
const PARENTS_HAPPINESS := -2
const COUCH_HAPPINESS := -5
const MORTGAGE_YEARS := 30
const MORTGAGE_DOWN_SHARE := 0.2
const MAX_PAYMENT_SHARE := 0.3  # of net income, for a mortgage
const CAR_LOAN_YEARS := 5
const CAR_DOWN_SHARE := 0.1
const CAR_RATE_EXTRA := 0.02
const MIN_LOAN_CREDIT := 580
const BASE_RATE := 0.04
const RATE_CREDIT_PIVOT := 750
const RATE_CREDIT_DIVISOR := 5000.0
const MIN_RATE := 0.03
const MAX_RATE := 0.12
const MISSED_LIMIT_BASE := 10000
const MISSED_LIMIT_SHARE := 0.5
const MISSED_CREDIT := -60
const PAID_CREDIT := 10
const LOAN_CREDIT := 5
const REPOSSESS_MISSED := 2
const FORECLOSE_MISSED := 3
const BANKRUPT_CREDIT := 450
const BANKRUPT_YEARS := 7
const BANKRUPT_KEEP_INVESTMENTS := 10000
## Lowest loan rate after a "loan_rate_cut" bonus.
const MIN_RATE_WITH_CUT := 0.01
## Yearly premiums: a share of the home's value (times the neighbourhood's factor) or the car's.
const HOME_INSURANCE_SHARE := 0.005
const CAR_INSURANCE_SHARE := 0.04
const CAR_INSURANCE_MIN := 100
const SERVICE_PLAN_SHARE := 0.06
const SERVICE_PLAN_MIN := 100
## Personal loans: amount (scaled by the country's salaries), years and rate on top of the
## mortgage rate. Payments may take up to this share of net income.
const PERSONAL_LOANS: Array[Dictionary] = [
	{"amount": 5000, "years": 3, "extra": 0.03},
	{"amount": 20000, "years": 5, "extra": 0.035},
	{"amount": 50000, "years": 8, "extra": 0.05},
]
const PERSONAL_PAYMENT_SHARE := 0.2
## Refinancing needs a rate at least this much lower, and costs a share of what's left owed.
const REFINANCE_GAIN := 0.005
const REFINANCE_FEE_SHARE := 0.01
## Buying a rental: the bank counts this share of the expected rent as income.
const RENT_INCOME_SHARE := 0.5

var assets: Assets


func _init(asset_data: Assets) -> void:
	assets = asset_data


func on_year(state: GameState) -> void:
	var p := state.player
	var f := state.finances
	if f.bankrupt_years > 0:
		f.bankrupt_years -= 1
	_pay_trust_fund(state)
	_give_home(state)
	if is_tax_free(state, p.age) and state.job != null:
		state.log_entry(TextFormat.line("My accountant looked at my taxes, then out of the window. There are none this year."))
	var net := net_salary(state.job.salary, tax_cut(state), tax_rate(state)) \
			if state.job != null else 0
	var income := net_income(state)
	var yearly := incomes(state, assets)
	yearly.merge(costs(state, assets))
	for part: String in yearly:
		p.money += int(yearly[part])
		Ledger.note(state, part, int(yearly[part]))
	_apply_living_happiness(state)
	Abilities.end_frugal(state, yearly.has("living"))
	# Student debt is repaid from salary only (not pension), and never counts as missed.
	var repayment := debt_repayment(state, net)
	state.debt -= repayment
	p.money -= repayment
	Ledger.note(state, "student", -repayment)
	if p.age < ADULT_AGE:
		return
	var had_loans := has_loans(state)
	var due := loan_payments_due(state)
	p.money -= due
	if p.money >= missed_limit(income):
		var paid := loan_payments(state)
		for part: String in paid:
			Ledger.note(state, part, -int(paid[part]))
		_make_loan_payments(state)
		f.missed_payments = 0
		f.add_credit(PAID_CREDIT + (LOAN_CREDIT if had_loans else 0))
		return
	# Missed: the loan payments aren't made and their interest is added to the principal.
	p.money += due
	_add_unpaid_interest(state)
	_miss_payment(state, income)


# Everything it does is booked by its own part, so anything left would be a mistake.
func money_part() -> String:
	return "rest"


## tax is the country's rate (Countries.tax_rate); cut comes from the "tax_cut" bonus
## (see tax_cut()).
static func net_salary(gross: int, cut: float = 0.0, tax: float = TAX_RATE) -> int:
	return roundi(gross * (1.0 - maxf(tax - cut, 0.0)))


## Net salary plus pension. ahead: years from now (see tax_rate).
static func net_income(state: GameState, ahead := 0) -> int:
	var net := net_salary(state.job.salary, tax_cut(state), tax_rate(state, ahead)) \
			if state.job != null else 0
	return net + (state.pension if state.retired else 0)


## What comes in on a birthday, by its part of the books (see Ledger). Taxes are below 0.
static func incomes(state: GameState, asset_data: Assets, ahead := 0) -> Dictionary:
	var out := {"benefit": unemployment_benefit(state), "tenants": rental_income(state, asset_data),
			"pension": state.pension if state.retired else 0}
	if state.job != null:
		out["salary"] = state.job.salary
		out["tax"] = net_salary(state.job.salary, tax_cut(state), tax_rate(state, ahead)) \
				- state.job.salary
	return out


## What goes out on a birthday, by its part of the books, all below 0: lifestyle (not in prison),
## children, housing and what owning things costs; not loans or student debt.
static func costs(state: GameState, asset_data: Assets) -> Dictionary:
	var out := {
		"children": -children_cost(state),
		"rent" if state.home != null and state.home.rented else "upkeep":
				-housing_cost(state, asset_data),
		"home_insurance": -home_insurance(state, asset_data, state.home),
		"cover": -Collecting.cover_cost(state, asset_data),
	}
	for home in state.properties:
		out["rentals"] = int(out.get("rentals", 0)) - upkeep(state, asset_data, home) \
				- home_insurance(state, asset_data, home)
	for car in state.cars:
		out["car_costs"] = int(out.get("car_costs", 0)) - car_insurance(state, car) \
				- service_plan_cost(state, car)
	# Prison covers food and a bed.
	if state.player.age >= ADULT_AGE and not state.legal.in_prison() \
			and (not state.education.in_school() or works_full_time(state)):
		out["living"] = -lifestyle_cost(net_income(state), Countries.factor(state, "cost"))
		if Abilities.is_frugal(state):
			out["living"] = roundi(int(out["living"]) * Abilities.FRUGAL_SHARE)
	return out


## What my next birthday changes if everything stays as it is.
static func next_year(state: GameState, asset_data: Assets) -> int:
	var total := 0
	for part: int in incomes(state, asset_data, 1).values() + costs(state, asset_data).values():
		total += part
	var net := net_income(state, 1) - (state.pension if state.retired else 0)
	return total - debt_repayment(state, net) - loan_payments_due(state)


## This year's student debt repayment: a share of net salary above the threshold.
static func debt_repayment(state: GameState, net: int) -> int:
	if state.debt <= 0:
		return 0
	var threshold := roundi(DEBT_REPAYMENT_THRESHOLD * Countries.factor(state, "salary"))
	return mini(state.debt, maxi(0, roundi((net - threshold) * DEBT_REPAYMENT_SHARE)))


static func unemployment_benefit(state: GameState) -> int:
	var p := state.player
	if p.age < ADULT_AGE or state.job != null or state.retired or state.education.in_school() \
			or state.legal.in_prison():
		return 0
	return roundi(UNEMPLOYMENT_BENEFIT * Countries.factor(state, "cost"))


static func pension_for(salary: int) -> int:
	return roundi(salary * PENSION_SHARE)


## Lifestyle for adults out of school: base (scaled by the country's cost of living) plus a
## share of net income.
static func lifestyle_cost(net_income_value: int, cost: float = 1.0) -> int:
	return roundi(LIFESTYLE_BASE * cost) + roundi(net_income_value * LIFESTYLE_SHARE)


static func children_cost(state: GameState) -> int:
	var kids := state.living(["child"]).filter(
			func(r: Relationship) -> bool: return r.person.age < CHILD_AGE)
	return kids.size() * child_cost(net_income(state), Countries.factor(state, "cost"))


static func child_cost(net_income_value: int, cost: float = 1.0) -> int:
	return maxi(roundi(CHILD_COST_MIN * cost), roundi(net_income_value * CHILD_COST_SHARE))


## Yearly rent, or upkeep for an owned home (mortgage payments are separate). 0 without a home.
static func housing_cost(state: GameState, asset_data: Assets) -> int:
	var home := state.home
	if home == null or asset_data == null:
		return 0
	var def := asset_data.home(home.def_id)
	var base := int(def.get("rent" if home.rented else "upkeep", 0))
	return roundi(base * Countries.factor(state, "housing") * Love.home_factor(state))


## Upkeep, insurance and service plans for rental properties and cars (not the player's home:
## see housing_cost()).
static func ownership_cost(state: GameState, asset_data: Assets) -> int:
	var yearly := costs(state, asset_data)
	return -int(yearly.get("rentals", 0)) - int(yearly.get("car_costs", 0))


static func upkeep(state: GameState, asset_data: Assets, home: Home) -> int:
	if asset_data == null:
		return 0
	return roundi(int(asset_data.home(home.def_id).get("upkeep", 0)) * Countries.factor(state, "housing"))


## Yearly premium for an insured owned home, else 0.
static func home_insurance(state: GameState, asset_data: Assets, home: Home) -> int:
	if home == null or not home.insured or home.rented:
		return 0
	return insurance_quote(asset_data, home)


## What insuring a home would cost a year.
static func insurance_quote(asset_data: Assets, home: Home) -> int:
	var factor := 1.0
	if asset_data != null and not home.hood.is_empty():
		factor = float(asset_data.hood(home.hood).get("insurance", 1.0))
	return roundi(home.value * HOME_INSURANCE_SHARE * factor)


static func car_insurance(state: GameState, car: Car) -> int:
	return car_insurance_quote(state, car) if car.insured else 0


static func car_insurance_quote(state: GameState, car: Car) -> int:
	return maxi(roundi(CAR_INSURANCE_MIN * Countries.factor(state, "cost")),
			roundi(car.value * CAR_INSURANCE_SHARE))


static func service_plan_cost(state: GameState, car: Car) -> int:
	return service_plan_quote(state, car) if car.serviced else 0


static func service_plan_quote(state: GameState, car: Car) -> int:
	return maxi(roundi(SERVICE_PLAN_MIN * Countries.factor(state, "cost")),
			roundi(car.value * SERVICE_PLAN_SHARE))


## Yearly rent a rental property brings in with tenants (0 when empty).
static func property_rent(state: GameState, asset_data: Assets, home: Home) -> int:
	if home.tenant.is_empty():
		return 0
	return rent_for(state, asset_data, home)


## Rent for a property whether or not anyone lives there: the def's rent where the player lives,
## times the neighbourhood's price factor, plus any raise.
static func rent_for(state: GameState, asset_data: Assets, home: Home) -> int:
	if asset_data == null:
		return 0
	var base := int(asset_data.home(home.def_id).get("rent", 0)) * Countries.factor(state, "housing")
	var hood := 1.0
	if not home.hood.is_empty():
		hood = float(asset_data.hood(home.hood).get("price", 1.0))
	return roundi(base * hood * (100 + home.rent_raise) / 100.0)


static func rental_income(state: GameState, asset_data: Assets) -> int:
	var total := 0
	for home in state.properties:
		total += property_rent(state, asset_data, home)
	return total


## All of costs() together, above 0.
static func yearly_expenses(state: GameState, asset_data: Assets) -> int:
	var total := 0
	for part: int in costs(state, asset_data).values():
		total -= part
	return total


## "own", "rent", "parents" or "couch".
static func living_situation(state: GameState) -> String:
	if state.home != null:
		return "rent" if state.home.rented else "own"
	if state.player.age < ADULT_AGE or can_live_with_parents(state):
		return "parents"
	return "couch"


static func can_live_with_parents(state: GameState) -> bool:
	return state.player.age < PARENTS_MAX_AGE and not state.living(["mother", "father"]).is_empty()


## Money below this after the year's expenses means missed payments.
static func missed_limit(net_income_value: int) -> int:
	return -(MISSED_LIMIT_BASE + roundi(net_income_value * MISSED_LIMIT_SHARE))


static func has_loans(state: GameState) -> bool:
	if state.debt > 0 or state.finances.loan > 0:
		return true
	if mortgaged_homes(state).any(func(h: Home) -> bool: return h.mortgage > 0):
		return true
	return state.cars.any(func(c: Car) -> bool: return c.loan > 0)


## The player's home (if owned) and rental properties.
static func owned_homes(state: GameState) -> Array[Home]:
	var out: Array[Home] = []
	if state.home != null and state.home.is_owned():
		out.append(state.home)
	out.append_array(state.properties)
	return out


static func mortgaged_homes(state: GameState) -> Array[Home]:
	return owned_homes(state).filter(func(h: Home) -> bool: return h.mortgage > 0)


## A mortgage's yearly rate: fixed when taken out (older saves: today's rate).
static func mortgage_rate_of(state: GameState, home: Home) -> float:
	if home.mortgage_rate > 0.0:
		return home.mortgage_rate
	return loan_rate(state.finances.credit_score, rate_cut(state))


static func tax_cut(state: GameState) -> float:
	return Bonuses.number(state.bonuses, "tax_cut")


## The country's rate, and none in every tenth year with Creative Accountant. ahead: for a later year.
static func tax_rate(state: GameState, ahead := 0) -> float:
	return 0.0 if is_tax_free(state, state.player.age + ahead) else Countries.tax_rate(state)


static func is_tax_free(state: GameState, age: int) -> bool:
	return age % TAX_FREE_YEARS == 0 and Perks.has(state, "creative_accountant")


## A job beside my studies that pays for a life of its own (see the Scholar skill).
static func works_full_time(state: GameState) -> bool:
	return state.job != null and state.careers != null \
			and not state.careers.get_career(state.job.career_id).get("part_time", false)


static func rate_cut(state: GameState) -> float:
	return Bonuses.number(state.bonuses, "loan_rate_cut")


## Yearly mortgage rate for a credit score, minus a "loan_rate_cut" bonus (see rate_cut());
## car loans add CAR_RATE_EXTRA.
static func loan_rate(credit_score: int, cut: float = 0.0) -> float:
	var rate := BASE_RATE + (RATE_CREDIT_PIVOT - credit_score) / RATE_CREDIT_DIVISOR
	var clamped := clampf(rate, MIN_RATE, MAX_RATE)
	return clamped if cut <= 0.0 else maxf(clamped - cut, MIN_RATE_WITH_CUT)


static func car_loan_rate(credit_score: int, cut: float = 0.0) -> float:
	return loan_rate(credit_score, cut) + CAR_RATE_EXTRA


## Annuity payment: P × r / (1 - (1 + r)^-n), rounded.
static func annuity(principal: int, rate: float, years: int) -> int:
	if principal <= 0:
		return 0
	if years <= 1 or rate <= 0.0:
		return roundi(principal * (1.0 + maxf(rate, 0.0)) / maxi(years, 1))
	return roundi(principal * rate / (1.0 - pow(1.0 + rate, -years)))


static func mortgage_down_payment(price: int) -> int:
	return roundi(price * MORTGAGE_DOWN_SHARE)


static func car_down_payment(price: int) -> int:
	return roundi(price * CAR_DOWN_SHARE)


## First yearly payment of a new mortgage on a home at this price.
static func mortgage_quote(price: int, credit_score: int, cut: float = 0.0) -> int:
	var principal := price - mortgage_down_payment(price)
	return annuity(principal, loan_rate(credit_score, cut), MORTGAGE_YEARS)


static func car_loan_quote(price: int, credit_score: int, cut: float = 0.0) -> int:
	var principal := price - car_down_payment(price)
	return annuity(principal, car_loan_rate(credit_score, cut), CAR_LOAN_YEARS)


## Adult, no bankruptcy on record, and a good enough credit score.
static func can_borrow(state: GameState) -> bool:
	return state.player.age >= ADULT_AGE and state.finances.bankrupt_years == 0 \
			and state.finances.credit_score >= MIN_LOAN_CREDIT


## rent: the yearly rent the home would bring in, when it's bought to rent out. Then the bank
## counts part of it as income, and the payments already due on other loans.
static func mortgage_eligible(state: GameState, price: int, rent: int = 0) -> bool:
	if not can_borrow(state) or state.player.money < mortgage_down_payment(price):
		return false
	var quote := mortgage_quote(price, state.finances.credit_score, rate_cut(state))
	if rent <= 0:
		return quote <= net_income(state) * MAX_PAYMENT_SHARE
	var income := net_income(state) + rental_income_estimate(state, rent)
	return quote + loan_payments_due(state) <= income * MAX_PAYMENT_SHARE


static func rental_income_estimate(state: GameState, rent: int) -> int:
	return roundi(rent * RENT_INCOME_SHARE)


## A cheaper mortgage rate than this home's, or -1.0 when refinancing wouldn't pay.
static func refinance_rate(state: GameState, home: Home) -> float:
	if home == null or home.mortgage <= 0 or not can_borrow(state):
		return -1.0
	var rate := loan_rate(state.finances.credit_score, rate_cut(state))
	return rate if rate <= mortgage_rate_of(state, home) - REFINANCE_GAIN else -1.0


static func refinance_fee(home: Home) -> int:
	return roundi(home.mortgage * REFINANCE_FEE_SHARE)


## Personal loan offers: [{"index", "amount", "years", "rate", "payment"}], none while one is
## being paid off or without credit. Payments must fit PERSONAL_PAYMENT_SHARE of net income.
static func personal_loan_offers(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not can_borrow(state) or state.finances.loan > 0:
		return out
	var base := loan_rate(state.finances.credit_score, rate_cut(state))
	for i in PERSONAL_LOANS.size():
		var offer: Dictionary = PERSONAL_LOANS[i]
		var amount := roundi(int(offer["amount"]) * Countries.factor(state, "salary"))
		var rate := base + float(offer["extra"])
		var payment := annuity(amount, rate, int(offer["years"]))
		if payment <= net_income(state) * PERSONAL_PAYMENT_SHARE:
			out.append({"index": i, "amount": amount, "years": int(offer["years"]), "rate": rate,
					"payment": payment})
	return out


static func car_loan_eligible(state: GameState, price: int) -> bool:
	return can_borrow(state) and state.player.money >= car_down_payment(price)


## This year's mortgage, car loan and personal loan payments, by their part of the books.
static func loan_payments(state: GameState) -> Dictionary:
	var f := state.finances
	var rate := car_loan_rate(f.credit_score, rate_cut(state))
	var out := {"mortgage": 0, "car_loan": 0,
			"loan": _payment_due(f.loan, f.loan_rate, f.loan_years)}
	for home in mortgaged_homes(state):
		out["mortgage"] += _payment_due(home.mortgage, mortgage_rate_of(state, home),
				home.mortgage_years)
	for car in state.cars:
		out["car_loan"] += _payment_due(car.loan, rate, car.loan_years)
	return out


static func loan_payments_due(state: GameState) -> int:
	var due := loan_payments(state)
	return int(due["mortgage"]) + int(due["car_loan"]) + int(due["loan"])


## Clears debts, takes items and most investments, resets cash to 0 and marks the record.
static func declare_bankruptcy(state: GameState) -> void:
	var f := state.finances
	var worth := Estate.net_worth(state, state.assets)
	state.debt = 0
	f.loan = 0
	f.loan_years = 0
	for home in owned_homes(state):
		home.mortgage = 0
		home.mortgage_years = 0
	for car in state.cars:
		car.loan = 0
		car.loan_years = 0
	f.items.clear()
	f.collection.clear()
	Outfit.lose(state.player)
	var total := f.investment_total()
	if total > BANKRUPT_KEEP_INVESTMENTS:
		for id in f.investment_ids():
			f.investments[id] = int(f.investments[id]) * BANKRUPT_KEEP_INVESTMENTS / total
		for id in f.stocks.owned():
			var kept := f.stocks.shares(id) * BANKRUPT_KEEP_INVESTMENTS / total
			f.stocks.take_shares(id, f.stocks.shares(id) - kept)
	state.player.money = 0
	Ledger.settle(state, "bankrupt")
	Ledger.move(state, "bankrupt", Estate.net_worth(state, state.assets) - worth)
	f.credit_score = BANKRUPT_CREDIT
	f.bankrupt_years = BANKRUPT_YEARS
	f.missed_payments = 0
	state.player.add_stat("happiness", -10)
	state.log_entry(TextFormat.line(
			"I declared bankruptcy. My debts are gone, and so is my dignity."))


static func _payment_due(principal: int, rate: float, years: int) -> int:
	if principal <= 0:
		return 0
	return mini(annuity(principal, rate, years), principal + roundi(principal * rate))


func _apply_living_happiness(state: GameState) -> void:
	var p := state.player
	if state.legal.in_prison():
		return
	match living_situation(state):
		"parents":
			if p.age >= PARENTS_UNHAPPY_AGE:
				p.add_stat("happiness", PARENTS_HAPPINESS)
		"couch":
			p.add_stat("happiness", COUCH_HAPPINESS)
		_:
			if assets != null:
				p.add_stat("happiness", int(assets.home(state.home.def_id).get("happiness", 0)))


func _make_loan_payments(state: GameState) -> void:
	var f := state.finances
	var score := f.credit_score
	var cut := rate_cut(state)
	for home in mortgaged_homes(state):
		var rate := mortgage_rate_of(state, home)
		var payment := _payment_due(home.mortgage, rate, home.mortgage_years)
		home.mortgage += roundi(home.mortgage * rate) - payment
		home.mortgage_years = maxi(0, home.mortgage_years - 1)
	if f.loan > 0:
		f.loan += roundi(f.loan * f.loan_rate) - _payment_due(f.loan, f.loan_rate, f.loan_years)
		f.loan_years = maxi(0, f.loan_years - 1)
	for car in state.cars:
		if car.loan > 0:
			var rate := car_loan_rate(score, cut)
			car.loan += roundi(car.loan * rate) - _payment_due(car.loan, rate, car.loan_years)
			car.loan_years = maxi(0, car.loan_years - 1)


func _add_unpaid_interest(state: GameState) -> void:
	var f := state.finances
	var score := f.credit_score
	var cut := rate_cut(state)
	for home in mortgaged_homes(state):
		home.mortgage += roundi(home.mortgage * mortgage_rate_of(state, home))
	if f.loan > 0:
		f.loan += roundi(f.loan * f.loan_rate)
	for car in state.cars:
		if car.loan > 0:
			car.loan += roundi(car.loan * car_loan_rate(score, cut))


# "trust_fund" bonus: a one-time gift on turning 18.
func _pay_trust_fund(state: GameState) -> void:
	var fund := Bonuses.whole(state.bonuses, "trust_fund")
	if fund <= 0 or state.player.age != ADULT_AGE:
		return
	state.player.money += fund
	Ledger.note(state, "trust", fund)
	Ledger.move(state, "trust", fund)
	state.log_entry(TextFormat.line(
			"A trust fund I didn't know about paid out %s. Thanks, ancestors.")
			% TextFormat.money(fund))


# Old Money: a home of my own at 18, beside the one I have if I own one.
func _give_home(state: GameState) -> void:
	if state.player.age != ADULT_AGE or not Perks.has(state, "old_money") or assets == null:
		return
	var home := Home.new()
	home.def_id = OLD_MONEY_HOME
	home.hood = OLD_MONEY_HOOD
	home.value = Money.home_price(state, assets.home(home.def_id), assets.hood(home.hood))
	home.last_value = home.value
	if state.home != null and state.home.is_owned():
		state.properties.append(home)
	else:
		state.home = home
	Ledger.move(state, "trust", home.value)
	state.log_with({"art": "home_tiny"}, TextFormat.line(
			"Great-aunt Cordelia left me a tiny house for my birthday. She's fine, she just had one too many."))


# Banker's Golf Buddy: half of what I owe, instead of going bankrupt.
func _forget_half(state: GameState) -> void:
	Perks.use(state, "golf_buddy")
	var before := Estate.net_worth(state, assets)
	var f := state.finances
	state.debt /= 2
	f.loan /= 2
	for home in owned_homes(state):
		home.mortgage /= 2
	for car in state.cars:
		car.loan /= 2
	state.player.money = mini(state.player.money, 0) / 2 + maxi(state.player.money, 0)
	f.missed_payments = 0
	var forgotten := Estate.net_worth(state, assets) - before
	Ledger.move(state, "bankrupt", forgotten)
	Perks.tell(state, {"kicker": "The ninth hole", "perk": "golf_buddy", "art": "golf",
			"text": TextFormat.line("I was about to go bankrupt. My banker missed a very short putt, looked at me, and forgot half of what I owe."),
			"chip": TextFormat.line("Debts −%s") % TextFormat.money(forgotten)})


func _miss_payment(state: GameState, income: int) -> void:
	var f := state.finances
	f.missed_payments += 1
	f.add_credit(MISSED_CREDIT)
	state.log_entry(TextFormat.line(
			"I couldn't pay my bills this year. My credit score took a dive."))
	if f.missed_payments >= REPOSSESS_MISSED:
		for car: Car in state.cars.duplicate():
			if car.loan > 0:
				state.cars.erase(car)
				state.log_entry(TextFormat.line(
						"The bank repossessed my %s while I watched from the window."
				) % assets.name_of("cars", car.def_id))
	if f.missed_payments < FORECLOSE_MISSED:
		return
	if Perks.is_ready(state, "golf_buddy"):
		_forget_half(state)
		return
	for property: Home in state.properties.duplicate():
		if property.mortgage > 0:
			state.properties.erase(property)
			state.log_entry(TextFormat.line("The bank foreclosed on a rental I owned: %s.") %
					assets.name_of("homes", property.def_id))
	var home := state.home
	if home != null and home.mortgage > 0:
		state.home = null
		state.player.add_stat("happiness", -10)
		state.log_entry(TextFormat.line("The bank foreclosed on my %s. All that equity, gone.") %
				assets.name_of("homes", home.def_id))
	elif home != null and home.rented:
		# Renters who can't pay get evicted, so the rent stops piling up.
		state.home = null
		state.player.add_stat("happiness", -5)
		state.log_entry(TextFormat.line("My landlord evicted me. My stuff is on the curb."))
	if state.player.money < missed_limit(income):
		declare_bankruptcy(state)
