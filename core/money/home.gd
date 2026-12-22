class_name Home
extends RefCounted
## A home, rented or owned: the one the player lives in, or a rental property with tenants.
## Owned homes carry a value and maybe a mortgage at a rate fixed when it was taken out.

var def_id: String = ""
var value: int = 0  # market value; 0 for rentals
var condition: int = 100  # 0–100
var mortgage: int = 0  # remaining principal
var mortgage_years: int = 0  # yearly payments left on the mortgage
var mortgage_rate: float = 0.0  # yearly, fixed until refinanced
var rented: bool = false
var years_owned: int = 0  # years lived here
var hood: String = ""  # neighbourhood id (assets.json "hoods"); "" for rentals and old saves
var insured: bool = false
## Price drift from the neighbourhood's growth, in thousandths (1000 = none).
var drift: int = 1000
var last_value: int = 0  # value a year ago, for the change shown on the Assets tab
## Rental properties only: the tenants' family name ("" = empty) and the rent raise in percent.
var tenant: String = ""
var rent_raise: int = 0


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
		"mortgage_rate": mortgage_rate,
		"rented": rented,
		"years_owned": years_owned,
		"hood": hood,
		"insured": insured,
		"drift": drift,
		"last_value": last_value,
		"tenant": tenant,
		"rent_raise": rent_raise,
	}


static func from_dict(d: Dictionary) -> Home:
	var h := Home.new()
	h.def_id = String(d.get("def_id", ""))
	h.value = int(d.get("value", 0))
	h.condition = int(d.get("condition", 100))
	h.mortgage = int(d.get("mortgage", 0))
	h.mortgage_years = int(d.get("mortgage_years", 0))
	h.mortgage_rate = float(d.get("mortgage_rate", 0.0))
	h.rented = bool(d.get("rented", false))
	h.years_owned = int(d.get("years_owned", 0))
	h.hood = String(d.get("hood", ""))
	h.insured = bool(d.get("insured", false))
	h.drift = int(d.get("drift", 1000))
	h.last_value = int(d.get("last_value", h.value))
	h.tenant = String(d.get("tenant", ""))
	h.rent_raise = int(d.get("rent_raise", 0))
	return h
