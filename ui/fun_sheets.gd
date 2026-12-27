class_name FunSheets
extends RefCounted
## Sheets for EventModal.show_sheet that stay open after a choice, with what happened on top: going
## out, a walk, the library, kid games, an addiction and staying clean. Also who comes along, the
## Favorite button of every activity, and events with a scene of their own.

## Under the search field, above the keyboard: the filters and three people.
const ROOM_FOR_ROWS := 240
const TILE_HEIGHT := 70
const FACE := 38
const ROW_FACE := 38
const ROW_BAR := 62
const STAGES: Array[String] = ["Habit", "Problem", "Out of control"]
const YEARLY_ICONS := {"health": "heart", "happiness": "happy", "looks": "looks", "money": "coin",
	"family": "people", "work": "work"}


## A sheet about an activity. banner: {"text", "chips"} of the last choice, {} for none. parts: what
## stands between the title and the cards. chip: right of the title, or null.
static func build(state: GameState, activity_id: String, title: String, prompt: String,
		options: Array[Dictionary], banner: Dictionary, parts: Array[Control], chip: Control,
		info: Dictionary) -> Dictionary:
	var scene := OptionSheets.scene_of(activity_id)
	var body: Array[Control] = []
	if not banner.is_empty():
		body.append(told(banner))
	body.append_array(parts)
	var buttons: Array[Control] = []
	for option in options:
		buttons.append(OptionSheets.card(state, option, false))
	var close := OptionSheets.not_now()
	if not banner.is_empty():
		close.text = TextFormat.line("Done")
	return {"scene": scene, "info": info, "body": body, "buttons": buttons, "grid": true,
			"fade": true, "footer": close,
			"header": OptionSheets.header(title, prompt, scene, "", chip)}


## What happened, with chips for what changed and maybe a note under them.
static func told(banner: Dictionary) -> PanelContainer:
	var box := PanelContainer.new()
	box.name = "Banner"
	box.theme_type_variation = &"TintCard"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var column := UiKit.vbox(8)
	column.add_child(UiKit.label(String(banner["text"]), &"Body", true))
	var chips: Array[Dictionary] = []
	chips.assign(banner.get("chips", []))
	if not chips.is_empty():
		column.add_child(pills(chips))
	box.add_child(column)
	return box


static func pills(chips: Array[Dictionary]) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for gap: String in ["h_separation", "v_separation"]:
		flow.add_theme_constant_override(gap, Palette.px(6))
	UiKit.chips(flow, chips)
	return flow


static func left_chip(left: int, some: String, none: String) -> PanelContainer:
	if left == 0:
		return OptionSheets.pill("clock", none, &"ChipNeutral", &"ChipNeutralText")
	return OptionSheets.pill("clock", some, &"Pill", &"ChipLabel")


# Favorites ------------------------------------------------------------------------------------

## Puts the Favorite button left of the sheet's close button. changed: called after a tap.
static func add_favorite(sheet: Dictionary, activity_id: String, changed: Callable) -> void:
	var close := sheet.get("footer") as Button
	if close == null:  # only an OK button
		close = OptionSheets.not_now()
		close.text = TextFormat.line("OK")
		for button: Control in sheet["buttons"]:
			button.queue_free()
		sheet["buttons"] = [] as Array[Control]
	var row := UiKit.hbox(8)
	var star := Button.new()
	star.name = "Favorite"
	star.theme_type_variation = &"TextButton"
	star.toggle_mode = true
	star.custom_minimum_size.y = Palette.px(48)
	star.set_meta(EventModal.OWN_ACTION, true)
	# Side by side in the middle, which a button's own icon can't do.
	var middle := CenterContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var both := UiKit.hbox(7)
	var icon := Icons.art_rect("star", 20)
	icon.name = "Star"
	both.add_child(icon)
	both.add_child(UiKit.label(TextFormat.line("Favorite"), &"FavoriteText"))
	middle.add_child(both)
	star.add_child(middle)
	var thought := (sheet["header"] as Control).find_child("SheetPrompt", true, false) as Label
	var line := thought.text
	var show := func(on: bool) -> void:
		star.set_pressed_no_signal(on)
		icon.texture = Icons.art("star") if on else Icons.named("star")
		icon.self_modulate = Color.WHITE if on else Palette.accent_text
		star.accessibility_name = TextFormat.line("Remove from my favorites") if on \
				else TextFormat.line("Add to my favorites")
		thought.text = TextFormat.line("Now it's at the top of my Activities.") if on else line
	show.call(activity_id in Settings.favorites)
	thought.text = line
	star.toggled.connect(func(on: bool) -> void:
		thought.custom_minimum_size.y = maxf(thought.custom_minimum_size.y, thought.size.y)
		Settings.set_favorite(activity_id, on)
		show.call(on)
		changed.call())
	for button: Button in [star, close]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(button)
	sheet["footer"] = row


# Who's coming ---------------------------------------------------------------------------------

## "Who's coming?" over a tile for nobody, for the people closest to me and for everybody I know.
## near: Outings.nearest when the sheet opened, so nobody moves when I pick.
## on_pick: called with a person's id or Outings.ALONE; on_all: called for the whole list.
static func company(state: GameState, activity_id: String, near: Array[Relationship],
		on_pick: Callable, on_all: Callable) -> VBoxContainer:
	var column := UiKit.vbox(6)
	column.name = "Company"
	column.add_child(UiKit.section(TextFormat.line("Who's coming?")))
	var row := UiKit.hbox(6)
	column.add_child(row)
	var who := Outings.company(state, activity_id)
	if state.player.age >= Outings.ALONE_AGE:
		var alone := _tile(Icons.art_slot("shoe", 26, FACE), TextFormat.line("Alone"), who == null)
		alone.name = "Alone"
		alone.pressed.connect(on_pick.bind(Outings.ALONE))
		row.add_child(alone)
	for r in near:
		var tile := _tile(Portrait.rect(r.person, FACE), r.person.first_name, r == who)
		tile.pressed.connect(on_pick.bind(r.person.id))
		row.add_child(tile)
	var everybody := Outings.known(state, activity_id).size()
	if everybody > Outings.NEAREST:
		var all := _tile(Icons.art_slot("people", 26, FACE), TextFormat.line("All %d") % everybody,
				false)
		all.name = "Everybody"
		all.pressed.connect(on_all)
		row.add_child(all)
	return column


static func _tile(picture: Control, text: String, on: bool) -> Button:
	var button := Button.new()
	button.toggle_mode = true
	button.accessibility_name = text
	button.custom_minimum_size.y = Palette.px(TILE_HEIGHT)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	PickRing.dress(button, on)
	var column := UiKit.vbox(1)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE,
			Palette.px(3))
	column.add_child(picture)
	var name := UiKit.label(text, &"TileName")
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if on:
		name.add_theme_color_override("font_color", Palette.accent_text)
	column.add_child(name)
	button.add_child(column)
	# A second tap on the picked one changes nothing.
	button.toggled.connect(func(_on: bool) -> void: PickRing.dress(button, on))
	return button


## Everybody I know as a list with a search field and filters. Its buttons are the people in the
## order of Outings.known; those who can't come say why. back: see EventModal.show_sheet.
static func everybody(state: GameState, activity_id: String, back: Array) -> Dictionary:
	var people := Outings.known(state, activity_id)
	var rows: Array[Control] = []
	for r in people:
		rows.append(_person_row(r, Outings.reason_not(r, activity_id)))
	var header := OptionSheets.header(TextFormat.line("Who's coming?"), "", "-", "", null)
	var line := header.find_child("SheetPrompt", true, false) as Label
	var picked := {"group": "", "text": ""}
	var apply := func() -> void:
		var shown := 0
		var love := false
		for i in people.size():
			var r := people[i]
			var fits := (String(picked["group"]).is_empty() or r.kind in _kinds(picked["group"])) \
					and (String(picked["text"]).is_empty()
					or r.person.full_name().containsn(String(picked["text"])))
			rows[i].visible = fits
			shown += int(fits)
			love = love or (fits and r.is_romantic()
					and Outings.reason_not(r, activity_id).is_empty())
		line.text = TextFormat.line("Nobody I know is called that.") if shown == 0 \
				else (TextFormat.line("%d of %d people. Love life first, then closest.") if love
				else TextFormat.line("%d of %d people, closest first.")) % [shown, people.size()]
	apply.call()
	var search := _search()
	(search.find_child("Search", true, false) as LineEdit).text_changed.connect(
			func(text: String) -> void:
				picked["text"] = text.strip_edges()
				apply.call())
	var filters := HFlowContainer.new()
	filters.name = "Filters"
	filters.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for gap: String in ["h_separation", "v_separation"]:
		filters.add_theme_constant_override(gap, Palette.px(6))
	var group := ButtonGroup.new()
	for filter: Array in [["", TextFormat.line("Everyone")], ["family", TextFormat.line("Family")],
			["friends", TextFormat.line("Friends")], ["work", TextFormat.line("Work")]]:
		var chip := Button.new()
		chip.theme_type_variation = &"Chip"
		chip.toggle_mode = true
		chip.button_group = group
		chip.button_pressed = String(filter[0]).is_empty()
		chip.text = filter[1]
		chip.custom_minimum_size.y = Palette.px(48)
		chip.pressed.connect(func() -> void:
			picked["group"] = filter[0]
			apply.call())
		filters.add_child(chip)
	return {"header": header, "body": [search, filters] as Array[Control], "buttons": rows,
			"back": back, "tall": true, "fade": true}


static func _kinds(group: String) -> Array[String]:
	match group:
		"family":
			return Relationship.FAMILY + Relationship.ROMANTIC
		"friends":
			return ["friend", "classmate"]
	return Crew.KINDS


static func _search() -> PanelContainer:
	var box := PanelContainer.new()
	box.theme_type_variation = &"SearchField"
	var row := UiKit.hbox(8)
	row.add_child(Icons.art_slot("search", 20, 22))
	var input := LineEdit.new()
	input.name = "Search"
	input.theme_type_variation = &"SearchInput"
	input.placeholder_text = TextFormat.line("Find a name")
	input.accessibility_name = input.placeholder_text
	input.custom_minimum_size.y = Palette.px(48)
	input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(input)
	box.add_child(row)
	box.add_child(KeyboardRoom.new(input, ROOM_FOR_ROWS))
	return box


static func _person_row(r: Relationship, reason: String) -> Button:
	var button := Button.new()
	button.name = "Person_%d" % r.person.id
	var trailing: Control = null
	if reason.is_empty():
		var bar := UiKit.bar(r.closeness, PeoplePage.closeness_bar(r.closeness), 5)
		bar.custom_minimum_size.x = Palette.px(ROW_BAR)
		trailing = bar
		button.accessibility_name = "%s, %s, %s" % [r.person.full_name(), r.title(),
				TextFormat.line("%d closeness") % r.closeness]
	else:
		trailing = UiKit.label(reason, &"Small")
		button.accessibility_name = "%s, %s, %s" % [r.person.full_name(), r.title(), reason]
		button.disabled = true
	var face := Portrait.rect(r.person, ROW_FACE)
	var labels := UiKit.list_row(button, face, r.person.full_name(), r.title(), trailing, 52)
	if button.disabled:
		face.modulate.a = OptionSheets.FADE
		(labels["title"] as Label).add_theme_color_override("font_color", Palette.muted)
	return button


# Steps ----------------------------------------------------------------------------------------

## A bar in equal parts with a word under each: the first `done` are filled, `now` is bold (-1 for
## none).
static func steps(names: Array[String], done: int, now: int, color: Color) -> HBoxContainer:
	var row := UiKit.hbox(5)
	row.name = "Steps"
	for i in names.size():
		var part := UiKit.vbox(4)
		part.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		part.add_child(_line(color if i < done else Palette.track))
		var name := UiKit.label(names[i], &"StepName")
		if i == now or (now < 0 and i < done):
			name.add_theme_color_override("font_color", Palette.ink)
		part.add_child(name)
		row.add_child(part)
	return row


static func _line(color: Color) -> Panel:
	var line := Panel.new()
	line.custom_minimum_size.y = Palette.px(5)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(Palette.px(3))
	line.add_theme_stylebox_override("panel", box)
	return line


static func fort(state: GameState) -> HBoxContainer:
	var names: Array[String] = []
	for step in PlayTime.STEPS:
		names.append(TextFormat.line(step))
	return steps(names, PlayTime.fort_steps(state), -1, Palette.close)


# An addiction ---------------------------------------------------------------------------------

## How far it is and what it takes every year, over the ways out.
static func addiction(state: GameState, ailment_id: String) -> Array[Control]:
	var stage := state.health.stage_of(ailment_id)
	var names: Array[String] = []
	for name in STAGES:
		names.append(TextFormat.line(name))
	var parts: Array[Control] = [steps(names, stage, stage - 1,
			Palette.negative if stage == Health.OUT_OF_CONTROL else Palette.warm)]
	parts.append(UiKit.section(TextFormat.line("Every year it takes")))
	var row := HFlowContainer.new()
	row.name = "Yearly"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for gap: String in ["h_separation", "v_separation"]:
		row.add_theme_constant_override(gap, Palette.px(6))
	for cost in Addiction.yearly(state, ailment_id):
		row.add_child(OptionSheets.pill(YEARLY_ICONS[cost["stat"]], _yearly_text(cost),
				&"ChipNegative", &"ChipNegativeText"))
	parts.append(row)
	if state.ailments.get_def(ailment_id).has("police") and not state.legal.in_prison():
		parts.append(UiKit.label(TextFormat.line(
				"The police may catch me with it: a fine, or up to a year in jail."), &"Small", true))
	var note := TextFormat.line("one try a year")
	var helper := Addiction.helper(state, ailment_id)
	if helper != null:
		note += " · " + TextFormat.line("%s helps: +%d%%") % [helper.person.first_name,
				roundi(Ailments.HELP_BONUS * 100)]
	parts.append(OptionSheets.heading(TextFormat.line("Ways out"), note))
	return parts


static func _yearly_text(cost: Dictionary) -> String:
	var amount := int(cost["amount"])
	match String(cost["stat"]):
		"money":
			return TextFormat.money(-amount)
		"work":
			return TextFormat.line("Work slips")
		"family":
			return TextFormat.line("Family −%d") % -amount
	return "%s −%d" % [TextFormat.line(String(cost["stat"]).capitalize()), -amount]


## The doctor's treatments as ways out: the price under the name, the chance on the right.
static func ways_out(state: GameState, activity_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for option in Activities.options(state, activity_id):
		if option.has("odds"):
			option["chance"] = option["odds"]
			option.erase("odds")
			option["short"] = not state.player.can_pay(int(option["cost"]))
			option["fact"] = TextFormat.line("Free") if int(option["cost"]) == 0 \
					else TextFormat.money(int(option["cost"]))
		option.erase("cost")
		option.erase("group")
		out.append(option)
	return out


## The ten years after a cure.
static func clean_years(state: GameState, ailment_id: String) -> VBoxContainer:
	var years := int(state.health.sober.get(ailment_id, 0))
	var column := UiKit.vbox(5)
	column.name = "CleanYears"
	var row := UiKit.hbox(4)
	for i in Health.SOBER_SAFE_YEARS:
		var line := _line(Palette.close if i < years else Palette.track)
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(line)
	column.add_child(row)
	var words := UiKit.hbox(8)
	var now := UiKit.label(Addiction.clean_text(state, ailment_id), &"StepName")
	now.add_theme_color_override("font_color", Palette.ink)
	now.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_child(now)
	words.add_child(UiKit.label(TextFormat.line("Safe after %d") % Health.SOBER_SAFE_YEARS,
			&"StepName"))
	column.add_child(words)
	return column


# Events with a scene --------------------------------------------------------------------------

static func event(state: GameState, data: Dictionary, target: Relationship,
		info: Dictionary) -> Dictionary:
	var buttons: Array[Control] = []
	for choice: Dictionary in data["choices"]:
		if choice.get("main", false):
			buttons.append_array(PastimeSheets.main_button(choice["label"], choice.get("fact", "")))
		else:
			buttons.append(OptionSheets.card(state, _event_option(state, data, choice, target), false))
	var body := PastimeSheets.parts(data.get("body", []))
	var card := Fortune.card_of(state, String(data.get("id", "")))
	if not card.is_empty():
		body.append(PastimeSheets.fortune(card, true))
	return {"scene": data["scene"], "info": info, "body": body,
			"buttons": buttons, "grid": true, "fade": true, "header": OptionSheets.header(
				say(state, data, data["title"], target),
				say(state, data, data["text"], target), data["scene"], "", null)}


## A text of an event, filled in unless it's one made from my life (see Pastimes.view).
static func say(state: GameState, data: Dictionary, text: String, target: Relationship) -> String:
	return text if data.get("ready", false) else StoryText.format(state, text, target)


static func _event_option(state: GameState, data: Dictionary, choice: Dictionary,
		target: Relationship) -> Dictionary:
	var name := say(state, data, choice["label"], target)
	var option := {"id": "event", "picture": choice["icon"], "name": name, "label": name,
			"fact": say(state, data, choice["fact"], target)}
	if choice.has("price"):
		option["price"] = choice["price"]
	if choice.has("chance") or choice.has("check"):
		option["chance"] = roundi(EventEngine.success_chance(state, choice, target) * 100)
	if choice.has("treat"):
		var treat: Dictionary = choice["treat"]
		var id := String(treat["id"]).get_slice(":", 0)
		var way := state.ailments.get_treatment(id, String(treat["id"]).get_slice(":", 1))
		var cost := Ailments.price(state, int(way["cost"]))
		option["chance"] = roundi(100 * Ailments.treatment_chance(state, way, id,
				float(treat["bonus"])))
		option["fact"] += " · " + TextFormat.money(cost)
		option["short"] = not state.player.can_pay(cost)
		# The event asks only once, so a try I can't have must not use it up.
		option["off"] = option["short"] or "treat:" + id in state.health.used_this_year
	return option


## Its answers for an EventCard (see EventCard.show_event).
static func card_choices(state: GameState, data: Dictionary,
		target: Relationship) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for choice: Dictionary in data["choices"]:
		var option := _event_option(state, data, choice, target)
		var hint := {"text": option["fact"], "mood": "plain"}
		if option.has("price"):
			hint["text"] += " · " + String(option["price"])
		if option.has("chance"):
			hint = OptionSheets.odds_hint(int(option["chance"]))
			hint["text"] = "%s · %s" % [hint["text"], option["fact"]]
		out.append({"label": option["name"], "hint": hint})
	return out


## What came of it. choice: the answer from the event's data.
static func event_result(state: GameState, data: Dictionary, choice: Dictionary, result: Dictionary,
		chips: Array[Dictionary], target: Relationship, info: Dictionary) -> Dictionary:
	var title := String(choice.get("title", data["title"]))
	var line := String(choice.get("line", ""))
	var header := OptionSheets.header(say(state, data, title, target),
			say(state, data, line, target) if not line.is_empty() else "",
			data["scene"], "", null)
	(header.find_child("SheetPrompt", true, false) as Control).visible = not line.is_empty()
	var body: Array[Control] = [told({"text": result["text"], "chips": chips})]
	var parts: Array = result.get("body", [])
	var pages := parts.filter(func(p: Dictionary) -> bool: return p.has("page"))
	body.append_array(PastimeSheets.parts(
			parts.filter(func(p: Dictionary) -> bool: return not p.has("page"))))
	var party: Dictionary = result.get("party", {})
	if not party.is_empty():
		body.push_front(PastimeSheets.faces(state, party["came"], party["of"]))
		body.append(UiKit.label(String(party["text"]), &"Body", true))
	if choice.has("note"):
		body.append(UiKit.label(TextFormat.line(String(choice["note"])), &"Small", true))
	var close := Button.new()
	close.theme_type_variation = &"PrimaryButton"
	close.text = TextFormat.line(String(choice.get("ok", "OK")))
	close.custom_minimum_size.y = Palette.px(52)
	close.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return {"scene": data["scene"], "info": info, "header": header, "body": body, "buttons": [],
			"footer": close, "more": PastimeSheets.parts(pages), "fade": true, "result": true}
