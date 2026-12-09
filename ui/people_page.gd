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
	var tree_button := Button.new()
	tree_button.name = "FamilyTreeButton"
	tree_button.text = TextFormat.line("Family tree")
	tree_button.custom_minimum_size.y = 72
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
	label.add_theme_font_size_override("font_size", 26)
	label.add_theme_color_override("font_color", Color(0.55, 0.75, 1.0))
	_list.add_child(label)


func _add_row(r: Relationship) -> void:
	var row := HBoxContainer.new()
	var button := Button.new()
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size.y = 72
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.clip_text = true
	if r.is_alive():
		button.text = "%s · %s, %d" % [r.title(), r.person.full_name(), r.person.age]
		button.pressed.connect(person_selected.emit.bind(r.person.id))
	else:
		button.text = TextFormat.line("%s · %s, died at %d") % [r.title(), r.person.full_name(), r.person.age]
		button.disabled = true
	row.add_child(button)
	if r.is_alive():
		var bar := ProgressBar.new()
		bar.max_value = 100
		bar.value = r.closeness
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(140, 20)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(bar)
	_list.add_child(row)
