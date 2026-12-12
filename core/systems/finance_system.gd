class_name FinanceSystem
extends LifeSystem
## Yearly money flow: income after a flat tax, living and housing costs, student debt,
## mortgage and car loan payments, missed payments (repossession, foreclosure, bankruptcy)
## and the credit score. Also holds the loan and living-situation rules the Money tab uses.

const TAX_RATE := 0.2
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

var assets: Assets


func _init(asset_data: Assets) -> void:
	assets = asset_data


func on_year(state: GameState) -> void:
	var p := state.player
	var f := state.finances
	if f.bankrupt_years > 0:
		f.bankrupt_years -= 1
	_pay_trust_fund(state)
	var net := net_salary(state.job.salary, tax_cut(state), Countries.tax_rate(state)) \
			if state.job != null else 0
	var income := net_income(state)
	p.money += income + unemployment_benefit(state)
	p.money -= yearly_expenses(state, assets)
	_apply_living_happiness(state)
	# Student debt is repaid from salary only (not pension), and never counts as missed.
	var repayment := debt_repayment(state, net)
	state.debt -= repayment
	p.money -= repayment
	if p.age < ADULT_AGE:
		return
	var had_loans := has_loans(state)
	var due := loan_payments_due(state)
	p.money -= due
	if p.money >= missed_limit(income):
		_make_loan_payments(state)
		f.missed_payments = 0
		f.add_credit(PAID_CREDIT + (LOAN_CREDIT if had_loans else 0))
		return
	# Missed: the loan payments aren't made and their interest is added to the principal.
	p.money += due
	_add_unpaid_interest(state)
	_miss_payment(state, income)


## tax is the country's rate (Countries.tax_rate); cut comes from the "tax_cut" bonus
## (see tax_cut()).
static func net_salary(gross: int, cut: float = 0.0, tax: float = TAX_RATE) -> int:
	return roundi(gross * (1.0 - maxf(tax - cut, 0.0)))


## Net salary plus pension.
static func net_income(state: GameState) -> int:
	var net := net_salary(state.job.salary, tax_cut(state), Countries.tax_rate(state)) \
			if state.job != null else 0
	return net + (state.pension if state.retired else 0)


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
	return roundi(base * Countries.factor(state, "housing"))


## Lifestyle (not in prison), children and housing; not loans or student debt.
static func yearly_expenses(state: GameState, asset_data: Assets) -> int:
	var total := children_cost(state) + housing_cost(state, asset_data)
	# Prison covers food and a bed.
	if state.player.age >= ADULT_AGE and not state.education.in_school() \
			and not state.legal.in_prison():
		total += lifestyle_cost(net_income(state), Countries.factor(state, "cost"))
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
	if state.debt > 0 or (state.home != null and state.home.mortgage > 0):
		return true
	return state.cars.any(func(c: Car) -> bool: return c.loan > 0)


static func tax_cut(state: GameState) -> float:
	return Bonuses.number(state.bonuses, "tax_cut")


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


static func mortgage_eligible(state: GameState, price: int) -> bool:
	return can_borrow(state) and state.player.money >= mortgage_down_payment(price) \
			and mortgage_quote(price, state.finances.credit_score, rate_cut(state)) \
					<= net_income(state) * MAX_PAYMENT_SHARE


static func car_loan_eligible(state: GameState, price: int) -> bool:
	return can_borrow(state) and state.player.money >= car_down_payment(price)


## This year's mortgage and car loan payments.
static func loan_payments_due(state: GameState) -> int:
	var score := state.finances.credit_score
	var cut := rate_cut(state)
	var total := 0
	if state.home != null:
		total += _payment_due(state.home.mortgage, loan_rate(score, cut), state.home.mortgage_years)
	for car in state.cars:
		total += _payment_due(car.loan, car_loan_rate(score, cut), car.loan_years)
	return total


## Clears debts, takes items and most investments, resets cash to 0 and marks the record.
static func declare_bankruptcy(state: GameState) -> void:
	var f := state.finances
	state.debt = 0
	if state.home != null:
		state.home.mortgage = 0
		state.home.mortgage_years = 0
	for car in state.cars:
		car.loan = 0
		car.loan_years = 0
	f.items.clear()
	var total := f.investment_total()
	if total > BANKRUPT_KEEP_INVESTMENTS:
		for id in f.investment_ids():
			f.investments[id] = int(f.investments[id]) * BANKRUPT_KEEP_INVESTMENTS / total
	state.player.money = 0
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
	var score := state.finances.credit_score
	var cut := rate_cut(state)
	var home := state.home
	if home != null and home.mortgage > 0:
		var rate := loan_rate(score, cut)
		var payment := _payment_due(home.mortgage, rate, home.mortgage_years)
		home.mortgage += roundi(home.mortgage * rate) - payment
		home.mortgage_years = maxi(0, home.mortgage_years - 1)
	for car in state.cars:
		if car.loan > 0:
			var rate := car_loan_rate(score, cut)
			car.loan += roundi(car.loan * rate) - _payment_due(car.loan, rate, car.loan_years)
			car.loan_years = maxi(0, car.loan_years - 1)


func _add_unpaid_interest(state: GameState) -> void:
	var score := state.finances.credit_score
	var cut := rate_cut(state)
	if state.home != null and state.home.mortgage > 0:
		state.home.mortgage += roundi(state.home.mortgage * loan_rate(score, cut))
	for car in state.cars:
		if car.loan > 0:
			car.loan += roundi(car.loan * car_loan_rate(score, cut))


# "trust_fund" bonus: a one-time gift on turning 18.
func _pay_trust_fund(state: GameState) -> void:
	var fund := Bonuses.whole(state.bonuses, "trust_fund")
	if fund <= 0 or state.player.age != ADULT_AGE:
		return
	state.player.money += fund
	state.log_entry(TextFormat.line(
			"A trust fund I didn't know about paid out %s. Thanks, ancestors.")
			% TextFormat.money(fund))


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
