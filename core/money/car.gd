class_name Car
extends RefCounted
## A car the player owns, maybe with a loan.

var def_id: String = ""
var value: int = 0
var condition: int = 100  # 0–100
var loan: int = 0  # remaining principal
var loan_years: int = 0  # yearly payments left on the loan
var years_owned: int = 0


func add_condition(delta: int) -> void:
	condition = clampi(condition + delta, 0, 100)


func to_dict() -> Dictionary:
	return {
		"def_id": def_id,
		"value": value,
		"condition": condition,
		"loan": loan,
		"loan_years": loan_years,
		"years_owned": years_owned,
	}


static func from_dict(d: Dictionary) -> Car:
	var c := Car.new()
	c.def_id = String(d.get("def_id", ""))
	c.value = int(d.get("value", 0))
	c.condition = int(d.get("condition", 100))
	c.loan = int(d.get("loan", 0))
	c.loan_years = int(d.get("loan_years", 0))
	c.years_owned = int(d.get("years_owned", 0))
	return c
