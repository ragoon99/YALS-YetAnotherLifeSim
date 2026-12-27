class_name PeoplePage
extends ScrollContainer
## Everyone the player knows, grouped, each an open row: portrait, role and a closeness bar.
## Recent comes first. In memory lists the newest deaths first. Tapping a living person emits
## person_selected. My pets come after my family, with a way to get one. The first section's title
## shares its row with the Family tree link. A long section of people outside the family shows only
## the closest ones, and a way to see the rest (see PeopleList).

signal person_selected(person_id: int)
signal family_tree_requested
## A pet's row, or a way to get one: a step of PetDesk and the pet's id (0 for none).
signal pet_selected(step: String, pet_id: int)
## "Show all" under a section.
signal all_requested(section: String)
## The button of a Recent row.
signal again_requested(person_id: int)

## Section title -> relation kinds, in display order.
const SECTIONS := {
	"Love life": ["spouse", "partner", "affair", "casual", "fling"],
	"Children": ["child", "grandchild"],
	"Family": ["mother", "father", "grandmother", "grandfather", "sibling"],
	"School": ["teacher", "classmate", "rival"],
	"At work": ["boss", "coworker"],
	"Friends": ["friend"],
	"Exes": ["ex"],
}
const PETS_AFTER := "Family"
## These are never cut short.
const WHOLE: Array[String] = ["Recent", "Love life", "Children", "Family"]
## A section with more people than MOST shows FIRST of them.
const MOST := 5
const FIRST := 3
const RECENT := "Recent"
const MEMORY := "In memory"
const HEADER_HEIGHT := 32
const PORTRAIT := 40
const BAR_WIDTH := 62

var _state: GameState
var _again: Dictionary = {}

@onready var _list: VBoxContainer = %List


## again: person id -> what their Recent button does (see main.gd _again); {} for no button.
func show_people(state: GameState, again := {}) -> void:
	_state = state
	_again = again
	UiKit.clear(_list)
	var recent := state.recent_relations()
	if not recent.is_empty():
		_add_section(RECENT, recent, true)
	for title: String in SECTIONS:
		_add_people(title)
		if title == PETS_AFTER:
			_add_pets()
	_add_people(MEMORY)
	if _list.get_child_count() == 0:
		_list.add_child(UiKit.label(TextFormat.line("Nobody yet. Go meet people!"), &"Caption"))


## Everybody in a section: those outside the family closest first (but my boss before them), the dead newest first (old saves
## without a death age go last, in their saved order).
static func people_in(state: GameState, title: String) -> Array[Relationship]:
	var out: Array[Relationship] = []
	if title == MEMORY:
		out.assign(state.relations.filter(func(r: Relationship) -> bool: return not r.is_alive()))
		out.sort_custom(func(a: Relationship, b: Relationship) -> bool:
			return a.died_at > b.died_at)
		return out
	var kinds: Array[String] = []
	kinds.assign(SECTIONS[title])
	out = state.living(kinds)
	if title not in WHOLE:
		out.sort_custom(func(a: Relationship, b: Relationship) -> bool:
			if (a.kind == Crew.BOSS) != (b.kind == Crew.BOSS):
				return a.kind == Crew.BOSS
			return a.closeness > b.closeness or (a.closeness == b.closeness
					and a.person.id < b.person.id))
	return out


## "Mother · 61 · Seriously ill": who they are to me, their age and what note() says.
static func about(state: GameState, r: Relationship) -> String:
	var out := "%s · %d" % [r.title(), r.person.age] if r.is_alive() \
			else TextFormat.line("%s · died at %d") % [r.title(), r.person.age]
	var more := note(state, r)
	return out if more.is_empty() else out + " · " + more


## A rival's start, my age when someone died, or the person's life ("Head Chef · married · 2 kids").
static func note(state: GameState, r: Relationship) -> String:
	if not r.is_alive():
		return TextFormat.line("Died when I was %d") % r.died_at if r.died_at >= 0 else ""
	if r.kind in Crew.KINDS and state.office_data != null:
		return Crew.mood_line(state, r)["text"]
	if r.kind == "rival" and r.person.flags.has("rival_since"):
		return TextFormat.line("Rival since age %d") % int(r.person.flags["rival_since"])
	return NpcLife.note(state, r)


## "this year", "last year" or "5 years ago" for something at that age.
static func years_ago(state: GameState, age: int) -> String:
	var years := state.player.age - age
	if years <= 0:
		return TextFormat.line("this year")
	return TextFormat.line("last year") if years == 1 else TextFormat.line("%d years ago") % years


## Closeness bar variation: green when close, gold in between, red when distant.
static func closeness_bar(closeness: float) -> StringName:
	if closeness >= 70:
		return &"StatBar_high"
	return &"StatBar_mid" if closeness >= 40 else &"StatBar_low"


func _add_pets() -> void:
	var data := _state.pet_data
	if data == null or data.kinds.is_empty():
		return
	var pets := _state.leisure.pets
	var can_get := data.can_get_pet(_state)
	var can_ask := PetMoments.has_asker(_state)
	if pets.is_empty() and not can_get and not can_ask:
		return
	_add_header(TextFormat.line("Pets"))
	for pet in pets:
		var button := Button.new()
		button.name = "Pet_%d" % int(pet["id"])
		var ill := Pets.is_ill(pet)
		var line := "%s · %d · %s" % [TextFormat.upper_first(data.kind_name(pet["kind"])),
				int(pet["age"]), data.mood(_state, pet)]
		button.accessibility_name = "%s, %s" % [pet["name"], line]
		var bar := UiKit.bar(pet["bond"], closeness_bar(pet["bond"]), 5)
		bar.custom_minimum_size.x = Palette.px(BAR_WIDTH)
		var labels := UiKit.list_row(button, IconSticker.rect(Pets.art(pet), PORTRAIT), pet["name"],
				line, bar)
		if ill:
			(labels["sub"] as Label).add_theme_color_override("font_color", Palette.stamp)
		button.pressed.connect(pet_selected.emit.bind(PetDesk.PAGE, int(pet["id"])))
		_list.add_child(button)
	if can_ask:
		var asked := PetMoments.has_asked(_state)
		_add_get_row(TextFormat.line("Ask for a pet"), TextFormat.line("Asked this year") if asked
				else TextFormat.line("Once a year"), PetDesk.ASK, asked)
	elif can_get:
		var room := Pets.MAX_PETS - _state.leisure.mine().size()
		_add_get_row(TextFormat.line("Get a pet") if pets.is_empty()
				else TextFormat.line("Get another pet"), TextFormat.line("Room for %d") % room
				if pets.is_empty() else TextFormat.line("Room for %d more") % room, PetDesk.NEW)


func _add_get_row(text: String, note: String, step: String, off := false) -> void:
	var plus := CenterContainer.new()
	plus.custom_minimum_size = Vector2.ONE * Palette.px(PORTRAIT)
	plus.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sign := UiKit.label("+", &"LinkLabel")
	sign.add_theme_font_size_override("font_size", Palette.px(24))
	plus.add_child(sign)
	var end := UiKit.hbox(6)
	end.add_child(UiKit.label(note, &"Small"))
	var arrow := Icons.line_rect("chevron", 16, Palette.accent_text)
	arrow.visible = not off
	end.add_child(arrow)
	var button := Button.new()
	button.name = "GetPet"
	button.disabled = off
	button.accessibility_name = "%s, %s" % [text, note]
	var labels := UiKit.list_row(button, plus, text, "", end, 52)
	if off:
		plus.modulate.a = OptionSheets.FADE
		(labels["title"] as Label).add_theme_color_override("font_color", Palette.muted)
	button.pressed.connect(pet_selected.emit.bind(step, 0))
	_list.add_child(button)


func _add_people(title: String) -> void:
	var people := people_in(_state, title)
	if people.is_empty():
		return
	var cut := title not in WHOLE and people.size() > MOST
	_add_section(title, people.slice(0, FIRST) if cut else people)
	if cut:
		_add_show_all(title, people.size())


func _add_show_all(title: String, count: int) -> void:
	var button := Button.new()
	button.name = "ShowAll_" + title.replace(" ", "")
	button.accessibility_name = "%s, %s" % [TextFormat.line("Show all %d") % count,
			TextFormat.line(title)]
	button.mouse_filter = Control.MOUSE_FILTER_PASS  # drags scroll the list
	var content := UiKit.card_button(button, &"RowButton", 52, 0, 4)
	var words := UiKit.label(TextFormat.line("Show all %d") % count, &"LinkLabel")
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	content.add_child(words)
	content.add_child(Icons.line_rect("chevron", 16, Palette.accent_text))
	button.pressed.connect(all_requested.emit.bind(title))
	_list.add_child(button)


func _add_section(title: String, people: Array[Relationship], recent := false) -> void:
	_add_header(title)
	for r in people:
		var again: Dictionary = _again.get(r.person.id, {}) if recent else {}
		if again.is_empty():
			_add_row(r, _recent_note(r) if recent else "")
		else:
			_add_recent_row(r, again)


func _add_header(title: String) -> void:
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


# "Spend time together · last year" for the Recent section.
func _recent_note(r: Relationship) -> String:
	if r.history.is_empty():
		return ""
	var last: Dictionary = r.history[0]
	return "%s · %s" % [TextFormat.without_price(StoryText.format(_state, String(last["label"]), r)),
			years_ago(_state, int(last["age"]))]


# "Chat · this year" under the name, and a button that does it again. The button lies over the
# row rather than in it, so a tap on it doesn't also open the person.
func _add_recent_row(r: Relationship, again: Dictionary) -> void:
	var stack := MarginContainer.new()
	stack.name = &"Recent" + str(r.person.id)
	var button := Button.new()
	var note := _recent_note(r)
	button.accessibility_name = "%s, %s" % [r.person.full_name(), note]
	button.pressed.connect(person_selected.emit.bind(r.person.id))
	var room := Control.new()
	room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.list_row(button, Portrait.rect(r.person, PORTRAIT), r.person.full_name(), note, room, 64)
	stack.add_child(button)
	var shortcut := _again_button(r, again)
	stack.add_child(shortcut)
	var fit := func() -> void:
		room.custom_minimum_size.x = shortcut.get_combined_minimum_size().x
	shortcut.minimum_size_changed.connect(fit)
	_list.add_child(stack)
	fit.call()


# "Again" with the action's icon ("Chat" when it isn't the last thing), over the price if any.
func _again_button(r: Relationship, again: Dictionary) -> Button:
	var button := Button.new()
	button.name = "Again"
	button.mouse_filter = Control.MOUSE_FILTER_PASS  # drags scroll the list
	button.accessibility_name = "%s, %s" % [again["label"], r.person.first_name]
	var content := UiKit.card_button(button, &"ChoiceButton", 48, 10, 3)
	content.add_theme_constant_override("separation", Palette.px(8))
	button.size_flags_horizontal = Control.SIZE_SHRINK_END
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	content.add_child(Icons.art_slot(String(again["icon"]), 24, 24))
	var words := UiKit.vbox(0)
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_child(UiKit.label(TextFormat.line("Again") if again["again"] else again["label"],
			&"ChoiceText"))
	if not String(again["price"]).is_empty():
		words.add_child(UiKit.label(again["price"], &"Caption"))
	content.add_child(words)
	var margin := content.get_parent() as Control
	var fit := func() -> void:
		button.custom_minimum_size = Vector2(margin.get_combined_minimum_size().x,
				maxf(Palette.px(48), margin.get_combined_minimum_size().y))
	margin.minimum_size_changed.connect(fit)
	button.ready.connect(fit)
	button.pressed.connect(again_requested.emit.bind(r.person.id))
	return button


# One open row per person: portrait, name over about() (recent: over the last thing done together),
# closeness bar.
func _add_row(r: Relationship, recent: String) -> void:
	var alive := r.is_alive()
	var row := HBoxContainer.new()
	var button := Button.new()
	var name_text := r.person.full_name()
	var sub := PeoplePage.about(_state, r) if recent.is_empty() \
			else "%s · %d · %s" % [r.title(), r.person.age, recent]
	button.accessibility_name = "%s, %s" % [name_text, sub]
	var bar: ProgressBar = null
	if alive:
		bar = UiKit.bar(r.closeness, closeness_bar(r.closeness), 5)
		bar.custom_minimum_size.x = Palette.px(BAR_WIDTH)
		button.pressed.connect(person_selected.emit.bind(r.person.id))
	else:
		button.disabled = true
	UiKit.list_row(button, Portrait.rect(r.person, PORTRAIT), name_text, sub, bar)
	row.add_child(button)
	_list.add_child(row)
