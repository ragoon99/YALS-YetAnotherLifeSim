class_name Finances
extends RefCounted
## Credit, investments, luxury items, the will, a personal loan and the housing market.

const CREDIT_MIN := 300
const CREDIT_MAX := 850
const CREDIT_START := 650
const MARKET_START := 1000  # index in thousandths (1000 = 1.0x)
const RETURN_YEARS := 5  # yearly returns kept per investment

var credit_score: int = CREDIT_START
var missed_payments: int = 0  # consecutive years
var investments: Dictionary = {}  # investment id -> int value
var items: Array[String] = []  # item ids owned
## My will (see Will): who gets how much of my money, person id (String) -> percent. What isn't
## in it goes to my family as usual.
var will: Dictionary = {}
var will_things := ""  # "" = sold, Will.FAIR or the id of the person who gets them all
var gifts: Dictionary = {}  # piece id -> id of the person who gets it, before anything else
var bankrupt_years: int = 0  # years left with a bankruptcy on record
var market: Dictionary = {"housing": MARKET_START}
## One personal loan at a time: remaining principal, yearly payments left, fixed yearly rate.
var loan: int = 0
var loan_years: int = 0
var loan_rate: float = 0.0
var last_net_worth: int = 0  # a year ago, for the change shown on the Assets tab
var knows_last_net_worth := false  # false until a year has been recorded (new life, old save)
## Investment id -> its last yearly returns in basis points (1% = 100), oldest first.
var returns: Dictionary = {}
var last_investments: Dictionary = {}  # investment id -> value a year ago
var put_in: Dictionary = {}  # investment id -> money put in, less what was cashed out
var stocks: StockMarket = StockMarket.new()  # share prices, and the shares I own
var collection: Collection = Collection.new()  # valuables, and what they go for
var ledger: Ledger = Ledger.new()  # what came in and went out, year by year


func add_credit(delta: int) -> void:
	credit_score = clampi(credit_score + delta, CREDIT_MIN, CREDIT_MAX)


func housing_index() -> int:
	return int(market.get("housing", MARKET_START))


## Everything invested: shares and funds.
func investment_total() -> int:
	var total := stocks.total()
	for id: String in investments:
		total += int(investments[id])
	return total


func has_investments() -> bool:
	return not investments.is_empty() or not stocks.owned().is_empty()


## Changes the worth of every fund by a share of it (-0.3 = -30%); empty ones are dropped.
func scale_funds(amount: float) -> void:
	for id in investment_ids():
		var value := roundi(int(investments[id]) * (1.0 + amount))
		if value > 0:
			investments[id] = value
		else:
			investments.erase(id)


## Drops a fund I no longer hold, with its history.
func forget(id: String) -> void:
	for kept: Dictionary in [investments, put_in, returns, last_investments]:
		kept.erase(id)


## Investment ids in sorted order, so iteration doesn't depend on load order.
func investment_ids() -> Array[String]:
	var ids: Array[String] = []
	for id: String in investments:
		ids.append(id)
	ids.sort()
	return ids


## Records one year's return for an investment, keeping the last RETURN_YEARS.
func add_return(id: String, basis_points: int) -> void:
	var list: Array = returns.get(id, [])
	list.append(basis_points)
	while list.size() > RETURN_YEARS:
		list.pop_front()
	returns[id] = list


func returns_of(id: String) -> Array[int]:
	var out: Array[int] = []
	for v: Variant in returns.get(id, []):
		out.append(int(v))
	return out


func to_dict() -> Dictionary:
	return {
		"credit_score": credit_score,
		"missed_payments": missed_payments,
		"investments": investments.duplicate(),
		"items": items.duplicate(),
		"will": will.duplicate(),
		"will_things": will_things,
		"gifts": gifts.duplicate(),
		"bankrupt_years": bankrupt_years,
		"market": market.duplicate(),
		"loan": loan,
		"loan_years": loan_years,
		"loan_rate": loan_rate,
		"last_net_worth": last_net_worth,
		"knows_last_net_worth": knows_last_net_worth,
		"returns": returns.duplicate(true),
		"last_investments": last_investments.duplicate(),
		"put_in": put_in.duplicate(),
		"stocks": stocks.to_dict(),
		"collection": collection.to_dict(),
		"ledger": ledger.to_dict(),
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
	f.will_things = String(d.get("will_things", ""))
	f.gifts = DataLoader.int_values(d.get("gifts", {}))
	f.bankrupt_years = int(d.get("bankrupt_years", 0))
	f.market = {"housing": MARKET_START}
	f.market.merge(DataLoader.int_values(d.get("market", {})), true)
	f.loan = int(d.get("loan", 0))
	f.loan_years = int(d.get("loan_years", 0))
	f.loan_rate = float(d.get("loan_rate", 0.0))
	f.last_net_worth = int(d.get("last_net_worth", 0))
	f.knows_last_net_worth = bool(d.get("knows_last_net_worth", false))
	var saved_returns: Dictionary = d.get("returns", {})
	for id: String in saved_returns:
		var list: Array = saved_returns[id]
		f.returns[id] = list.map(func(v: Variant) -> int: return int(v))
	f.last_investments = DataLoader.int_values(d.get("last_investments", {}))
	# Older saves didn't track what went in: today's value stands in for it.
	f.put_in = DataLoader.int_values(d.get("put_in", f.investments))
	f.stocks = StockMarket.from_dict(d.get("stocks", {}))
	f.collection = Collection.from_dict(d.get("collection", {}))
	f.ledger = Ledger.from_dict(d.get("ledger", {}))
	return f
