class_name PeopleList
extends RefCounted
## Many people in one sheet, with a search field and filters: a whole section of the People page
## (see PeoplePage), or who could come along (see FunSheets.everybody).

const FACE := 40
const BAR := 62
const ROOM_FOR_ROWS := 240  # that stay above the keyboard
const CLOSE := 60
const DRIFTING := 20
## Section of the People page -> what its list is called.
const TITLES := {
	"School": "People at school",
	"At work": "People at work",
	"Friends": "My friends",
	"Exes": "My exes",
	"In memory": "In memory",
}


## The search field and the filters over rows, which are people's in the same order. filters:
## [[id, text]], the first with the id "" for everyone. fits: (Relationship, filter id) -> bool.
## picked: {"group": filter id, "text"}, kept up to date, so a list can come back as it was.
## tell: called with those shown, now and after every change.
static func finders(people: Array[Relationship], rows: Array[Control], filters: Array[Array],
		fits: Callable, picked: Dictionary, tell: Callable) -> Array[Control]:
	picked.merge({"group": "", "text": ""})
	var apply := func() -> void:
		var shown: Array[Relationship] = []
		for i in people.size():
			var r := people[i]
			rows[i].visible = (String(picked["group"]).is_empty() or fits.call(r, picked["group"])) \
					and (String(picked["text"]).is_empty()
					or r.person.full_name().containsn(String(picked["text"])))
			if rows[i].visible:
				shown.append(r)
		tell.call(shown)
	apply.call()
	var search := _search(picked["text"])
	(search.find_child("Search", true, false) as LineEdit).text_changed.connect(
			func(text: String) -> void:
				picked["text"] = text.strip_edges()
				apply.call())
	var out: Array[Control] = [search]
	if filters.size() < 2:
		return out
	var chips := HFlowContainer.new()
	chips.name = "Filters"
	chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for gap: String in ["h_separation", "v_separation"]:
		chips.add_theme_constant_override(gap, Palette.px(6))
	var group := ButtonGroup.new()
	for filter in filters:
		var chip := Button.new()
		chip.theme_type_variation = &"Chip"
		chip.toggle_mode = true
		chip.button_group = group
		chip.button_pressed = filter[0] == picked["group"]
		chip.text = filter[1]
		chip.custom_minimum_size.y = Palette.px(48)
		chip.pressed.connect(func() -> void:
			picked["group"] = filter[0]
			apply.call())
		chips.add_child(chip)
	out.append(chips)
	return out


## Everybody of a section of the People page, in the order given. Its buttons are the people;
## picked: see finders().
static func section(state: GameState, title: String, people: Array[Relationship],
		picked: Dictionary) -> Dictionary:
	var rows: Array[Control] = []
	for r in people:
		rows.append(row(r, about(state, r, title, people)))
	var header := OptionSheets.header(TextFormat.line(String(TITLES[title])), "", "-", "", null)
	var line := header.find_child("SheetPrompt", true, false) as Label
	var filters: Array[Array] = [["", TextFormat.line("All %d") % people.size()]]
	if title != PeoplePage.MEMORY:
		filters.append(["close", TextFormat.line("Close %d") % _count(people, "close")])
	if title == "Friends":  # the only ones who go when I forget them
		filters.append(["drifting", TextFormat.line("Drifting %d") % _count(people, "drifting")])
	if not filters.any(func(f: Array) -> bool: return f[0] == picked.get("group", "")):
		picked["group"] = ""
	var tell := func(shown: Array[Relationship]) -> void:
		line.text = _thought(title, picked, shown.is_empty())
	return {"header": header, "body": finders(people, rows, filters, _fits, picked, tell),
			"buttons": rows, "tall": true, "fade": true, "footer": OptionSheets.close_link()}


# Always one line, so a filter moves nothing.
static func _thought(title: String, picked: Dictionary, nobody: bool) -> String:
	if nobody:
		return TextFormat.line("Nobody here is called that.") \
				if not String(picked["text"]).is_empty() else TextFormat.line("Nobody, right now.")
	match String(picked["group"]):
		"close":
			return TextFormat.line("The ones who'd help me move.")
		"drifting":
			return TextFormat.line("They'll be gone soon if I don't call.")
	return TextFormat.line("The newest first.") if title == PeoplePage.MEMORY \
			else TextFormat.line("The closest first.")


static func _fits(r: Relationship, group: String) -> bool:
	return r.closeness >= CLOSE if group == "close" else r.closeness < DRIFTING


static func _count(people: Array[Relationship], group: String) -> int:
	return people.filter(_fits.bind(group)).size()


## What stands under a name in the list: "25 · Head Chef", with who they are to me when the section
## has several kinds of people. For a friend I'm losing it's when I last did something with them.
static func about(state: GameState, r: Relationship, title: String,
		people: Array[Relationship]) -> String:
	if not r.is_alive() or people.any(func(o: Relationship) -> bool: return o.kind != people[0].kind):
		return PeoplePage.about(state, r)
	if title == "Friends" and r.closeness < DRIFTING:
		return TextFormat.line("We never had that coffee") if r.history.is_empty() \
				else TextFormat.line("Last seen when I was %d") % int(r.history[0]["age"])
	var note := PeoplePage.note(state, r)
	return str(r.person.age) if note.is_empty() else "%d · %s" % [r.person.age, note]


static func row(r: Relationship, sub: String) -> Button:
	var button := Button.new()
	button.name = "Person_%d" % r.person.id
	button.accessibility_name = "%s, %s" % [r.person.full_name(), sub]
	var bar: ProgressBar = null
	if r.is_alive():
		bar = UiKit.bar(r.closeness, PeoplePage.closeness_bar(r.closeness), 5)
		bar.custom_minimum_size.x = Palette.px(BAR)
		button.accessibility_name += ", " + TextFormat.line("%d closeness") % r.closeness
	else:
		button.disabled = true
	UiKit.list_row(button, Portrait.rect(r.person, FACE), r.person.full_name(), sub, bar)
	return button


static func _search(text: String) -> PanelContainer:
	var box := PanelContainer.new()
	box.theme_type_variation = &"SearchField"
	var line := UiKit.hbox(8)
	line.add_child(Icons.art_slot("search", 20, 22))
	var input := LineEdit.new()
	input.name = "Search"
	input.theme_type_variation = &"SearchInput"
	input.text = text
	input.placeholder_text = TextFormat.line("Find a name")
	input.accessibility_name = input.placeholder_text
	input.custom_minimum_size.y = Palette.px(48)
	input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(input)
	box.add_child(line)
	box.add_child(KeyboardRoom.new(input, ROOM_FOR_ROWS))
	return box
