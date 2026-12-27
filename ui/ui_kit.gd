class_name UiKit
extends RefCounted
## Small builders for the design's repeated pieces: section labels, initials tiles, thin bars
## and card buttons with laid-out content. Sizes are design px (see Palette.px).


static func clear(container: Node) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()


## Clear at the top, the paper's colour at the bottom: laid over a list that goes on below.
static func fade() -> Texture2D:
	var colors := Gradient.new()
	colors.set_color(0, Color(Palette.bg, 0.0))
	colors.set_color(1, Palette.bg)
	var texture := GradientTexture2D.new()
	texture.gradient = colors
	texture.width = 4
	texture.height = 64
	texture.fill_to = Vector2(0, 1)
	return texture


## Section title ("Assets").
static func section(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"SectionLabel"
	return label


static func label(text: String, variation: StringName, wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = variation
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## The way back at the top left of a sheet, named after the sheet it leads to.
static func back_link(to: String, on_back: Callable) -> Button:
	var link := Button.new()
	link.name = "BackButton"
	link.theme_type_variation = &"TextButton"
	link.text = to
	link.accessibility_name = TextFormat.line("Back to %s") % to
	link.icon = Icons.named("back")
	link.add_theme_constant_override("icon_max_width", Palette.px(18))
	link.custom_minimum_size.y = Palette.px(48)
	link.pressed.connect(on_back)
	return link


## The same with something at the right end of its row, or null.
static func back_row(to: String, on_back: Callable, end: Control) -> HBoxContainer:
	var row := hbox(8)
	row.add_child(back_link(to, on_back))
	if end != null:
		end.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
		end.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(end)
	return row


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
		suffix := "") -> VBoxContainer:
	var cell := VBoxContainer.new()
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.add_theme_constant_override("separation", Palette.px(4))
	var row := HBoxContainer.new()
	var title := label(name, &"StatLabel")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var amount := label("%d%s" % [value, suffix], &"StatLabel")
	row.add_child(title)
	row.add_child(amount)
	cell.add_child(row)
	cell.add_child(bar(value, variation, design_height))
	return cell


## A thin bar over "Label ... value" (stats and attributes).
static func stat(name: String, value: int, variation: StringName) -> VBoxContainer:
	var cell := vbox(4)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.add_child(bar(value, variation, 5))
	var row := hbox(8)
	var title := label(name, &"Caption")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	row.add_child(label(str(value), &"Caption"))
	cell.add_child(row)
	return cell


## A card button whose content is laid out by the caller: returns the HBox inside it.
## The content ignores the mouse so taps reach the button.
static func card_button(button: Button, variation: StringName, design_min_height: int,
		pad_x := 14, pad_y := 12) -> HBoxContainer:
	button.theme_type_variation = variation
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size.y = Palette.px(design_min_height)
	var margin := MarginContainer.new()
	margin.name = &"Margin"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["margin_left", "margin_right"]:
		margin.add_theme_constant_override(side, Palette.px(pad_x))
	for side: String in ["margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, Palette.px(pad_y))
	button.add_child(margin)
	var content := HBoxContainer.new()
	content.name = &"Content"
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", Palette.px(12))
	margin.add_child(content)
	return content


## An open list row with a rule above it: a lead (icon or portrait), a title over a small
## line, and an optional trailing control. Returns {"title", "sub"} labels (sub may be null).
static func list_row(button: Button, lead: Control, title: String, sub := "",
		trailing: Control = null, design_height := 58) -> Dictionary:
	button.mouse_filter = Control.MOUSE_FILTER_PASS  # drags scroll the list
	var content := card_button(button, &"RowButton", design_height, 0, 4)
	content.add_theme_constant_override("separation", Palette.px(10))
	fit_height(button, content, design_height, 4)
	content.add_child(lead)
	var text := vbox(1)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var title_label := label(title, &"RowTitle", true)
	text.add_child(title_label)
	var sub_label: Label = null
	if not sub.is_empty():
		sub_label = label(sub, &"Small")
		sub_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		text.add_child(sub_label)
	content.add_child(text)
	if trailing != null:
		trailing.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		content.add_child(trailing)
	return {"title": title_label, "sub": sub_label}


## Makes a button as wide as the longest of the texts it will show, so nothing moves when they
## change. It must be in the tree already.
static func keep_widest(button: Button, texts: Array[String]) -> void:
	var now := button.text
	var width := 0.0
	for text in texts:
		button.text = text
		width = maxf(width, button.get_minimum_size().x)
	button.text = now
	button.custom_minimum_size.x = width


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
		ScrollReach.ask_now(control)
	var extra := screen.get_combined_minimum_size().x - screen.get_viewport_rect().size.x
	if extra <= 0.0:
		return
	for control in controls:
		control.custom_minimum_size.x = maxf(0.0, full - ceilf(extra / per_row))
		ScrollReach.ask_now(control)


## A filled circle (year tones, "wants a word").
static func dot(color: Color, design_size: int) -> Panel:
	var mark := Panel.new()
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(JournalTheme.PILL)
	mark.add_theme_stylebox_override("panel", box)
	mark.custom_minimum_size = Vector2.ONE * Palette.px(design_size)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return mark


static func hbox(design_gap: int) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", Palette.px(design_gap))
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return box


## Pills for what changed: chips [{"text", "kind"}], kind "positive", "negative", "neutral",
## "relation" or "gold".
static func chips(flow: HFlowContainer, list: Array[Dictionary]) -> void:
	clear(flow)
	for chip in list:
		var look := "Chip" + String(chip["kind"]).capitalize()
		var box := PanelContainer.new()
		box.theme_type_variation = StringName(look)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(label(chip["text"], StringName(look + "Text")))
		flow.add_child(box)
	flow.visible = not list.is_empty()


## An answer or action button: an optional lead (number or icon), the label over a small hint,
## and a chevron. hint: see EventEngine.choice_hint ({} for none). compact: two lines of words
## fit in 52 design px.
static func choice(text: String, hint: Dictionary, lead: Control, variation: StringName,
		design_height: int, danger := false, compact := false) -> Button:
	var button := Button.new()
	button.accessibility_name = text
	button.mouse_filter = Control.MOUSE_FILTER_PASS  # drags scroll the choices
	# "Small gift ($40)": the price goes on the line below.
	var price_at := text.rfind(" (")
	if hint.is_empty() and price_at > 0 and text.ends_with(")") \
			and text.substr(price_at).contains(TextFormat.currency_symbol):
		hint = {"text": text.substr(price_at + 2).trim_suffix(")"), "mood": "plain"}
		text = text.left(price_at)
	var pad_x := 0 if variation == &"RowButton" else 10
	var pad_y := 3 if compact else 6
	var content := card_button(button, variation, design_height, pad_x, pad_y)
	content.add_theme_constant_override("separation", Palette.px(9))
	fit_height(button, content, design_height, pad_y)
	if lead != null:
		lead.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		content.add_child(lead)
	var column := vbox(1)
	column.name = &"Words"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var title := label(text, &"ChoiceTextDanger" if danger else &"ChoiceText", true)
	if compact:
		title.add_theme_constant_override("line_spacing", -Palette.px(3))
	column.add_child(title)
	if not hint.is_empty():
		var look := "Hint" + String(hint["mood"]).capitalize()
		column.add_child(label(hint["text"], StringName(look), true))
	content.add_child(column)
	var chevron := Icons.line_rect("chevron", 16, Palette.accent_text)
	chevron.name = &"Chevron"
	content.add_child(chevron)
	return button


## Puts an icon right before a button's centred text (Button's own icon sticks to the edge).
## texture null takes it away again.
static func lead_icon(button: Button, texture: Texture2D, design_size: int, tinted := true) -> void:
	# Nothing to do when it's already there in the same look (the Life screen asks on every tap).
	var look := [texture, design_size, tinted, Palette.skin, Palette.dark,
			button.theme_type_variation]
	if texture != null and button.has_meta(&"lead_icon") and button.get_meta(&"lead_icon") == look:
		return
	button.set_meta(&"lead_icon", look)
	for state in JournalTheme.STATES:
		button.remove_theme_stylebox_override(state)
	var image := button.get_node_or_null("LeadIcon") as TextureRect
	if texture == null:
		if image != null:
			image.hide()
		return
	var side := float(Palette.px(design_size))
	var gap := float(Palette.px(6))
	for state in JournalTheme.STATES:
		var box := button.get_theme_stylebox(state).duplicate() as StyleBox
		box.content_margin_left += side + gap
		button.add_theme_stylebox_override(state, box)
	if image == null:
		image = TextureRect.new()
		image.name = "LeadIcon"
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(image)
		button.draw.connect(_place_lead_icon.bind(button, image, side, gap))
	image.texture = texture
	image.modulate = button.get_theme_color("font_color") if tinted else Color.WHITE
	image.show()
	button.queue_redraw()


static func _place_lead_icon(button: Button, image: TextureRect, side: float, gap: float) -> void:
	var text := button.get_theme_font("font").get_string_size(button.atr(button.text),
			HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size("font_size")).x
	var left := maxf((button.size.x - text - side - gap) / 2.0,
			button.get_theme_stylebox("normal").content_margin_left - side - gap)
	image.size = Vector2(side, side)
	image.position = Vector2(left, (button.size.y - side) / 2.0)


## Keeps an illustrated icon's own colours on a button whose style tints icons.
static func keep_icon_colors(button: Button) -> void:
	for key in JournalTheme.ICON_COLORS:
		button.add_theme_color_override(key, Color.WHITE)


static func initials(full_name: String) -> String:
	var letters := ""
	for word in full_name.split(" ", false):
		letters += word.left(1).to_upper()
	return letters.left(2)
