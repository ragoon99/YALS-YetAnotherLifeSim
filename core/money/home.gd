class_name Home
extends RefCounted
## The place the player lives in, rented or owned. Owned homes carry a value and maybe a mortgage.

var def_id: String = ""
var value: int = 0  # market value; 0 for rentals
var condition: int = 100  # 0–100
var mortgage: int = 0  # remaining principal
var mortgage_years: int = 0  # yearly payments left on the mortgage
var rented: bool = false
var years_owned: int = 0  # years lived here


func is_owned() -> bool:
	return not rented


func add_condition(delta: int) -> void:
	condition = clampi(condition + delta, 0, 100)


## Value of a home: def price × housing index (thousandths) × (0.6 + 0.4 × condition/100).
static func market_value(price: int, index: int, condition_value: int) -> int:
	return roundi(price * index / 1000.0 * (0.6 + 0.4 * condition_value / 100.0))


func to_dict() -> Dictionary:
	return {
		"def_id": def_id,
		"value": value,
		"condition": condition,
		"mortgage": mortgage,
		"mortgage_years": mortgage_years,
		"rented": rented,
		"years_owned": years_owned,
	}


static func from_dict(d: Dictionary) -> Home:
	var h := Home.new()
	h.def_id = String(d.get("def_id", ""))
	h.value = int(d.get("value", 0))
	h.condition = int(d.get("condition", 100))
	h.mortgage = int(d.get("mortgage", 0))
	h.mortgage_years = int(d.get("mortgage_years", 0))
	h.rented = bool(d.get("rented", false))
	h.years_owned = int(d.get("years_owned", 0))
	return h
