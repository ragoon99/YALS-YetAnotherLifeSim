class_name MoneyView
extends RefCounted
## What the My money page shows (see Ledger): a year as a $100 note, what's mine and what's the
## bank's, and my net worth over the years.

## Where money goes: what the pieces of the note stand for. A part that isn't in one is income, or
## one of SWAPS.
const GROUPS := {
	"live": ["living"],
	"home": ["mortgage", "rent", "upkeep", "home_insurance", "repairs", "rentals", "cover"],
	"tax": ["tax"],
	"debt": ["car_loan", "car_costs", "loan", "student"],
	"kids": ["children", "pets", "adoption"],
	"fun": ["outings", "dates", "gifts", "trips", "hobbies", "casino", "fame"],
}
## The rest of what goes out.
const OTHER := "other"
## Money that turned into something I own or owe, or back: not made and not spent.
const SWAPS: Array[String] = ["homes", "cars", "shares", "things", "loans", "bankrupt", "covered"]
const NOTE := 100
## Income I worked or saved for; the rest was given or found.
const EARNED: Array[String] = ["salary", "severance", "pension", "tenants", "dividends", "fame",
	"gigs", "jobs", "show"]
const NAMED := 3  # incomes told by name
const MOVES := 3
## Parts that can tell what moved my net worth, besides Ledger.move().
const TOLD: Array[String] = ["casino", "loot", "luck", "event", "stolen", "court", "severance"]
## Less than this share of the biggest net worth of my life isn't worth telling.
const WORTH_TELLING := 0.05


## {"age", "made", "spent", "kept", "from" ([{"name", "amount"}], the biggest incomes, the last one
## for all others), "pieces" ([{"group", "name", "sub", "amount", "of_note"}], the biggest first:
## of_note is its part of a $100 note, of what I made or, if that's nothing, of what I spent),
## "kept_of_note", "over" (how much of $100 I spent on top), "swaps" ([{"part", "name", "amount"}])}.
static func year(state: GameState, age: int) -> Dictionary:
	var nets := _nets(state.finances.ledger.at(age))
	var made := 0
	var spent := 0
	var from: Array[Dictionary] = []
	var swaps: Array[Dictionary] = []
	var groups := {}
	for part: String in nets:
		var net := int(nets[part])
		if part in SWAPS:
			swaps.append({"part": part, "name": swap_name(part), "amount": net})
		elif net > 0:
			made += net
			from.append({"name": income_name(part), "amount": net})
		elif net < 0:
			spent -= net
			var group := group_of(part)
			var inside: Dictionary = groups.get_or_add(group, {})
			inside[part] = -net
	var by_amount := func(a: Dictionary, b: Dictionary) -> bool:
		return absi(int(a["amount"])) > absi(int(b["amount"]))
	from.sort_custom(by_amount)
	swaps.sort_custom(by_amount)
	if from.size() > NAMED:
		var rest := 0
		for income: Dictionary in from.slice(NAMED - 1):
			rest += int(income["amount"])
		from.resize(NAMED - 1)
		from.append({"name": TextFormat.line("other"), "amount": rest})
	var pieces: Array[Dictionary] = []
	for group: String in groups:
		pieces.append(_piece(state, age, group, groups[group]))
	pieces.sort_custom(by_amount)
	var kept := made - spent
	var whole := made if made > 0 else spent
	var amounts: Array[int] = []
	for piece in pieces:
		amounts.append(int(piece["amount"]))
	if kept > 0:
		amounts.append(kept)
	var shares := shares_of_note(amounts, whole)
	for i in pieces.size():
		pieces[i]["of_note"] = shares[i]
	return {"age": age, "made": made, "spent": spent, "kept": kept, "from": from, "pieces": pieces,
			"kept_of_note": shares[-1] if kept > 0 else 0,
			"over": roundi(float(-kept) * NOTE / made) if kept < 0 and made > 0 else 0,
			"swaps": swaps}


## Whole numbers for each amount's part of $100 of whole; together they are what the amounts are.
static func shares_of_note(amounts: Array[int], whole: int) -> Array[int]:
	var out: Array[int] = []
	var left: Array[Array] = []
	var total := 0
	for i in amounts.size():
		var exact := float(amounts[i]) * NOTE / maxi(whole, 1)
		out.append(floori(exact))
		left.append([exact - floorf(exact), i])
		total += amounts[i]
	var missing := roundi(float(total) * NOTE / maxi(whole, 1))
	for share in out:
		missing -= share
	left.sort_custom(func(a: Array, b: Array) -> bool:
		return a[0] > b[0] if a[0] != b[0] else a[1] < b[1])
	for i in mini(maxi(missing, 0), left.size()):
		out[int(left[i][1])] += 1
	return out


## The parts of one piece of the note: [{"name", "amount", "times"}], the biggest first.
static func parts(state: GameState, age: int, group: String) -> Array[Dictionary]:
	var books := state.finances.ledger.at(age)
	var nets := _nets(books)
	var out: Array[Dictionary] = []
	for part: String in nets:
		if int(nets[part]) < 0 and part not in SWAPS and group_of(part) == group:
			out.append({"name": cost_name(part), "amount": -int(nets[part]),
					"times": int((books["parts"] as Dictionary)[part][2])})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["amount"]) > int(b["amount"]))
	return out


## Ages with books, oldest first. The one now is always there; the first ones may be missing in a
## life from before there were any.
static func ages(state: GameState) -> Array[int]:
	var out: Array[int] = []
	for books in state.finances.ledger.years:
		if int(books["age"]) >= state.finances.ledger.from_age \
				and int(books["age"]) < state.player.age:
			out.append(int(books["age"]))
	out.append(state.player.age)
	return out


## True while this year's books are missing what came before there were any.
static func is_too_new(state: GameState) -> bool:
	return state.player.age < state.finances.ledger.from_age


## What my next birthday brings if nothing changes: {"amount", "loan" (name of the loan that ends
## first, "" for none), "years"}. {} for whom that says nothing: children, in prison.
static func forecast(state: GameState, assets: Assets) -> Dictionary:
	if state.player.age < FinanceSystem.ADULT_AGE or state.legal.in_prison():
		return {}
	var loan := ""
	var years := 0
	var loans: Array[Array] = []
	if state.finances.loan > 0:
		loans.append([TextFormat.line("My loan"), state.finances.loan_years])
	for car in state.cars:
		if car.loan > 0:
			loans.append([assets.name_of("cars", car.def_id), car.loan_years])
	for home in FinanceSystem.mortgaged_homes(state):
		loans.append([assets.name_of("homes", home.def_id), home.mortgage_years])
	for one: Array in loans:
		if int(one[1]) > 0 and (loan.is_empty() or int(one[1]) < years):
			loan = one[0]
			years = one[1]
	return {"amount": FinanceSystem.next_year(state, assets), "loan": loan, "years": years}


## {"worth", "own", "owe", "have" and "debts"}: rows {"id" (asset id, "" without a sheet), "icon"
## (a key of Icons.ASSETS or an icon), "name", "sub", "amount", "loan" (what the bank's part is, only
## for what can have one)}.
static func holdings(state: GameState, assets: Assets) -> Dictionary:
	var f := state.finances
	var have: Array[Dictionary] = []
	var debts: Array[Dictionary] = []
	var homes: Array[Array] = []
	if state.home != null and state.home.is_owned():
		homes.append(["home", state.home])
	for i in state.properties.size():
		homes.append(["prop:%d" % i, state.properties[i]])
	for entry: Array in homes:
		var home: Home = entry[1]
		var name := assets.name_of("homes", home.def_id)
		have.append(_row(entry[0], "own_home", name, "", home.value, home.mortgage))
		if home.mortgage > 0:
			debts.append(_row(entry[0], "own_home", name, TextFormat.line("%s to go · %.1f%%") % [
					years_text(home.mortgage_years),
					FinanceSystem.mortgage_rate_of(state, home) * 100.0], -home.mortgage))
	for i in state.cars.size():
		var car := state.cars[i]
		var name := assets.name_of("cars", car.def_id)
		have.append(_row("car:%d" % i, "own_car", name, "", car.value, car.loan))
		if car.loan > 0:
			debts.append(_row("car:%d" % i, "own_car", name, TextFormat.line("%s to go")
					% years_text(car.loan_years), -car.loan))
	if state.player.money >= 0:
		have.append(_row("", "assets_pig", TextFormat.line("In the bank"), "", state.player.money))
	else:
		debts.append(_row("", "assets_pig", TextFormat.line("Overdrawn"),
				TextFormat.line("The bank has noticed"), state.player.money))
	if f.investment_total() > 0:
		have.append(_row("market" if f.stocks.total() > 0 else "", "chart",
				TextFormat.line("Shares and funds"), "", f.investment_total()))
	var things := Collecting.total(state, assets)
	for id in f.items:
		things += Estate.item_resale(assets, id)
	if things > 0:
		have.append(_row("mine", "own_things", TextFormat.line("My things"),
				TextFormat.line("At a guess"), things))
	if f.loan > 0:
		debts.append(_row("", "cash_out", TextFormat.line("My loan"), TextFormat.line("%s to go")
				% years_text(f.loan_years), -f.loan))
	if state.debt > 0:
		debts.append(_row("", "school_cap", TextFormat.line("Student debt"),
				TextFormat.line("Paid from my salary"), -state.debt))
	var own := 0
	var owe := 0
	for row in have:
		own += int(row["amount"])
	for row in debts:
		owe += int(row["amount"])
	return {"worth": own + owe, "own": own, "owe": owe, "have": have, "debts": debts}


## My net worth over the years: {"worth" (now), "line" ([{"age", "worth"}]), "moves" ([{"age",
## "name", "sub", "amount"}] by age), "since" (the first age in the books), "totals" ([{"icon",
## "name", "amount"}])}.
static func life(state: GameState, worth: int) -> Dictionary:
	var books := state.finances.ledger
	var line: Array[Dictionary] = []
	var peak := absi(worth)
	for entry in books.years:
		if entry.has("worth") and int(entry["age"]) < state.player.age:
			line.append({"age": int(entry["age"]), "worth": int(entry["worth"])})
			peak = maxi(peak, absi(int(entry["worth"])))
	line.append({"age": state.player.age, "worth": worth})
	var totals := {"made": 0, "tax": 0, "live": 0, "fun": 0}
	var moves: Array[Dictionary] = []
	for entry in books.years:
		var is_whole := int(entry["age"]) >= books.from_age
		var nets := _nets(entry)
		for part: String in nets:
			var net := int(nets[part])
			if part in SWAPS:
				continue
			if not is_whole:
				pass
			elif net > 0:
				if part in EARNED:
					totals["made"] += net
			elif totals.has(group_of(part)):
				totals[group_of(part)] -= net
			if part in TOLD:
				moves.append(_move(int(entry["age"]), part, net))
		var told: Dictionary = entry.get("moves", {})
		for what: String in told:
			var last: Dictionary = {}
			for earlier in moves:
				if what == "study" and earlier["what"] == what \
						and int(earlier["age"]) == int(entry["age"]) - 1:
					last = earlier
			if not last.is_empty():  # a degree is one thing, paid for over some years
				last["amount"] = int(last["amount"]) + int(told[what][0])
				last["age"] = int(entry["age"])
				last["sub"] = TextFormat.line("At %d") % int(entry["age"])
				continue
			moves.append(_move(int(entry["age"]), what, int(told[what][0]), told[what][1]))
	moves = moves.filter(func(m: Dictionary) -> bool:
		return absi(int(m["amount"])) >= maxi(1, roundi(peak * WORTH_TELLING))
	)
	moves.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return absi(int(a["amount"])) > absi(int(b["amount"])))
	moves.resize(mini(moves.size(), MOVES))
	moves.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["age"]) < int(b["age"]))
	return {"worth": worth, "line": line, "moves": moves, "since": books.from_age, "totals": [
		{"icon": "work", "name": TextFormat.line("Earned"), "amount": totals["made"]},
		{"icon": "percent", "name": TextFormat.line("Given to the taxman"), "amount": totals["tax"]},
		{"icon": "soup", "name": TextFormat.line("Living"), "amount": totals["live"]},
		{"icon": "ticket", "name": TextFormat.line("Fun and gifts"), "amount": totals["fun"]},
	]}


static func group_of(part: String) -> String:
	for group: String in GROUPS:
		if part in GROUPS[group]:
			return group
	return OTHER


static func years_text(years: int) -> String:
	return TextFormat.line("1 year") if years == 1 else TextFormat.line("%d years") % years


static func income_name(part: String) -> String:
	match part:
		"salary": return TextFormat.line("salary")
		"severance": return TextFormat.line("severance")
		"pension": return TextFormat.line("pension")
		"benefit": return TextFormat.line("benefits")
		"tenants": return TextFormat.line("my tenants")
		"dividends": return TextFormat.line("dividends")
		"fame": return TextFormat.line("brand deals")
		"cash_gifts": return TextFormat.line("cash from people")
		"gigs": return TextFormat.line("hobbies")
		"jobs": return TextFormat.line("odd jobs")
		"show": return TextFormat.line("pet shows")
		"grant": return TextFormat.line("a grant")
		"inheritance": return TextFormat.line("an inheritance")
		"trust": return TextFormat.line("a trust fund")
		"casino": return TextFormat.line("the casino")
		"loot": return TextFormat.line("things I won't discuss")
		"luck": return TextFormat.line("strokes of luck")
	return TextFormat.line("this and that")


static func cost_name(part: String) -> String:
	match part:
		"living": return TextFormat.line("Food, clothes and bills")
		"mortgage": return TextFormat.line("Mortgage")
		"rent": return TextFormat.line("Rent")
		"upkeep": return TextFormat.line("Upkeep")
		"home_insurance": return TextFormat.line("Insurance")
		"repairs": return TextFormat.line("Renovating")
		"tax": return TextFormat.line("Taxes")
		"car_loan": return TextFormat.line("Car loan")
		"car_costs": return TextFormat.line("Car upkeep")
		"loan": return TextFormat.line("My loan")
		"student": return TextFormat.line("Student debt")
		"children": return TextFormat.line("Raising children")
		"pets": return TextFormat.line("Pets")
		"adoption": return TextFormat.line("Adoption")
		"outings": return TextFormat.line("Going out")
		"dates": return TextFormat.line("Dates")
		"gifts": return TextFormat.line("Gifts")
		"trips": return TextFormat.line("Trips")
		"hobbies": return TextFormat.line("Hobbies")
		"casino": return TextFormat.line("Casino")
		"fame": return TextFormat.line("Social media")
		"rentals": return TextFormat.line("The homes I rent out")
		"cover": return TextFormat.line("Insuring my things")
		"health": return TextFormat.line("Doctors")
		"study": return TextFormat.line("Studying")
		"court": return TextFormat.line("Court and prison")
		"crime": return TextFormat.line("Crime")
		"moving": return TextFormat.line("Moving")
		"divorce": return TextFormat.line("The divorce")
		"stolen": return TextFormat.line("Burglars and late rent")
		"event": return TextFormat.line("Life happened")
	return TextFormat.line("This and that")


static func swap_name(part: String) -> String:
	match part:
		"homes": return TextFormat.line("Homes")
		"cars": return TextFormat.line("Cars")
		"shares": return TextFormat.line("Shares and funds")
		"things": return TextFormat.line("My things")
		"loans": return TextFormat.line("Loans")
		"bankrupt": return TextFormat.line("Bankruptcy")
	return TextFormat.line("My family stepped in")


# part -> what it brought in less what it cost, over a year.
static func _nets(books: Dictionary) -> Dictionary:
	var out := {}
	var booked: Dictionary = books.get("parts", {})
	for part: String in booked:
		var line: Array = booked[part]
		var net := int(line[0]) - int(line[1])
		if net != 0:
			out[part] = net
	return out


static func _piece(state: GameState, age: int, group: String, inside: Dictionary) -> Dictionary:
	var ids := inside.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return int(inside[a]) > int(inside[b]))
	var amount := 0
	var names: Array[String] = []
	for part: String in ids:
		amount += int(inside[part])
		names.append(cost_name(part))
	var name := ""
	var sub := " · ".join(names) if names.size() > 1 else ""
	match group:
		"live":
			name = TextFormat.line("Living")
			sub = TextFormat.line("Food, clothes, a phone that's always full")
		"home":
			name = TextFormat.line("Home")
			sub = " · ".join(names)
		"tax":
			name = TextFormat.line("Taxes")
		"debt":
			name = TextFormat.line("Car and loans") if names.size() > 1 else names[0]
		"kids":
			name = names[0] if names.size() == 1 else TextFormat.line("Kids and pets")
			var ago := state.player.age - age
			var children := state.relations.filter(func(r: Relationship) -> bool:
				var then := r.person.age - ago
				return r.kind == "child" and then >= 0 and then < FinanceSystem.CHILD_AGE)
			if ids == ["children"]:
				name = TextFormat.line("The kids")
				if children.size() == 1:
					name = (children[0] as Relationship).person.first_name
				sub = TextFormat.line("Mostly shoes")
		"fun":
			name = TextFormat.line("Fun and gifts")
			sub = " · ".join(names)
		_:
			name = TextFormat.line("Everything else") if names.size() > 1 else names[0]
	return {"group": group, "name": name, "sub": sub, "amount": amount, "of_note": 0,
			"parts": names.size()}


static func _row(id: String, icon: String, name: String, sub: String, amount: int,
		loan := 0) -> Dictionary:
	return {"id": id, "icon": icon, "name": name, "sub": sub, "amount": amount, "loan": loan}


static func _move(age: int, what: String, amount: int, who := "") -> Dictionary:
	var name := ""
	match what:
		"study": name = TextFormat.line("Paid to learn things")
		"inheritance": name = TextFormat.line("%s left me money") % who
		"divorce": name = TextFormat.line("Divorced %s") % who
		"bankrupt": name = TextFormat.line("Went bankrupt")
		"bust": name = TextFormat.line("%s went under") % who
		"trust": name = TextFormat.line("A trust fund")
		"casino": name = TextFormat.line("A year at the casino")
		"loot": name = TextFormat.line("Something I won't discuss")
		"luck": name = TextFormat.line("A stroke of luck")
		"stolen": name = TextFormat.line("Burglars")
		"severance": name = TextFormat.line("Severance")
		"court": name = TextFormat.line("Court")
		_: name = TextFormat.line("Life happened")
	return {"age": age, "what": what, "name": name, "sub": TextFormat.line("At %d") % age, "amount": amount}
