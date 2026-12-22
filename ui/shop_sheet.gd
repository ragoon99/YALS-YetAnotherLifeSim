class_name ShopSheet
extends RefCounted
## Builds a buying screen from Shop.view(): title with the bank chip, a Cash / Loan switch,
## then boxed rows with a big picture, price and perk chips. Rows I can't afford yet stay,
## faded, with how far I am from the price. Neighbourhoods open their homes; funds have
## amount buttons. Picks call on_pick with an option id, or "open:<action>" for a neighbourhood.

const ICON := 48
const ICON_SLOT := 56
const ROW_HEIGHT := 64
const STREET := Vector2(88, 56)
const FUND_ICON := 40
const AMOUNT_HEIGHT := 48
const GOAL_BAR := 4
const RISK_DOT := 10
const FADE := 0.6


static func header(shop: Dictionary) -> VBoxContainer:
	var box := UiKit.vbox(6)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var top := UiKit.hbox(10)
	var title := UiKit.label(String(shop["title"]), &"StatValue", true)
	title.name = "ShopTitle"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(title)
	top.add_child(_bank_chip(int(shop["bank"])))
	box.add_child(top)
	var lede := String(shop["lede"])
	if not lede.is_empty():
		box.add_child(UiKit.label(lede, &"Caption", true))
	return box


static func build(shop: Dictionary, mode: int, on_pick: Callable) -> VBoxContainer:
	var body := UiKit.vbox(12)
	body.name = "Shop"
	match String(shop["kind"]):
		"hoods":
			body.add_child(_list(shop["items"], func(h: Dictionary) -> Control: return _hood(h, on_pick)))
		"funds":
			body.add_child(_list(shop["items"], func(f: Dictionary) -> Control: return _fund(f, on_pick)))
		_:
			var modes: Array = shop["modes"]
			var list := UiKit.vbox(8)
			list.name = "Items"
			if modes.size() > 1:
				body.add_child(_switch(modes, mode, list, on_pick))
			body.add_child(list)
			_fill(list, modes[mode]["items"], on_pick)
	if _is_empty(shop, mode):
		body.add_child(UiKit.label(TextFormat.line("Nothing here yet."), &"Caption", true))
	return body


static func _is_empty(shop: Dictionary, mode: int) -> bool:
	if String(shop["kind"]) != "items":
		return (shop["items"] as Array).is_empty()
	return ((shop["modes"] as Array)[mode]["items"] as Array).is_empty()


static func _list(items: Array, make: Callable) -> VBoxContainer:
	var list := UiKit.vbox(8)
	list.name = "Items"
	for entry: Dictionary in items:
		list.add_child(make.call(entry) as Control)
	return list


static func _fill(list: VBoxContainer, items: Array, on_pick: Callable) -> void:
	UiKit.clear(list)
	for entry: Dictionary in items:
		list.add_child(_item(entry, on_pick))


# "Pay cash | Car loan": the picked side is raised; switching refills the list in place.
static func _switch(modes: Array, mode: int, list: VBoxContainer, on_pick: Callable) -> PanelContainer:
	var track := PanelContainer.new()
	track.name = "Switch"
	track.theme_type_variation = &"SegmentBar"
	var row := UiKit.hbox(4)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	track.add_child(row)
	var group := ButtonGroup.new()
	for i in modes.size():
		var segment := Button.new()
		segment.name = "Mode%d" % i
		segment.theme_type_variation = &"SegmentButton"
		segment.text = String(modes[i]["label"])
		segment.toggle_mode = true
		segment.button_group = group
		segment.button_pressed = i == mode
		segment.custom_minimum_size.y = Palette.px(44)
		segment.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var items: Array = modes[i]["items"]
		segment.pressed.connect(func() -> void: _fill(list, items, on_pick))
		row.add_child(segment)
	return track


# A boxed row: picture, name over perk chips (and what's missing), price on the right.
static func _item(entry: Dictionary, on_pick: Callable) -> Button:
	var id := String(entry["id"])
	var short := String(entry["short"])
	var button := Button.new()
	button.name = "Item_" + String(entry["thing"])
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.accessibility_name = "%s, %s %s%s" % [entry["name"], entry["price"], entry["note"],
			", " + short if not short.is_empty() else ""]
	var content := UiKit.card_button(button, &"ChoiceButton", ROW_HEIGHT, 10, 8)
	content.add_theme_constant_override("separation", Palette.px(10))
	UiKit.fit_height(button, content, ROW_HEIGHT, 8)
	var picture := Icons.art_slot(Icons.BUY.get(entry["thing"], Icons.ART_FALLBACK), ICON, ICON_SLOT)
	content.add_child(picture)
	var column := UiKit.vbox(4)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var top := UiKit.hbox(8)
	var name := UiKit.label(String(entry["name"]), &"RowTitle", true)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name)
	var price := UiKit.vbox(0)
	var amount := UiKit.label(String(entry["price"]), &"Strong")
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	price.add_child(amount)
	var note := UiKit.label(String(entry["note"]), &"Small")
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	price.add_child(note)
	top.add_child(price)
	column.add_child(top)
	column.add_child(_chips(entry["chips"]))
	if short.is_empty():
		button.pressed.connect(on_pick.bind(id))
	else:
		button.disabled = true
		button.focus_mode = Control.FOCUS_NONE
		picture.modulate.a = FADE
		for label: Label in [name, amount]:
			label.add_theme_color_override("font_color", Palette.muted)
		column.add_child(_goal(float(entry["progress"]), short))
	content.add_child(column)
	return button


# A thin bar of how much of the price I have, and "₽9,800 to go".
static func _goal(progress: float, short: String) -> HBoxContainer:
	var row := UiKit.hbox(8)
	row.name = "Goal"
	var bar := UiKit.bar(progress * 100.0, &"ProgressBar", GOAL_BAR)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	var text := UiKit.label(short, &"ChipLabel")
	text.name = "ToGo"
	row.add_child(text)
	return row


static func _hood(entry: Dictionary, on_pick: Callable) -> Button:
	var button := Button.new()
	button.name = "Hood_" + String(entry["thing"])
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.accessibility_name = "%s, %s" % [entry["name"], entry["price_chip"]]
	var content := UiKit.card_button(button, &"ChoiceButton", 72, 8, 8)
	content.add_theme_constant_override("separation", Palette.px(12))
	UiKit.fit_height(button, content, 72, 8)
	if bool(entry["risky"]):
		var box := (button.get_theme_stylebox("normal") as StyleBoxFlat).duplicate() as StyleBoxFlat
		box.border_color = Palette.negative
		button.add_theme_stylebox_override("normal", box)
	var street := TextureRect.new()
	street.texture = Icons.art(Icons.BUY.get(entry["thing"], Icons.ART_FALLBACK))
	street.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	street.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	street.custom_minimum_size = STREET * Palette.px(1)
	street.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	street.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(street)
	var column := UiKit.vbox(4)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var top := UiKit.hbox(6)
	var name := UiKit.label(String(entry["name"]), &"RowTitle", true)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name)
	top.add_child(_chip({"text": entry["price_chip"], "kind": "plain"}))
	column.add_child(top)
	column.add_child(_chips(entry["chips"]))
	content.add_child(column)
	content.add_child(Icons.line_rect("chevron", 16, Palette.accent_text))
	button.pressed.connect(on_pick.bind("open:" + String(entry["open"])))
	return button


# A box per fund: picture, name, risk dots and usual returns, then amount buttons.
static func _fund(entry: Dictionary, on_pick: Callable) -> PanelContainer:
	var card := PanelContainer.new()
	card.name = "Fund_" + String(entry["thing"])
	card.theme_type_variation = &"Card"
	var column := UiKit.vbox(8)
	card.add_child(column)
	var top := UiKit.hbox(10)
	top.add_child(Icons.art_slot(Icons.BUY.get(entry["thing"], Icons.ART_FALLBACK), FUND_ICON, 46))
	var text := UiKit.vbox(3)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.add_child(UiKit.label(String(entry["name"]), &"RowTitle", true))
	var line := HFlowContainer.new()
	line.add_theme_constant_override("h_separation", Palette.px(10))
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(_risk(int(entry["risk"])))
	line.add_child(UiKit.label(String(entry["usual"]), &"Small"))
	text.add_child(line)
	top.add_child(text)
	column.add_child(top)
	var amounts: Array = entry["amounts"]
	if amounts.is_empty():
		column.add_child(UiKit.label(TextFormat.line("I need cash to put in."), &"Small", true))
		return card
	var row := UiKit.hbox(6)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	for a: Dictionary in amounts:
		var button := Button.new()
		button.name = "Amount"
		button.theme_type_variation = &"SmallButton"
		button.text = String(a["label"])
		button.custom_minimum_size.y = Palette.px(AMOUNT_HEIGHT)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(on_pick.bind(String(a["id"])))
		row.add_child(button)
	column.add_child(row)
	return card


# ●●○ Some risk: green, amber or red dots, always with the word.
static func _risk(level: int) -> HBoxContainer:
	var row := UiKit.hbox(4)
	var colors: Array[Color] = [Palette.positive, Palette.gold_text, Palette.negative]
	for i in 3:
		row.add_child(UiKit.dot(colors[level - 1] if i < level else Palette.line, RISK_DOT))
	var words: Array[String] = [TextFormat.line("Low risk"), TextFormat.line("Some risk"),
			TextFormat.line("Wild")]
	row.add_child(UiKit.label(words[level - 1], &"ChipNeutralText"))
	return row


static func _chips(list: Array) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", Palette.px(4))
	flow.add_theme_constant_override("v_separation", Palette.px(4))
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for chip: Dictionary in list:
		flow.add_child(_chip(chip))
	flow.visible = not list.is_empty()
	return flow


static func _chip(chip: Dictionary) -> PanelContainer:
	var look: String = {"happy": "ChipPositive", "warn": "ChipNegative"}.get(chip["kind"], "ChipNeutral")
	var box := PanelContainer.new()
	box.theme_type_variation = StringName(look)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := UiKit.hbox(4)
	if chip["kind"] == "happy":
		row.add_child(Icons.art_rect("heart", 14))
	row.add_child(UiKit.label(String(chip["text"]), StringName(look + "Text")))
	box.add_child(row)
	return box


# "🪙 In the bank ₽48,200" in gold.
static func _bank_chip(money: int) -> PanelContainer:
	var box := PanelContainer.new()
	box.name = "Bank"
	box.theme_type_variation = &"ChipGold"
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := UiKit.hbox(6)
	row.add_child(Icons.art_rect("coin", 20))
	row.add_child(UiKit.label(TextFormat.line("In the bank %s") % TextFormat.money(money),
			&"ChipGoldText"))
	box.add_child(row)
	return box
