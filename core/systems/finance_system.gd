class_name FinanceSystem
extends LifeSystem
## Yearly money flow: salary after a flat tax, living costs, student debt and pension.
## Step 5 (money & assets) replaces this with a fuller economy.

const TAX_RATE := 0.2
const ADULT_AGE := 18
const BASE_LIVING_COST := 8000
const LIVING_COST_SHARE := 0.25
const DEBT_REPAYMENT_SHARE := 0.1
const PENSION_SHARE := 0.4


func on_year(state: GameState) -> void:
	var p := state.player
	var net := net_salary(state.job.salary) if state.job != null else 0
	# Pension counts as income for living costs but doesn't repay student debt.
	var income := net + (state.pension if state.retired else 0)
	p.money += income
	if p.age >= ADULT_AGE and not state.education.in_school():
		p.money -= living_costs(income)
	if state.debt > 0 and net > 0:
		var payment := mini(state.debt, roundi(net * DEBT_REPAYMENT_SHARE))
		state.debt -= payment
		p.money -= payment


static func net_salary(gross: int) -> int:
	return roundi(gross * (1.0 - TAX_RATE))


static func living_costs(net_income: int) -> int:
	return BASE_LIVING_COST + roundi(net_income * LIVING_COST_SHARE)


static func pension_for(salary: int) -> int:
	return roundi(salary * PENSION_SHARE)
