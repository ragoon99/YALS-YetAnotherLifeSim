class_name PeoplePage
extends ScrollContainer
## Everyone the player knows, grouped, each an open row: portrait, role and a closeness bar.
## Recent comes first. In memory lists the newest deaths first. Tapping a living person emits
## person_selected. The first section's title shares its row with the Family tree link.

signal person_selected(person_id: int)
signal family_tree_requested

## Section title -> relation kinds, in display order.
const SECTIONS := {
	"Love life": ["spouse", "partner", "affair"],
	"Family": ["mother", "father", "grandmother", "grandfather", "sibling"],
	"Children": ["child", "grandchild"],
	"School": ["teacher", "classmate", "rival"],
	"At work": ["boss", "coworker"],
	"Friends": ["friend"],
	"Exes": ["ex"],
}
const RECENT := "Recent"
const MEMORY := "In memory"
const HEADER_HEIGHT := 32
const PORTRAIT := 40
const BAR_WIDTH := 62

var _state: GameState

@onready var _list: VBoxContainer = %List


func show_people(state: GameState) -> void:
	_state = state
	UiKit.clear(_list)
	var recent := state.recent_relations()
	if not recent.is_empty():
		_add_section(RECENT, recent, true)
	for title: String in SECTIONS:
		var kinds: Array[String] = []
		kinds.assign(SECTIONS[title])
		var living := state.living(kinds)
		if not living.is_empty():
			_add_section(title, living)
	var dead: Array[Relationship] = []
	for r in state.relations:
		if not r.is_alive():
			dead.append(r)
	if not dead.is_empty():
		# Newest death first; old saves without a death age go last, in their saved order.
		dead.sort_custom(func(a: Relationship, b: Relationship) -> bool:
			return a.died_at > b.died_at)
		_add_section(MEMORY, dead)
	if _list.get_child_count() == 0:
		_list.add_child(UiKit.label(TextFormat.line("Nobody yet. Go meet people!"), &"Caption"))


## Closeness bar variation: green when close, gold in between, red when distant.
static func closeness_bar(closeness: float) -> StringName:
	if closeness >= 70:
		return &"StatBar_high"
	return &"StatBar_mid" if closeness >= 40 else &"StatBar_low"


func _add_section(title: String, people: Array[Relationship], recent := false) -> void:
	var header := _header(title)
	if _list.get_child_count() == 0:
		header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		header.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		header.size_flags_vertical = Control.SIZE_FILL
		var row := HBoxContainer.new()
		row.name = "FirstHeader"
		row.add_child(header)
		row.add_child(_tree_link())
		_list.add_child(row)
	else:
		_list.add_child(header)
	for r in people:
		_add_row(r, _note(r, recent))


# Section title sitting on the rule of the row below it.
func _header(title: String) -> Label:
	var label := UiKit.section(TextFormat.line(title))
	label.custom_minimum_size.y = Palette.px(HEADER_HEIGHT)
	label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	return label


func _tree_link() -> Button:
	var link := Button.new()
	link.name = "FamilyTreeLink"
	link.theme_type_variation = &"TextButton"
	link.text = TextFormat.line("Family tree")
	link.icon = Icons.art("tree")
	link.add_theme_constant_override("icon_max_width", Palette.px(20))
	link.add_theme_constant_override("h_separation", Palette.px(6))
	link.custom_minimum_size.y = Palette.px(48)
	link.mouse_filter = Control.MOUSE_FILTER_PASS
	UiKit.keep_icon_colors(link)
	link.pressed.connect(family_tree_requested.emit)
	return link


# Recent: the last thing done together. Otherwise a rival's start, the age of the player when
# someone died, or the person's life ("Head Chef · married · 2 kids").
func _note(r: Relationship, recent: bool) -> String:
	if recent:
		return _recent_note(r)
	if not r.is_alive():
		return TextFormat.line("Died when I was %d") % r.died_at if r.died_at >= 0 else ""
	if r.kind in Crew.KINDS and _state.office_data != null:
		return Crew.mood_line(_state, r)["text"]
	var rival := _rival_note(r)
	return rival if not rival.is_empty() else NpcLife.note(_state, r)


# "Spend time together · last year" for the Recent section.
func _recent_note(r: Relationship) -> String:
	if r.history.is_empty():
		return ""
	var last: Dictionary = r.history[0]
	var years := _state.player.age - int(last["age"])
	var when := TextFormat.line("this year") if years <= 0 \
			else TextFormat.line("last year") if years == 1 \
			else TextFormat.line("%d years ago") % years
	return "%s · %s" % [TextFormat.format(_state, String(last["label"])), when]


# "Rival since age 14" under a rival.
func _rival_note(r: Relationship) -> String:
	if r.kind != "rival" or not r.person.flags.has("rival_since"):
		return ""
	return TextFormat.line("Rival since age %d") % int(r.person.flags["rival_since"])


# One open row per person: portrait, name over "Mother · 61 · Seriously ill", closeness bar.
func _add_row(r: Relationship, note: String) -> void:
	var alive := r.is_alive()
	var row := HBoxContainer.new()
	var button := Button.new()
	var name_text := r.person.full_name()
	var about := "%s · %d" % [r.title(), r.person.age] if alive \
			else TextFormat.line("%s · died at %d") % [r.title(), r.person.age]
	if not note.is_empty():
		about += " · " + note
	button.accessibility_name = "%s, %s" % [name_text, about]
	var bar: ProgressBar = null
	if alive:
		bar = UiKit.bar(r.closeness, closeness_bar(r.closeness), 5)
		bar.custom_minimum_size.x = Palette.px(BAR_WIDTH)
		button.pressed.connect(person_selected.emit.bind(r.person.id))
	else:
		button.disabled = true
	UiKit.list_row(button, Portrait.rect(r.person, PORTRAIT), name_text, about, bar)
	row.add_child(button)
	_list.add_child(row)
