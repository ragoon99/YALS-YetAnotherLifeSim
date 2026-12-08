extends GutTest
## FinanceSystem: tax, living costs, debt repayment and pension.

var careers: Careers
var state: GameState
var system := FinanceSystem.new()


func before_all() -> void:
	careers = Careers.new()
	careers.load_files("res://tests/fixtures/careers.json", "res://tests/fixtures/majors.json")


func before_each() -> void:
	state = GameState.new_life(1, 2000)
	state.player.age = 30


func _give_job(salary: int) -> void:
	state.job = Job.new()
	state.job.career_id = "clerk"
	state.job.salary = salary


func test_salary_taxed_and_living_costs_paid() -> void:
	_give_job(50000)
	system.on_year(state)
	# net 40000, living costs 8000 + 25% of 40000
	assert_eq(state.player.money, 40000 - 18000)


func test_debt_repaid_from_net_salary() -> void:
	_give_job(50000)
	state.debt = 10000
	system.on_year(state)
	assert_eq(state.debt, 6000)
	assert_eq(state.player.money, 22000 - 4000)


func test_debt_repayment_capped_at_debt() -> void:
	_give_job(50000)
	state.debt = 1000
	system.on_year(state)
	assert_eq(state.debt, 0)
	assert_eq(state.player.money, 22000 - 1000)


func test_unemployed_adult_pays_living_costs_and_no_repayment() -> void:
	state.debt = 5000
	system.on_year(state)
	assert_eq(state.player.money, -8000)
	assert_eq(state.debt, 5000)


func test_children_and_students_pay_nothing() -> void:
	state.player.age = 10
	system.on_year(state)
	assert_eq(state.player.money, 0)
	state.player.age = 20
	state.education.stage = "university"
	system.on_year(state)
	assert_eq(state.player.money, 0)


func test_student_with_part_time_job_keeps_net_pay() -> void:
	state.player.age = 20
	state.education.stage = "university"
	_give_job(10000)
	system.on_year(state)
	assert_eq(state.player.money, 8000)


func test_retirement_pension() -> void:
	state.player.age = 65
	_give_job(50000)
	var text := Work.do_option(state, careers, "retire")
	assert_string_contains(text, "$20,000")
	assert_true(state.retired)
	assert_null(state.job)
	assert_eq(state.pension, 20000)
	system.on_year(state)
	# pension counts as income: 8000 + 25% of 20000
	assert_eq(state.player.money, 20000 - 13000)


func test_helpers() -> void:
	assert_eq(FinanceSystem.net_salary(62000), 49600)
	assert_eq(FinanceSystem.living_costs(0), 8000)
	assert_eq(FinanceSystem.pension_for(85000), 34000)
