class_name Ledger
extends RefCounted
## The books of my life: for every age what each part of it brought in and cost (see MoneyView for
## what they're called). Whoever changes my money doesn't write here. After each step settle() books
## what my money did since the last one, so the books always add up; note() books a part of a step
## that mixes several. Nothing here changes the life itself.

## Parts that go by another name when they bring money in.
const INCOME := {
	"gifts": "cash_gifts",
	"hobbies": "gigs",
	"event": "luck",
	"outings": "luck",
	"pets": "show",
	"study": "grant",
	"crime": "loot",
	"stolen": "luck",
	"dates": "luck",
	"living": "luck",
}
## Which part an activity, a minigame or a money option belongs to, by the start of its id.
const ACTIVITIES := {
	"crime": "crime", "prison": "court", "care": "living", "health": "health", "clean": "health",
	"pets": "pets", "hobby": "hobbies", "social": "fame", "meet": "dates", "date_male": "dates",
	"date_female": "dates", "adopt": "adoption", "lemon": "jobs", "odd": "jobs",
}
const MINIGAMES := {"date": "dates", "heist": "crime", "escape": "crime", "quiz": "study"}
const MONEY := {
	"rent": "rent", "stop_renting": "rent", "buy": "homes", "sell_home": "homes",
	"renovate": "repairs", "refinance": "mortgage", "borrow": "loans", "paydebt": "loans",
	"car": "cars", "sellcar": "cars", "mod": "car_costs", "service": "car_costs",
	"invest": "shares", "withdraw": "shares", "item": "things", "sellitem": "things",
	"frugal": "living", "vac": "trips", "city": "moving", "visa": "moving",
}
const SOLD := {"home": "homes", "prop": "homes", "car": "cars", "inv": "shares", "item": "things"}

## One per age that something happened at, oldest first: {"age", "parts": {part: [in, out, times]},
## "worth" (net worth when the year ended), "moves": {what: [amount, name]}}.
var years: Array[Dictionary] = []
## My money as far as the books know.
var balance := 0
var is_open := false
## The first age whose books are complete: a life from before there were any starts later.
var from_age := 0


## Starts the books, for a new life and for one that had none yet.
static func open(state: GameState) -> void:
	var books := state.finances.ledger
	if books.is_open:
		return
	books.is_open = true
	books.balance = state.player.money
	books.from_age = 0 if state.player.age == 0 else state.player.age + 1
	if state.finances.knows_last_net_worth and state.player.age > 0:
		books.years.append({"age": state.player.age - 1, "parts": {},
				"worth": state.finances.last_net_worth})


## Books whatever my money did since the last time under this part.
static func settle(state: GameState, part: String) -> void:
	var books := state.finances.ledger
	if not books.is_open:
		return
	var change := state.player.money - books.balance
	if change != 0:
		note(state, INCOME.get(part, part) if change > 0 else part, change)


## Books an amount under a part: above 0 it came in, below 0 it went out.
static func note(state: GameState, part: String, amount: int) -> void:
	var books := state.finances.ledger
	if not books.is_open or amount == 0:
		return
	var parts: Dictionary = books._year(state.player.age)["parts"]
	var line: Array = parts.get_or_add(part, [0, 0, 0])
	line[0 if amount > 0 else 1] += absi(amount)
	line[2] += 1
	books.balance += amount


## Remembers something that changed what I'm worth, for My life. who: a name, "" for nobody.
static func move(state: GameState, what: String, amount: int, who := "") -> void:
	var books := state.finances.ledger
	if not books.is_open or amount == 0:
		return
	var moves: Dictionary = books._year(state.player.age).get_or_add("moves", {})
	var now: Array = moves.get(what, [0, who])
	moves[what] = [int(now[0]) + amount, who if not who.is_empty() else String(now[1])]


## The year is over: what I'm worth at the end of it.
static func close_year(state: GameState, worth: int) -> void:
	if state.finances.ledger.is_open:
		state.finances.ledger._year(state.player.age)["worth"] = worth


## Which part an option of LifeSession.do_activity belongs to.
static func of_activity(option_id: String) -> String:
	return ACTIVITIES.get(option_id.get_slice(":", 0), "outings")


static func of_minigame(option_id: String) -> String:
	return MINIGAMES.get(Minigames.kind_of(option_id), "rest")


static func of_money(option_id: String) -> String:
	var parts := option_id.split(":")
	if parts[0] == "sell" and parts.size() > 1:
		return SOLD.get(parts[1], "rest")
	return MONEY.get(parts[0], "rest")


## The books of one age, {} if there are none.
func at(age: int) -> Dictionary:
	for i in range(years.size() - 1, -1, -1):
		if years[i]["age"] == age:
			return years[i]
	return {}


func to_dict() -> Dictionary:
	return {"years": years.duplicate(true), "balance": balance, "open": is_open, "from": from_age}


static func from_dict(d: Dictionary) -> Ledger:
	var books := Ledger.new()
	books.is_open = bool(d.get("open", false))
	books.balance = int(d.get("balance", 0))
	books.from_age = int(d.get("from", 0))
	for saved: Dictionary in d.get("years", []):
		var year := {"age": int(saved["age"]), "parts": {}}
		var parts: Dictionary = saved.get("parts", {})
		for part: String in parts:
			var line: Array = parts[part]
			year["parts"][part] = [int(line[0]), int(line[1]), int(line[2])]
		if saved.has("worth"):
			year["worth"] = int(saved["worth"])
		if saved.has("moves"):
			var moves: Dictionary = saved["moves"]
			year["moves"] = {}
			for what: String in moves:
				var line: Array = moves[what]
				year["moves"][what] = [int(line[0]), String(line[1])]
		books.years.append(year)
	return books


func _year(age: int) -> Dictionary:
	if years.is_empty() or years[-1]["age"] != age:
		years.append({"age": age, "parts": {}})
	return years[-1]
