class_name Shop
extends RefCounted
## What a buying screen shows (car lot, neighbourhoods, homes, funds, fancy things), built on
## Money.options(): option ids come from there, so a pick is done with Money.do_option().
## Things I can't afford yet are listed too, without an id, with what's missing.
##
## view() -> {"kind": "items" | "hoods" | "funds", "title", "lede", "bank": int,
##   "modes": [{"label", "items": [...]}] (one mode, or Cash / Loan),
##   "items": [...] for hoods and funds, "foot": ""}.
## An item: {"id" ("" when out of reach), "thing" (data id, for its icon), "name", "price",
##   "note", "chips": [{"text", "kind": "plain" | "happy" | "warn"}], "short" (what's missing,
##   "" when affordable), "progress" (0..1 of the way there)}.
## A hood: {"open" (action to open), "thing", "name", "price_chip", "chips", "risky"}.
## A fund: {"thing", "name", "risk" (1..3), "usual", "amounts": [{"id", "label"}]}.

const SHOPS: Array[String] = ["buy_car", "buy_home", "invest", "buy_item"]
## Return (one standard deviation) under which a fund counts as low or some risk.
const LOW_RISK := 0.2
const SOME_RISK := 0.5


static func has_view(action_id: String) -> bool:
	return action_id in SHOPS or action_id.begins_with("buy_home@")


static func view(state: GameState, assets: Assets, action_id: String) -> Dictionary:
	var offered := {}
	for o in Money.options(state, assets, action_id):
		offered[String(o["id"])] = o
	var out := {
		"kind": "items",
		"title": "",
		"lede": Money.prompt(state, assets, action_id),
		"bank": state.player.money,
		"modes": [],
		"items": [],
		"foot": "",
	}
	if action_id.begins_with("buy_home@"):
		var hood := action_id.trim_prefix("buy_home@")
		out["title"] = assets.name_of("hoods", hood)
		out["modes"] = [
			{"label": TextFormat.line("Pay cash"), "items": _homes(state, assets, hood, offered, false)},
			{"label": TextFormat.line("Mortgage"), "items": _homes(state, assets, hood, offered, true)},
		]
		return out
	match action_id:
		"buy_car":
			out["title"] = TextFormat.line("Car lot")
			out["modes"] = [
				{"label": TextFormat.line("Pay cash"), "items": _cars(state, assets, offered, false)},
				{"label": TextFormat.line("Car loan"), "items": _cars(state, assets, offered, true)},
			]
		"buy_home":
			out["kind"] = "hoods"
			out["title"] = TextFormat.line("Where to live?")
			out["items"] = _hoods(state, assets, offered)
		"invest":
			out["kind"] = "funds"
			out["title"] = TextFormat.line("Invest")
			out["items"] = _funds(state, assets, offered)
		"buy_item":
			out["title"] = TextFormat.line("Something fancy")
			out["modes"] = [{"label": "", "items": _items(state, assets, offered)}]
	return out


## Which mode to open on: the first with something I can pick, else the first.
static func first_mode(shop: Dictionary) -> int:
	var modes: Array = shop["modes"]
	for i in modes.size():
		var items: Array = modes[i]["items"]
		if items.any(func(item: Dictionary) -> bool: return not String(item["id"]).is_empty()):
			return i
	return 0


static func _cars(state: GameState, assets: Assets, offered: Dictionary, loan: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var f := state.finances
	var cut := FinanceSystem.rate_cut(state)
	for def in _by_price(assets.cars):
		if not state.launched(def):
			continue
		var car_id := String(def["id"])
		var price := int(def.get("price", 0))
		var id := "car:%s:%s" % [car_id, "loan" if loan else "cash"]
		var chips: Array[Dictionary] = []
		if def.get("new", false) == true:
			chips.append(_chip(TextFormat.line("New")))
		else:
			chips.append(_chip(TextFormat.line("Used")))
			chips.append(_chip(TextFormat.line("Condition %d") % Money.USED_CAR_CONDITION))
		_add_happy(chips, def)
		var item := _item(id if offered.has(id) else "", car_id, assets.name_of("cars", car_id), chips)
		if loan:
			var down := FinanceSystem.car_down_payment(price)
			item["price"] = TextFormat.money(down)
			item["note"] = TextFormat.line("down, then %s a year") \
					% TextFormat.money(FinanceSystem.car_loan_quote(price, f.credit_score, cut))
			if not offered.has(id) and not _short(item, state, down):
				continue  # out of reach for some other reason than cash (credit, income)
		else:
			item["price"] = TextFormat.money(price)
			item["note"] = TextFormat.line("cash")
			if not offered.has(id):
				_short(item, state, price)
		out.append(item)
	return out


static func _homes(state: GameState, assets: Assets, hood: String, offered: Dictionary,
		mortgage: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var hood_def := assets.hood(hood)
	var f := state.finances
	var cut := FinanceSystem.rate_cut(state)
	for def in _by_price(assets.homes):
		var home_id := String(def["id"])
		var price := Money.home_price(state, def, hood_def)
		var id := "buy:%s:%s:%s" % [home_id, "mortgage" if mortgage else "cash", hood]
		var chips: Array[Dictionary] = []
		var upkeep := roundi(int(def.get("upkeep", 0)) * Countries.factor(state, "housing"))
		if upkeep > 0:
			chips.append(_chip(TextFormat.line("Upkeep %s") % TextFormat.money(upkeep)))
		_add_happy(chips, def)
		var item := _item(id if offered.has(id) else "", home_id, assets.name_of("homes", home_id), chips)
		if mortgage:
			var down := FinanceSystem.mortgage_down_payment(price)
			item["price"] = TextFormat.money(down)
			item["note"] = TextFormat.line("down, then %s a year") \
					% TextFormat.money(FinanceSystem.mortgage_quote(price, f.credit_score, cut))
			if not offered.has(id) and not _short(item, state, down):
				continue
		else:
			item["price"] = TextFormat.money(price)
			item["note"] = TextFormat.line("cash")
			if not offered.has(id):
				_short(item, state, price)
		out.append(item)
	return out


static func _hoods(state: GameState, assets: Assets, offered: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for def in assets.hoods:
		var hood := String(def["id"])
		var id := "hood:" + hood
		if not offered.has(id):
			continue
		var factor := float(def.get("price", 1.0))
		var percent := roundi(absf(factor - 1.0) * 100.0)
		var price_chip := TextFormat.line("Normal prices") if percent == 0 \
				else TextFormat.line("Homes +%d%%") % percent if factor > 1.0 \
				else TextFormat.line("Homes −%d%%") % percent
		var risky: bool = def.get("risky", false) == true
		var chips: Array[Dictionary] = []
		# The blurb's first part is the price, already on the chip.
		var parts := TextFormat.line(String(def.get("blurb", ""))).split(" · ", false)
		for i in range(1, parts.size()):
			chips.append(_chip(parts[i].left(1).to_upper() + parts[i].substr(1), "warn" if risky else "plain"))
		out.append({
			"open": String(offered[id]["open"]),
			"thing": hood,
			"name": assets.name_of("hoods", hood),
			"price_chip": price_chip,
			"chips": chips,
			"risky": risky,
		})
	return out


static func _funds(state: GameState, assets: Assets, offered: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for def in assets.investments:
		if bool(def.get("closed", false)) or not state.launched(def):
			continue
		var fund_id := String(def["id"])
		var amounts: Array[Dictionary] = []
		for id: String in offered:
			if id.begins_with("invest:%s:" % fund_id):
				var amount := id.get_slice(":", 2)
				amounts.append({
					"id": id,
					"label": TextFormat.line("All %s") % TextFormat.money(state.player.money)
							if amount == "all" else TextFormat.money(amount.to_int()),
				})
		var mean := float(def.get("mean", 0.0))
		var stdev := float(def.get("stdev", 0.0))
		out.append({
			"thing": fund_id,
			"name": assets.name_of("investments", fund_id),
			"risk": 1 if stdev < LOW_RISK else 2 if stdev < SOME_RISK else 3,
			"usual": TextFormat.line("Usually %s to %s") % [_percent(mean - stdev), _percent(mean + stdev)],
			"amounts": amounts,
		})
	return out


static func _items(state: GameState, assets: Assets, offered: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for def in _by_price(assets.items):
		var item_id := String(def["id"])
		if not state.launched(def) or item_id in state.finances.items:
			continue
		var id := "item:" + item_id
		var chips: Array[Dictionary] = []
		_add_happy(chips, def)
		if float(def.get("resale", 0.0)) >= 0.5:
			chips.append(_chip(TextFormat.line("Holds value")))
		var item := _item(id if offered.has(id) else "", item_id, assets.name_of("items", item_id), chips)
		var price := int(def.get("price", 0))
		item["price"] = TextFormat.money(price)
		item["note"] = TextFormat.line("sells for %s") % TextFormat.money(Estate.item_resale(assets, item_id))
		if not offered.has(id):
			_short(item, state, price)
		out.append(item)
	return out


static func _item(id: String, thing: String, name: String, chips: Array[Dictionary]) -> Dictionary:
	return {"id": id, "thing": thing, "name": name, "price": "", "note": "", "chips": chips,
			"short": "", "progress": 1.0}


# Marks an item out of reach by cash: "₽9,800 to go" and how far along I am. False when money
# isn't what's missing.
static func _short(item: Dictionary, state: GameState, cost: int) -> bool:
	var money := maxi(state.player.money, 0)
	if cost <= money:
		return false
	item["short"] = TextFormat.line("%s to go") % TextFormat.money(cost - money)
	item["progress"] = float(money) / cost
	return true


static func _add_happy(chips: Array[Dictionary], def: Dictionary) -> void:
	var happy := int(def.get("happiness", 0))
	if happy > 0:
		chips.append(_chip(TextFormat.line("Happy +%d") % happy, "happy"))


static func _chip(text: String, kind := "plain") -> Dictionary:
	return {"text": text, "kind": kind}


static func _percent(share: float) -> String:
	var value := roundi(share * 20.0) * 5  # nearest 5%
	return "%s%d%%" % ["+" if value > 0 else "−" if value < 0 else "", absi(value)]


static func _by_price(defs: Array[Dictionary]) -> Array[Dictionary]:
	var out := defs.duplicate()
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("price", 0)) < int(b.get("price", 0)))
	return out
