extends GutTest
## FinanceSystem: housing and child costs, living situation, loans, missed payments,
## repossession, foreclosure, bankruptcy and the credit score.

var assets: Assets
var state: GameState
var system: FinanceSystem


func before_all() -> void:
	assets = Assets.new()
	assets.load_file("res://tests/fixtures/assets.json")
	system = FinanceSystem.new(assets)


func before_each() -> void:
	state = GameState.new_life(3, 2000)
	state.assets = assets
	state.player.age = 30
	state.player.set_stat("happiness", 50)


func test_loan_rates() -> void:
	assert_almost_eq(FinanceSystem.loan_rate(650), 0.06, 0.0001)
	assert_almost_eq(FinanceSystem.loan_rate(850), 0.03, 0.0001, "clamped at 3%")
	assert_almost_eq(FinanceSystem.loan_rate(300), 0.12, 0.0001, "clamped at 12%")
	assert_almost_eq(FinanceSystem.car_loan_rate(650), 0.08, 0.0001)


func test_annuity_payment() -> void:
	assert_eq(FinanceSystem.annuity(100000, 0.06, 30), 7265)
	assert_eq(FinanceSystem.annuity(96000, 0.06, 30), 6974)
	assert_eq(FinanceSystem.annuity(1000, 0.1, 1), 1100, "last year pays principal plus interest")
	assert_eq(FinanceSystem.annuity(0, 0.06, 30), 0)
	assert_eq(FinanceSystem.mortgage_quote(120000, 650), 6974)
	assert_eq(FinanceSystem.car_loan_quote(18000, 650), 4057)


func test_mortgage_eligibility() -> void:
	_give_job(30000)  # net 24000: payments up to 7200 a year
	state.player.money = 24000
	assert_true(FinanceSystem.mortgage_eligible(state, 120000))
	state.player.money = 23999
	assert_false(FinanceSystem.mortgage_eligible(state, 120000), "needs 20% down")
	state.player.money = 24000
	state.finances.credit_score = 579
	assert_false(FinanceSystem.mortgage_eligible(state, 120000), "needs a score of 580")
	state.finances.credit_score = 650
	state.finances.bankrupt_years = 1
	assert_false(FinanceSystem.mortgage_eligible(state, 120000), "not with a bankruptcy on record")
	state.finances.bankrupt_years = 0
	_give_job(29000)  # net 23200: up to 6960, payment is 6974
	assert_false(FinanceSystem.mortgage_eligible(state, 120000), "payment over 30% of income")
	state.player.age = 17
	assert_false(FinanceSystem.can_borrow(state))


func test_mortgage_payment_reduces_principal() -> void:
	_give_job(50000)
	_owned_home("studio", 96000)
	system.on_year(state)
	assert_eq(state.home.mortgage, 94786)
	assert_eq(state.home.mortgage_years, 29)
	# net 40000 - lifestyle 20000 - upkeep 1200 - payment 6974
	assert_eq(state.player.money, 40000 - 20000 - 1200 - 6974)
	assert_eq(state.finances.credit_score, 650 + 15, "paid year plus a loan paid on time")


func test_mortgage_is_paid_off_at_term() -> void:
	_give_job(500000)
	_owned_home("studio", 10000)
	state.home.mortgage_years = 2
	system.on_year(state)
	system.on_year(state)
	assert_eq(state.home.mortgage, 0)
	assert_eq(state.home.mortgage_years, 0)
	assert_eq(FinanceSystem.loan_payments_due(state), 0)


func test_car_loan_payment() -> void:
	_give_job(50000)
	var car := _car_with_loan(16200)
	system.on_year(state)
	assert_eq(car.loan, 16200 + 1296 - 4057)
	assert_eq(car.loan_years, 4)


func test_rent_and_happiness() -> void:
	_give_job(50000)
	var home := Home.new()
	home.def_id = "condo"
	home.rented = true
	state.home = home
	system.on_year(state)
	assert_eq(state.player.money, 40000 - 20000 - 12000)
	assert_eq(state.player.get_stat("happiness"), 51, "condo gives +1 a year")
	assert_eq(FinanceSystem.living_situation(state), "rent")


func test_upkeep_for_owners() -> void:
	_owned_home("suburban_house", 0)
	assert_eq(FinanceSystem.housing_cost(state, assets), 4000)
	assert_eq(FinanceSystem.living_situation(state), "own")


func test_child_costs() -> void:
	_add_relation("child", 5)
	_add_relation("child", 12)
	_add_relation("child", 20)
	var dead := _add_relation("child", 3)
	dead.person.alive = false
	assert_eq(FinanceSystem.children_cost(state), 3000, "two minors at the floor (no income)")
	system.on_year(state)
	# The unemployment benefit covers the 4000 lifestyle base.
	assert_eq(state.player.money, FinanceSystem.UNEMPLOYMENT_BENEFIT - 4000 - 3000)
	_give_job(50000)
	assert_eq(FinanceSystem.children_cost(state), 8000, "10% of net 40000 each")


func test_living_with_parents_rules() -> void:
	state.player.age = 10
	assert_eq(FinanceSystem.living_situation(state), "parents", "minors always live with parents")
	state.player.age = 20
	assert_eq(FinanceSystem.living_situation(state), "couch", "no parent alive")
	var mom := _add_relation("mother", 50)
	assert_eq(FinanceSystem.living_situation(state), "parents")
	system.on_year(state)
	assert_eq(state.player.get_stat("happiness"), 50, "no penalty before 25")
	state.player.age = 26
	system.on_year(state)
	assert_eq(state.player.get_stat("happiness"), 48)
	state.player.age = 30
	assert_eq(FinanceSystem.living_situation(state), "couch", "too old to stay")
	system.on_year(state)
	assert_eq(state.player.get_stat("happiness"), 43)
	state.player.age = 22
	mom.person.alive = false
	assert_eq(FinanceSystem.living_situation(state), "couch")


func test_paid_year_raises_credit_to_cap() -> void:
	_give_job(50000)
	state.finances.credit_score = 845
	state.finances.missed_payments = 1
	system.on_year(state)
	assert_eq(state.finances.credit_score, 850)
	assert_eq(state.finances.missed_payments, 0)


func test_missed_payment_threshold() -> void:
	_give_job(20000)  # net 16000: limit is -(10000 + 8000)
	assert_eq(FinanceSystem.missed_limit(16000), -18000)
	# After the year: -20000 + 16000 - lifestyle 8400 = -12400, above the limit.
	state.player.money = -20000
	system.on_year(state)
	assert_eq(state.finances.missed_payments, 0)
	state.player.money = -30000
	system.on_year(state)
	assert_eq(state.finances.missed_payments, 1)
	assert_eq(state.finances.credit_score, 660 - 60)


func test_missed_loan_payment_adds_interest() -> void:
	var car := _car_with_loan(10000)
	state.player.money = -50000
	system.on_year(state)
	assert_eq(car.loan, 10800, "unpaid, so the interest is added")
	assert_eq(car.loan_years, 5)
	assert_eq(state.player.money, -54000 + FinanceSystem.UNEMPLOYMENT_BENEFIT,
			"the payment wasn't taken")


func test_missed_payments_lead_to_repossession_foreclosure_and_bankruptcy() -> void:
	var home := _owned_home("studio", 90000)
	_car_with_loan(10000)
	var paid_car := Car.new()
	paid_car.def_id = "used_hatchback"
	paid_car.value = 4000
	state.cars.append(paid_car)
	state.debt = 20000
	state.finances.items.append("designer_watch")
	state.finances.investments = {"index_fund": 30000, "crypto": 10000}
	state.player.money = -50000
	system.on_year(state)
	assert_eq(state.finances.missed_payments, 1)
	assert_eq(state.cars.size(), 2)
	system.on_year(state)
	assert_eq(state.finances.missed_payments, 2)
	assert_eq(state.cars, [paid_car] as Array[Car], "financed car repossessed, paid one kept")
	assert_eq(state.home, home)
	system.on_year(state)
	assert_null(state.home, "foreclosed")
	# Still far below the limit: bankruptcy.
	assert_eq(state.player.money, 0)
	assert_eq(state.debt, 0)
	assert_eq(state.finances.credit_score, 450)
	assert_eq(state.finances.bankrupt_years, 7)
	assert_eq(state.finances.missed_payments, 0)
	assert_true(state.finances.items.is_empty())
	assert_eq(state.finances.investments, {"index_fund": 7500, "crypto": 2500})
	assert_false(FinanceSystem.can_borrow(state))
	var log_text := "\n".join(state.life_log.map(func(e: Dictionary) -> String: return e["text"]))
	assert_string_contains(log_text, "repossessed my Used sedan")
	assert_string_contains(log_text, "foreclosed on my Studio apartment")
	assert_string_contains(log_text, "bankruptcy")


func test_renters_get_evicted_after_three_missed_years() -> void:
	var home := Home.new()
	home.def_id = "studio"
	home.rented = true
	state.home = home
	state.player.money = -50000
	for i in 3:
		system.on_year(state)
	assert_null(state.home)
	assert_eq(state.finances.bankrupt_years, 7)


func test_bankruptcy_record_expires() -> void:
	_give_job(50000)
	state.finances.bankrupt_years = 2
	system.on_year(state)
	assert_eq(state.finances.bankrupt_years, 1)
	system.on_year(state)
	assert_eq(state.finances.bankrupt_years, 0)
	assert_true(FinanceSystem.can_borrow(state))


func test_student_debt_repaid_above_threshold() -> void:
	state.debt = 50000
	assert_eq(FinanceSystem.debt_repayment(state, 15000), 0, "below the threshold")
	assert_eq(FinanceSystem.debt_repayment(state, 60000), 4000)
	state.debt = 1000
	assert_eq(FinanceSystem.debt_repayment(state, 60000), 1000, "never more than owed")


func test_unemployment_benefit_for_jobless_adults() -> void:
	assert_eq(FinanceSystem.unemployment_benefit(state), FinanceSystem.UNEMPLOYMENT_BENEFIT)
	state.job = Job.new()
	assert_eq(FinanceSystem.unemployment_benefit(state), 0)
	state.job = null
	state.retired = true
	assert_eq(FinanceSystem.unemployment_benefit(state), 0)
	state.retired = false
	state.legal.imprison(2)
	assert_eq(FinanceSystem.unemployment_benefit(state), 0)
	state.legal.release()
	state.player.age = 16
	assert_eq(FinanceSystem.unemployment_benefit(state), 0)


func _give_job(salary: int) -> void:
	state.job = Job.new()
	state.job.career_id = "clerk"
	state.job.salary = salary


func _add_relation(kind: String, age: int) -> Relationship:
	var c := LifeCharacter.new()
	c.id = state.take_person_id()
	c.first_name = kind.capitalize()
	c.age = age
	return state.add_relation(Relationship.create(c, kind, 50, state.player.age))


func _owned_home(def_id: String, mortgage: int) -> Home:
	var home := Home.new()
	home.def_id = def_id
	home.value = 120000
	home.mortgage = mortgage
	home.mortgage_years = FinanceSystem.MORTGAGE_YEARS if mortgage > 0 else 0
	state.home = home
	return home


func _car_with_loan(loan: int) -> Car:
	var car := Car.new()
	car.def_id = "used_sedan"
	car.value = 15000
	car.loan = loan
	car.loan_years = FinanceSystem.CAR_LOAN_YEARS
	state.cars.append(car)
	return car
