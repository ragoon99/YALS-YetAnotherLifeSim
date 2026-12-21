class_name Money
extends RefCounted
## Money tab: housing, cars, investments, luxury items, vacations, the will and debts.
## Same shape as Work: actions() -> options() -> do_option() returns the result text.

const MIN_AGE := 18
const AMOUNTS: Array[int] = [1000, 10000, 100000]
const RENOVATE_SHARE := 0.1
const USED_CAR_CONDITION := 70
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
	"city": "move_city",
	"visa": "emigrate",
}


## {"net_worth": int, "lines": Array[String]}: cash, home, cars, investments, items, debts,
## credit score and living situation. Also the same data in parts for the Money page:
## "cash", "investments" and "debt" (ints), "assets" ([{"mark", "name", "sub", "value"}])
## and "notes" (living situation, credit score, brand deals, bankruptcy).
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
	for id in f.items:
		lines.append(TextFormat.line("Owned: %s") % assets.name_of("items", id))
	if state.debt > 0:
		lines.append(TextFormat.line("Student debt: %s") % TextFormat.money(state.debt))
	lines.append(TextFormat.line("Credit score: %d") % f.credit_score)
	var income := FameSystem.sponsor_income(state)
	if income > 0:
		lines.append(TextFormat.line("Brand deals: %s a year") % TextFormat.money(income))
	if f.bankrupt_years > 0:
		lines.append(TextFormat.line("Bankruptcy on record for %d more years") % f.bankrupt_years)
	return {
		"net_worth": Estate.net_worth(state, assets),
		"lines": lines,
		"cash": state.player.money,
		"investments": _investment_total(f),
		"debt": _debt_total(state),
		"assets": _asset_rows(state, assets),
		"notes": _notes(state),
	}


## [{"id", "label"}] actions available right now.
static func actions(state: GameState, assets: Assets) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if state.player.age < MIN_AGE or state.legal.in_prison():
		return out
	var f := state.finances
	var money := state.player.money
	var situation := FinanceSystem.living_situation(state)
	if situation != "own":
		out.append({"id": "rent_home", "label": TextFormat.line("Rent a place")})
		out.append({"id": "buy_home", "label": TextFormat.line("Buy a home")})
	else:
		out.append({"id": "sell_home", "label": TextFormat.line("Sell my home")})
		if state.home.condition < 100:
			out.append({"id": "renovate", "label": TextFormat.line("Renovate")})
	if situation == "rent":
		out.append({"id": "stop_renting", "label": TextFormat.line("Give up my rental")})
	out.append({"id": "buy_car", "label": TextFormat.line("Buy a car")})
	if not state.cars.is_empty():
		out.append({"id": "sell_car", "label": TextFormat.line("Sell a car")})
	if money > 0:
		out.append({"id": "invest", "label": TextFormat.line("Invest")})
	if not f.investments.is_empty():
		out.append({"id": "withdraw", "label": TextFormat.line("Cash out investments")})
	if not options(state, assets, "buy_item").is_empty():
		out.append({"id": "buy_item", "label": TextFormat.line("Buy something fancy")})
	if not f.items.is_empty():
		out.append({"id": "sell_item", "label": TextFormat.line("Sell my stuff")})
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
			for def in assets.homes:
				var price := home_price(state, def)
				var name := assets.name_of("homes", def["id"])
				if money >= price:
					var label := TextFormat.line("%s · %s cash") % [name, TextFormat.money(price)]
					out.append(_option("buy:%s:cash" % def["id"], label))
				if FinanceSystem.mortgage_eligible(state, price):
					var label := TextFormat.line("%s · %s down, then %s a year") % [
						name,
						TextFormat.money(FinanceSystem.mortgage_down_payment(price)),
						TextFormat.money(FinanceSystem.mortgage_quote(price, f.credit_score, cut)),
					]
					out.append(_option("buy:%s:mortgage" % def["id"], label))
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
					if not state.launched(def):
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
	match action_id:
		"move_city", "emigrate":
			return Relocation.prompt(state, action_id)
		"rent_home":
			if empty:
				return TextFormat.line(
						"Nothing out there fits my budget. Landlords want proof of income.")
			return TextFormat.line("Rent is due every year, rain or shine.")
		"buy_home":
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
	var action_id := String(OPTION_ACTIONS.get(parts[0], ""))
	if action_id.is_empty() or not options(state, assets, action_id).any(
			func(o: Dictionary) -> bool: return o["id"] == option_id):
		push_error("Money: %s isn't available now" % option_id)
		return ""
	match parts[0]:
		"rent":
			return _rent(state, assets, parts[1])
		"buy":
			return _buy_home(state, assets, parts[1], parts[2] == "mortgage")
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


## Price of a home def at today's market, in new condition.
static func home_price(state: GameState, def: Dictionary) -> int:
	var price := roundi(int(def.get("price", 0)) * Countries.factor(state, "housing"))
	return Home.market_value(price, state.finances.housing_index(), 100)


## Yearly rent of a home def where the player lives.
static func home_rent(state: GameState, def: Dictionary) -> int:
	return roundi(int(def.get("rent", 0)) * Countries.factor(state, "housing"))


static func renovation_cost(state: GameState) -> int:
	return roundi(state.home.value * RENOVATE_SHARE) if state.home != null else 0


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


static func _investment_total(f: Finances) -> int:
	var total := 0
	for id in f.investment_ids():
		total += int(f.investments[id])
	return total


static func _debt_total(state: GameState) -> int:
	var total := state.debt
	for car in state.cars:
		total += car.loan
	if state.home != null:
		total += state.home.mortgage
	return total


static func _asset_rows(state: GameState, assets: Assets) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var home := state.home
	match FinanceSystem.living_situation(state):
		"own":
			var sub := TextFormat.line("Condition %d%%") % home.condition
			if home.mortgage > 0:
				sub += " · " + TextFormat.line("%s mortgage") % TextFormat.money(home.mortgage)
			rows.append(_asset("H", assets.name_of("homes", home.def_id), sub,
					TextFormat.money(home.value)))
		"rent":
			rows.append(_asset("H",
					TextFormat.line("%s (rent)") % assets.name_of("homes", home.def_id),
					TextFormat.line("Rented"), TextFormat.line("%s/yr") % TextFormat.money(
							FinanceSystem.housing_cost(state, assets))))
	for car in state.cars:
		var sub := TextFormat.line("Condition %d%%") % car.condition
		if car.loan > 0:
			sub += " · " + TextFormat.line("%s loan") % TextFormat.money(car.loan)
		rows.append(_asset("C", assets.name_of("cars", car.def_id), sub,
				TextFormat.money(car.value)))
	var f := state.finances
	for id in f.investment_ids():
		rows.append(_asset("I", assets.name_of("investments", id), TextFormat.line("Investment"),
				TextFormat.money(int(f.investments[id]))))
	for id in f.items:
		rows.append(_asset("O", assets.name_of("items", id), TextFormat.line("Owned"), ""))
	return rows


static func _asset(mark: String, name: String, sub: String, value: String) -> Dictionary:
	return {"mark": mark, "name": name, "sub": sub, "value": value}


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


static func _buy_home(state: GameState, assets: Assets, home_id: String, mortgage: bool) -> String:
	var price := home_price(state, assets.home(home_id))
	var home := Home.new()
	home.def_id = home_id
	home.value = price
	var name := assets.name_of("homes", home_id)
	state.home = home
	if not mortgage:
		state.player.money -= price
		return TextFormat.line("I bought a %s for %s in cash. No bank owns a piece of me.") % [
			name,
			TextFormat.money(price),
		]
	var down := FinanceSystem.mortgage_down_payment(price)
	state.player.money -= down
	home.mortgage = price - down
	home.mortgage_years = FinanceSystem.MORTGAGE_YEARS
	return TextFormat.line(
			"I bought a %s for %s with a mortgage. The bank and I are roommates for 30 years."
	) % [name, TextFormat.money(price)]


static func _sell_home(state: GameState, assets: Assets) -> String:
	var home := state.home
	var proceeds := home.value - home.mortgage
	state.player.money += proceeds
	state.home = null
	return TextFormat.line("I sold my %s and walked away with %s.") % [
			assets.name_of("homes", home.def_id), TextFormat.money(proceeds)]


static func _renovate(state: GameState, assets: Assets) -> String:
	var cost := renovation_cost(state)
	state.player.money -= cost
	state.home.condition = 100
	state.home.value = AssetSystem.home_value(state, assets)
	return TextFormat.line("I renovated my home for %s. It looks brand new, and so does my debt.") \
			% TextFormat.money(cost)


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
	return TextFormat.line("I put %s into %s. To the moon, or at least not to zero.") % [
			TextFormat.money(amount), assets.name_of("investments", id)]


static func _withdraw(state: GameState, assets: Assets, id: String, amount: int) -> String:
	var f := state.finances
	var left := int(f.investments[id]) - amount
	if left > 0:
		f.investments[id] = left
	else:
		f.investments.erase(id)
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
	elif kind == "mortgage":
		state.home.mortgage -= amount
		if state.home.mortgage == 0:
			state.home.mortgage_years = 0
	else:
		var car := state.cars[kind.trim_prefix("car").to_int()]
		car.loan -= amount
		if car.loan == 0:
			car.loan_years = 0
	if amount == balance:
		return TextFormat.line("I paid off a debt of %s. Freedom!") % TextFormat.money(amount)
	return TextFormat.line("I paid %s off my debt.") % TextFormat.money(amount)
