class_name PeoplePage
extends ScrollContainer
## Everyone the player knows, grouped, each a card with initials, role and a closeness bar.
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
		return &"StatBar_health"
	if closeness >= 40:
		return &"StatBar_happiness"
	return &"StatBar_hunger"


## Tile panel and label variations for a person's gender.
static func tile_look(gender: String) -> Array[StringName]:
	if gender == "female":
		return [&"TileFemale", &"TileLabelFemale"]
	if gender == "male":
		return [&"TileMale", &"TileLabelMale"]
	return [&"Tile", &"TileLabel"]


## Avatar panel and label variations for the player's gender. base: &"Avatar" or &"AvatarMenu".
static func avatar_look(gender: String, base: StringName) -> Array[StringName]:
	if gender in ["male", "female"]:
		var suffix := gender.capitalize()
		return [StringName(base + suffix), StringName("AvatarLabel" + suffix)]
	return [base, &"AvatarLabel"]


## Small ♂/♀ icon in the gender's colour (grey for the dead), or null for other genders.
static func gender_icon(gender: String, muted := false) -> TextureRect:
	if gender not in ["male", "female"]:
		return null
	var icon := TextureRect.new()
	icon.texture = Icons.named(gender)
	icon.modulate = Palette.muted if muted else Palette.tones[gender][1]
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2.ONE * Palette.px(14)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.accessibility_name = TextFormat.line("Female" if gender == "female" else "Male")
	return icon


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
		more.theme_type_variation = &"SoftButton"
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
	var chevron := TextureRect.new()
	chevron.texture = Icons.named("chevron" if folded else "chevron_down")
	chevron.modulate = Palette.muted
	chevron.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	chevron.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	chevron.custom_minimum_size = Vector2.ONE * Palette.px(18)
	chevron.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chevron.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(chevron)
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


# One card button per person: gender-tinted initials tile, then name, gender icon and role
# over a closeness bar, then a note line when there is one.
func _add_row(r: Relationship, note: String) -> void:
	var alive := r.is_alive()
	var row := HBoxContainer.new()
	var button := Button.new()
	button.mouse_filter = Control.MOUSE_FILTER_PASS  # drags scroll the list
	var content := UiKit.card_button(button, &"CardButton", 64)
	UiKit.fit_height(button, content, 64)  # a note line makes the card taller
	var name_text := r.person.full_name()
	var role_text := "%s · %d" % [r.title(), r.person.age] if alive \
			else TextFormat.line("%s · died at %d") % [r.title(), r.person.age]
	button.accessibility_name = "%s, %s" % [name_text, role_text]
	if alive:
		button.pressed.connect(person_selected.emit.bind(r.person.id))
	else:
		button.disabled = true
	var look := tile_look(r.person.gender)
	var tile := UiKit.tile(UiKit.initials(name_text), 40, look[0], look[1]) if alive \
			else UiKit.tile(UiKit.initials(name_text), 40, &"TileMuted", &"TileLabel", Palette.muted)
	content.add_child(tile)
	var text := UiKit.vbox(5)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", Palette.px(6))
	var name_label := UiKit.label(name_text, &"Strong")
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top.add_child(name_label)
	var icon := gender_icon(r.person.gender, not alive)
	if icon != null:
		top.add_child(icon)
		# Keep the icon beside the name, not pushed to the role by the name's expand.
		name_label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		name_label.clip_text = true
		var spacer := Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top.add_child(spacer)
	var role := UiKit.label(role_text, &"Small")
	top.add_child(role)
	if icon != null:
		top.resized.connect(_fit_name.bind(top, name_label, icon, role))
	text.add_child(top)
	if alive:
		text.add_child(UiKit.bar(r.closeness, closeness_bar(r.closeness), 6))
	else:
		name_label.add_theme_color_override("font_color", Palette.muted)
	if not note.is_empty():
		var note_label := UiKit.label(note, &"Small")
		note_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		note_label.clip_text = true
		text.add_child(note_label)
	content.add_child(text)
	row.add_child(button)
	_list.add_child(row)


# The name keeps its natural width so the gender icon sits right after it, and gives way
# (with an ellipsis) only when the role would not fit beside it.
func _fit_name(top: HBoxContainer, name_label: Label, icon: Control, role: Label) -> void:
	var font := name_label.get_theme_font("font")
	var font_size := name_label.get_theme_font_size("font_size")
	var natural := font.get_string_size(name_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			font_size).x
	var gaps := 3 * top.get_theme_constant("separation")
	var room := top.size.x - icon.get_combined_minimum_size().x \
			- role.get_combined_minimum_size().x - gaps
	name_label.custom_minimum_size.x = clampf(room, 0.0, ceilf(natural))
