class_name Finances
extends RefCounted
## Credit, investments, luxury items, the will and the housing market.

const CREDIT_MIN := 300
const CREDIT_MAX := 850
const CREDIT_START := 650
const MARKET_START := 1000  # index in thousandths (1000 = 1.0x)

var credit_score: int = CREDIT_START
var missed_payments: int = 0  # consecutive years
var investments: Dictionary = {}  # investment id -> int value
var items: Array[String] = []  # item ids owned
var will: Dictionary = {}  # person id (String) -> percent (int)
var bankrupt_years: int = 0  # years left with a bankruptcy on record
var market: Dictionary = {"housing": MARKET_START}


func add_credit(delta: int) -> void:
	credit_score = clampi(credit_score + delta, CREDIT_MIN, CREDIT_MAX)


func housing_index() -> int:
	return int(market.get("housing", MARKET_START))


func investment_total() -> int:
	var total := 0
	for id: String in investments:
		total += int(investments[id])
	return total


## Investment ids in sorted order, so iteration doesn't depend on load order.
func investment_ids() -> Array[String]:
	var ids: Array[String] = []
	for id: String in investments:
		ids.append(id)
	ids.sort()
	return ids


func will_total() -> int:
	var total := 0
	for id: String in will:
		total += int(will[id])
	return total


func to_dict() -> Dictionary:
	return {
		"credit_score": credit_score,
		"missed_payments": missed_payments,
		"investments": investments.duplicate(),
		"items": items.duplicate(),
		"will": will.duplicate(),
		"bankrupt_years": bankrupt_years,
		"market": market.duplicate(),
	}


static func from_dict(d: Dictionary) -> Finances:
	var f := Finances.new()
	f.credit_score = int(d.get("credit_score", CREDIT_START))
	f.missed_payments = int(d.get("missed_payments", 0))
	f.investments = DataLoader.int_values(d.get("investments", {}))
	var saved_items: Array = d.get("items", [])
	for id: Variant in saved_items:
		f.items.append(String(id))
	f.will = DataLoader.int_values(d.get("will", {}))
	f.bankrupt_years = int(d.get("bankrupt_years", 0))
	f.market = {"housing": MARKET_START}
	f.market.merge(DataLoader.int_values(d.get("market", {})), true)
	return f
