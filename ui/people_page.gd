class_name PeoplePage
extends ScrollContainer
## Everyone the player knows, grouped, each an open row: portrait, role and a closeness bar.
## Recent comes first; every section header folds its section. In memory lists the newest
## deaths first and shows MEMORY_SHOWN until "Show N more". Tapping a living person emits
## person_selected. (The Family tree link is in the page header.)

signal person_selected(person_id: int)
signal family_tree_requested

## Section title -> relation kinds, in display order.
const SECTIONS := {
	"Love life": ["spouse", "partner", "affair"],
	"Family": ["mother", "father", "grandmother", "grandfather", "sibling"],
	"Children": ["child", "grandchild"],
	"School": ["teacher", "classmate", "rival"],
	"Friends": ["friend"],
	"Exes": ["ex"],
}
const RECENT := "Recent"
const MEMORY := "In memory"
const MEMORY_SHOWN := 5
const PORTRAIT := 40
const BAR_WIDTH := 62
const DEAD_ALPHA := 0.7

var _state: GameState
## Section titles the player folded. Kept while the app runs, not saved.
var _folded: Dictionary = {}
var _memory_all := false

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
	var folded := bool(_folded.get(title, false))
	_list.add_child(_header(title, people.size(), folded))
	if folded:
		return
	var shown := people
	if title == MEMORY and not _memory_all:
		shown = people.slice(0, MEMORY_SHOWN)
	for r in shown:
		_add_row(r, _note(r, recent))
	if title == MEMORY and people.size() > MEMORY_SHOWN:
		var more := Button.new()
		more.text = TextFormat.line("Show fewer") if _memory_all \
				else TextFormat.line("Show %d more") % (people.size() - MEMORY_SHOWN)
		more.theme_type_variation = &"SmallButton"
		more.custom_minimum_size.y = Palette.px(44)
		more.mouse_filter = Control.MOUSE_FILTER_PASS
		more.pressed.connect(func() -> void:
			_memory_all = not _memory_all
			show_people(_state))
		_list.add_child(more)


# Full-width header button: "FAMILY 2 ............ v". Tapping folds the section.
func _header(title: String, count: int, folded: bool) -> Button:
	var button := Button.new()
	button.flat = true
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.custom_minimum_size.y = Palette.px(44)
	button.focus_mode = Control.FOCUS_ALL
	var text := TextFormat.line(title)
	button.accessibility_name = "%s, %d" % [text, count]
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", Palette.px(8))
	var label := UiKit.section(text)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(label)
	var amount := UiKit.label(str(count), &"Small")
	amount.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(amount)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spacer)
	row.add_child(Icons.line_rect("chevron" if folded else "chevron_down", 18, Palette.muted))
	button.add_child(row)
	button.pressed.connect(func() -> void:
		_folded[title] = not folded
		show_people(_state))
	return button


# Recent: the last thing done together. Otherwise a rival's start, the age of the player when
# someone died, or the person's life ("Head Chef · married · 2 kids").
func _note(r: Relationship, recent: bool) -> String:
	if recent:
		return _recent_note(r)
	if not r.is_alive():
		return TextFormat.line("Died when I was %d") % r.died_at if r.died_at >= 0 else ""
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
		button.modulate.a = DEAD_ALPHA
	UiKit.list_row(button, Portrait.rect(r.person, PORTRAIT), name_text, about, bar)
	row.add_child(button)
	_list.add_child(row)
