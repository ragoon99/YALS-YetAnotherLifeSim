class_name AssetKinds
extends RefCounted
## What I own by kind, for the Assets page (one row for each kind, always in the same order) and
## for the sheet each kind opens. A row: {"id" (what it opens, "" for nothing), "icon", "name",
## "sub", "warn" (the worst that's wrong with it, "" for nothing), "value", "change" (text, ""
## for none), "trend" (1 up, -1 down, 0 flat)}.

const HOMES := "homes"
const CARS := "cars"
const SHARES := "shares"
const LOANS := "loans"
const MOVE := "move"
## Below this a home needs repairs and a car is worn out, like the red condition bar.
const BAD_CONDITION := 40


## The rows of the page. My pets have their own when there are any ("pets": see PetData.costs()),
## the row of the shops can be "off". Before 18 only what I have shows.
static func rows(state: GameState, assets: Assets) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var grown := state.player.age >= Money.MIN_AGE
	if grown or state.home != null or not state.properties.is_empty():
		out.append(_homes_row(state, assets))
	if grown or not state.cars.is_empty():
		out.append(_cars_row(state))
	if grown or not state.finances.stocks.owned().is_empty() \
			or not state.finances.investments.is_empty():
		out.append(_shares_row(state, assets))
	var things := Things.section_view(state, assets)
	if things.is_empty():
		return out
	var change := int(things["change"])
	out.append(_row("mine", "own_things", TextFormat.line("My things"), things["own"], "",
			things["value"], "" if change == 0 else TextFormat.money(absi(change)), signi(change)))
	if not (things["pets"]["pets"] as Array).is_empty():
		out.append({"id": "pets", "pets": things["pets"]})
	var shops := _row("shops", "shop", TextFormat.line("Shops and sales"), things["news"])
	shops["off"] = not bool(things["can_go"])
	out.append(shops)
	return out


## {"live": the row of where I live (or nothing), "place": where I live without a home of my
## own, "rented": rows, "income": rent a year}.
static func homes(state: GameState, assets: Assets) -> Dictionary:
	var live := {}
	match FinanceSystem.living_situation(state):
		"own":
			live = _priced("home", "own_home", assets.name_of("homes", state.home.def_id),
					state.home.value, state.home.last_value)
			live["sub"] = "%s · %s" % [TextFormat.line("I live here"),
					TextFormat.line("condition %d") % state.home.condition]
			live["warn"] = TextFormat.line("not insured") if not state.home.insured \
					else TextFormat.line("needs repairs") if state.home.condition < BAD_CONDITION else ""
		"rent":
			live = _row("", "own_home", assets.name_of("homes", state.home.def_id),
					_rent_text(state, assets))
	var rented: Array[Dictionary] = []
	for i in state.properties.size():
		var home := state.properties[i]
		var row := _priced("prop:%d" % i, "own_townhouse", assets.name_of("homes", home.def_id),
				home.value, home.last_value)
		row["sub"] = TextFormat.line("Empty · looking for tenants") if home.tenant.is_empty() \
				else "%s · %s" % [TextFormat.line("The %s family") % home.tenant,
				TextFormat.line("%s a year") % TextFormat.money(
				FinanceSystem.property_rent(state, assets, home))]
		if home.condition < BAD_CONDITION:
			row["warn"] = TextFormat.line("needs repairs")
		rented.append(row)
	return {"live": live, "place": _place(state), "rented": rented,
			"income": FinanceSystem.rental_income(state, assets)}


static func cars(state: GameState, assets: Assets) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in state.cars.size():
		var car := state.cars[i]
		var row := _priced("car:%d" % i, "own_car", assets.name_of("cars", car.def_id), car.value,
				car.last_value)
		var bits: Array[String] = [TextFormat.line("Condition %d") % car.condition]
		if car.serviced:
			bits.append(TextFormat.line("serviced yearly"))
		if car.insured:
			bits.append(TextFormat.line("insured"))
		if car.loan > 0:
			bits.append(TextFormat.line("%s loan") % TextFormat.money(car.loan))
		row["sub"] = " · ".join(bits)
		row["warn"] = TextFormat.line("worn out") if car.condition < BAD_CONDITION \
				else "" if car.insured else TextFormat.line("not insured")
		out.append(row)
	return out


## The funds I put money into before there was a market.
static func funds(state: GameState, assets: Assets) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var f := state.finances
	for id in f.investment_ids():
		var value := int(f.investments[id])
		var row := _row("inv:" + id, "chart", assets.name_of("investments", id),
				TextFormat.line("Put in %s") % TextFormat.money(int(f.put_in.get(id, value))), "",
				TextFormat.money(value))
		var returns := f.returns_of(id)
		if not returns.is_empty():
			row["change"] = "%.1f%%" % (absi(returns[-1]) / 100.0)
			row["trend"] = signi(returns[-1])
		out.append(row)
	return out


## All my shares and funds: {"total", "percent" (this year's)}.
static func shares_total(state: GameState) -> Dictionary:
	var f := state.finances
	var total := f.stocks.total()
	var gain := 0
	for id in f.stocks.owned():
		gain += f.stocks.shares(id) * f.stocks.change(id)
	for id in f.investment_ids():
		var value := int(f.investments[id])
		total += value
		gain += value - int(f.last_investments.get(id, value))
	return {"total": total, "percent": roundi(100.0 * gain / maxi(1, total - gain))}


static func _homes_row(state: GameState, assets: Assets) -> Dictionary:
	var mine := FinanceSystem.owned_homes(state)
	var name := TextFormat.line("Homes")
	if mine.is_empty():
		var sub := _rent_text(state, assets) if state.home != null else _place(state)
		if state.home == null and not state.legal.in_prison():
			sub = TextFormat.line("%s · rent or buy") % sub
		return _row(HOMES, "own_home", name, sub)
	var value := 0
	var last := 0
	var broken := 0
	for home in mine:
		value += home.value
		last += home.last_value
		broken += int(home.condition < BAD_CONDITION)
	var row := _priced(HOMES, "own_home", name, value, last)
	row["sub"] = TextFormat.line("1 home") if mine.size() == 1 \
			else TextFormat.line("%d homes") % mine.size()
	var uninsured := state.home != null and state.home.is_owned() and not state.home.insured
	if broken > 0:
		row["warn"] = TextFormat.line("needs repairs") if mine.size() == 1 \
				else TextFormat.line("1 needs repairs") if broken == 1 \
				else TextFormat.line("%d need repairs") % broken
	elif uninsured:
		row["warn"] = TextFormat.line("not insured") if mine.size() == 1 \
				else TextFormat.line("1 not insured")
	return row


static func _cars_row(state: GameState) -> Dictionary:
	var name := TextFormat.line("Cars")
	var count := state.cars.size()
	if count == 0:
		return _row(CARS, "own_car", name, TextFormat.line("None yet · I know the bus driver by name"))
	var value := 0
	var last := 0
	var worn := 0
	var uninsured := 0
	for car in state.cars:
		value += car.value
		last += car.last_value
		worn += int(car.condition < BAD_CONDITION)
		uninsured += int(not car.insured)
	var row := _priced(CARS, "own_car", name, value, last)
	row["sub"] = TextFormat.line("1 car") if count == 1 else TextFormat.line("%d cars") % count
	if worn > 0:
		row["warn"] = _of(worn, count, [TextFormat.line("worn out"), TextFormat.line("both worn out"),
				TextFormat.line("all worn out"), TextFormat.line("%d worn out")])
	elif uninsured > 0:
		row["warn"] = _of(uninsured, count, [TextFormat.line("not insured"),
				TextFormat.line("both not insured"), TextFormat.line("all not insured"),
				TextFormat.line("%d not insured")])
	return row


# words: for the only one, for both, for all, for some ("%d ...").
static func _of(bad: int, count: int, words: Array[String]) -> String:
	if bad < count:
		return words[3] % bad
	return words[mini(count, 3) - 1]


static func _shares_row(state: GameState, assets: Assets) -> Dictionary:
	var name := TextFormat.line("Shares and funds")
	var owned := state.finances.stocks.owned()
	var fund_count := state.finances.investment_ids().size() + int(Companies.FUND in owned)
	var company_count := owned.size() - int(Companies.FUND in owned)
	if fund_count + company_count == 0:
		return _row(SHARES, "chart", name, TextFormat.line("None yet"))
	var bits: Array[String] = []
	if company_count > 0:
		bits.append(TextFormat.line("1 company") if company_count == 1
				else TextFormat.line("%d companies") % company_count)
	if fund_count > 0:
		bits.append(TextFormat.line("1 fund") if fund_count == 1
				else TextFormat.line("%d funds") % fund_count)
	var stories := Stocks.news(state, assets).size()
	if stories > 0:
		bits.append(TextFormat.line("%d in the news") % stories)
	var all := shares_total(state)
	var percent := int(all["percent"])
	return _row(SHARES, "chart", name, " · ".join(bits), "", TextFormat.money(all["total"]),
			"" if percent == 0 else "%d%%" % absi(percent), signi(percent))


# Where I live when it isn't in a home of my own.
static func _place(state: GameState) -> String:
	if state.legal.in_prison():
		return TextFormat.line("In a cell for now")
	return TextFormat.line("With my parents") if FinanceSystem.living_situation(state) == "parents" \
			else TextFormat.line("Couch surfing")


static func _rent_text(state: GameState, assets: Assets) -> String:
	return TextFormat.line("Rented · %s a year") % TextFormat.money(
			FinanceSystem.housing_cost(state, assets))


static func _priced(id: String, icon: String, name: String, value: int, last: int) -> Dictionary:
	var change := value - last
	return _row(id, icon, name, "", "", TextFormat.money(value),
			"" if change == 0 else TextFormat.money(absi(change)), signi(change))


static func _row(id: String, icon: String, name: String, sub: String, warn := "", value := "",
		change := "", trend := 0) -> Dictionary:
	return {"id": id, "icon": icon, "name": name, "sub": sub, "warn": warn, "value": value,
			"change": change, "trend": trend}
