class_name LoveSheets
extends RefCounted
## The sheets about my love life, for EventModal.show_sheet: a date, making love, a night out, the
## door, the morning after, the dating app, speed dating and flings. LoveDesk runs them; the rows
## come from Love, Nights and Flings. back: see Desk._back(). banner: {"text", "chips", "icon", "know"}.

const FACE := 62
const FACE_LARGE := 70
const PICTURE := 34
const CARD_ICON := 28
const CARD_SLOT := 32
const CARD := 58
const ROW := 58
const FACE_ON_DATE := 84
const STORY_ICON := 40
const CLUE := 42
const PROFILE_FACE := 158
const PROFILE_WALL := 176
const BEHIND := 6
const SEGMENT := 6


## Everything a sheet with somebody (or something) on top can have: {"back", "chip": a chip or
## "note": beside the way back, "face": LifeCharacter or "icon", "title", "sub", "line",
## "bars": Relationship, "parts": [Control], "banner", "sections": [{"title", "rows", "grid"}],
## "main": the big button, "link": the last one}.
static func page(view: Dictionary) -> Dictionary:
	var column := UiKit.vbox(8)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var end: Control = null
	if view.has("chip"):
		end = view["chip"] as Control
	elif view.has("note"):
		end = UiKit.label(view["note"], &"Small")
	var back: Array = view.get("back", [])
	if not back.is_empty():
		column.add_child(UiKit.back_row(back[0], back[1], end))
	elif end != null:
		end.size_flags_horizontal = Control.SIZE_SHRINK_END
		column.add_child(end)
	column.add_child(_top(view))
	if not String(view.get("line", "")).is_empty():
		column.add_child(UiKit.label(view["line"], &"Tagline", true))
	if view.has("bars"):
		column.add_child(bars(view["bars"] as Relationship))
	var body: Array[Control] = []
	body.assign(view.get("parts", []) as Array)
	var banner: Dictionary = view.get("banner", {})
	if not banner.is_empty():
		body.append(story(banner))
	var buttons: Array[Control] = []
	for section: Dictionary in view.get("sections", []):
		if (section["rows"] as Array).is_empty():
			continue
		if section.has("title"):
			var heading := OptionSheets.heading(section["title"], section.get("note", ""))
			heading.set_meta(ChoiceGrid.WHOLE_ROW, true)
			buttons.append(heading)
		for row: Dictionary in section["rows"]:
			buttons.append(card(row) if section.get("grid", false) else open_row(row))
	return {"header": column, "body": body, "buttons": buttons, "grid": true, "fade": true,
			"footer": _foot(view)}


static func _top(view: Dictionary) -> Control:
	var words := UiKit.vbox(2)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var title := UiKit.label(view["title"], &"CardTitle", true)
	title.name = "SheetTitle"
	words.add_child(title)
	if not String(view.get("sub", "")).is_empty():
		words.add_child(UiKit.label(view["sub"], &"Caption", true))
	if not view.has("face") and not view.has("icon"):
		return words
	var row := UiKit.hbox(14)
	row.add_child(Portrait.rect(view["face"] as LifeCharacter, view.get("size", FACE)) if view.has("face")
			else Icons.art_rect(view["icon"], FACE))
	row.add_child(words)
	return row


## How close we are.
static func bars(r: Relationship) -> Control:
	return UiKit.meter(TextFormat.line("Closeness"), r.closeness,
			PeoplePage.closeness_bar(r.closeness), 5)


## A moment on a date: what happens, them, and what I could say. moment: see Love.scene.
static func scene(person: LifeCharacter, moment: Dictionary) -> Dictionary:
	var band := PanelContainer.new()
	band.name = "Moment"
	band.theme_type_variation = &"DateBand"
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := UiKit.hbox(12)
	var words := UiKit.vbox(6)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var heading := HFlowContainer.new()
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading.add_theme_constant_override("h_separation", Palette.px(6))
	var title := UiKit.label(moment["label"], &"RowTitle")
	title.name = "SheetTitle"
	heading.add_child(title)
	heading.add_child(UiKit.label(TextFormat.line("with %s") % person.first_name, &"Caption"))
	words.add_child(heading)
	words.add_child(UiKit.label(moment["text"], &"DateText", true))
	row.add_child(words)
	var face := Portrait.rect(person, FACE_ON_DATE)
	face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(face)
	band.add_child(row)
	var buttons: Array[Control] = []
	for answer: Dictionary in moment["answers"]:
		var look := String(answer["mood"])
		if answer.has("odds"):
			look = String(OptionSheets.odds_hint(int(answer["odds"]))["mood"])
		var button := UiKit.choice(answer["label"], {"text": answer["hint"], "mood": look}, null,
				&"ChoiceButton", CARD)
		button.name = "Love_" + String(answer["id"])
		button.set_meta(ChoiceGrid.WHOLE_ROW, true)
		buttons.append(button)
	return {"header": band, "body": [] as Array[Control], "buttons": buttons, "grid": true, "fade": true}


## What came of an evening together or a big step. banner: see story().
static func outcome(person: LifeCharacter, banner: Dictionary) -> Dictionary:
	var parts: Array[Control] = [UiKit.label(banner["text"], &"DateText", true)]
	parts[0].name = "Story"
	var chips: Array[Dictionary] = []
	chips.assign(banner.get("chips", []) as Array)
	if not chips.is_empty():
		parts.append(FunSheets.pills(chips))
	if not String(banner.get("know", "")).is_empty():
		parts.append(UiKit.label(banner["know"], &"Tagline", true))
	return page({"face": person, "title": banner.get("title", person.first_name),
			"sub": TextFormat.line("with %s") % person.first_name, "parts": parts,
			"main": TextFormat.line("Nice.") if banner.get("good", true) else TextFormat.line("Oh well.")})


static func _foot(view: Dictionary) -> Control:
	var foot := UiKit.vbox(4)
	if view.has("main"):
		var main := Button.new()
		main.name = "Main"
		main.theme_type_variation = &"PrimaryButton"
		main.text = view["main"]
		main.custom_minimum_size.y = Palette.px(52)
		foot.add_child(main)
	if view.has("link"):
		var link := OptionSheets.not_now()
		link.text = view["link"]
		foot.add_child(link)
	return foot


## [text, mood] under a row's title: its odds first, if it has any.
static func hint_of(row: Dictionary) -> Dictionary:
	var hint := String(row.get("hint", ""))
	if not row.has("odds"):
		return {"text": hint, "mood": row.get("mood", "plain")}
	var odds := OptionSheets.odds_hint(int(row["odds"]))
	if row.get("mood", "plain") == "bad":  # what's wrong with it matters more than the odds
		return {"text": "%d%% · %s" % [int(row["odds"]), hint], "mood": "bad"}
	if not hint.is_empty():
		odds["text"] += " · " + hint
	return odds


## Two to a row.
static func card(row: Dictionary) -> Button:
	var hint := hint_of(row)
	var button := UiKit.choice(row["label"], hint if not String(hint["text"]).is_empty() else {},
			Icons.art_slot(row["icon"], CARD_ICON, CARD_SLOT), &"ChoiceButton", CARD, false, true)
	button.name = "Love_" + String(row["id"])
	(button.get_node("Margin/Content/Chevron") as Control).hide()
	_switch_off(button, row)
	return button


## An open row over the whole width.
static func open_row(row: Dictionary) -> Button:
	var hint := hint_of(row)
	var button := GiftSheets.action(row["icon"], row["label"], hint["text"], hint["mood"])
	button.name = "Love_" + String(row["id"])
	button.set_meta(ChoiceGrid.WHOLE_ROW, true)
	_switch_off(button, row)
	return button


static func _switch_off(button: Button, row: Dictionary) -> void:
	if not row.get("off", false):
		return
	button.disabled = true
	button.focus_mode = Control.FOCUS_NONE
	(button.get_node("Margin/Content") as Control).modulate.a = OptionSheets.FADE


## What just happened, on rose paper: the words, what it changed and what I found out.
static func story(banner: Dictionary) -> Control:
	var column := UiKit.vbox(10)
	column.name = "Story"
	var paper := PanelContainer.new()
	paper.theme_type_variation = &"LoveCard"
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := UiKit.hbox(12)
	if banner.has("icon"):
		var icon := Icons.art_rect(banner["icon"], STORY_ICON)
		icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(icon)
	var words := UiKit.label(banner["text"], &"CardText", true)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	paper.add_child(row)
	column.add_child(paper)
	var chips: Array[Dictionary] = []
	chips.assign(banner.get("chips", []) as Array)
	if not chips.is_empty():
		column.add_child(FunSheets.pills(chips))
	if not String(banner.get("know", "")).is_empty():
		column.add_child(UiKit.label(banner["know"], &"Tagline", true))
	return column


## The door closes. main: the button.
static func door(banner: Dictionary, main: String) -> Dictionary:
	var column := UiKit.vbox(14)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(DoorScene.new())
	column.add_child(UiKit.label(banner["text"], &"CardText", true))
	var chips: Array[Dictionary] = []
	chips.assign(banner.get("chips", []) as Array)
	if not chips.is_empty():
		column.add_child(FunSheets.pills(chips))
	return {"header": column, "body": [] as Array[Control], "buttons": [], "footer": _foot({"main": main})}


## A row with a switch: careful or not. on_change gets the new value.
static func careful_row(careful: bool, on_change: Callable) -> Control:
	var button := CheckButton.new()
	button.name = "Careful"
	button.set_meta(EventModal.OWN_ACTION, true)
	button.button_pressed = careful
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.accessibility_name = "%s, %s" % [TextFormat.line("Be careful"),
			TextFormat.line("No surprises later")]
	button.toggled.connect(on_change)
	button.custom_minimum_size.y = Palette.px(ROW)
	var row := UiKit.hbox(12)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.add_child(Icons.art_slot("shield", 30, 36))
	var words := UiKit.vbox(1)
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_child(UiKit.label(TextFormat.line("Be careful"), &"RowTitle"))
	words.add_child(UiKit.label(TextFormat.line("No surprises later"), &"HintPlain"))
	row.add_child(words)
	button.add_child(row)
	return button


## Three things I see when I wake up. clues: [[icon, text]].
static func clues(list: Array[Array]) -> Control:
	var paper := PanelContainer.new()
	paper.name = "Clues"
	paper.theme_type_variation = &"ClueCard"
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := UiKit.hbox(6)
	for clue in list:
		var column := UiKit.vbox(6)
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.size_flags_stretch_ratio = 1.0
		var icon := IconSticker.rect(clue[0], CLUE)
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		column.add_child(icon)
		var words := UiKit.label(clue[1], &"Small", true)
		words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		words.custom_minimum_size.x = 1
		column.add_child(words)
		row.add_child(column)
	paper.add_child(row)
	return paper


## How many of the memories are picked, as segments.
static func memories(picked: int, most: int) -> Control:
	var column := UiKit.vbox(8)
	column.name = "Memories"
	column.add_child(OptionSheets.heading(TextFormat.line("Pick three memories"),
			TextFormat.line("%d of %d") % [picked, most]))
	var row := UiKit.hbox(6)
	for i in most:
		var part := Panel.new()
		var look := StyleBoxFlat.new()
		look.bg_color = Palette.looks if i < picked else Palette.looks_track
		look.set_corner_radius_all(Palette.px(SEGMENT / 2))
		part.add_theme_stylebox_override("panel", look)
		part.custom_minimum_size.y = Palette.px(SEGMENT)
		part.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(part)
	column.add_child(row)
	return column


## Somebody in the app. who: MaybeApp.current(), {} when there's nobody left.
static func profile(who: Dictionary, left: int, tagline: String, banner: Dictionary,
		back: Array) -> Dictionary:
	var view := {"back": back, "note": TextFormat.line("%d of %d left this year") % [left, MaybeApp.MOST],
			"title": TextFormat.line("Maybe"), "line": tagline, "banner": banner,
			"link": TextFormat.line("Put the phone away")}
	if who.is_empty():
		view["parts"] = [UiKit.label(TextFormat.line(String(
				GameManager.session.state.love_data.data["maybe"]["empty"])), &"EventText", true)]
		return page(view)
	var person := who["person"] as LifeCharacter
	var paper := PanelContainer.new()
	paper.name = "Profile"
	paper.theme_type_variation = &"ProfileCard"
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var column := UiKit.vbox(0)
	var wall := Panel.new()
	wall.theme_type_variation = &"ProfileWall"
	wall.custom_minimum_size.y = Palette.px(PROFILE_WALL)
	wall.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wall.clip_contents = true  # they stand behind the edge of the paper
	var face := Portrait.rect(person, PROFILE_FACE)
	face.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE)
	face.position.y += Palette.px(BEHIND)
	wall.add_child(face)
	column.add_child(wall)
	var pad := MarginContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["margin_left", "margin_right"]:
		pad.add_theme_constant_override(side, Palette.px(16))
	pad.add_theme_constant_override("margin_top", Palette.px(10))
	pad.add_theme_constant_override("margin_bottom", Palette.px(12))
	var words := UiKit.vbox(6)
	words.add_child(UiKit.label("%s, %d" % [person.first_name, person.age], &"CardTitle"))
	words.add_child(UiKit.label("“%s”" % who["line"], &"CardText", true))
	var tags := HFlowContainer.new()
	tags.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for gap: String in ["h_separation", "v_separation"]:
		tags.add_theme_constant_override(gap, Palette.px(6))
	for tag: String in who["tags"]:
		var chip := PanelContainer.new()
		chip.theme_type_variation = &"Pill"
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_child(UiKit.label(tag, &"ChipLabel"))
		tags.add_child(chip)
	words.add_child(tags)
	pad.add_child(words)
	column.add_child(pad)
	paper.add_child(column)
	var female := person.gender == "female"
	view["sections"] = [{"grid": true, "rows": [
		{"id": "no", "label": TextFormat.line("No"), "icon": "broken", "hint": TextFormat.line("Next one")},
		{"id": "yes", "label": TextFormat.line("Maybe"), "icon": "heart",
			"hint": TextFormat.line("%d%% she says so too" if female else "%d%% he says so too")
			% int(who["odds"]), "mood": "good" if int(who["odds"]) >= 50 else "risky"},
	]}]
	var sheet := page(view)
	paper.set_meta(ChoiceGrid.WHOLE_ROW, true)
	(sheet["buttons"] as Array[Control]).push_front(paper)  # scrolls with them on a small screen
	if not String(who["odd"]).is_empty():
		var odd := UiKit.hbox(10)
		odd.name = "Odd"
		odd.set_meta(ChoiceGrid.WHOLE_ROW, true)
		odd.add_child(Icons.art_slot("search", 24, 26))
		var line := UiKit.label(TextFormat.line("Perception: %s.") % who["odd"], &"HintRisky", true)
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		odd.add_child(line)
		(sheet["buttons"] as Array[Control]).append(odd)
	return sheet
