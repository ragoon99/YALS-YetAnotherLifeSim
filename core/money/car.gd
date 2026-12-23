class_name Car
extends RefCounted
## A car the player owns, maybe with a loan, a service plan, insurance and mods.

var def_id: String = ""
var value: int = 0
var condition: int = 100  # 0–100
var loan: int = 0  # remaining principal
var loan_years: int = 0  # yearly payments left on the loan
var years_owned: int = 0
var serviced: bool = false  # yearly service plan: wears out slower
var insured: bool = false
var mods: Array[String] = []  # mod ids (assets.json "mods")
var last_value: int = 0  # value a year ago, for the change shown on the Assets tab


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
		"serviced": serviced,
		"insured": insured,
		"mods": mods.duplicate(),
		"last_value": last_value,
	}


static func from_dict(d: Dictionary) -> Car:
	var c := Car.new()
	c.def_id = String(d.get("def_id", ""))
	c.value = int(d.get("value", 0))
	c.condition = int(d.get("condition", 100))
	c.loan = int(d.get("loan", 0))
	c.loan_years = int(d.get("loan_years", 0))
	c.years_owned = int(d.get("years_owned", 0))
	c.serviced = bool(d.get("serviced", false))
	c.insured = bool(d.get("insured", false))
	var saved_mods: Array = d.get("mods", [])
	for id: Variant in saved_mods:
		c.mods.append(String(id))
	c.last_value = int(d.get("last_value", c.value))
	return c
