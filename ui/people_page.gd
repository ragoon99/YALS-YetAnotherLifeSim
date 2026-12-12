class_name PeoplePage
extends ScrollContainer
## Everyone the player knows, grouped, with a closeness bar. Tapping a person emits
## person_selected; the button on top emits family_tree_requested.

signal person_selected(person_id: int)
signal family_tree_requested

## Section title -> relation kinds, in display order.
const SECTIONS := {
	"Love life": ["spouse", "partner", "affair"],
	"Family": ["mother", "father", "grandmother", "grandfather", "sibling"],
	"Children": ["child"],
	"Friends": ["friend"],
	"Exes": ["ex"],
}

@onready var _list: VBoxContainer = %List


func show_people(state: GameState) -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	var tree_button := ActionButton.make(TextFormat.line("Family tree"))
	tree_button.name = "FamilyTreeButton"
	tree_button.theme_type_variation = &"ChoiceButton"
	tree_button.pressed.connect(family_tree_requested.emit)
	_list.add_child(tree_button)
	for title: String in SECTIONS:
		var kinds: Array[String] = []
		kinds.assign(SECTIONS[title])
		var living := state.living(kinds)
		if living.is_empty():
			continue
		_add_header(TextFormat.line(title))
		for r in living:
			_add_row(r)
	var dead := state.relations.filter(func(r: Relationship) -> bool: return not r.is_alive())
	if not dead.is_empty():
		_add_header(TextFormat.line("In memory"))
		for r: Relationship in dead:
			_add_row(r)
	if _list.get_child_count() == 1:
		_add_header(TextFormat.line("Nobody yet. Go meet people!"))


func _add_header(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"SectionLabel"
	_list.add_child(label)


# A row is one card button; its labels and closeness bar sit inside it and ignore the mouse.
func _add_row(r: Relationship) -> void:
	var alive := r.is_alive()
	var row := HBoxContainer.new()
	var button := Button.new()
	button.theme_type_variation = &"CardButton"
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size.y = 128 if alive else 104
	var name_text := r.person.full_name()
	var role_text := "%s · %d" % [r.title(), r.person.age] if alive \
			else TextFormat.line("%s · died at %d") % [r.title(), r.person.age]
	button.accessibility_name = "%s, %s" % [name_text, role_text]
	if alive:
		button.pressed.connect(person_selected.emit.bind(r.person.id))
	else:
		button.disabled = true
	row.add_child(button)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["margin_left", "margin_right"]:
		margin.add_theme_constant_override(side, 24)
	button.add_child(margin)
	var content := HBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 20)
	margin.add_child(content)

	var badge := PanelContainer.new()
	badge.theme_type_variation = &"Badge" if alive else &"BadgeMuted"
	badge.custom_minimum_size = Vector2(72, 72)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var initials := Label.new()
	initials.text = _initials(name_text)
	initials.theme_type_variation = &"Subheading"
	initials.add_theme_font_size_override("font_size", 26)
	initials.add_theme_color_override("font_color", Palette.PRIMARY_PRESSED if alive else Palette.MUTED)
	initials.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	initials.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_child(initials)
	content.add_child(badge)

	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_theme_constant_override("separation", 4)
	var name_label := Label.new()
	name_label.text = name_text
	name_label.theme_type_variation = &"StatLabel"
	name_label.add_theme_font_size_override("font_size", 28)
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var role := Label.new()
	role.text = role_text
	role.theme_type_variation = &"Caption"
	text.add_child(name_label)
	text.add_child(role)
	if alive:
		var bar := ProgressBar.new()
		bar.max_value = 100
		bar.value = r.closeness
		bar.show_percentage = false
		bar.custom_minimum_size.y = 10
		bar.theme_type_variation = _closeness_bar(r.closeness)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text.add_child(bar)
	content.add_child(text)
	_list.add_child(row)


static func _closeness_bar(closeness: float) -> StringName:
	if closeness >= 70:
		return &"StatBar_health"
	if closeness >= 40:
		return &"StatBar_happiness"
	return &"StatBar_hunger"


static func _initials(full_name: String) -> String:
	var letters := ""
	for word in full_name.split(" ", false):
		letters += word.left(1).to_upper()
	return letters.left(2)
