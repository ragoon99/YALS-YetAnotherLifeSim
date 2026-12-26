class_name CompanySheet
extends VBoxContainer
## One company or the fund: how it's doing, what it pays, what I own, and buying or selling
## shares of it. Emits picked with "market", "trade:<buy|sell>:<id>:<count>",
## "auto:<amount>" or "boss:<id>".

signal picked(pick: String)

const ICON := 64
const NEWS_ICON := 22
const CHART_HEIGHT := 104
const FACT_HEIGHT := 36
const KEY := 48
## Design px from the number to the end of the button to buy.
const BELOW := 156
const FACE := 42
## The buttons under the number, between Min and Max.
const JUMPS: Array[int] = [10, 50, 100]

var _state: GameState
var _id := ""
var _unit := ""
var _side := "buy"
var _count := 0
var _sides: Array[Button] = []
var _amount: AmountField
var _note: Label
var _most: Button
var _costs: Control
var _cost_name: Label
var _cost: Label
var _go: Button
var _done: Label


## done: what the last trade did ("" for none). side: what to start on.
func _init(state: GameState, id: String, side := "buy", done := "") -> void:
	name = "Company"
	add_theme_constant_override("separation", Palette.px(11))
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_state = state
	_id = id
	var view := Stocks.company_view(state, state.assets, id)
	_unit = view["unit"]
	var top := UiKit.vbox(0)
	top.add_child(_back())
	top.add_child(_title(view))
	add_child(top)
	if not String(view.get("story", "")).is_empty():
		add_child(_story(view["story"]))
	var past: Array[int] = view["past"]
	var ages: Array[int] = view["ages"]
	var marks: Array[String] = []
	for value in past:
		marks.append(str(value))
	var color := PriceLine.color_of(int(view["percent"]))
	var chart := PriceLine.chart(past, ages.slice(-past.size()), marks, color, color, CHART_HEIGHT)
	chart.least_span = MarketSheet.CALM_SPAN if view["calm"] else 0.0
	chart.accessibility_name = TextFormat.line("Price at each age: %s") % ", ".join(marks)
	add_child(chart)
	var boss := CompanyStories.view(state, state.assets, id)
	if not boss.is_empty():
		_add_boss(boss)
	_add_facts(view)
	if int(view["auto"]) >= 0:
		_add_auto(int(view["auto"]))
	if not Stocks.can_trade(state):
		add_child(UiKit.label(TextFormat.line("I can't buy or sell shares right now."),
				&"Caption", true))
		return
	if not bool(view["can_buy"]):
		add_child(UiKit.label(view["not_sold"], &"Caption", true))
	_side = side if side == "sell" and view["can_sell"] else "buy" if view["can_buy"] else "sell"
	if view["can_buy"] or view["can_sell"]:
		_add_trade(view["can_buy"] and view["can_sell"], done)


func _limit() -> int:
	return _state.finances.stocks.shares(_id) if _side == "sell" \
			else Stocks.max_buy(_state, _state.assets, _id)


func _set_side(side: String) -> void:
	_side = side
	_amount.least = mini(1, _limit())
	_amount.most = _limit()
	_done.hide()
	_set_count(_limit() if side == "sell" else Stocks.START_COUNT)


# _done stays: without it the sheet would shrink and move the buttons from under the finger.
func _set_count(count: int) -> void:
	_count = clampi(count, mini(1, _limit()), _limit())
	_amount.set_value(_count)
	_update()


func _on_amount(count: int) -> void:
	_count = count
	_update()


func _too_many(most: int) -> String:
	if _side == "sell":
		return TextFormat.line("I have %d") % most
	if most == Stocks.room_for(_state, _state.assets, _id):
		return TextFormat.line("They sell me %d at most") % most
	return TextFormat.line("I can afford %d") % most


func _update() -> void:
	var selling := _side == "sell"
	for i in _sides.size():
		_sides[i].set_pressed_no_signal((i == 1) == selling)
	_most.text = TextFormat.line("All") if selling else TextFormat.line("Max")
	_most.accessibility_name = TextFormat.line("All I have") if selling \
			else TextFormat.line("As many as I can pay")
	_costs.visible = selling
	var most := _limit()
	_go.disabled = _count == 0 or _count > most
	var height := _note.size.y
	_note.custom_minimum_size.y = 0
	_note.theme_type_variation = &"Caption"
	if most > 0 and _go.disabled:  # typed
		_note.custom_minimum_size.y = height  # so nothing moves while I type
		_note.theme_type_variation = &"Danger"
		_note.text = TextFormat.line("At least %s") % Stocks.shares_text(1, _unit) if _count == 0 else _too_many(most)
		_cost.text = "–"
		_go.text = TextFormat.line("Sell") if selling else TextFormat.line("Buy")
		return
	var price := _state.finances.stocks.price(_id)
	if selling:
		var quote := Stocks.sell_quote(_state, _id, _count)
		var gain := int(quote["gain"])
		_note.text = TextFormat.money(quote["amount"]) if gain == 0 \
				else (TextFormat.line("%s, a gain of %s") if gain > 0
				else TextFormat.line("%s, a loss of %s")) \
				% [TextFormat.money(quote["amount"]), TextFormat.money(absi(gain))]
		_cost_name.text = TextFormat.line("Fee and tax on the gain") if gain > 0 \
				else TextFormat.line("Fee, no tax on a loss") if gain < 0 else TextFormat.line("Fee")
		_cost.text = "−" + TextFormat.money(quote["taken"])
		_go.text = TextFormat.line("Sell and get %s") % TextFormat.money(quote["get"])
	elif most == 0:
		_note.text = Stocks.cant_buy_note(_state, _state.assets, _id)
		_go.text = TextFormat.line("Can't buy any")
	else:
		_note.text = TextFormat.line("%s × %s, and a %s fee") % [
				Stocks.shares_text(_count, _unit), TextFormat.money(price),
				TextFormat.money(Stocks.fee(_count * price))]
		_go.text = TextFormat.line("Buy for %s") % TextFormat.money(
				Stocks.buy_cost(_state, _id, _count))


func _back() -> Button:
	var back := Button.new()
	back.name = "BackButton"
	back.theme_type_variation = &"TextButton"
	back.text = TextFormat.line("The market")
	back.icon = Icons.named("back")
	back.add_theme_constant_override("icon_max_width", Palette.px(18))
	back.custom_minimum_size.y = Palette.px(48)
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.pressed.connect(picked.emit.bind("market"))
	return back


func _title(view: Dictionary) -> Control:
	var row := UiKit.hbox(14)
	row.add_child(Icons.company(_id, view["mood"], ICON))
	var words := UiKit.vbox(1)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var title := UiKit.label(view["name"], &"StatValue", true)
	title.name = "SheetTitle"
	words.add_child(title)
	words.add_child(UiKit.label(view["sub"], &"Caption", true))
	row.add_child(words)
	var figures := UiKit.vbox(0)
	figures.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var labels: Array[Label] = [UiKit.label(TextFormat.money(view["price"]), &"NewsHeadline"),
			MarketSheet.percent(int(view["percent"]))]
	for label in labels:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		figures.add_child(label)
	row.add_child(figures)
	return row


# Who runs it, "Juno Blink  Runs Blorp", over the story's part. Opens their sheet.
func _add_boss(boss: Dictionary) -> void:
	var button := Button.new()
	button.name = "Boss"
	button.accessibility_name = "%s, %s, %s" % [boss["name"], boss["runs"], boss["story"]]
	var parts := UiKit.list_row(button, BossSheet.face(boss, FACE), boss["name"], boss["story"],
			Icons.line_rect("chevron", 16, Palette.accent_text), 56)
	var sub := parts["sub"] as Label
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	var title := parts["title"] as Label
	var words := title.get_parent()
	var line := HFlowContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("h_separation", Palette.px(5))
	words.add_child(line)
	words.move_child(line, title.get_index())
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title.reparent(line)
	var runs := UiKit.label(boss["runs"], &"Caption")
	runs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(runs)
	button.pressed.connect(picked.emit.bind("boss:" + _id))
	add_child(button)


static func _story(text: String) -> HBoxContainer:
	var row := UiKit.hbox(10)
	row.name = "CrazeNews"
	row.add_child(Icons.art_slot("news", NEWS_ICON, NEWS_ICON))
	var words := UiKit.label(text, &"CardText", true)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	return row


func _add_facts(view: Dictionary) -> void:
	var paper: Dictionary = view.get("leaflet", {})
	if not paper.is_empty():
		add_child(Leaflet.new(paper))
		if not view["can_sell"]:
			return
	var box := UiKit.vbox(0)
	if view.has("facts"):
		for fact: Dictionary in view["facts"]:
			box.add_child(_fact(TextFormat.line(String(fact["name"])),
					TextFormat.line(String(fact["text"])), int(fact["trend"]))[0])
	else:
		box.add_child(_fact(TextFormat.line("Pays me each year"), view["pays"],
				int(view["pays_trend"]))[0])
		if not String(view["bad"]).is_empty():
			box.add_child(_fact(TextFormat.line("When the economy is bad"), view["bad"],
					int(view["bad_trend"]))[0])
	box.add_child(_fact(TextFormat.line("I own"), view["owned"], 0)[0])
	add_child(box)


func _add_auto(amount: int) -> void:
	var box := UiKit.vbox(6)
	box.add_child(UiKit.section(TextFormat.line("Buy some every birthday")))
	var names: Array[String] = []
	for each in Stocks.AUTO_AMOUNTS:
		names.append(TextFormat.line("Off") if each == 0 else TextFormat.money(each))
	var bar := _segments(names, Stocks.AUTO_AMOUNTS.find(amount), func(index: int) -> void:
		picked.emit("auto:%d" % Stocks.AUTO_AMOUNTS[index]))
	bar.name = "Auto"
	box.add_child(bar)
	box.add_child(UiKit.label(TextFormat.line(
			"Buys whole shares for me. Skips a year when the bank is under %s.")
			% TextFormat.money(Stocks.AUTO_FLOOR), &"Caption", true))
	add_child(box)


func _add_trade(both_ways: bool, done: String) -> void:
	if both_ways:
		var names: Array[String] = [TextFormat.line("Buy"), TextFormat.line("Sell")]
		var bar := _segments(names, 0, func(index: int) -> void:
			_set_side("sell" if index == 1 else "buy"))
		bar.name = "Sides"
		_sides.assign(bar.get_child(0).get_children())
		add_child(bar)
	var box := UiKit.vbox(6)
	_amount = AmountField.new(TextFormat.line("How many"), true)
	_amount.changed.connect(_on_amount)
	_note = UiKit.label("", &"Caption", true)
	_note.name = "Costing"
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var jumps := UiKit.hbox(8)
	jumps.name = "Jumps"
	jumps.add_child(_jump("Min", TextFormat.line("Min"), func() -> void: _set_count(1)))
	for by in JUMPS:
		jumps.add_child(_jump("Add%d" % by, "+%d" % by, func() -> void: _set_count(_count + by)))
	_most = _jump("Most", "", func() -> void: _set_count(_limit()))
	jumps.add_child(_most)
	for part: Control in [_amount, _note, jumps]:
		box.add_child(part)
	add_child(box)
	var parts := _fact("", "", 0)
	_costs = parts[0]
	_cost_name = parts[1]
	_cost = parts[2]
	add_child(_costs)
	_go = Button.new()
	_go.name = "Go"
	_go.theme_type_variation = &"PrimaryButton"
	_go.custom_minimum_size.y = Palette.px(52)
	_go.pressed.connect(func() -> void: picked.emit("trade:%s:%s:%d" % [_side, _id, _count]))
	add_child(_go)
	_done = UiKit.label("", &"NodeOwnedText", true)
	_done.name = "Done"
	_done.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_done)
	_set_side(_side)
	# The keyboard may cover what I paid last time, not the button to pay now.
	_amount.keep_below = BELOW + (FACT_HEIGHT if both_ways else 0)
	_done.text = done
	_done.visible = not done.is_empty()


func _jump(node_name: String, text: String, on_press: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.custom_minimum_size.y = Palette.px(KEY)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(on_press)
	return button


# A ruled row, its name and its value.
static func _fact(title: String, value: String, trend: int) -> Array[Control]:
	var box := UiKit.vbox(0)
	var line := ColorRect.new()
	line.color = Palette.line
	line.custom_minimum_size.y = 2
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(line)
	var row := UiKit.hbox(10)
	row.custom_minimum_size.y = Palette.px(FACT_HEIGHT)
	var name := UiKit.label(title, &"Caption")
	name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(name)
	var text := UiKit.label(value, &"Strong", true)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if trend != 0:
		text.add_theme_color_override("font_color", PriceLine.color_of(trend))
	row.add_child(text)
	box.add_child(row)
	return [box, name, text]


static func _segments(names: Array[String], picked_index: int, on_pick: Callable) -> PanelContainer:
	var track := PanelContainer.new()
	track.theme_type_variation = &"SegmentBar"
	var row := UiKit.hbox(0)
	track.add_child(row)
	var group := ButtonGroup.new()
	for i in names.size():
		var segment := Button.new()
		segment.theme_type_variation = &"StyleSegment"
		segment.text = names[i]
		segment.toggle_mode = true
		segment.button_group = group
		segment.button_pressed = i == picked_index
		segment.custom_minimum_size.y = Palette.px(KEY)
		segment.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		segment.mouse_filter = Control.MOUSE_FILTER_PASS
		segment.pressed.connect(on_pick.bind(i))
		row.add_child(segment)
	return track
