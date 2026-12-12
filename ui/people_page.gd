class_name PeoplePage
extends ScrollContainer
## Everyone the player knows, grouped, each a card with initials, role and a closeness bar.
## Tapping a living person emits person_selected. (The Family tree link is in the page header.)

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
	UiKit.clear(_list)
	for title: String in SECTIONS:
		var kinds: Array[String] = []
		kinds.assign(SECTIONS[title])
		var living := state.living(kinds)
		if living.is_empty():
			continue
		_list.add_child(UiKit.section(TextFormat.line(title)))
		for r in living:
			_add_row(r)
	var dead := state.relations.filter(func(r: Relationship) -> bool: return not r.is_alive())
	if not dead.is_empty():
		_list.add_child(UiKit.section(TextFormat.line("In memory")))
		for r: Relationship in dead:
			_add_row(r)
	if _list.get_child_count() == 0:
		_list.add_child(UiKit.label(TextFormat.line("Nobody yet. Go meet people!"), &"Caption"))


# One card button per person: initials tile, then name and role over a closeness bar.
func _add_row(r: Relationship) -> void:
	var alive := r.is_alive()
	var row := HBoxContainer.new()
	var button := Button.new()
	button.mouse_filter = Control.MOUSE_FILTER_PASS  # drags scroll the list
	var content := UiKit.card_button(button, &"CardButton", 64)
	var name_text := r.person.full_name()
	var role_text := "%s · %d" % [r.title(), r.person.age] if alive \
			else TextFormat.line("%s · died at %d") % [r.title(), r.person.age]
	button.accessibility_name = "%s, %s" % [name_text, role_text]
	if alive:
		button.pressed.connect(person_selected.emit.bind(r.person.id))
	else:
		button.disabled = true
	content.add_child(UiKit.tile(UiKit.initials(name_text), 40, &"Tile", &"TileLabel"))
	var text := UiKit.vbox(5)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var name_label := UiKit.label(name_text, &"Strong")
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top.add_child(name_label)
	top.add_child(UiKit.label(role_text, &"Small"))
	text.add_child(top)
	if alive:
		text.add_child(UiKit.bar(r.closeness, closeness_bar(r.closeness), 6))
	else:
		name_label.add_theme_color_override("font_color", Palette.MUTED)
	content.add_child(text)
	row.add_child(button)
	_list.add_child(row)


## Closeness bar variation: green when close, gold in between, red when distant.
static func closeness_bar(closeness: float) -> StringName:
	if closeness >= 70:
		return &"StatBar_health"
	if closeness >= 40:
		return &"StatBar_happiness"
	return &"StatBar_hunger"
