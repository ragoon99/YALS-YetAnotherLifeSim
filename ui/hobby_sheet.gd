class_name HobbySheet
extends RefCounted
## Builds the hobbies sheet's content from Hobbies.sheet(): your hobbies (skill bar, rust
## warning, Practice, and Compete once skilled enough) and rows of new hobbies to start.
## Buttons call on_option with the option id.

const SKILL_BAR := 6
## The bar colour of each hobby: a StatBar_<key> theme variation.
const BARS := {
	"guitar": "happiness", "piano": "looks", "painting": "looks", "writing": "happiness",
	"coding": "smarts", "chess": "smarts", "soccer": "health", "running": "health",
	"photography": "smarts", "cooking": "looks", "acting": "happiness",
}


## The title and the rules under it.
static func header() -> VBoxContainer:
	var box := UiKit.vbox(4)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title := UiKit.label(TextFormat.line("Hobbies"), &"Heading")
	title.name = "PersonName"
	title.add_theme_color_override("font_color", Palette.ink)
	box.add_child(title)
	box.add_child(UiKit.label(TextFormat.line(
			"Practice two hobbies a year. Skill fades after two years off; 50 unlocks competing."),
			&"Caption", true))
	return box


## banner: the last action's outcome, shown above the cards ("" for none).
static func build(info: Dictionary, banner: String, on_option: Callable) -> VBoxContainer:
	var body := UiKit.vbox(14)
	if not banner.is_empty():
		var card := PanelContainer.new()
		card.name = "Banner"
		card.theme_type_variation = &"Card"
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(UiKit.label(banner, &"Body", true))
		body.add_child(card)
	var owned: Array = info["owned"]
	if not owned.is_empty():
		body.add_child(UiKit.section(TextFormat.line("Your hobbies")))
		for hobby: Dictionary in owned:
			body.add_child(_hobby_block(hobby, on_option))
	var fresh: Array = info["new"]
	if not fresh.is_empty():
		body.add_child(UiKit.section(TextFormat.line("Try something new")))
		var rows := UiKit.vbox(0)
		for hobby: Dictionary in fresh:
			rows.add_child(_new_row(hobby, on_option))
		body.add_child(rows)
		if int(info["left"]) <= 0:
			body.add_child(UiKit.label(TextFormat.line(
					"Starting a hobby uses a practice too. Come back next year."), &"Small", true))
	return body


# An open block: icon, "Guitar ... Skilled · skill 54" over its bar, then the buttons.
static func _hobby_block(hobby: Dictionary, on_option: Callable) -> VBoxContainer:
	var id := String(hobby["id"])
	var skill := int(hobby["skill"])
	var box := UiKit.vbox(10)
	var top := UiKit.hbox(12)
	top.add_child(Icons.hobby_slot(id, 32, 40))
	var text := UiKit.vbox(4)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var title := UiKit.hbox(8)
	var name_label := UiKit.label(hobby["name"], &"RowTitle")
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_child(name_label)
	var level := UiKit.label(TextFormat.line("%s · skill %d") % [
		TextFormat.line(String(hobby["level"])), skill], &"RowTitle")
	level.add_theme_color_override("font_color", Palette.muted)
	title.add_child(level)
	text.add_child(title)
	text.add_child(UiKit.bar(skill, StringName("StatBar_" + String(BARS.get(id, "smarts"))),
			SKILL_BAR))
	if bool(hobby["rusty"]):
		text.add_child(UiKit.label(TextFormat.line("Getting rusty: %d years since you practiced")
				% int(hobby["idle"]), &"Warning", true))
	top.add_child(text)
	box.add_child(top)
	var actions := UiKit.hbox(8)
	actions.add_child(_action(hobby["practice"], &"CardAction", on_option))
	if skill >= Hobbies.COMPETE_SKILL:
		actions.add_child(_action(hobby["compete"], &"CompeteButton", on_option))
	box.add_child(actions)
	return box


static func _action(spec: Dictionary, variation: StringName, on_option: Callable) -> Button:
	var button := Button.new()
	button.theme_type_variation = variation
	button.text = spec["label"]
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size.y = Palette.px(44)
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.disabled = not bool(spec["enabled"])
	button.pressed.connect(on_option.bind(String(spec["id"])))
	return button


static func _new_row(hobby: Dictionary, on_option: Callable) -> Button:
	var button := Button.new()
	UiKit.list_row(button, Icons.hobby_slot(String(hobby["hobby"]), 22, 28), hobby["name"],
			hobby["about"], UiKit.label(hobby["price"], &"StatLabel"))
	button.accessibility_name = "%s, %s" % [hobby["name"], hobby["price"]]
	button.disabled = not bool(hobby["enabled"])
	if button.disabled:
		button.modulate.a = 0.5
	button.pressed.connect(on_option.bind(String(hobby["id"])))
	return button
