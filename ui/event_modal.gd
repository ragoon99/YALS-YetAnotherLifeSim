class_name EventModal
extends Control
## Overlay sheet: an event with its choices then the outcome (with chips for what changed), a
## person's actions, or the player's character sheet.

signal choice_selected(index: int)
signal dismissed
## A tap on the dim area around the sheet; main.gd decides whether it closes.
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

var _result := false
var _tween: Tween

@onready var _tag: Label = %Tag
@onready var _text: Label = %Text
@onready var _choices: VBoxContainer = %Choices
@onready var _person: HBoxContainer = %Person
@onready var _chips: HFlowContainer = %Chips
@onready var _note: Label = %Note
@onready var _details_scroll: ScrollContainer = %DetailsScroll
@onready var _details: VBoxContainer = %Details
@onready var _layout: Control = %Layout
@onready var _dim: Control = %Dim


func _ready() -> void:
	_dim.gui_input.connect(_on_dim_input)


func show_event(text: String, labels: Array[String]) -> void:
	_text.text = text
	_text.show()
	_person.hide()
	_tag.hide()
	_hide_extras()
	_result = false
	_clear_choices()
	for i in labels.size():
		_add_button(labels[i], choice_selected.emit.bind(i), &"ChoiceButton")
	_choices.visible = not labels.is_empty()  # the character sheet has no buttons
	_open()


## A person's sheet: initials, name, "Mom · 56" and a closeness bar over the actions.
## info: {"name", "role", "closeness", "bar"} (bar = the closeness bar variation).
func show_person(info: Dictionary, labels: Array[String]) -> void:
	show_event("", labels)
	_text.hide()
	var text := _header(info["name"], info["role"], &"Tile", &"Subheading", 56)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", Palette.px(10))
	var bar := UiKit.bar(float(info["closeness"]), info["bar"], 6)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	row.add_child(UiKit.label(TextFormat.line("Closeness %d") % int(info["closeness"]), &"Small"))
	text.add_child(row)


## The player's sheet from tapping their name: header, then facts, stats and attributes.
## info: {"name", "caption", "facts": [[label, value]], "stats": [[label, value, bar variation]],
## "attributes": [[label, value]]}. Closed by a tap outside or back; no buttons.
func show_character(info: Dictionary) -> void:
	show_event("", [])
	_text.hide()
	_header(info["name"], info["caption"], &"Avatar", &"AvatarLabel", 60)
	UiKit.clear(_details)
	var facts := UiKit.vbox(0)
	for fact: Array in info["facts"]:
		var line := ColorRect.new()
		line.color = Palette.TRACK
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
	_fit_details.call_deferred()


## tag: "" for plain choices, otherwise e.g. "Success!" / "Failed". chips: [{"text", "kind"}]
## with kind "positive", "negative" or "neutral"; note: a line under them ("" for none).
func show_result(text: String, tag: String, chips: Array[Dictionary] = [], note := "") -> void:
	_text.text = text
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
	_result = true
	_clear_choices()
	_add_button("OK", dismissed.emit, &"PrimaryButton")
	_choices.show()
	_open()


## True while showing an outcome (one OK button) rather than choices.
func is_result() -> bool:
	return _result


func _add_button(label: String, on_pressed: Callable, variation: StringName) -> void:
	var button := Button.new()
	button.theme_type_variation = variation
	button.text = label
	# Choices: 14 px padding around 15 px text; the OK button is 52 px tall.
	button.custom_minimum_size.y = Palette.px(52)
	if variation == &"ChoiceButton":
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.pressed.connect(on_pressed)
	_choices.add_child(button)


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


# Initials tile, name and a caption under it; returns the text column for more rows.
func _header(full_name: String, caption: String, tile: StringName, initials: StringName,
		design_size: int) -> VBoxContainer:
	UiKit.clear(_person)
	_person.add_child(UiKit.tile(UiKit.initials(full_name), design_size, tile, initials))
	var text := UiKit.vbox(4)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var name_label := UiKit.label(full_name, &"Heading")
	name_label.name = "PersonName"
	text.add_child(name_label)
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
func _fit_details() -> void:
	var needed := _details.get_combined_minimum_size().y
	_details_scroll.custom_minimum_size.y = minf(needed,
			get_viewport_rect().size.y * DETAILS_MAX_SHARE)


func _hide_extras() -> void:
	UiKit.clear(_chips)
	_chips.hide()
	_note.hide()
	_details_scroll.hide()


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
