class_name HobbySheet
extends RefCounted
## The hobbies sheets from Hobbies.sheet(), for EventModal.show_sheet: a row for each of my hobbies,
## best first, the ones I could start, one hobby (practicing, competing and the job it can become),
## and trying out for that job. They stay open after a choice, with what happened on top.

## The rows and cards of a sheet lead to one of these: "open" of its options.
const NEW := "new"
const PRO := "pro"
const ROW_HEIGHT := 48
const ROW_ICON := 26
const ROW_BAR := 4
const SKILL_BAR := 5
const BIG_ICON := 58
const JOB_HEIGHT := 58
const JOB_ICON := 30
const FACT_HEIGHT := 41
## The bar colour of each hobby: a StatBar_<key> theme variation.
const BARS := {
	"guitar": "happiness", "piano": "looks", "painting": "looks", "writing": "happiness",
	"coding": "smarts", "chess": "smarts", "soccer": "health", "running": "health",
	"photography": "smarts", "cooking": "looks", "acting": "happiness",
}


## What each button of list() does, in order: {"open": a hobby or NEW} or an option to start one.
static func list_options(hobbies: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for hobby: Dictionary in hobbies["owned"]:
		out.append({"open": hobby["id"]})
	if out.is_empty():
		return new_options(hobbies)
	if not (hobbies["new"] as Array).is_empty():
		out.append({"open": NEW})
	return out


static func new_options(hobbies: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for hobby: Dictionary in hobbies["new"]:
		out.append({"id": hobby["id"], "name": hobby["name"], "label": hobby["name"],
			"fact": hobby["about"], "cost": hobby["cost"], "off": not bool(hobby["enabled"])})
	return out


static func one_options(hobby: Dictionary) -> Array[Dictionary]:
	return [_practice(hobby), _compete(hobby), {"open": PRO}]


## My hobbies. With none yet, the ones I could start.
static func list(state: GameState, hobbies: Dictionary, banner: Dictionary,
		info: Dictionary) -> Dictionary:
	var owned: Array = hobbies["owned"]
	var left := int(hobbies["left"])
	var line := TextFormat.line("Two a year. Skill fades after two years off.")
	var buttons: Array[Control] = []
	for hobby: Dictionary in owned:
		buttons.append(_row(hobby))
	var fresh: Array = hobbies["new"]
	if owned.is_empty():
		line = TextFormat.line("I don't have any hobbies. Scrolling doesn't count, apparently.")
		buttons = _new_cards(state, hobbies)
	elif not fresh.is_empty():
		buttons.append(_more(fresh.size()))
	var sheet := {
		"scene": "hobbies",
		"info": info,
		"header": OptionSheets.header(TextFormat.line("Hobbies"), line, "hobbies", "",
				_chip(left)),
		"body": _told(banner),
		"buttons": buttons,
		"grid": owned.is_empty(),
		"fade": true,
		"footer": OptionSheets.not_now(),
	}
	if buttons.is_empty():
		buttons.append(OptionSheets.ok())
		sheet.erase("footer")
	return sheet


## The hobbies I could start. back: called by the link to my hobbies.
static func fresh(state: GameState, hobbies: Dictionary, banner: Dictionary,
		back: Callable) -> Dictionary:
	var column := UiKit.vbox(6)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(_top(TextFormat.line("Hobbies"), back, _chip(int(hobbies["left"]))))
	column.add_child(UiKit.label(TextFormat.line("Try something new"), &"CardTitle", true))
	return {"header": column, "body": _told(banner), "buttons": _new_cards(state, hobbies),
			"grid": true, "fade": true, "footer": _close()}


## One hobby. banner: {"text", "chip" (or "")} of the last choice, {} for none.
static func one(state: GameState, hobbies: Dictionary, hobby: Dictionary, banner: Dictionary,
		back: Callable) -> Dictionary:
	var skill := int(hobby["skill"])
	var trained: Array = hobby["trains"]
	var trains := String(trained[0]) if trained.size() < 2 \
			else TextFormat.line("%s and %s") % [trained[0], trained[1]]
	var line := UiKit.label(TextFormat.line("%s · skill %d · trains %s")
			% [TextFormat.line(String(hobby["level"])), skill, trains], &"Caption", true)
	var words: Array[Control] = [line]
	if bool(hobby["rusty"]):
		words.append(UiKit.label(TextFormat.line("Getting rusty: %d years since I practiced")
				% int(hobby["idle"]), &"Warning", true))
	var column := UiKit.vbox(8)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(_top(TextFormat.line("Hobbies"), back, _chip(int(hobbies["left"]))))
	column.add_child(_title(String(Icons.HOBBIES.get(hobby["id"], Icons.ART_FALLBACK)),
			hobby["name"], words))
	column.add_child(UiKit.bar(skill, _bar_look(hobby), SKILL_BAR))
	var buttons: Array[Control] = []
	for option in one_options(hobby):
		if option.has("id"):
			buttons.append(OptionSheets.card(state, option, false))
	buttons.append(OptionSheets.heading(TextFormat.line("As a job"), ""))
	buttons.append(_job_row(hobby["pro"] as Dictionary))
	return {"header": column, "body": _told(banner), "buttons": buttons, "grid": true,
			"fade": true, "footer": _close()}


## Trying out for the hobby's job: "Not yet" (0) and "Try out" (1).
static func go_pro(state: GameState, hobby: Dictionary, back: Callable) -> Dictionary:
	var pro: Dictionary = hobby["pro"]
	var odds := OptionSheets.odds_hint(int(pro["odds"]))
	var column := UiKit.vbox(8)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(_top(hobby["name"], back, null))
	column.add_child(_title(Icons.career(pro["career"]), pro["label"], [UiKit.label(odds["text"],
			StringName("Hint" + String(odds["mood"]).capitalize()))] as Array[Control]))
	var keeps := TextFormat.line("I can try again next year")
	var facts := UiKit.vbox(0)
	facts.add_child(_fact(TextFormat.line("I start as"), pro["title"]))
	facts.add_child(_fact(TextFormat.line("Pay"),
			TextFormat.line("%s a year") % TextFormat.money(pro["salary"])))
	if state.job != null:
		keeps = TextFormat.line("I keep my job")
		facts.add_child(_fact(TextFormat.line("I give up"), "%s, %s" % [
				state.careers.title(state.job), TextFormat.money(state.job.salary)], true))
	facts.add_child(_fact(TextFormat.line("If they say no"), keeps))
	facts.add_child(_line())
	var note := TextFormat.line("At skill %d I'd start one step higher.") % Hobbies.PRO_HEAD_START
	if int(hobby["skill"]) >= Hobbies.PRO_HEAD_START:
		note = TextFormat.line("I'm good enough to start one step higher.")
	return {"header": column, "body": [facts, UiKit.label(note, &"SheetText", true)],
			"buttons": [], "footer": CourseSheets.button_pair(TextFormat.line("Not yet"),
			TextFormat.line("Try out"))}


# "Cooking ... Skilled · 80" over its bar.
static func _row(hobby: Dictionary) -> Button:
	var level := "%s · %d" % [TextFormat.line(String(hobby["level"])), int(hobby["skill"])]
	var note := UiKit.label(level, &"Small")
	if bool(hobby["rusty"]):
		note = UiKit.label(TextFormat.line("Rusty: %d years off") % int(hobby["idle"]), &"Warning")
		note.add_theme_font_size_override("font_size", Palette.px(13))
	var button := _ruled(hobby["name"],
			Icons.art_slot(Icons.HOBBIES.get(hobby["id"], Icons.ART_FALLBACK), ROW_ICON, ROW_ICON), note)
	button.name = "Hobby_" + String(hobby["id"])
	button.accessibility_name = "%s, %s" % [hobby["name"], level]
	if bool(hobby["rusty"]):
		button.accessibility_name += ", " + note.text
	button.get_node("Margin/Content/Words").add_child(
			UiKit.bar(int(hobby["skill"]), _bar_look(hobby), ROW_BAR))
	return button


static func _more(count: int) -> Button:
	var note := UiKit.label(TextFormat.line("%d to pick from") % count, &"Small")
	var plus := CenterContainer.new()
	plus.custom_minimum_size = Vector2.ONE * Palette.px(ROW_ICON)
	plus.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sign := UiKit.label("+", &"LinkLabel")
	sign.add_theme_font_size_override("font_size", Palette.px(24))
	plus.add_child(sign)
	var button := _ruled(TextFormat.line("Try something new"), plus, note)
	button.name = "NewHobby"
	button.accessibility_name += ", " + note.text
	return button


# A row whose name shares its line with a note.
static func _ruled(text: String, lead: Control, note: Label) -> Button:
	var button := UiKit.choice(text, {}, lead, &"RowButton", ROW_HEIGHT)
	var words := button.get_node("Margin/Content/Words") as VBoxContainer
	words.add_theme_constant_override("separation", Palette.px(3))
	var name := words.get_child(0) as Label
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var line := UiKit.hbox(8)
	name.reparent(line, false)
	line.add_child(note)
	words.add_child(line)
	return button


static func _new_cards(state: GameState, hobbies: Dictionary) -> Array[Control]:
	var out: Array[Control] = []
	if int(hobbies["left"]) <= 0:
		out.append(UiKit.label(TextFormat.line(
				"Starting a hobby uses a practice too. Come back next year."), &"Small", true))
	for option in new_options(hobbies):
		out.append(OptionSheets.card(state, option, false))
	return out


static func _practice(hobby: Dictionary) -> Dictionary:
	var spec: Dictionary = hobby["practice"]
	var hint := TextFormat.line("Skill +%d") % int(spec["gain"]) if int(spec["gain"]) > 0 \
			else TextFormat.line("A little better")
	if bool(spec["done"]):
		hint = TextFormat.line("Done this year")
	elif not bool(spec["enabled"]):
		hint = TextFormat.line("No time left")
	return {"id": spec["id"], "name": spec["name"], "hint": hint, "off": not bool(spec["enabled"]),
		"label": "%s: %s, %s" % [hobby["name"], spec["name"], hint], "wide": true}


static func _compete(hobby: Dictionary) -> Dictionary:
	var spec: Dictionary = hobby["compete"]
	var option := {"id": spec["id"], "name": spec["name"], "off": not bool(spec["enabled"]),
		"wide": true}
	var hint := String(OptionSheets.odds_hint(int(spec["odds"]))["text"])
	if bool(spec["enabled"]):
		option["odds"] = spec["odds"]
	else:
		hint = TextFormat.line("From skill %d") % Hobbies.COMPETE_SKILL \
				if int(hobby["skill"]) < Hobbies.COMPETE_SKILL else TextFormat.line("Done this year")
		option["hint"] = hint
	option["label"] = "%s: %s, %s" % [hobby["name"], spec["name"], hint]
	return option


# The job a hobby can become, ruled above and below; what's missing when it can't yet.
static func _job_row(pro: Dictionary) -> Button:
	var closed := String(pro["closed"])
	var hint := {"text": closed, "mood": "plain"}
	if closed.is_empty():
		hint = OptionSheets.odds_hint(int(pro["odds"]))
		hint["text"] = TextFormat.line("%s · one try a year") % hint["text"]
	var name := String(pro["label"] if closed.is_empty() else pro["name"])
	var button := UiKit.choice(name, hint, Icons.art_slot(Icons.career(pro["career"]), JOB_ICON,
			JOB_ICON), &"RowButton", JOB_HEIGHT)
	button.name = "GoPro"
	button.accessibility_name = "%s, %s" % [name, hint["text"]]
	button.disabled = not closed.is_empty()
	button.set_meta(ChoiceGrid.WHOLE_ROW, true)
	if button.disabled:
		var content := button.get_node("Margin/Content") as HBoxContainer
		(content.get_node("Chevron") as Control).hide()
		if bool(pro["locked"]):
			content.add_child(Icons.art_slot("lock", 20, 20))
	return button


static func _top(back_to: String, back: Callable, chip: Control) -> HBoxContainer:
	var row := UiKit.hbox(8)
	var link := Button.new()
	link.name = "BackButton"
	link.theme_type_variation = &"TextButton"
	link.text = back_to
	link.icon = Icons.named("back")
	link.add_theme_constant_override("icon_max_width", Palette.px(18))
	link.custom_minimum_size.y = Palette.px(48)
	link.pressed.connect(back)
	row.add_child(link)
	if chip != null:
		chip.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(chip)
	return row


static func _title(icon: String, text: String, lines: Array[Control]) -> HBoxContainer:
	var row := UiKit.hbox(14)
	row.add_child(Icons.art_slot(icon, BIG_ICON, BIG_ICON))
	var words := UiKit.vbox(1)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var name := UiKit.label(text, &"CardTitle", true)
	name.name = "SheetTitle"
	words.add_child(name)
	for line in lines:
		words.add_child(line)
	row.add_child(words)
	return row


static func _fact(what: String, value: String, loss := false) -> VBoxContainer:
	var text := UiKit.label(value, &"Strong", true)
	if loss:
		text.add_theme_color_override("font_color", Palette.stamp)
	var box := UiKit.vbox(0)
	box.add_child(_line())
	var row := UiKit.hbox(12)
	row.custom_minimum_size.y = Palette.px(FACT_HEIGHT)
	var name := UiKit.label(what, &"Caption")
	name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(name)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(text)
	box.add_child(row)
	return box


static func _line() -> ColorRect:
	var line := ColorRect.new()
	line.color = Palette.line
	line.custom_minimum_size.y = 2
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


static func _bar_look(hobby: Dictionary) -> StringName:
	return StringName("StatBar_" + String(BARS.get(hobby["id"], "smarts")))


static func _close() -> Button:
	var button := OptionSheets.not_now()
	button.text = TextFormat.line("Close")
	return button


static func _chip(left: int) -> PanelContainer:
	return FunSheets.left_chip(left, TextFormat.line("%d of %d practices left")
			% [left, Hobbies.MAX_PRACTICE], TextFormat.line("No practices left"))


static func _told(banner: Dictionary) -> Array[Control]:
	var out: Array[Control] = []
	if banner.is_empty():
		return out
	var box := FunSheets.told({"text": banner["text"]})
	if not String(banner["chip"]).is_empty():
		var chip := OptionSheets.pill(banner["icon"], banner["chip"], &"ChipPositive",
				&"ChipPositiveText")
		chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		box.get_child(0).add_child(chip)
	out.append(box)
	return out
