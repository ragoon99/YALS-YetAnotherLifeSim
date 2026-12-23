class_name Money
extends RefCounted
## Money tab: housing, rental properties, cars, investments, luxury items, vacations, loans,
## the will and debts. Same shape as Work: actions() -> options() -> do_option() returns the
## result text. Each thing owned also has a sheet (sheet(), "sheet:<asset id>" options) with its
## own actions. Asset ids: "home", "prop:<index>", "car:<index>", "inv:<id>", "item:<id>".
## An option with "open" opens that action's options instead of being done.

const MIN_AGE := 18
const AMOUNTS: Array[int] = [1000, 10000, 100000]
const RENOVATE_SHARE := 0.1
const USED_CAR_CONDITION := 70
const SERVICE_SHARE := 0.05
const SERVICE_MIN := 100
const SERVICE_CONDITION := 15
const RENT_RAISE := 10  # percent per raise
const MAX_RENT_RAISE := 50
const RAISE_LEAVE_CHANCE := 0.35
## Option verbs used on asset sheets: "<verb>:<asset id>".
const SHEET_VERBS: Array[String] = [
	"sell", "renovate", "refinance", "insure", "uninsure", "rentout", "movein", "raise",
	"service", "plan", "noplan",
]
const ASSET_KINDS: Array[String] = ["home", "prop", "car", "inv", "item"]
## Option id prefix -> the action whose options() lists it.
const OPTION_ACTIONS := {
	"rent": "rent_home",
	"buy": "buy_home",
	"sell_home": "sell_home",
	"renovate": "renovate",
	"stop_renting": "stop_renting",
	"car": "buy_car",
	"sellcar": "sell_car",
	"invest": "invest",
	"withdraw": "withdraw",
	"item": "buy_item",
	"sellitem": "sell_item",
	"vac": "vacation",
	"will": "write_will",
	"paydebt": "pay_debt",
	"borrow": "borrow",
	"mod": "mod",
	"city": "move_city",
	"visa": "emigrate",
}


## {"net_worth": int, "lines": Array[String]}: cash, home, cars, investments, items, debts,
## credit score and living situation. Also the same data in parts for the Money page:
## "change" (net worth since a year ago), "cash", "investments" and "debt" (ints), "groups"
## (what's owned by kind: see _groups()) and "notes" (living situation, credit score, brand
## deals, bankruptcy).
static func summary(state: GameState, assets: Assets) -> Dictionary:
	var f := state.finances
	var lines: Array[String] = []
	lines.append(TextFormat.line("Cash: %s") % TextFormat.money(state.player.money))
	lines.append_array(_home_lines(state, assets))
	for car in state.cars:
		lines.append(TextFormat.line("Car: %s, worth %s, condition %d/100") % [
				assets.name_of("cars", car.def_id), TextFormat.money(car.value), car.condition])
		if car.loan > 0:
			lines.append(TextFormat.line("Car loan: %s") % TextFormat.money(car.loan))
	for id in f.investment_ids():
		lines.append(TextFormat.line("Investment: %s, %s") % [
				assets.name_of("investments", id), TextFormat.money(int(f.investments[id]))])
	for id in f.stocks.owned():
		lines.append(TextFormat.line("Shares: %s, %s") % [
				assets.companies.name_of(id), TextFormat.money(f.stocks.worth(id))])
	for id in f.items:
		lines.append(TextFormat.line("Owned: %s") % assets.name_of("items", id))
	for id: String in f.collection.pieces:
		lines.append(TextFormat.line("Owned: %s") % assets.valuables.name_of(id))
	if state.debt > 0:
		lines.append(TextFormat.line("Student debt: %s") % TextFormat.money(state.debt))
	lines.append(TextFormat.line("Credit score: %d") % f.credit_score)
	var income := FameSystem.sponsor_income(state)
	if income > 0:
		lines.append(TextFormat.line("Brand deals: %s a year") % TextFormat.money(income))
	if f.bankrupt_years > 0:
		lines.append(TextFormat.line("Bankruptcy on record for %d more years") % f.bankrupt_years)
	var net_worth := Estate.net_worth(state, assets)
	return {
		"net_worth": net_worth,
		"change": net_worth - f.last_net_worth if f.knows_last_net_worth else 0,
		"lines": lines,
		"cash": state.player.money,
		"investments": f.investment_total(),
		"debt": _debt_total(state),
		"groups": _groups(state, assets),
		"notes": _notes(state),
	}


## [{"id", "label"}] actions available right now.
static func actions(state: GameState, assets: Assets) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if state.player.age < MIN_AGE or state.legal.in_prison():
		return out
	var money := state.player.money
	var situation := FinanceSystem.living_situation(state)
	if situation != "own":
		out.append({"id": "rent_home", "label": TextFormat.line("Rent a place")})
	out.append({"id": "buy_home", "label": TextFormat.line("Buy a home")})
	if situation == "rent":
		out.append({"id": "stop_renting", "label": TextFormat.line("Give up my rental")})
	out.append({"id": "buy_car", "label": TextFormat.line("Buy a car")})
	if money > 0:
		out.append({"id": "invest", "label": TextFormat.line("Invest")})
	if not FinanceSystem.personal_loan_offers(state).is_empty():
		out.append({"id": "borrow", "label": TextFormat.line("Borrow money")})
	if not options(state, assets, "buy_item").is_empty():
		out.append({"id": "buy_item", "label": TextFormat.line("Buy something fancy")})
	if not options(state, assets, "vacation").is_empty():
		out.append({"id": "vacation", "label": TextFormat.line("Go on vacation")})
	if not state.living().is_empty():
		out.append({"id": "write_will", "label": TextFormat.line("Write my will")})
	if money > 0 and not _debts(state, assets).is_empty():
		out.append({"id": "pay_debt", "label": TextFormat.line("Pay down debt")})
	out.append_array(Relocation.actions(state))
	return out


## [{"id", "label"}] options for one action.
static func options(state: GameState, assets: Assets, action_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if state.player.age < MIN_AGE:
		return out
	if action_id.begins_with("sheet:"):
		return _sheet_options(state, assets, action_id.trim_prefix("sheet:"))
	if action_id.contains("@"):
		var scope := action_id.split("@")
		return _scoped_options(state, assets, scope[0], scope[1])
	var f := state.finances
	var money := state.player.money
	var cut := FinanceSystem.rate_cut(state)
	match action_id:
		"move_city", "emigrate":
			return Relocation.options(state, action_id)
		"rent_home":
			var budget := maxi(money, 0) + FinanceSystem.net_income(state)
			for def in assets.homes:
				var rent := home_rent(state, def)
				if (state.home != null and state.home.def_id == def["id"]) or rent > budget:
					continue
				var label := TextFormat.line("%s · %s a year") % [
					assets.name_of("homes", def["id"]),
					TextFormat.money(rent),
				]
				out.append(_option("rent:" + String(def["id"]), label))
		"buy_home":
			# Where first; each neighbourhood then lists its homes (buy_home@<hood>).
			for def in assets.hoods:
				var hood := String(def["id"])
				if _scoped_options(state, assets, "buy_home", hood).is_empty():
					continue
				var option := _option("hood:" + hood, assets.name_of("hoods", hood))
				option["hint"] = TextFormat.line(String(def.get("blurb", "")))
				option["tone"] = "bad" if def.get("risky", false) == true else ""
				option["open"] = "buy_home@" + hood
				out.append(option)
		"borrow":
			for offer in FinanceSystem.personal_loan_offers(state):
				var option := _option("borrow:%d" % offer["index"],
						TextFormat.line("%s over %d years") % [
							TextFormat.money(offer["amount"]), offer["years"]])
				option["hint"] = TextFormat.line("%s a year · %.1f%%") % [
					TextFormat.money(offer["payment"]), float(offer["rate"]) * 100.0]
				out.append(option)
		"sell_home":
			if _owns_home(state):
				var label := TextFormat.line("Sell for %s, keeping %s after the mortgage") % [
					TextFormat.money(state.home.value),
					TextFormat.money(state.home.value - state.home.mortgage),
				]
				out.append(_option("sell_home", label))
		"renovate":
			if _owns_home(state) and state.home.condition < 100 and money >= renovation_cost(state):
				var cost := TextFormat.money(renovation_cost(state))
				out.append(_option("renovate", TextFormat.line("Renovate for %s") % cost))
		"stop_renting":
			if state.home != null and state.home.rented:
				var label := "Move back in with my parents" \
						if FinanceSystem.can_live_with_parents(state) \
						else "Move out and sleep on friends' couches"
				out.append(_option("stop_renting", TextFormat.line(label)))
		"buy_car":
			for def in assets.cars:
				if not state.launched(def):
					continue
				var price := int(def.get("price", 0))
				var name := assets.name_of("cars", def["id"])
				if money >= price:
					var label := TextFormat.line("%s · %s cash") % [name, TextFormat.money(price)]
					out.append(_option("car:%s:cash" % def["id"], label))
				if FinanceSystem.car_loan_eligible(state, price):
					var label := TextFormat.line("%s · %s down, then %s a year") % [
						name,
						TextFormat.money(FinanceSystem.car_down_payment(price)),
						TextFormat.money(FinanceSystem.car_loan_quote(price, f.credit_score, cut)),
					]
					out.append(_option("car:%s:loan" % def["id"], label))
		"sell_car":
			for i in state.cars.size():
				var car := state.cars[i]
				var label := TextFormat.line("Sell my %s for %s") % [
					assets.name_of("cars", car.def_id),
					TextFormat.money(car.value),
				]
				out.append(_option("sellcar:%d" % i, label))
		"invest":
			if money > 0:
				for def in assets.investments:
					if bool(def.get("closed", false)) or not state.launched(def):
						continue
					var name := assets.name_of("investments", def["id"])
					for amount in AMOUNTS:
						if amount <= money:
							var label := "%s · %s" % [name, TextFormat.money(amount)]
							out.append(_option("invest:%s:%d" % [def["id"], amount], label))
					var all_label := TextFormat.line("%s · all my cash (%s)") % [
						name,
						TextFormat.money(money),
					]
					out.append(_option("invest:%s:all" % def["id"], all_label))
		"withdraw":
			for id in f.investment_ids():
				var held := int(f.investments[id])
				var name := assets.name_of("investments", id)
				for amount in AMOUNTS:
					if amount < held:
						var label := "%s · %s" % [name, TextFormat.money(amount)]
						out.append(_option("withdraw:%s:%d" % [id, amount], label))
				var all_label := TextFormat.line("%s · everything (%s)") % [
					name,
					TextFormat.money(held),
				]
				out.append(_option("withdraw:%s:all" % id, all_label))
		"buy_item":
			for def in assets.items:
				var price := int(def.get("price", 0))
				if String(def["id"]) not in f.items and price <= money and state.launched(def):
					var label := "%s · %s" % [
						assets.name_of("items", def["id"]),
						TextFormat.money(price),
					]
					out.append(_option("item:" + String(def["id"]), label))
		"sell_item":
			var seen := {}
			for id in f.items:
				if not seen.has(id):
					seen[id] = true
					var label := TextFormat.line("Sell my %s for %s") % [
						assets.name_of("items", id),
						TextFormat.money(Estate.item_resale(assets, id)),
					]
					out.append(_option("sellitem:" + id, label))
		"vacation":
			for def in assets.vacations:
				var price := int(def.get("price", 0))
				if price <= money:
					var label := "%s · %s" % [
						assets.name_of("vacations", def["id"]),
						TextFormat.money(price),
					]
					out.append(_option("vac:" + String(def["id"]), label))
		"write_will":
			var total := f.will_total()
			for r in state.living():
				if r.kind in Crew.KINDS:
					continue
				var current := int(f.will.get(str(r.person.id), 0))
				for percent in Estate.WILL_PERCENTS:
					if percent == current or total - current + percent > 100:
						continue
					var label := TextFormat.line("%s (%s): %d%%") % [
						r.person.full_name(),
						r.title(),
						percent,
					]
					out.append(_option("will:%d:%d" % [r.person.id, percent], label))
		"pay_debt":
			for debt in _debts(state, assets):
				var balance: int = debt["balance"]
				for amount in AMOUNTS:
					if amount < balance and amount <= money:
						var label := "%s · %s" % [debt["name"], TextFormat.money(amount)]
						out.append(_option("paydebt:%s:%d" % [debt["kind"], amount], label))
				if money >= balance:
					var all_label := TextFormat.line("%s · pay it all off (%s)") % [
						debt["name"],
						TextFormat.money(balance),
					]
					out.append(_option("paydebt:%s:all" % debt["kind"], all_label))
	return out


## Short description shown above the options; explains why a list is empty.
static func prompt(state: GameState, assets: Assets, action_id: String) -> String:
	var f := state.finances
	var empty := options(state, assets, action_id).is_empty()
	if action_id.begins_with("buy_home@"):
		return _mortgage_prompt(state, empty)
	if action_id.begins_with("invest@"):
		return prompt(state, assets, "invest")
	if action_id.begins_with("withdraw@"):
		return prompt(state, assets, "withdraw")
	if action_id.begins_with("mod@"):
		return TextFormat.line("Nothing I can afford right now.") if empty \
				else TextFormat.line("It won't sell for more. I'll just enjoy it more.")
	match action_id:
		"move_city", "emigrate":
			return Relocation.prompt(state, action_id)
		"rent_home":
			if empty:
				return TextFormat.line(
						"Nothing out there fits my budget. Landlords want proof of income.")
			return TextFormat.line("Rent is due every year, rain or shine.")
		"buy_home":
			if not empty:
				var where := TextFormat.line("Where should I live? Then I pick the home.")
				if _owns_home(state):
					where += " " + TextFormat.line("I already have a home, so this one gets tenants.")
				return where
			return _mortgage_prompt(state, empty)
		"borrow":
			if empty:
				if f.loan > 0:
					return TextFormat.line("One loan at a time. I'm still paying off the last one.")
				return TextFormat.line("No bank will give me a loan right now.")
			return TextFormat.line(
					"My credit score is %d. Better scores get lower rates. " +
					"Missed payments hurt it, same as the mortgage.") % f.credit_score
		"sell_home":
			if not _owns_home(state):
				return ""
			return TextFormat.line("The market says my place is worth %s.") \
					% TextFormat.money(state.home.value)
		"renovate":
			if empty:
				if not _owns_home(state):
					return ""
				return TextFormat.line("A renovation would cost %s. I can't afford it.") \
						% TextFormat.money(renovation_cost(state))
			return TextFormat.line(
					"Fresh paint, new floors and a contractor who vanishes for weeks.")
		"stop_renting":
			return TextFormat.line("No more rent. No more privacy either.")
		"buy_car":
			if empty:
				return TextFormat.line("I can't afford any car, even with a loan.")
			return TextFormat.line("A new car loses value the moment it leaves the lot.")
		"sell_car":
			return TextFormat.line("Used car buyers can smell desperation.")
		"invest":
			if empty:
				return TextFormat.line("I need cash to invest.")
			return TextFormat.line("Past performance does not guarantee future results.")
		"withdraw":
			return TextFormat.line("Cash out? The market will surely skyrocket the day after.")
		"buy_item":
			if empty:
				return TextFormat.line("I can't afford anything fancy right now.")
			return TextFormat.line("Things I don't need, at prices I can't justify.")
		"sell_item":
			return TextFormat.line("Resale buyers pay a fraction of the price.")
		"vacation":
			if empty:
				return TextFormat.line("I can't afford a vacation right now.")
			return TextFormat.line("I deserve a break. My bank account disagrees.")
		"write_will":
			if empty:
				return TextFormat.line("There's nobody to leave anything to.")
			return TextFormat.line(
					"%d%% of my estate is assigned. The rest goes to my family by default."
			) % f.will_total()
		"pay_debt":
			if empty:
				return TextFormat.line("I can't afford any payment right now.")
			return TextFormat.line("Paying early saves interest. Boring, but smart.")
	return ""


static func do_option(state: GameState, assets: Assets, option_id: String) -> String:
	var parts := option_id.split(":")
	var action_id := action_for(option_id)
	if action_id.is_empty() or not options(state, assets, action_id).any(
			func(o: Dictionary) -> bool: return o["id"] == option_id):
		push_error("Money: %s isn't available now" % option_id)
		return ""
	if action_id.begins_with("sheet:"):
		return _do_sheet(state, assets, parts[0], action_id.trim_prefix("sheet:"))
	match parts[0]:
		"rent":
			return _rent(state, assets, parts[1])
		"buy":
			return _buy_home(state, assets, parts[1], parts[2] == "mortgage", parts[3])
		"borrow":
			return _borrow(state, parts[1].to_int())
		"mod":
			return _mod_car(state, assets, parts[1].to_int(), parts[2])
		"sell_home":
			return _sell_home(state, assets)
		"renovate":
			return _renovate(state, assets)
		"stop_renting":
			return _stop_renting(state)
		"car":
			return _buy_car(state, assets, parts[1], parts[2] == "loan")
		"sellcar":
			return _sell_car(state, assets, parts[1].to_int())
		"invest":
			return _invest(state, assets, parts[1], _amount(parts[2], state.player.money))
		"withdraw":
			var held := int(state.finances.investments[parts[1]])
			return _withdraw(state, assets, parts[1], _amount(parts[2], held))
		"item":
			return _buy_item(state, assets, parts[1])
		"sellitem":
			return _sell_item(state, assets, parts[1])
		"vac":
			return _vacation(state, assets, parts[1])
		"will":
			return _write_will(state, parts[1].to_int(), parts[2].to_int())
		"paydebt":
			return _pay_debt(state, assets, parts[1], parts[2])
		"city", "visa":
			return Relocation.do_option(state, assets, option_id)
	return ""


## The action whose options list an option id ("" if unknown).
static func action_for(option_id: String) -> String:
	var parts := option_id.split(":")
	if parts.size() >= 2 and parts[0] in SHEET_VERBS and parts[1] in ASSET_KINDS:
		return "sheet:" + ":".join(parts.slice(1))
	match parts[0]:
		"buy":
			return "buy_home@" + parts[3] if parts.size() == 4 else ""
		"mod":
			return "mod@" + parts[1] if parts.size() == 3 else ""
	return String(OPTION_ACTIONS.get(parts[0], ""))


## What I own, for its sheet: {"mark", "title", "sub", "value", "change", "trend" (1 up,
## -1 down, 0 flat), "change_note", "condition" (-1 if none), "returns" ([{"age", "bp"}], oldest
## first), "facts" ([{"name", "value", "trend"}]) and "actions" (its options)}. {} if it's gone.
static func sheet(state: GameState, assets: Assets, asset_id: String) -> Dictionary:
	var parts := asset_id.split(":")
	var out := {}
	match parts[0]:
		"home", "prop":
			var home := _home_at(state, asset_id)
			if home == null:
				return {}
			out = _home_sheet(state, assets, home, parts[0] == "prop")
		"car":
			var car := _car_at(state, parts[1].to_int())
			if car == null:
				return {}
			out = _car_sheet(state, assets, car)
		"inv":
			if not state.finances.investments.has(parts[1]):
				return {}
			out = _fund_sheet(state, assets, parts[1])
		"item":
			if parts[1] not in state.finances.items:
				return {}
			var resale := Estate.item_resale(assets, parts[1])
			out = _sheet_base("item", assets.name_of("items", parts[1]), TextFormat.line("Stuff"),
					resale, resale)
			out["change_note"] = TextFormat.line("Holds its value")
			out["facts"] = [_fact(TextFormat.line("Paid"),
					TextFormat.money(int(assets.item(parts[1]).get("price", 0))))]
	out["actions"] = options(state, assets, "sheet:" + asset_id)
	return out


## Price of a home def at today's market, in new condition, in a neighbourhood ("" = none).
static func home_price(state: GameState, def: Dictionary, hood: Dictionary = {}) -> int:
	var price := roundi(int(def.get("price", 0)) * Countries.factor(state, "housing")
			* float(hood.get("price", 1.0)))
	return Home.market_value(price, state.finances.housing_index(), 100)


## A home def's price in this country and neighbourhood, before the market and condition.
static func base_price(state: GameState, assets: Assets, def: Dictionary, hood: String) -> float:
	return int(def.get("price", 0)) * Countries.factor(state, "housing") \
			* float(assets.hood(hood).get("price", 1.0))


## Yearly rent of a home def where the player lives.
static func home_rent(state: GameState, def: Dictionary) -> int:
	return roundi(int(def.get("rent", 0)) * Countries.factor(state, "housing"))


static func renovation_cost(state: GameState) -> int:
	return renovation_cost_of(state.home) if state.home != null else 0


## The player's best car: highest tier, then highest value. null without a car.
static func best_car(state: GameState, assets: Assets) -> Car:
	var best: Car = null
	var best_tier := -1
	for car in state.cars:
		var tier := car_tier(assets, car)
		if best == null or tier > best_tier or (tier == best_tier and car.value > best.value):
			best = car
			best_tier = tier
	return best


## Tier of a car's def (0 if unknown or without a catalog).
static func car_tier(assets: Assets, car: Car) -> int:
	return int(assets.car(car.def_id).get("tier", 0)) if assets != null else 0


static func home_tier(state: GameState, assets: Assets) -> int:
	if state.home == null or assets == null:
		return 0
	return int(assets.home(state.home.def_id).get("tier", 0))


static func service_cost(state: GameState, car: Car) -> int:
	return maxi(roundi(SERVICE_MIN * Countries.factor(state, "cost")),
			roundi(car.value * SERVICE_SHARE))


static func _debt_total(state: GameState) -> int:
	var total := state.debt + state.finances.loan
	for car in state.cars:
		total += car.loan
	for home in FinanceSystem.owned_homes(state):
		total += home.mortgage
	return total


## [{"title", "note", "rows"}]: Home, Properties, Vehicles, Investments, Stuff (empty ones left
## out). Rows: {"id" (asset id; "" if it has no sheet), "mark", "name", "sub", "value",
## "change" (text, "" for none), "trend" (1 up, -1 down, 0 flat)}. My shares are a group of
## their own, {"shares": see Stocks.shares_view()}.
static func _groups(state: GameState, assets: Assets) -> Array[Dictionary]:
	var groups: Array[Dictionary] = []
	var home := state.home
	match FinanceSystem.living_situation(state):
		"own":
			groups.append(_group(TextFormat.line("Home"), "",
					[_home_row(state, assets, home, "home")]))
		"rent":
			var rent := TextFormat.line("Rented · %s a year") % TextFormat.money(
					FinanceSystem.housing_cost(state, assets))
			groups.append(_group(TextFormat.line("Home"), "",
					[_row("", "H", assets.name_of("homes", home.def_id), rent, "", 0, 0)]))
	if not state.properties.is_empty():
		var rows: Array[Dictionary] = []
		for i in state.properties.size():
			rows.append(_home_row(state, assets, state.properties[i], "prop:%d" % i))
		var rent := FinanceSystem.rental_income(state, assets)
		groups.append(_group(TextFormat.line("Properties"),
				TextFormat.line("Rent %s a year") % TextFormat.money(rent), rows))
	if not state.cars.is_empty():
		var rows: Array[Dictionary] = []
		for i in state.cars.size():
			var car := state.cars[i]
			rows.append(_row("car:%d" % i, "C", assets.name_of("cars", car.def_id),
					_car_sub(state, car), TextFormat.money(car.value), car.value, car.last_value))
		groups.append(_group(TextFormat.line("Vehicles"), "", rows))
	var f := state.finances
	if not f.stocks.owned().is_empty():
		groups.append({"shares": Stocks.shares_view(state, assets)})
	var collection := Collecting.section_view(state, assets)
	if not collection.is_empty():
		groups.append({"collection": collection})
	if not f.investments.is_empty():
		var rows: Array[Dictionary] = []
		var change := 0
		for id in f.investment_ids():
			var value := int(f.investments[id])
			change += value - int(f.last_investments.get(id, value))
			var row := _row("inv:" + id, "I", assets.name_of("investments", id),
					TextFormat.line("Put in %s") % TextFormat.money(int(f.put_in.get(id, value))),
					TextFormat.money(value), 0, 0)
			var returns := f.returns_of(id)
			if not returns.is_empty():
				row["change"] = _percent(returns[-1])
				row["trend"] = signi(returns[-1])
			rows.append(row)
		var note := "" if change == 0 else TextFormat.line("%s this year") % _signed_money(change)
		groups.append(_group(TextFormat.line("Investments"), note, rows))
	if not f.items.is_empty():
		var rows: Array[Dictionary] = []
		var seen := {}
		for id in f.items:
			if seen.has(id):
				continue
			seen[id] = true
			var row := _row("item:" + id, "O", assets.name_of("items", id),
					TextFormat.line("Bought for %s") % TextFormat.money(
							int(assets.item(id).get("price", 0))),
					TextFormat.money(Estate.item_resale(assets, id)), 0, 0)
			row["change"] = TextFormat.line("Holds its value")
			rows.append(row)
		groups.append(_group(TextFormat.line("Stuff"), "", rows))
	return groups


static func _group(title: String, note: String, rows: Array[Dictionary]) -> Dictionary:
	return {"title": title, "note": note, "rows": rows}


## A row whose change is value − last (both 0: no change shown).
static func _row(id: String, mark: String, name: String, sub: String, value: String,
		now: int, last: int) -> Dictionary:
	var delta := now - last
	return {
		"id": id, "mark": mark, "name": name, "sub": sub, "value": value,
		"change": "" if delta == 0 else TextFormat.money(absi(delta)),
		"trend": signi(delta),
	}


static func _home_row(state: GameState, assets: Assets, home: Home, id: String) -> Dictionary:
	var bits: Array[String] = []
	if id == "home":
		if home.hood.is_empty():
			bits.append(TextFormat.line("Condition %d") % home.condition)
		else:
			bits.append(assets.name_of("hoods", home.hood))
			bits.append(TextFormat.line("condition %d") % home.condition)
		bits.append(TextFormat.line("insured") if home.insured else TextFormat.line("not insured"))
	elif home.tenant.is_empty():
		bits.append(TextFormat.line("Empty · looking for tenants"))
	else:
		bits.append(TextFormat.line("Rented to the %s family") % home.tenant)
		bits.append(TextFormat.line("%s a year") % TextFormat.money(
				FinanceSystem.property_rent(state, assets, home)))
	return _row(id, "H" if id == "home" else "P", assets.name_of("homes", home.def_id),
			" · ".join(bits),
			TextFormat.money(home.value), home.value, home.last_value)


static func _car_sub(state: GameState, car: Car) -> String:
	var bits: Array[String] = [TextFormat.line("Condition %d") % car.condition]
	if car.serviced:
		bits.append(TextFormat.line("serviced yearly"))
	if car.insured:
		bits.append(TextFormat.line("insured"))
	if car.loan > 0:
		bits.append(TextFormat.line("%s loan") % TextFormat.money(car.loan))
	return " · ".join(bits)


static func _notes(state: GameState) -> Array[String]:
	var f := state.finances
	var notes: Array[String] = []
	match FinanceSystem.living_situation(state):
		"parents":
			notes.append(TextFormat.line("Living with my parents"))
		"couch":
			notes.append(TextFormat.line("Couch surfing"))
	notes.append(TextFormat.line("Credit score: %d") % f.credit_score)
	var income := FameSystem.sponsor_income(state)
	if income > 0:
		notes.append(TextFormat.line("Brand deals: %s a year") % TextFormat.money(income))
	if f.bankrupt_years > 0:
		notes.append(TextFormat.line("Bankruptcy on record for %d more years") % f.bankrupt_years)
	return notes


static func _home_lines(state: GameState, assets: Assets) -> Array[String]:
	var lines: Array[String] = []
	var home := state.home
	match FinanceSystem.living_situation(state):
		"own":
			lines.append(TextFormat.line("Home: %s, worth %s, condition %d/100") % [
				assets.name_of("homes", home.def_id),
				TextFormat.money(home.value),
				home.condition,
			])
			if home.mortgage > 0:
				lines.append(TextFormat.line("Mortgage: %s, %d years left") % [
						TextFormat.money(home.mortgage), home.mortgage_years])
		"rent":
			lines.append(TextFormat.line("Renting: %s for %s a year") % [
				assets.name_of("homes", home.def_id),
				TextFormat.money(FinanceSystem.housing_cost(state, assets)),
			])
		"parents":
			lines.append(TextFormat.line("Living with my parents"))
		"couch":
			lines.append(TextFormat.line("Couch surfing"))
	return lines


static func _option(id: String, label: String) -> Dictionary:
	return {"id": id, "label": label}


static func _debt(kind: String, name: String, balance: int) -> Dictionary:
	return {"kind": kind, "name": name, "balance": balance}


static func _owns_home(state: GameState) -> bool:
	return state.home != null and state.home.is_owned()


## [{"kind", "name", "balance"}] debts that can be paid down.
static func _debts(state: GameState, assets: Assets) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if state.debt > 0:
		out.append(_debt("student", TextFormat.line("Student debt"), state.debt))
	if state.home != null and state.home.mortgage > 0:
		out.append(_debt("mortgage", TextFormat.line("Mortgage"), state.home.mortgage))
	for i in state.properties.size():
		var property := state.properties[i]
		if property.mortgage > 0:
			out.append(_debt("prop%d" % i, TextFormat.line("Mortgage on my rental %s")
					% assets.name_of("homes", property.def_id), property.mortgage))
	if state.finances.loan > 0:
		out.append(_debt("personal", TextFormat.line("Personal loan"), state.finances.loan))
	for i in state.cars.size():
		if state.cars[i].loan > 0:
			var car_name := assets.name_of("cars", state.cars[i].def_id)
			var name := TextFormat.line("Loan on my %s") % car_name
			out.append(_debt("car%d" % i, name, state.cars[i].loan))
	return out


static func _amount(text: String, all: int) -> int:
	return all if text == "all" else text.to_int()


static func _rent(state: GameState, assets: Assets, home_id: String) -> String:
	var home := Home.new()
	home.def_id = home_id
	home.rented = true
	state.home = home
	return TextFormat.line("I signed a lease on a %s. The landlord seems... present.") \
			% assets.name_of("homes", home_id)


## Owning a home already, the new one is a rental property (tenants come at the year's end).
static func _buy_home(state: GameState, assets: Assets, home_id: String, mortgage: bool,
		hood: String) -> String:
	var price := home_price(state, assets.home(home_id), assets.hood(hood))
	var home := Home.new()
	home.def_id = home_id
	home.hood = hood
	home.value = price
	home.last_value = price
	var name := assets.name_of("homes", home_id)
	var rental := _owns_home(state)
	if rental:
		state.properties.append(home)
	else:
		state.home = home
	var text := ""
	if not mortgage:
		state.player.money -= price
		text = TextFormat.line("I bought a %s for %s in cash. No bank owns a piece of me.") % [
			name,
			TextFormat.money(price),
		]
	else:
		var down := FinanceSystem.mortgage_down_payment(price)
		state.player.money -= down
		home.mortgage = price - down
		home.mortgage_years = FinanceSystem.MORTGAGE_YEARS
		home.mortgage_rate = FinanceSystem.loan_rate(state.finances.credit_score,
				FinanceSystem.rate_cut(state))
		text = TextFormat.line(
				"I bought a %s for %s with a mortgage. The bank and I are roommates for 30 years."
		) % [name, TextFormat.money(price)]
	if rental:
		text += " " + TextFormat.line("It's for renting out. Now I need tenants.")
	return text


static func _sell_home(state: GameState, assets: Assets) -> String:
	var home := state.home
	var proceeds := home.value - home.mortgage
	state.player.money += proceeds
	state.home = null
	return TextFormat.line("I sold my %s and walked away with %s.") % [
			assets.name_of("homes", home.def_id), TextFormat.money(proceeds)]


static func _renovate(state: GameState, assets: Assets) -> String:
	return _renovate_home(state, assets, state.home)


static func _stop_renting(state: GameState) -> String:
	state.home = null
	if FinanceSystem.can_live_with_parents(state):
		return TextFormat.line(
				"I moved back in with my parents. My old room still has the posters.")
	return TextFormat.line("I gave up my place. My friends' couches are now my home.")


static func _buy_car(state: GameState, assets: Assets, car_id: String, loan: bool) -> String:
	var def := assets.car(car_id)
	var price := int(def.get("price", 0))
	var car := Car.new()
	car.def_id = car_id
	car.value = price
	car.last_value = price  # no change shown until a year has passed
	car.condition = 100 if def.get("new", false) == true else USED_CAR_CONDITION
	if loan:
		var down := FinanceSystem.car_down_payment(price)
		state.player.money -= down
		car.loan = price - down
		car.loan_years = FinanceSystem.CAR_LOAN_YEARS
	else:
		state.player.money -= price
	state.cars.append(car)
	state.player.add_stat("happiness", int(def.get("happiness", 0)))
	return TextFormat.line("I bought a %s. Vroom.") % assets.name_of("cars", car_id)


static func _sell_car(state: GameState, assets: Assets, index: int) -> String:
	var car := state.cars[index]
	var proceeds := car.value - car.loan
	state.player.money += proceeds
	state.cars.remove_at(index)
	return TextFormat.line("I sold my %s and pocketed %s.") % [
		assets.name_of("cars", car.def_id),
		TextFormat.money(proceeds),
	]


static func _invest(state: GameState, assets: Assets, id: String, amount: int) -> String:
	var f := state.finances
	state.player.money -= amount
	f.investments[id] = int(f.investments.get(id, 0)) + amount
	f.put_in[id] = int(f.put_in.get(id, 0)) + amount
	if f.last_investments.has(id):  # so "this year" counts growth, not money moved in
		f.last_investments[id] = int(f.last_investments[id]) + amount
	return TextFormat.line("I put %s into %s. To the moon, or at least not to zero.") % [
			TextFormat.money(amount), assets.name_of("investments", id)]


static func _withdraw(state: GameState, assets: Assets, id: String, amount: int) -> String:
	var f := state.finances
	var held := int(f.investments[id])
	var left := held - amount
	if left > 0:
		f.investments[id] = left
		# What's left keeps its share of what went in.
		f.put_in[id] = roundi(int(f.put_in.get(id, held)) * float(left) / held)
		if f.last_investments.has(id):
			f.last_investments[id] = roundi(int(f.last_investments[id]) * float(left) / held)
	else:
		f.forget(id)
	state.player.money += amount
	return TextFormat.line("I cashed out %s from %s.") % [
		TextFormat.money(amount),
		assets.name_of("investments", id),
	]


static func _buy_item(state: GameState, assets: Assets, id: String) -> String:
	var def := assets.item(id)
	state.player.money -= int(def.get("price", 0))
	state.finances.items.append(id)
	state.player.add_stat("happiness", int(def.get("happiness", 0)))
	return TextFormat.line("I bought a %s. I feel richer already, despite being poorer.") \
			% assets.name_of("items", id)


static func _sell_item(state: GameState, assets: Assets, id: String) -> String:
	var proceeds := Estate.item_resale(assets, id)
	state.finances.items.erase(id)
	state.player.money += proceeds
	return TextFormat.line("I sold my %s for %s.") % [
		assets.name_of("items", id),
		TextFormat.money(proceeds),
	]


static func _vacation(state: GameState, assets: Assets, id: String) -> String:
	var def := assets.vacation(id)
	state.player.money -= int(def.get("price", 0))
	state.player.add_stat("happiness", int(def.get("happiness", 0)))
	var name := assets.name_of("vacations", id)
	# "abroad" trips name a random other country.
	if bool(def.get("abroad", false)) and state.countries != null \
			and state.countries.defs.size() > 1:
		var others := state.countries.ids().filter(
				func(c: String) -> bool: return c != state.country)
		var where := state.countries.short_name(String(state.rng.pick(others)))
		return TextFormat.line("Vacation: %s, in %s. I needed that.") % [name, where]
	return TextFormat.line("Vacation: %s. I needed that.") % name


static func _write_will(state: GameState, person_id: int, percent: int) -> String:
	Estate.set_will(state, person_id, percent)
	var r := state.find_relation(person_id)
	if percent == 0:
		return TextFormat.line("I wrote %s out of my will.") % r.person.full_name()
	return TextFormat.line("I left %d%% of my estate to %s in my will.") % [
		percent,
		r.person.full_name(),
	]


static func _pay_debt(state: GameState, assets: Assets, kind: String,
		amount_text: String) -> String:
	var balance := 0
	for debt in _debts(state, assets):
		if debt["kind"] == kind:
			balance = debt["balance"]
	var amount := _amount(amount_text, balance)
	state.player.money -= amount
	if kind == "student":
		state.debt -= amount
	elif kind == "personal":
		state.finances.loan -= amount
		if state.finances.loan == 0:
			state.finances.loan_years = 0
	elif kind == "mortgage" or kind.begins_with("prop"):
		var home := state.home if kind == "mortgage" \
				else state.properties[kind.trim_prefix("prop").to_int()]
		home.mortgage -= amount
		if home.mortgage == 0:
			home.mortgage_years = 0
	else:
		var car := state.cars[kind.trim_prefix("car").to_int()]
		car.loan -= amount
		if car.loan == 0:
			car.loan_years = 0
	if amount == balance:
		return TextFormat.line("I paid off a debt of %s. Freedom!") % TextFormat.money(amount)
	return TextFormat.line("I paid %s off my debt.") % TextFormat.money(amount)


# Options of an action scoped to one thing: "buy_home@<hood>", "invest@<id>", "withdraw@<id>",
# "mod@<car index>".
static func _scoped_options(state: GameState, assets: Assets, action_id: String,
		scope: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	match action_id:
		"buy_home":
			var hood_def := assets.hood(scope)
			if hood_def.is_empty():
				return out
			var money := state.player.money
			var f := state.finances
			var cut := FinanceSystem.rate_cut(state)
			var rental := _owns_home(state)
			for def in assets.homes:
				var price := home_price(state, def, hood_def)
				var name := assets.name_of("homes", def["id"])
				if money >= price:
					var label := TextFormat.line("%s · %s cash") % [name, TextFormat.money(price)]
					out.append(_option("buy:%s:cash:%s" % [def["id"], scope], label))
				var rent := _expected_rent(state, assets, String(def["id"]), scope) if rental else 0
				if FinanceSystem.mortgage_eligible(state, price, rent):
					var label := TextFormat.line("%s · %s down, then %s a year") % [
						name,
						TextFormat.money(FinanceSystem.mortgage_down_payment(price)),
						TextFormat.money(FinanceSystem.mortgage_quote(price, f.credit_score, cut)),
					]
					out.append(_option("buy:%s:mortgage:%s" % [def["id"], scope], label))
		"invest", "withdraw":
			var prefix := "%s:%s:" % [action_id, scope]
			for o in options(state, assets, action_id):
				if String(o["id"]).begins_with(prefix):
					out.append(o)
		"mod":
			var car := _car_at(state, scope.to_int())
			if car == null:
				return out
			for def in assets.mods:
				var price := roundi(int(def.get("price", 0)) * Countries.factor(state, "cost"))
				if String(def["id"]) in car.mods or price > state.player.money:
					continue
				var option := _option("mod:%s:%s" % [scope, def["id"]],
						assets.name_of("mods", def["id"]))
				option["hint"] = TextFormat.money(price)
				out.append(option)
	return out


# The actions on one thing's sheet. See sheet().
static func _sheet_options(state: GameState, assets: Assets, asset_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if state.player.age < MIN_AGE or state.legal.in_prison():
		return out
	var parts := asset_id.split(":")
	var money := state.player.money
	match parts[0]:
		"home", "prop":
			var home := _home_at(state, asset_id)
			if home == null:
				return out
			var rental := parts[0] == "prop"
			if rental and not home.tenant.is_empty() and home.rent_raise < MAX_RENT_RAISE:
				out.append(_sheet_option("raise", asset_id, TextFormat.line("Raise the rent"),
						TextFormat.line("+%d%% · they might move out") % RENT_RAISE, "bad"))
			var cost := renovation_cost_of(home)
			if home.condition < 100 and money >= cost:
				out.append(_sheet_option("renovate", asset_id,
						TextFormat.line("Repair") if rental else TextFormat.line("Renovate"),
						TextFormat.line("Like new · %s") % TextFormat.money(cost)))
			var rate := FinanceSystem.refinance_rate(state, home)
			var fee := FinanceSystem.refinance_fee(home)
			if rate >= 0.0 and money >= fee:
				var old := FinanceSystem.mortgage_rate_of(state, home)
				var option := _sheet_option("refinance", asset_id,
						TextFormat.line("Refinance the mortgage"),
						TextFormat.line("Rate %.1f%% → %.1f%% · %s fee") % [
							old * 100.0, rate * 100.0, TextFormat.money(fee)], "good")
				var saved := FinanceSystem.annuity(home.mortgage, old, home.mortgage_years) \
						- FinanceSystem.annuity(home.mortgage, rate, home.mortgage_years)
				option["confirm"] = {
					"title": TextFormat.line("Refinance the mortgage?"),
					"text": TextFormat.line(
							"My credit earns a better rate. Pay %s now and the rate goes from " +
							"%.1f%% to %.1f%%, about %s less a year.") % [
						TextFormat.money(fee), old * 100.0, rate * 100.0, TextFormat.money(saved)],
					"yes": TextFormat.line("Refinance for %s") % TextFormat.money(fee),
					"no": TextFormat.line("Not now"),
				}
				out.append(option)
			if not rental:
				out.append(_sheet_option("rentout", asset_id,
						TextFormat.line("Move out and rent it"),
						TextFormat.line("About %s a year") % TextFormat.money(
								FinanceSystem.rent_for(state, assets, home))))
			elif state.home == null or state.home.rented:
				var hint := TextFormat.line("It's empty and ready") if home.tenant.is_empty() \
						else TextFormat.line("The %s family gets a year's notice") % home.tenant
				out.append(_sheet_option("movein", asset_id, TextFormat.line("Move in"), hint))
			var premium := FinanceSystem.insurance_quote(assets, home)
			if home.insured:
				out.append(_sheet_option("uninsure", asset_id, TextFormat.line("Drop insurance"),
						TextFormat.line("Save %s · fires and floods are on me")
						% TextFormat.money(premium), "bad"))
			else:
				out.append(_sheet_option("insure", asset_id, TextFormat.line("Insure it"),
						TextFormat.line("%s a year · fires, floods and break-ins are covered")
						% TextFormat.money(premium)))
			var sell := _sheet_option("sell", asset_id, TextFormat.line("Sell"),
					(TextFormat.line("%s left after the mortgage") if home.mortgage > 0
					else TextFormat.line("%s to the bank"))
					% TextFormat.money(home.value - home.mortgage))
			sell["danger"] = true
			out.append(sell)
		"car":
			var index := parts[1].to_int()
			var car := _car_at(state, index)
			if car == null:
				return out
			var cost := service_cost(state, car)
			if car.condition < 100 and money >= cost:
				out.append(_sheet_option("service", asset_id, TextFormat.line("Service it now"),
						TextFormat.line("Condition +%d · %s") % [SERVICE_CONDITION,
								TextFormat.money(cost)]))
			if car.serviced:
				out.append(_sheet_option("noplan", asset_id,
						TextFormat.line("Stop the service plan"),
						TextFormat.line("Wears out twice as fast"), "bad"))
			else:
				out.append(_sheet_option("plan", asset_id, TextFormat.line("Start a service plan"),
						TextFormat.line("%s a year · wears out half as fast")
						% TextFormat.money(FinanceSystem.service_plan_quote(state, car))))
			var premium := FinanceSystem.car_insurance_quote(state, car)
			if car.insured:
				out.append(_sheet_option("uninsure", asset_id, TextFormat.line("Drop insurance"),
						TextFormat.line("Save %s · crashes are on me") % TextFormat.money(premium),
						"bad"))
			else:
				out.append(_sheet_option("insure", asset_id, TextFormat.line("Insure it"),
						TextFormat.line("%s a year · pays for crashes") % TextFormat.money(premium)))
			if not _scoped_options(state, assets, "mod", str(index)).is_empty():
				var mod := _option("mod@%d" % index, TextFormat.line("Mod it"))
				mod["hint"] = TextFormat.line("Happier · value stays the same")
				mod["open"] = "mod@%d" % index
				out.append(mod)
			var hint := TextFormat.line("About %s") % TextFormat.money(car.value) if car.loan == 0 \
					else TextFormat.line("%s after the loan") % TextFormat.money(car.value - car.loan)
			var sell := _sheet_option("sell", asset_id, TextFormat.line("Sell"), hint)
			sell["danger"] = true
			out.append(sell)
		"inv":
			var id := parts[1]
			if not state.finances.investments.has(id):
				return out
			if not _scoped_options(state, assets, "invest", id).is_empty():
				var more := _option("invest@" + id, TextFormat.line("Put more in"))
				more["open"] = "invest@" + id
				out.append(more)
			var cash_out := _option("withdraw@" + id, TextFormat.line("Cash out"))
			cash_out["hint"] = TextFormat.line("Up to %s to the bank") % TextFormat.money(
					int(state.finances.investments[id]))
			cash_out["open"] = "withdraw@" + id
			out.append(cash_out)
		"item":
			if parts[1] in state.finances.items:
				var sell := _sheet_option("sell", asset_id, TextFormat.line("Sell"),
						TextFormat.money(Estate.item_resale(assets, parts[1])))
				sell["danger"] = true
				out.append(sell)
	return out


static func _sheet_option(verb: String, asset_id: String, label: String, hint: String,
		tone: String = "") -> Dictionary:
	var option := _option("%s:%s" % [verb, asset_id], label)
	option["hint"] = hint
	option["tone"] = tone
	return option


static func _do_sheet(state: GameState, assets: Assets, verb: String, asset_id: String) -> String:
	var parts := asset_id.split(":")
	match parts[0]:
		"home", "prop":
			var home := _home_at(state, asset_id)
			var name := assets.name_of("homes", home.def_id)
			match verb:
				"sell":
					if parts[0] == "home":
						return _sell_home(state, assets)
					state.properties.erase(home)
					state.player.money += home.value - home.mortgage
					return TextFormat.line("I sold my rental %s and walked away with %s.") % [
							name, TextFormat.money(home.value - home.mortgage)]
				"renovate":
					return _renovate_home(state, assets, home)
				"refinance":
					var rate := FinanceSystem.refinance_rate(state, home)
					state.player.money -= FinanceSystem.refinance_fee(home)
					home.mortgage_rate = rate
					return TextFormat.line("I refinanced the mortgage on my %s at %.1f%%.") % [
							name, rate * 100.0]
				"insure":
					home.insured = true
					return TextFormat.line("I insured my %s. Now I can sleep through storms.") % name
				"uninsure":
					home.insured = false
					return TextFormat.line("I dropped the insurance on my %s. Fingers crossed.") \
							% name
				"rentout":
					state.home = null
					state.properties.append(home)
					return TextFormat.line(
							"I moved out of my %s to rent it out. Now I need tenants and a bed.") \
							% name
				"movein":
					state.properties.erase(home)
					home.tenant = ""
					home.rent_raise = 0
					state.home = home
					return TextFormat.line("I moved into my %s. No more tenants, no more rent.") \
							% name
				"raise":
					home.rent_raise += RENT_RAISE
					if state.rng.chance(RAISE_LEAVE_CHANCE):
						var family := home.tenant
						home.tenant = ""
						return TextFormat.line(
								"I raised the rent. The %s family packed up and left.") % family
					return TextFormat.line("I raised the rent. The %s family grumbled and paid.") \
							% home.tenant
		"car":
			var index := parts[1].to_int()
			var car := state.cars[index]
			var name := assets.name_of("cars", car.def_id)
			match verb:
				"sell":
					return _sell_car(state, assets, index)
				"service":
					state.player.money -= service_cost(state, car)
					car.add_condition(SERVICE_CONDITION)
					return TextFormat.line("I had my %s serviced. It purrs again.") % name
				"plan":
					car.serviced = true
					return TextFormat.line("I signed my %s up for a yearly service plan.") % name
				"noplan":
					car.serviced = false
					return TextFormat.line("I stopped the service plan on my %s.") % name
				"insure":
					car.insured = true
					return TextFormat.line("I insured my %s.") % name
				"uninsure":
					car.insured = false
					return TextFormat.line("I dropped the insurance on my %s. Drive carefully.") \
							% name
		"item":
			return _sell_item(state, assets, parts[1])
	return ""


## What renovating a home costs: a share of its value.
static func renovation_cost_of(home: Home) -> int:
	return roundi(home.value * RENOVATE_SHARE)


static func _renovate_home(state: GameState, assets: Assets, home: Home) -> String:
	var cost := renovation_cost_of(home)
	state.player.money -= cost
	home.condition = 100
	home.value = AssetSystem.value_of(state, assets, home)
	return TextFormat.line("I renovated my %s for %s. It looks brand new, and so does my debt.") \
			% [assets.name_of("homes", home.def_id), TextFormat.money(cost)]


static func _borrow(state: GameState, index: int) -> String:
	var f := state.finances
	for offer in FinanceSystem.personal_loan_offers(state):
		if offer["index"] == index:
			f.loan = offer["amount"]
			f.loan_years = offer["years"]
			f.loan_rate = offer["rate"]
			state.player.money += f.loan
			return TextFormat.line("I borrowed %s. Future me will pay %s a year for %d years.") % [
				TextFormat.money(f.loan), TextFormat.money(offer["payment"]), f.loan_years]
	return ""


static func _mod_car(state: GameState, assets: Assets, index: int, mod_id: String) -> String:
	var car := state.cars[index]
	var def := assets.mod(mod_id)
	state.player.money -= roundi(int(def.get("price", 0)) * Countries.factor(state, "cost"))
	car.mods.append(mod_id)
	state.player.add_stat("happiness", int(def.get("happiness", 0)))
	return TextFormat.line("I gave my %s a %s. Worth nothing to a buyer, everything to me.") % [
		assets.name_of("cars", car.def_id),
		_lower_first(assets.name_of("mods", mod_id)),
	]


# Why the bank says no, or the rate it offers.
static func _mortgage_prompt(state: GameState, empty: bool) -> String:
	var f := state.finances
	if f.bankrupt_years > 0:
		return TextFormat.line(
				"No bank will lend to me with a bankruptcy on record (%d more years)."
		) % f.bankrupt_years
	if f.credit_score < FinanceSystem.MIN_LOAN_CREDIT:
		return TextFormat.line(
				"My credit score of %d scares the banks off. They want at least %d."
		) % [f.credit_score, FinanceSystem.MIN_LOAN_CREDIT]
	if empty:
		return TextFormat.line(
				"I need 20% down and an income that can carry the mortgage. " +
				"I have neither.")
	var rate := FinanceSystem.loan_rate(f.credit_score, FinanceSystem.rate_cut(state))
	return TextFormat.line("With my credit score of %d, the bank offers %.1f%% a year.") % [
		f.credit_score,
		rate * 100.0,
	]


static func _expected_rent(state: GameState, assets: Assets, home_id: String,
		hood: String) -> int:
	var home := Home.new()
	home.def_id = home_id
	home.hood = hood
	return FinanceSystem.rent_for(state, assets, home)


## "home" or "prop:<index>" -> the home, or null.
static func _home_at(state: GameState, asset_id: String) -> Home:
	if asset_id == "home":
		return state.home if _owns_home(state) else null
	var index := asset_id.trim_prefix("prop:").to_int()
	return state.properties[index] if index >= 0 and index < state.properties.size() else null


static func _car_at(state: GameState, index: int) -> Car:
	return state.cars[index] if index >= 0 and index < state.cars.size() else null


static func _sheet_base(mark: String, title: String, sub: String, value: int, last: int) -> Dictionary:
	var delta := value - last
	return {
		"mark": mark, "title": title, "sub": sub, "value": TextFormat.money(value),
		"change": "" if delta == 0 else TextFormat.money(absi(delta)), "trend": signi(delta),
		"change_note": TextFormat.line("this year"), "condition": -1, "returns": [], "facts": [],
	}


static func _fact(name: String, value: String, trend: int = 0) -> Dictionary:
	return {"name": name, "value": value, "trend": trend}


static func _home_sheet(state: GameState, assets: Assets, home: Home, rental: bool) -> Dictionary:
	var kind := TextFormat.line("Rental") if rental else TextFormat.line("My home")
	var sub := kind if home.hood.is_empty() else "%s · %s" % [kind, assets.name_of("hoods", home.hood)]
	var out := _sheet_base("P" if rental else "H", assets.name_of("homes", home.def_id), sub,
			home.value,
			home.last_value)
	out["condition"] = home.condition
	var facts: Array[Dictionary] = []
	if rental:
		facts.append(_fact(TextFormat.line("Tenants"), TextFormat.line("Empty")
				if home.tenant.is_empty() else TextFormat.line("The %s family") % home.tenant))
		facts.append(_fact(TextFormat.line("Rent"), TextFormat.line("%s a year")
				% TextFormat.money(FinanceSystem.rent_for(state, assets, home))))
	if home.mortgage > 0:
		var payment := FinanceSystem.annuity(home.mortgage,
				FinanceSystem.mortgage_rate_of(state, home), home.mortgage_years)
		facts.append(_fact(TextFormat.line("Mortgage"), TextFormat.line("%d years · %s a year")
				% [home.mortgage_years, TextFormat.money(payment)]))
	var premium := FinanceSystem.insurance_quote(assets, home)
	facts.append(_fact(TextFormat.line("Insurance"), TextFormat.line("Covered · %s a year")
			% TextFormat.money(premium) if home.insured else TextFormat.line("None")))
	facts.append(_fact(TextFormat.line("Upkeep"), TextFormat.line("%s a year")
			% TextFormat.money(FinanceSystem.upkeep(state, assets, home))))
	out["facts"] = facts
	return out


static func _car_sheet(state: GameState, assets: Assets, car: Car) -> Dictionary:
	var how := TextFormat.line("Bought new") if assets.car(car.def_id).get("new", false) == true \
			else TextFormat.line("Bought used")
	var owned := TextFormat.line("this year") if car.years_owned == 0 \
			else TextFormat.line("1 year ago") if car.years_owned == 1 \
			else TextFormat.line("%d years ago") % car.years_owned
	var out := _sheet_base("C", assets.name_of("cars", car.def_id), "%s %s" % [how, owned],
			car.value, car.last_value)
	out["condition"] = car.condition
	var facts: Array[Dictionary] = []
	facts.append(_fact(TextFormat.line("Service plan"), TextFormat.line("On · %s a year")
			% TextFormat.money(FinanceSystem.service_plan_quote(state, car)) if car.serviced
			else TextFormat.line("Off")))
	facts.append(_fact(TextFormat.line("Insurance"), TextFormat.line("Covered · %s a year")
			% TextFormat.money(FinanceSystem.car_insurance_quote(state, car)) if car.insured
			else TextFormat.line("None")))
	if car.loan > 0:
		facts.append(_fact(TextFormat.line("Loan"), TextFormat.line("%s · %d years left")
				% [TextFormat.money(car.loan), car.loan_years]))
	var mods: Array[String] = []
	for id in car.mods:
		mods.append(assets.name_of("mods", id))
	facts.append(_fact(TextFormat.line("Mods"), ", ".join(mods) if not mods.is_empty()
			else TextFormat.line("None")))
	out["facts"] = facts
	return out


static func _fund_sheet(state: GameState, assets: Assets, id: String) -> Dictionary:
	var f := state.finances
	var value := int(f.investments[id])
	var out := _sheet_base("I", assets.name_of("investments", id), TextFormat.line("Investment"),
			value, value)
	var returns := f.returns_of(id)
	if not returns.is_empty():
		out["change"] = _percent(returns[-1])
		out["trend"] = signi(returns[-1])
	var history: Array[Dictionary] = []
	for i in returns.size():
		history.append({"age": state.player.age - returns.size() + i, "bp": returns[i]})
	out["returns"] = history
	var put_in := int(f.put_in.get(id, value))
	var gain := value - put_in
	out["facts"] = [
		_fact(TextFormat.line("Put in"), TextFormat.money(put_in)),
		_fact(TextFormat.line("Gain"), _signed_money(gain), signi(gain)),
	]
	return out


## "6.1%" from basis points (no sign: the trend shows it).
static func _percent(basis_points: int) -> String:
	return "%.1f%%" % (absi(basis_points) / 100.0)


static func _signed_money(amount: int) -> String:
	return ("+" if amount >= 0 else "−") + TextFormat.money(absi(amount))


static func _lower_first(text: String) -> String:
	return text.left(1).to_lower() + text.substr(1)
