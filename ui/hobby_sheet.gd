class_name HobbySheet
extends RefCounted
## The hobbies sheet from Hobbies.sheet(), for EventModal.show_sheet: a group for each of my
## hobbies (level, skill bar, rust warning, a card to practice and one to compete), then a card for
## every hobby I could start. It stays open after a choice, with what happened on top.

const SKILL_BAR := 5
## The bar colour of each hobby: a StatBar_<key> theme variation.
const BARS := {
	"guitar": "happiness", "piano": "looks", "painting": "looks", "writing": "happiness",
	"coding": "smarts", "chess": "smarts", "soccer": "health", "running": "health",
	"photography": "smarts", "cooking": "looks", "acting": "happiness",
}


## The option of every card, in the order of the sheet's buttons (see OptionSheets.card).
static func options(hobbies: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for hobby: Dictionary in hobbies["owned"]:
		out.append(_practice(hobby))
		out.append(_compete(hobby))
	for hobby: Dictionary in hobbies["new"]:
		out.append({"id": hobby["id"], "name": hobby["name"], "label": hobby["name"],
			"fact": hobby["about"], "cost": hobby["cost"], "off": not bool(hobby["enabled"])})
	return out


## banner: what the last choice did ("" for none). info: see RoomScene.show_room.
static func build(state: GameState, hobbies: Dictionary, banner: String,
		info: Dictionary) -> Dictionary:
	var owned: Array = hobbies["owned"]
	var left := int(hobbies["left"])
	var buttons: Array[Control] = []
	var cards := options(hobbies)
	for i in cards.size():
		if i % 2 == 0 and i / 2 < owned.size():
			buttons.append(_group(owned[i / 2] as Dictionary))
		elif i == owned.size() * 2:
			buttons.append(_new_heading(left))
		buttons.append(OptionSheets.card(state, cards[i], false))
	var line := TextFormat.line("Two a year. Skill fades after two years off.")
	if owned.is_empty():
		line = TextFormat.line("I don't have any hobbies. Scrolling doesn't count, apparently.")
	var sheet := {
		"scene": "hobbies",
		"info": info,
		"header": OptionSheets.header(TextFormat.line("Hobbies"), line, "hobbies", "",
				_chip(left)),
		"body": [] as Array[Control],
		"buttons": buttons,
		"grid": true,
		"fade": true,
	}
	if not banner.is_empty():
		(sheet["body"] as Array[Control]).append(_banner(banner))
	if cards.is_empty():
		buttons.append(OptionSheets.ok())
	else:
		var close := OptionSheets.not_now()
		if not banner.is_empty():
			close.text = TextFormat.line("Done")
		sheet["footer"] = close
	return sheet


# The card has room for the first thing it trains; a screen reader says them all.
static func _practice(hobby: Dictionary) -> Dictionary:
	var spec: Dictionary = hobby["practice"]
	var trained: Array = hobby["trains"]
	var trains := TextFormat.line("Trains %s") % String(trained[0])
	var done := TextFormat.line("Done this year")
	var no_time := TextFormat.line("No time left")
	var hint := trains
	var spoken := TextFormat.line("Trains %s") % ", ".join(trained)
	if bool(spec["done"]):
		hint = done
		spoken = done
	elif not bool(spec["enabled"]):
		hint = no_time
		spoken = no_time
	return {"id": spec["id"], "name": spec["name"], "hint": hint, "off": not bool(spec["enabled"]),
		"label": "%s: %s, %s" % [hobby["name"], spec["name"], spoken],
		"room_for": [trains, done, no_time]}


static func _compete(hobby: Dictionary) -> Dictionary:
	var spec: Dictionary = hobby["compete"]
	var locked := TextFormat.line("From skill %d") % Hobbies.COMPETE_SKILL
	var done := TextFormat.line("Done this year")
	var odds := String(OptionSheets.odds_hint(int(spec["odds"]))["text"])
	var option := {"id": spec["id"], "name": spec["name"], "off": not bool(spec["enabled"]),
		"room_for": [locked, done, odds]}
	var hint := odds
	if bool(spec["enabled"]):
		option["odds"] = spec["odds"]
	else:
		hint = locked if int(hobby["skill"]) < Hobbies.COMPETE_SKILL else done
		option["hint"] = hint
	option["label"] = "%s: %s, %s" % [hobby["name"], spec["name"], hint]
	return option


# "Guitar ... Beginner · skill 34" over its bar.
static func _group(hobby: Dictionary) -> VBoxContainer:
	var skill := int(hobby["skill"])
	var box := UiKit.vbox(4)
	box.add_child(OptionSheets.heading(hobby["name"], TextFormat.line("%s · skill %d") % [
		TextFormat.line(String(hobby["level"])), skill]))
	var id := String(hobby["id"])
	box.add_child(UiKit.bar(skill, StringName("StatBar_" + String(BARS.get(id, "smarts"))),
			SKILL_BAR))
	if bool(hobby["rusty"]):
		box.add_child(UiKit.label(TextFormat.line("Getting rusty: %d years since I practiced")
				% int(hobby["idle"]), &"Warning", true))
	return box


static func _new_heading(left: int) -> VBoxContainer:
	var box := UiKit.vbox(2)
	box.add_child(OptionSheets.heading(TextFormat.line("Try something new"), ""))
	if left <= 0:
		box.add_child(UiKit.label(TextFormat.line(
				"Starting a hobby uses a practice too. Come back next year."), &"Small", true))
	return box


static func _chip(left: int) -> PanelContainer:
	if left <= 0:
		return OptionSheets.pill("clock", TextFormat.line("No practices left"), &"ChipNeutral",
				&"ChipNeutralText")
	return OptionSheets.pill("clock", TextFormat.line("%d of %d practices left")
			% [left, Hobbies.MAX_PRACTICE], &"Pill", &"ChipLabel")


static func _banner(text: String) -> PanelContainer:
	var box := PanelContainer.new()
	box.name = "Banner"
	box.theme_type_variation = &"TintCard"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(UiKit.label(text, &"Body", true))
	return box
