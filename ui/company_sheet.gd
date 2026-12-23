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
const ALL_WIDTH := 52
const FACE := 42
const HOLD_SECONDS := 0.4
const REPEAT_SECONDS := 0.06

var _state: GameState
var _id := ""
var _unit := ""
var _side := "buy"
var _count := 0
var _held: Button  # the − or + a finger is on
var _held_by := 0
var _wait := 0.0
var _sides: Array[Button] = []
var _amount: Label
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


# On a phone a held button can miss the finger lifting, so any lifted finger ends the hold.
func _input(event: InputEvent) -> void:
	var tap := event as InputEventMouseButton
	var touch := event as InputEventScreenTouch
	if (tap != null and not tap.pressed) or (touch != null and not touch.pressed):
		_held = null


# Holding − or + goes on changing the count.
func _process(delta: float) -> void:
	if _held == null:
		return
	if not _held.is_pressed():
		_held = null
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = REPEAT_SECONDS
		_bump(_held_by)


func _limit() -> int:
	return _state.finances.stocks.shares(_id) if _side == "sell" \
			else Stocks.max_buy(_state, _state.assets, _id)


func _set_side(side: String) -> void:
	_side = side
	_count = _limit() if side == "sell" else mini(Stocks.START_COUNT, _limit())
	_done.hide()
	_update()


func _bump(by: int) -> void:
	_set_count(_count + by)


func _set_count(count: int) -> void:
	# _done stays: without it the sheet would shrink and move − and + from under the finger.
	_count = clampi(count, mini(1, _limit()), _limit())
	_update()


func _update() -> void:
	var selling := _side == "sell"
	for i in _sides.size():
		_sides[i].set_pressed_no_signal((i == 1) == selling)
	_amount.text = Stocks.shares_text(_count, _unit)
	_most.text = TextFormat.line("All") if selling else TextFormat.line("Max")
	_most.accessibility_name = TextFormat.line("All I have") if selling \
			else TextFormat.line("As many as I can pay")
	_costs.visible = selling
	_go.disabled = _count == 0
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
	elif _count == 0:
		_note.text = Stocks.cant_buy_note(_state, _state.assets, _id)
		_go.text = TextFormat.line("Can't buy any")
	else:
		_note.text = TextFormat.line("%d × %s, and a %s fee") % [_count, TextFormat.money(price),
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
	var row := UiKit.hbox(8)
	row.add_child(_step("Less", "−", TextFormat.line("One less"), -1))
	var words := UiKit.vbox(0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_amount = UiKit.label("", &"NewsHeadline", true)
	_amount.name = "Count"
	_note = UiKit.label("", &"Caption", true)
	for label: Label in [_amount, _note]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		words.add_child(label)
	row.add_child(words)
	row.add_child(_step("More", "+", TextFormat.line("One more"), 1))
	_most = Button.new()
	_most.name = "Most"
	_most.custom_minimum_size = Vector2(ALL_WIDTH, KEY) * Palette.SCALE
	_most.pressed.connect(func() -> void: _set_count(_limit()))
	row.add_child(_most)
	add_child(row)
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
	_done.text = done
	_done.visible = not done.is_empty()


func _step(node_name: String, sign: String, spoken: String, by: int) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = sign
	button.accessibility_name = spoken
	button.add_theme_font_size_override("font_size", Palette.px(24))
	button.custom_minimum_size = Vector2.ONE * Palette.px(KEY)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.button_down.connect(func() -> void:
		_bump(by)
		_held = button
		_held_by = by
		_wait = HOLD_SECONDS)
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
