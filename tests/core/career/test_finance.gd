extends GutTest
## FinanceSystem basics: tax, lifestyle costs, student debt and pension.
## Housing, loans and credit are covered in tests/core/money/.

var careers: Careers
var assets: Assets
var state: GameState
var system: FinanceSystem


func before_all() -> void:
	careers = Careers.new()
	careers.load_files("res://tests/fixtures/careers.json", "res://tests/fixtures/majors.json")
	assets = Assets.new()
	assets.load_file("res://tests/fixtures/assets.json")
	system = FinanceSystem.new(assets)


func before_each() -> void:
	state = GameState.new_life(1, 2000)
	state.player.age = 30


func test_salary_taxed_and_lifestyle_paid() -> void:
	_give_job(50000)
	system.on_year(state)
	# net 40000, lifestyle 4000 + 40% of 40000
	assert_eq(state.player.money, 40000 - 20000)


func test_debt_repaid_from_net_salary_above_threshold() -> void:
	_give_job(50000)
	state.debt = 10000
	system.on_year(state)
	# 10% of the net 40000 above the 20000 threshold
	assert_eq(state.debt, 8000)
	assert_eq(state.player.money, 20000 - 2000)


func test_debt_repayment_capped_at_debt() -> void:
	_give_job(50000)
	state.debt = 1000
	system.on_year(state)
	assert_eq(state.debt, 0)
	assert_eq(state.player.money, 20000 - 1000)


func test_unemployed_adult_benefit_covers_lifestyle_and_no_repayment() -> void:
	state.debt = 5000
	system.on_year(state)
	assert_eq(state.player.money, FinanceSystem.UNEMPLOYMENT_BENEFIT - 4000)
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
	# pension counts as income: 4000 + 40% of 20000
	assert_eq(state.player.money, 20000 - 12000)


func test_helpers() -> void:
	assert_eq(FinanceSystem.net_salary(62000), 49600)
	assert_eq(FinanceSystem.lifestyle_cost(0), 4000)
	assert_eq(FinanceSystem.lifestyle_cost(40000), 20000)
	assert_eq(FinanceSystem.child_cost(0), 1500, "floor")
	assert_eq(FinanceSystem.child_cost(40000), 4000)
	assert_eq(FinanceSystem.pension_for(85000), 34000)


func _give_job(salary: int) -> void:
	state.job = Job.new()
	state.job.career_id = "clerk"
	state.job.salary = salary
