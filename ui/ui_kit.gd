class_name UiKit
extends RefCounted
## Small builders for the design's repeated pieces: section labels, initials tiles, thin bars
## and card buttons with laid-out content. Sizes are design px (see Palette.px).


static func clear(container: Node) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()


## Uppercase, letter-spaced section title ("ASSETS").
static func section(text: String, on_dark := false) -> Label:
	var label := Label.new()
	label.text = text
	label.uppercase = true
	label.theme_type_variation = &"SectionLabelOnDark" if on_dark else &"SectionLabel"
	return label


static func label(text: String, variation: StringName, wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = variation
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## Rounded square with centred text (avatar initials, asset marks).
static func tile(text: String, design_size: int, panel: StringName, text_variation: StringName,
		text_color := Color.TRANSPARENT) -> PanelContainer:
	var box := PanelContainer.new()
	box.theme_type_variation = panel
	box.custom_minimum_size = Vector2.ONE * Palette.px(design_size)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := label(text, text_variation)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if text_color.a > 0:
		l.add_theme_color_override("font_color", text_color)
	box.add_child(l)
	return box


## Thin progress bar, design_height px tall.
static func bar(value: float, variation: StringName, design_height: int) -> ProgressBar:
	var b := ProgressBar.new()
	b.max_value = 100
	b.value = value
	b.show_percentage = false
	b.custom_minimum_size.y = Palette.px(design_height)
	b.theme_type_variation = variation
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


## "Label ......... value" over a thin bar (stats, attributes, closeness).
static func meter(name: String, value: int, variation: StringName, design_height: int,
		suffix := "", on_dark := false) -> VBoxContainer:
	var cell := VBoxContainer.new()
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.add_theme_constant_override("separation", Palette.px(4))
	var row := HBoxContainer.new()
	var title := label(name, &"StatLabelOnDark" if on_dark else &"StatLabel")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var amount := label("%d%s" % [value, suffix], &"SmallOnDark" if on_dark else &"Small")
	row.add_child(title)
	row.add_child(amount)
	cell.add_child(row)
	cell.add_child(bar(value, variation, design_height))
	return cell


## A card button whose content is laid out by the caller: returns the HBox inside it.
## The content ignores the mouse so taps reach the button.
static func card_button(button: Button, variation: StringName, design_min_height: int,
		pad_x := 14, pad_y := 12) -> HBoxContainer:
	button.theme_type_variation = variation
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size.y = Palette.px(design_min_height)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["margin_left", "margin_right"]:
		margin.add_theme_constant_override(side, Palette.px(pad_x))
	for side: String in ["margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, Palette.px(pad_y))
	button.add_child(margin)
	var content := HBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", Palette.px(12))
	margin.add_child(content)
	return content


static func vbox(design_gap: int) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", Palette.px(design_gap))
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return box


## Lets a card_button() grow when its content wraps to more lines than design_min_height fits.
static func fit_height(button: Button, content: Control, design_min_height: int,
		design_pad_y := 12) -> void:
	content.minimum_size_changed.connect(func() -> void:
		button.custom_minimum_size.y = maxf(Palette.px(design_min_height),
				content.get_combined_minimum_size().y + 2 * Palette.px(design_pad_y)))


## Gives each control its design width, narrowed just enough for the screen to fit the
## viewport (text size scales the canvas down to as little as 325 design px across).
## per_row: how many of the controls share one row, so each gives up its part.
static func fit_width(controls: Array[Control], screen: Control, design_width: int,
		per_row := 1) -> void:
	var full := float(Palette.px(design_width))
	for control in controls:
		control.custom_minimum_size.x = full
	var extra := screen.get_combined_minimum_size().x - screen.get_viewport_rect().size.x
	if extra <= 0.0:
		return
	for control in controls:
		control.custom_minimum_size.x = maxf(0.0, full - ceilf(extra / per_row))


## Dialog buttons in the theme's look: sage OK, soft Cancel, both full height.
static func style_dialog(dialog: ConfirmationDialog) -> void:
	for pair: Array in [[dialog.get_ok_button(), &"PrimaryButton"],
			[dialog.get_cancel_button(), &"HintButton"]]:
		var button := pair[0] as Button
		button.theme_type_variation = pair[1]
		button.custom_minimum_size = Vector2(Palette.px(110), Palette.px(48))


static func initials(full_name: String) -> String:
	var letters := ""
	for word in full_name.split(" ", false):
		letters += word.left(1).to_upper()
	return letters.left(2)
