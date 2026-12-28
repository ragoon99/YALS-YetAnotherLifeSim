class_name AssetRows
extends RefCounted
## The rows of the Assets page and of its sheets: a picture, what it is with what's wrong with it
## in red, what it's worth and how that changed.

const ICON := 34
const HEIGHT := 64
const CELL_ICON := 26
const CELL_HEIGHT := 52


## At the largest text the amounts go under the names, and two columns become one.
static func is_stacked() -> bool:
	return Settings.text_size == Settings.TEXT_SCALES.size() - 1


## view: see AssetKinds, and "note": a small line under the value. picture: instead of its icon. Without a pick it only tells something.
static func row(view: Dictionary, on_press: Callable, picture: Control = null) -> Button:
	var button := Button.new()
	button.name = "Row_" + String(view["id"]).replace(":", "_")
	button.mouse_filter = Control.MOUSE_FILTER_PASS  # drags scroll the list
	var content := UiKit.card_button(button, &"RowButton", HEIGHT, 0, 7)
	content.add_theme_constant_override("separation", Palette.px(12))
	UiKit.fit_height(button, content, HEIGHT, 7)
	var lead := picture if picture != null else Icons.art_slot(view["icon"], ICON, ICON)
	content.add_child(lead)
	var text := UiKit.vbox(1)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.add_child(UiKit.label(view["name"], &"RowTitle", true))
	content.add_child(text)
	var figures := _figures(view)
	if is_stacked():
		lead.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		text.add_child(figures)
	else:
		figures.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		content.add_child(figures)
	figures.visible = figures.get_child_count() > 0
	if not String(view["sub"]).is_empty() or not String(view["warn"]).is_empty():
		text.add_child(_sub(view["sub"], view["warn"]))
	if on_press.is_valid():
		var arrow := Icons.line_rect("chevron", 16, Palette.accent_text)
		arrow.name = "GoArrow"
		arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		content.add_child(arrow)
		button.pressed.connect(on_press)
	else:
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_filter = Control.MOUSE_FILTER_IGNORE  # shown, not pressed
	button.accessibility_name = _spoken(view)
	return button


## Something to do: an icon, what it is and a small line about it ("" for none).
static func cell(icon: String, name: String, on_press: Callable, sub := "") -> Button:
	var button := Button.new()
	button.accessibility_name = name if sub.is_empty() else "%s, %s" % [name, sub]
	var parts := UiKit.list_row(button, Icons.art_slot(icon, CELL_ICON, CELL_ICON + 2), name, sub,
			Icons.line_rect("chevron", 16, Palette.accent_text), CELL_HEIGHT)
	(parts["title"] as Label).theme_type_variation = &"ChoiceText"
	if not sub.is_empty():
		var line := parts["sub"] as Label
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	button.pressed.connect(on_press)
	return button


static func _figures(view: Dictionary) -> VBoxContainer:
	var box := UiKit.vbox(0)
	if not String(view["value"]).is_empty():
		box.add_child(UiKit.label(view["value"], &"Strong"))
	if not String(view["change"]).is_empty():
		box.add_child(MarketSheet.delta(int(view["trend"]), view["change"]))
	if view.has("note"):
		box.add_child(UiKit.label(view["note"], &"Small"))
	if not is_stacked():
		for label: Label in box.get_children():
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return box


# The warning in red after the rest; each part stays whole when the line breaks.
static func _sub(sub: String, warn: String) -> Control:
	if warn.is_empty():
		return UiKit.label(sub, &"Small", true)
	var line := HFlowContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("h_separation", Palette.px(4))
	line.add_theme_constant_override("v_separation", 0)
	for bit in sub.split(" · ", false):
		line.add_child(UiKit.label(bit + " ·", &"Small"))
	var bad := UiKit.label(warn, &"StatLabel")
	bad.name = "Warning"
	bad.add_theme_color_override("font_color", Palette.negative)
	line.add_child(bad)
	return line


static func _spoken(view: Dictionary) -> String:
	var bits: Array[String] = [view["name"], view["sub"], view["warn"], view["value"]]
	if not String(view["change"]).is_empty():
		bits.append(MarketSheet.spoken(int(view["trend"]), view["change"]))
	if view.has("note"):
		bits.append(view["note"])
	return ", ".join(bits.filter(func(bit: String) -> bool: return not bit.is_empty()))
