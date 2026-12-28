class_name KindSheets
extends RefCounted
## The sheets one tap below the Assets page (see AssetKinds), for EventModal.show_kind: everything
## I own of one kind and what I can do about it. on_pick gets "open:<money action>",
## "company:<id>", "market" or a pick of CollectionSheets.

const PICK := "kind:"
const CHART_HEIGHT := 148
## The actions each sheet offers, in their order.
const ACTIONS := {
	AssetKinds.HOMES: ["buy_home", "rent_home", "stop_renting"],
	AssetKinds.CARS: ["buy_car"],
	AssetKinds.LOANS: ["borrow", "pay_debt"],
	AssetKinds.MOVE: ["move_city", "emigrate"],
}


static func title(kind: String) -> String:
	match kind:
		AssetKinds.HOMES: return TextFormat.line("Homes")
		AssetKinds.CARS: return TextFormat.line("Cars")
		AssetKinds.SHARES: return TextFormat.line("Shares and funds")
		AssetKinds.LOANS: return TextFormat.line("Loans and debt")
	return TextFormat.line("Move away")


## actions: all of today's, from LifeSession.money_actions().
static func build(kind: String, state: GameState, assets: Assets, summary: Dictionary,
		actions: Array[Dictionary], on_pick: Callable) -> Dictionary:
	var body := UiKit.vbox(0)
	body.name = "Kind_" + kind
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	match kind:
		AssetKinds.HOMES: _add_homes(body, AssetKinds.homes(state, assets), on_pick)
		AssetKinds.CARS: _add_list(body, AssetKinds.cars(state, assets),
				TextFormat.line("None yet · I know the bus driver by name"), on_pick)
		AssetKinds.SHARES: _add_shares(body, state, assets, on_pick)
	var things: Array[Button] = []
	if kind == AssetKinds.SHARES:
		things = _share_actions(state, assets, actions, on_pick)
	else:
		for action in actions:
			if action["id"] in (ACTIONS[kind] as Array):
				things.append(AssetRows.cell(AssetSheets.icon_for(action["id"]), action["label"],
						on_pick.bind("open:" + String(action["id"])), _about(action["id"], summary)))
	if kind == AssetKinds.LOANS and things.is_empty():
		var debt := int(summary["debt"])
		body.add_child(_plain(TextFormat.line("No debts, and no bank wants to lend me anything.") if debt == 0
				else TextFormat.line("I owe %s and have nothing to pay it with.") % TextFormat.money(debt)))
	elif things.is_empty():
		var why := String(summary["closed"])
		if not why.is_empty():
			var note := UiKit.label(why, &"Caption", true)
			note.name = "Closed"
			body.add_child(_spaced(note))
	elif body.get_child_count() > 0:
		body.add_child(_spaced(UiKit.section(TextFormat.line("Do"))))
	for button in things:
		body.add_child(button)
	return {"title": title(kind), "body": body}


# A line under an action, "" for most.
static func _about(action: String, summary: Dictionary) -> String:
	match action:
		"borrow": return summary["notes"][0]
		"pay_debt": return TextFormat.line("%s to go") % TextFormat.money(summary["debt"])
	return ""


static func _add_homes(body: VBoxContainer, view: Dictionary, on_pick: Callable) -> void:
	var live: Dictionary = view["live"]
	if live.is_empty():
		body.add_child(_plain(view["place"]))
	else:
		body.add_child(_asset(live, on_pick))
	var rented: Array[Dictionary] = view["rented"]
	if rented.is_empty():
		return
	var income := int(view["income"])
	body.add_child(_spaced(UiKit.section(TextFormat.line("To rent out") if income == 0
			else TextFormat.line("Rented out · %s a year") % TextFormat.money(income))))
	for row in rented:
		body.add_child(_asset(row, on_pick))


static func _add_list(body: VBoxContainer, rows: Array[Dictionary], none: String,
		on_pick: Callable) -> void:
	if rows.is_empty():
		body.add_child(_plain(none))
	for row in rows:
		body.add_child(_asset(row, on_pick))


# What they're worth with their last five years, each company, then what they paid. The old funds
# have a heading of their own.
static func _add_shares(body: VBoxContainer, state: GameState, assets: Assets,
		on_pick: Callable) -> void:
	var shares := Stocks.shares_view(state, assets)
	var funds := AssetKinds.funds(state, assets)
	if shares.is_empty() and funds.is_empty():
		body.add_child(_plain(TextFormat.line("None yet")))
		return
	var all := AssetKinds.shares_total(state)
	var worth := UiKit.hbox(10)
	var total := UiKit.label(TextFormat.money(all["total"]), &"BigNumber")
	total.name = "Total"
	worth.add_child(total)
	worth.add_child(MarketSheet.percent(int(all["percent"])))
	worth.add_child(UiKit.label(TextFormat.line("this year"), &"Caption"))
	for part: Control in worth.get_children():
		part.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	body.add_child(worth)
	if not shares.is_empty():
		if not funds.is_empty():
			body.add_child(_spaced(UiKit.section("%s · %s" % [TextFormat.line("My shares"),
					TextFormat.money(shares["total"])])))
		body.add_child(_chart(shares))
		for row: Dictionary in shares["rows"]:
			body.add_child(_holding(row, on_pick))
		if int(shares["paid"]) > 0:
			var paid := AssetRows.row(_told("coin", TextFormat.line("%s paid into the bank")
					% TextFormat.money(shares["paid"]),
					TextFormat.line("Dividends this year: %s") % shares["payers"]), Callable())
			paid.name = "Dividends"
			body.add_child(paid)
	if not funds.is_empty():
		body.add_child(_spaced(UiKit.section(TextFormat.line("Funds"))))
		for row in funds:
			body.add_child(_asset(row, on_pick))


# The new year draws itself the first time I look.
static func _chart(view: Dictionary) -> PriceLine:
	var past: Array[int] = view["past"]
	var ages: Array[int] = view["ages"]
	var marks: Array[String] = []
	for worth in past:
		marks.append(TextFormat.money(worth) if worth < 10_000 else TextFormat.money_short(worth))
	var line := PriceLine.chart(past, ages, marks, Palette.accent_text,
			PriceLine.color_of(int(view["gain"])), CHART_HEIGHT)
	line.name = "Chart"
	line.label_free_sides()
	line.accessibility_name = TextFormat.line("My shares: %s last year, %s now") % [
			TextFormat.money(past[-2]), TextFormat.money(past[-1])]
	if view["new"]:
		line.ready.connect(line.draw_last)
	return line


static func _holding(row: Dictionary, on_pick: Callable) -> Button:
	var gain := int(row["gain"])
	var button := AssetRows.row({"id": "", "name": row["name"], "warn": "",
			"sub": TextFormat.line("%s · %s each") % [
			Stocks.shares_text(int(row["shares"]), row["unit"]), TextFormat.money(row["price"])],
			"value": TextFormat.money(row["worth"]), "trend": signi(gain),
			"change": "" if gain == 0 else TextFormat.money(absi(gain))},
			on_pick.bind("company:" + String(row["id"])),
			Icons.company(row["id"], row["mood"], AssetRows.ICON))
	button.name = "Holding_" + String(row["id"])
	return button


# The index fund is on the market too; the way there is short.
static func _share_actions(state: GameState, assets: Assets, actions: Array[Dictionary],
		on_pick: Callable) -> Array[Button]:
	var out: Array[Button] = []
	if actions.is_empty():
		return out
	if not state.finances.stocks.is_open():
		for action in actions:
			if action["id"] == "invest":
				out.append(AssetRows.row(_told("inv_stocks", TextFormat.line("Invest in a fund"), ""),
						on_pick.bind("open:invest")))
		return out
	var sub := TextFormat.line("%d to choose from") % Stocks.listed_count(state, assets)
	var stories := Stocks.news(state, assets).size()
	if stories > 0:
		sub += " · " + TextFormat.line("%d in the news") % stories
	var market := AssetRows.row(_told("search", TextFormat.line("The market"), sub),
			on_pick.bind("market"))
	market.name = "MarketRow"
	out.append(market)
	var fund := Stocks.row(state, assets, Companies.FUND)
	var invest := AssetRows.row(_told("inv_stocks", TextFormat.line("Invest in a fund"),
			"%s · %s" % [fund["name"], fund["kind"]]), on_pick.bind("company:" + Companies.FUND))
	invest.name = "FundRow"
	out.append(invest)
	return out


# A row without figures.
static func _told(icon: String, name: String, sub: String) -> Dictionary:
	return {"id": "", "icon": icon, "name": name, "sub": sub, "warn": "", "value": "", "change": "",
			"trend": 0}


static func _asset(row: Dictionary, on_pick: Callable) -> Button:
	var id := String(row["id"])
	return AssetRows.row(row, Callable() if id.is_empty()
			else on_pick.bind(CollectionSheets.PICK + "asset:" + id))


static func _plain(text: String) -> Label:
	var line := UiKit.label(text, &"Caption", true)
	line.name = "Nothing"
	return line


static func _spaced(control: Control) -> MarginContainer:
	var box := MarginContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("margin_top", Palette.px(16))
	box.add_theme_constant_override("margin_bottom", Palette.px(4))
	box.add_child(control)
	return box
