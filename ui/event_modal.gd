class_name EventModal
extends Control
## Overlay sheet: an event with its choices then the outcome (with chips for what changed), a
## person's actions, the hobbies sheet or the player's character sheet.
## Sheets that may be closed show a notch and can be dragged down; important ones (events that
## need an answer) have no notch and stay put.

signal choice_selected(index: int)
## An action on the hobbies sheet, by option id ("hobby:practice:guitar").
signal option_selected(option_id: String)
signal dismissed
## A tap on the dim area around the sheet, or the sheet dragged down; main.gd closes it.
signal outside_pressed

const SLIDE_SECONDS := 0.2
const CHIP_STYLES := {
	"positive": [&"ChipPositive", &"ChipPositiveText"],
	"negative": [&"ChipNegative", &"ChipNegativeText"],
	"neutral": [&"ChipNeutral", &"ChipNeutralText"],
}
const HIGH_ATTRIBUTE := 75
# The character sheet scrolls past this share of the screen height.
const DETAILS_MAX_SHARE := 0.62
const HOBBIES_MAX_SHARE := 0.74
## The whole sheet stays under this share of the screen; its choices scroll past it.
const SHEET_MAX_SHARE := 0.75
## Design px of choices that always show, however tall the rest of the sheet is.
const CHOICES_MIN_HEIGHT := 150
## Design px: a drag this far starts moving the sheet; past CLOSE_DRAG it closes on release.
const DRAG_START := 12
const CLOSE_DRAG := 140
## Design px of drag over which the dim fades out.
const DIM_FADE_DRAG := 400

var _result := false
var _important := false
var _tween: Tween
var _drag_from := Vector2.INF
var _dragging := false

@onready var _tag: Label = %Tag
@onready var _event_tag: PanelContainer = %EventTag
@onready var _event_tag_label: Label = %EventTagLabel
@onready var _text: Label = %Text
@onready var _choices_header: VBoxContainer = %ChoicesHeader
@onready var _choices: VBoxContainer = %Choices
@onready var _choices_scroll: ScrollContainer = %ChoicesScroll
@onready var _choices_box: VBoxContainer = %ChoicesBox
@onready var _history: VBoxContainer = %History
@onready var _pinned: VBoxContainer = %Pinned
@onready var _person: HBoxContainer = %Person
@onready var _chips: HFlowContainer = %Chips
@onready var _note: Label = %Note
@onready var _details_scroll: ScrollContainer = %DetailsScroll
@onready var _details: VBoxContainer = %Details
@onready var _layout: Control = %Layout
@onready var _dim: ColorRect = %Dim
@onready var _handle: ColorRect = %Handle
@onready var _panel: Control = %Panel


func _ready() -> void:
	_dim.gui_input.connect(_on_dim_input)
	_dim.color = Palette.dim
	_handle.color = Palette.notch
	get_viewport().size_changed.connect(_queue_fit)


# Drag down to close: follows a vertical drag that starts on the sheet, unless the drag is
# scrolling a list that isn't at its top.
func _input(event: InputEvent) -> void:
	if not visible or _important:
		return
	var press := event as InputEventMouseButton
	if press != null and press.button_index == MOUSE_BUTTON_LEFT:
		if press.pressed:
			_dragging = false
			_drag_from = press.position \
					if _panel.get_global_rect().has_point(press.position) else Vector2.INF
		elif _drag_from != Vector2.INF:
			if _dragging:
				get_viewport().set_input_as_handled()
				_end_drag(press.position.y - _drag_from.y)
			_drag_from = Vector2.INF
		return
	var motion := event as InputEventMouseMotion
	if motion == null or _drag_from == Vector2.INF:
		return
	var moved := motion.position - _drag_from
	if not _dragging:
		var start := float(Palette.px(DRAG_START))
		if moved.y > start and moved.y > absf(moved.x) * 1.5 \
				and not _scrolled_under(_drag_from):
			_begin_drag()
		elif absf(moved.x) > start or moved.y < -start:
			_drag_from = Vector2.INF
			return
	if _dragging:
		get_viewport().set_input_as_handled()
		_drag_to(maxf(moved.y - Palette.px(DRAG_START), 0.0))


## important: an event that must be answered (no notch, no drag, no tap outside), shown in
## focus: a darker dim, the age tag over the story and "What do you do?" over the choices.
func show_event(text: String, labels: Array[String], important := false, age_tag := "") -> void:
	_text.text = text
	_text.theme_type_variation = &"EventText"
	_text.show()
	_person.hide()
	_tag.hide()
	_hide_extras()
	_event_tag_label.text = age_tag
	_event_tag.visible = important and not age_tag.is_empty()
	_choices_header.visible = important and not labels.is_empty()
	_dim.color = Palette.dim_focus if important else Palette.dim
	_set_important(important)
	_result = false
	_clear_choices()
	for i in labels.size():
		_add_button(labels[i], choice_selected.emit.bind(i), &"ChoiceButton")
	_choices.visible = not labels.is_empty()  # the character sheet has no buttons
	_open()
	_queue_fit()


## A person's sheet: initials, name, "Mom · 56" and a closeness bar over the actions, then
## "Recent with <name>" (the history) under them and the last action pinned at the bottom.
## info: {"name", "first_name", "gender", "role", "closeness", "bar" (closeness bar
## variation), "history": [{"age", "label", "delta"}], "recent": index into labels or -1,
## "likes": what they like, once a gift revealed it ("" until then),
## "life": [{"icon", "chip"}] from NpcLife.facts}.
func show_person(info: Dictionary, labels: Array[String]) -> void:
	show_event("", labels)
	_text.hide()
	var gender := String(info.get("gender", ""))
	var look := PeoplePage.tile_look(gender)
	var text := _header(info["name"], info["role"], look[0], &"Subheading", 56, gender)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", Palette.px(10))
	var bar := UiKit.bar(float(info["closeness"]), info["bar"], 6)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	row.add_child(UiKit.label(TextFormat.line("Closeness %d") % int(info["closeness"]), &"Small"))
	text.add_child(row)
	var likes := String(info.get("likes", ""))
	if not likes.is_empty():
		text.add_child(_likes_row(likes))
	var life: Array = info.get("life", [])
	if not life.is_empty():
		text.add_child(_life_chips(life, gender))
	var history: Array = info.get("history", [])
	if not history.is_empty():
		_show_history(TextFormat.line("Recent with %s") % info.get("first_name", ""), history)
	var recent := int(info.get("recent", -1))
	if recent >= 0 and recent < labels.size():
		_pinned.add_child(UiKit.section(TextFormat.line("Recent")))
		var button := _make_button(labels[recent], choice_selected.emit.bind(recent),
				&"RecentChoiceButton")
		button.icon = Icons.named("repeat")
		_pinned.add_child(button)
		_pinned.show()


## The player's sheet from tapping their name: header, then facts, stats and attributes.
## info: {"name", "gender", "caption", "facts": [[label, value]], "stats": [[label, value, bar variation]],
## "attributes": [[label, value]]}. Closed by a tap outside or back; no buttons.
func show_character(info: Dictionary) -> void:
	show_event("", [])
	_text.hide()
	var gender := String(info.get("gender", ""))
	var avatar := PeoplePage.avatar_look(gender, &"Avatar")
	_header(info["name"], info["caption"], avatar[0], avatar[1], 60, gender)
	UiKit.clear(_details)
	var facts := UiKit.vbox(0)
	for fact: Array in info["facts"]:
		var line := ColorRect.new()
		line.color = Palette.track
		line.custom_minimum_size.y = 1
		facts.add_child(line)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", Palette.px(12))
		var key := UiKit.label(String(fact[0]), &"Caption")
		key.custom_minimum_size = Vector2(Palette.px(64), Palette.px(36))
		key.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var value := UiKit.label(String(fact[1]), &"Strong", true)
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(key)
		row.add_child(value)
		facts.add_child(row)
	_details.add_child(facts)
	var stats := _section_grid(TextFormat.line("Stats"))
	for stat: Array in info["stats"]:
		stats.add_child(UiKit.meter(String(stat[0]), int(stat[1]), stat[2], 8, "%"))
	var attributes := _section_grid(TextFormat.line("Attributes"))
	for attribute: Array in info["attributes"]:
		var amount := int(attribute[1])
		var look := &"StatBar_high" if amount >= HIGH_ATTRIBUTE else &"ProgressBar"
		attributes.add_child(UiKit.meter(String(attribute[0]), amount, look, 6))
	_details_scroll.show()
	_fit_details.call_deferred(DETAILS_MAX_SHARE)


## The hobbies sheet from Hobbies.sheet(); banner: the last action's outcome ("" for none).
## Its buttons emit option_selected; closed by a tap outside, a drag down or back.
func show_hobbies(info: Dictionary, banner: String) -> void:
	show_event("", [])
	_text.hide()
	UiKit.clear(_person)
	_person.add_child(HobbySheet.header(int(info["left"])))
	_person.show()
	UiKit.clear(_details)
	_details.add_child(HobbySheet.build(info, banner, option_selected.emit))
	_details_scroll.scroll_vertical = 0
	_details_scroll.show()
	_fit_details.call_deferred(HOBBIES_MAX_SHARE)


## tag: "" for plain choices, otherwise e.g. "Success!" / "Failed". chips: [{"text", "kind"}]
## with kind "positive", "negative" or "neutral"; note: a line under them ("" for none).
func show_result(text: String, tag: String, chips: Array[Dictionary] = [], note := "") -> void:
	_text.text = text
	_text.theme_type_variation = &"SheetText"
	_text.show()  # a person sheet hides the text and shows its header instead
	_person.hide()
	_hide_extras()
	_tag.text = tag
	_tag.visible = not tag.is_empty()
	for chip in chips:
		var style: Array = CHIP_STYLES[chip["kind"]]
		var box := PanelContainer.new()
		box.theme_type_variation = style[0]
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(UiKit.label(chip["text"], style[1]))
		_chips.add_child(box)
	_chips.visible = not chips.is_empty()
	_note.text = note
	_note.visible = not note.is_empty()
	_set_important(false)
	_result = true
	_clear_choices()
	_add_button("OK", dismissed.emit, &"PrimaryButton")
	_choices.show()
	_open()
	_queue_fit()


## True while showing an outcome (one OK button) rather than choices.
func is_result() -> bool:
	return _result


func _add_button(label: String, on_pressed: Callable, variation: StringName) -> void:
	_choices.add_child(_make_button(label, on_pressed, variation))


func _make_button(label: String, on_pressed: Callable, variation: StringName) -> Button:
	var button := Button.new()
	button.theme_type_variation = variation
	button.text = label
	# Choices: 14 px padding around 15 px text; the OK button is 52 px tall.
	button.custom_minimum_size.y = Palette.px(52)
	if variation != &"PrimaryButton":
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.mouse_filter = Control.MOUSE_FILTER_PASS  # drags scroll the choices
	button.pressed.connect(on_pressed)
	return button


# Slides the sheet up and fades the dim in, unless it is already open (event -> result).
func _open() -> void:
	if visible:
		return
	show()
	if _tween != null:
		_tween.kill()
	if Settings.reduce_motion:
		_layout.offset_top = 0
		_layout.offset_bottom = 0
		_dim.modulate.a = 1.0
		return
	# Offsets, not position: position would bake in the size of a not-yet-laid-out screen.
	var drop := get_viewport_rect().size.y * 0.5
	_layout.offset_top = drop
	_layout.offset_bottom = drop
	_dim.modulate.a = 0.0
	_tween = create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_tween.tween_property(_layout, "offset_top", 0.0, SLIDE_SECONDS)
	_tween.tween_property(_layout, "offset_bottom", 0.0, SLIDE_SECONDS)
	_tween.tween_property(_dim, "modulate:a", 1.0, SLIDE_SECONDS)


func _set_important(important: bool) -> void:
	_important = important
	_handle.visible = not important


func _scrolled_under(point: Vector2) -> bool:
	for scroll: ScrollContainer in [_details_scroll, _choices_scroll]:
		if scroll.visible and scroll.scroll_vertical > 0 \
				and scroll.get_global_rect().has_point(point):
			return true
	return false


func _begin_drag() -> void:
	_dragging = true
	if _tween != null:
		_tween.kill()
	# Toggling disabled drops the press on the button under the finger, so it won't fire.
	for button in _panel.find_children("*", "BaseButton", true, false):
		var b := button as BaseButton
		if not b.disabled:
			b.disabled = true
			b.disabled = false


func _drag_to(distance: float) -> void:
	_layout.offset_top = distance
	_layout.offset_bottom = distance
	_dim.modulate.a = clampf(1.0 - distance / Palette.px(DIM_FADE_DRAG), 0.0, 1.0)


func _end_drag(distance: float) -> void:
	_dragging = false
	var close := distance >= Palette.px(CLOSE_DRAG)
	var target := get_viewport_rect().size.y if close else 0.0
	var seconds := 0.0 if Settings.reduce_motion else SLIDE_SECONDS
	_tween = create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_tween.tween_property(_layout, "offset_top", target, seconds)
	_tween.tween_property(_layout, "offset_bottom", target, seconds)
	_tween.tween_property(_dim, "modulate:a", 0.0 if close else 1.0, seconds)
	if close:
		_tween.chain().tween_callback(_closed_by_drag)


# Back in place before main.gd decides: it hides the sheet or shows the next one in it.
func _closed_by_drag() -> void:
	_drag_to(0.0)
	outside_pressed.emit()


# Initials tile, name (with a gender icon when given) and a caption under it; returns the
# text column for more rows.
func _header(full_name: String, caption: String, tile: StringName, initials: StringName,
		design_size: int, gender := "") -> VBoxContainer:
	UiKit.clear(_person)
	var tile_color := Color.TRANSPARENT
	if gender in ["male", "female"]:
		tile_color = Palette.tones[gender][1]
	_person.add_child(UiKit.tile(UiKit.initials(full_name), design_size, tile, initials,
			tile_color))
	var text := UiKit.vbox(4)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var name_label := UiKit.label(full_name, &"Heading")
	name_label.name = "PersonName"
	var icon := PeoplePage.gender_icon(gender)
	if icon == null:
		text.add_child(name_label)
	else:
		var name_row := HBoxContainer.new()
		name_row.add_theme_constant_override("separation", Palette.px(6))
		icon.custom_minimum_size = Vector2.ONE * Palette.px(16)
		name_row.add_child(name_label)
		name_row.add_child(icon)
		text.add_child(name_row)
	text.add_child(UiKit.label(caption, &"Caption"))
	_person.add_child(text)
	_person.show()
	return text


func _section_grid(title: String) -> GridContainer:
	var section := UiKit.vbox(15)
	section.add_child(UiKit.section(title))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", Palette.px(16))
	grid.add_theme_constant_override("v_separation", Palette.px(10))
	section.add_child(grid)
	_details.add_child(section)
	return grid


# Tall sheets scroll inside instead of running off the top of the screen.
func _fit_details(share: float) -> void:
	var needed := _details.get_combined_minimum_size().y
	_details_scroll.custom_minimum_size.y = minf(needed, get_viewport_rect().size.y * share)


func _hide_extras() -> void:
	_event_tag.hide()
	_choices_header.hide()
	UiKit.clear(_chips)
	_chips.hide()
	_note.hide()
	_details_scroll.hide()
	UiKit.clear(_history)
	_history.hide()
	UiKit.clear(_pinned)
	_pinned.hide()
	_choices_scroll.scroll_vertical = 0


# "RECENT WITH DANIEL" over rows of "Age 33   Spend time together   +5".
func _show_history(title: String, history: Array) -> void:
	_history.add_child(UiKit.section(title))
	var card := PanelContainer.new()
	card.theme_type_variation = &"SoftCard"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rows := UiKit.vbox(8)
	for entry: Dictionary in history:
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", Palette.px(10))
		var age := UiKit.label(TextFormat.line("Age %d") % int(entry["age"]), &"Small")
		age.custom_minimum_size.x = Palette.px(52)
		row.add_child(age)
		var what := UiKit.label(String(entry["label"]), &"Body", true)
		what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(what)
		var delta := int(entry["delta"])
		if delta != 0:
			row.add_child(UiKit.label("%+d" % delta,
					&"ChipPositiveText" if delta > 0 else &"ChipNegativeText"))
		rows.add_child(row)
	card.add_child(rows)
	_history.add_child(card)
	_history.show()


# "Likes games" under the closeness bar: gift icon in the female tint, the like in bold.
func _likes_row(likes: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", Palette.px(6))
	var icon := TextureRect.new()
	icon.texture = Icons.named("gift")
	icon.modulate = Palette.tones["female"][1]
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2.ONE * Palette.px(14)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	row.add_child(UiKit.label(TextFormat.line("Likes"), &"Small"))
	row.add_child(UiKit.label(likes, &"Strong"))
	return row


# "Head Chef", "Married to Tom", "2 kids", "Lives far away": muted icon and text in pills,
# wrapping onto more rows when needed.
func _life_chips(life: Array, gender: String) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flow.add_theme_constant_override("h_separation", Palette.px(6))
	flow.add_theme_constant_override("v_separation", Palette.px(6))
	flow.accessibility_name = TextFormat.line("Her life") if gender == "female" \
			else TextFormat.line("His life") if gender == "male" \
			else TextFormat.line("Their life")
	for fact: Dictionary in life:
		var chip := PanelContainer.new()
		chip.theme_type_variation = &"LifeChip"
		chip.custom_minimum_size.y = Palette.px(26)
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", Palette.px(5))
		var icon := TextureRect.new()
		icon.texture = Icons.named(String(fact["icon"]))
		icon.modulate = Palette.muted
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2.ONE * Palette.px(14)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(icon)
		var label := UiKit.label(String(fact["chip"]), &"LifeChipText")
		label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(label)
		chip.add_child(row)
		flow.add_child(chip)
	return flow


func _queue_fit() -> void:
	if is_inside_tree():
		_fit_choices.call_deferred()


# Caps the sheet at SHEET_MAX_SHARE of the screen: the choices (and the history under them)
# scroll inside; the header, text and pinned Recent stay put.
func _fit_choices() -> void:
	if not is_inside_tree():  # freed before the deferred call ran
		return
	var needed := _choices_box.get_combined_minimum_size().y
	var others := _panel.get_combined_minimum_size().y - _choices_scroll.custom_minimum_size.y
	var room := get_viewport_rect().size.y * SHEET_MAX_SHARE - others
	_choices_scroll.custom_minimum_size.y = minf(needed,
			maxf(room, Palette.px(CHOICES_MIN_HEIGHT)))


# On release, so the lifted finger can't land on whatever is under the closed sheet.
func _on_dim_input(event: InputEvent) -> void:
	var tap := event as InputEventMouseButton
	if tap != null and tap.button_index == MOUSE_BUTTON_LEFT and not tap.pressed:
		_dim.accept_event()
		outside_pressed.emit()


func _clear_choices() -> void:
	for child in _choices.get_children():
		_choices.remove_child(child)
		child.queue_free()
