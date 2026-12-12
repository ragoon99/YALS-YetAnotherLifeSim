class_name HobbySheet
extends RefCounted
## Builds the hobbies sheet's content from Hobbies.sheet(): your hobbies as cards (level,
## skill bar with the compete mark, rust warning, Practice and Compete) and a grid of new
## hobbies to start. Buttons call on_option with the option id.

## Hobby id -> Palette.tones group for its icon square.
const TONES := {
	"guitar": "crime",
	"piano": "love",
	"painting": "love",
	"writing": "fame",
	"coding": "fun",
	"chess": "fame",
	"soccer": "body",
	"running": "body",
	"photography": "fame",
	"cooking": "crime",
	"acting": "love",
}
const LEVEL_STYLES := {
	"Beginner": [&"LevelBeginner", &"LevelBeginnerText"],
	"Skilled": [&"LevelSkilled", &"LevelSkilledText"],
	"Expert": [&"LevelExpert", &"LevelExpertText"],
}


## Title row ("Hobbies" and the practices-left pill) and the rules under it.
static func header(left: int) -> VBoxContainer:
	var box := UiKit.vbox(8)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title := UiKit.label(TextFormat.line("Hobbies"), &"Heading")
	title.name = "PersonName"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	row.add_child(_left_pill(left))
	box.add_child(row)
	box.add_child(UiKit.label(TextFormat.line(
			"Practice two hobbies a year. Skill fades after two years off; 50 unlocks competing."),
			&"Caption", true))
	return box


## banner: the last action's outcome, shown above the cards ("" for none).
static func build(info: Dictionary, banner: String, on_option: Callable) -> VBoxContainer:
	var body := UiKit.vbox(12)
	if not banner.is_empty():
		var card := PanelContainer.new()
		card.name = "Banner"
		card.theme_type_variation = &"DarkCard"
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(UiKit.label(banner, &"LabelOnDark", true))
		body.add_child(card)
	var owned: Array = info["owned"]
	if not owned.is_empty():
		body.add_child(UiKit.section(TextFormat.line("Your hobbies")))
		for hobby: Dictionary in owned:
			body.add_child(_hobby_card(hobby, on_option))
	var fresh: Array = info["new"]
	if not fresh.is_empty():
		body.add_child(UiKit.section(TextFormat.line("Try something new")))
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", Palette.px(10))
		grid.add_theme_constant_override("v_separation", Palette.px(10))
		for hobby: Dictionary in fresh:
			grid.add_child(_new_tile(hobby, on_option))
		body.add_child(grid)
		if int(info["left"]) <= 0:
			body.add_child(UiKit.label(TextFormat.line(
					"Starting a hobby uses a practice too. Come back next year."), &"Small", true))
	return body


static func _left_pill(left: int) -> PanelContainer:
	var pill := PanelContainer.new()
	pill.theme_type_variation = &"Pill"
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.accessibility_name = TextFormat.line("%d practices left this year") % left
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", Palette.px(6))
	for i in Hobbies.MAX_PRACTICE:
		var dot := Panel.new()
		var box := StyleBoxFlat.new()
		box.bg_color = Palette.primary if i < left else Color(Palette.primary, 0.3)
		box.set_corner_radius_all(Palette.px(4))
		dot.add_theme_stylebox_override("panel", box)
		dot.custom_minimum_size = Vector2.ONE * Palette.px(8)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(dot)
	row.add_child(UiKit.label(TextFormat.line("%d left") % left, &"LinkLabel"))
	pill.add_child(row)
	return pill


static func _hobby_card(hobby: Dictionary, on_option: Callable) -> PanelContainer:
	var card := PanelContainer.new()
	card.theme_type_variation = &"HobbyCard"
	card.mouse_filter = Control.MOUSE_FILTER_PASS  # drags still scroll the sheet
	var box := UiKit.vbox(12)
	card.add_child(box)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", Palette.px(12))
	top.add_child(_icon(String(hobby["id"]), 44, 22))
	var text := UiKit.vbox(2)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var title := HBoxContainer.new()
	title.add_theme_constant_override("separation", Palette.px(8))
	title.add_child(UiKit.label(hobby["name"], &"CardTitle"))
	var style: Array = LEVEL_STYLES.get(hobby["level"], LEVEL_STYLES["Beginner"])
	var badge := PanelContainer.new()
	badge.theme_type_variation = style[0]
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_child(UiKit.label(TextFormat.line(String(hobby["level"])), style[1]))
	title.add_child(badge)
	text.add_child(title)
	text.add_child(UiKit.label(hobby["about"], &"Small", true))
	top.add_child(text)
	box.add_child(top)
	box.add_child(_skill_meter(int(hobby["skill"])))
	if bool(hobby["rusty"]):
		box.add_child(UiKit.label(TextFormat.line("Getting rusty: %d years since you practiced")
				% int(hobby["idle"]), &"Warning", true))
	var actions := GridContainer.new()
	actions.columns = 2
	actions.add_theme_constant_override("h_separation", Palette.px(8))
	actions.add_child(_action(hobby["practice"], &"CardAction", on_option))
	actions.add_child(_action(hobby["compete"], &"CompeteButton", on_option))
	box.add_child(actions)
	return card


# Skill bar with a tick at the compete mark; sage once past it.
static func _skill_meter(skill: int) -> VBoxContainer:
	var look := &"StatBar_high" if skill >= Hobbies.COMPETE_SKILL else &"ProgressBar"
	var meter := UiKit.meter(TextFormat.line("Skill"), skill, look, 8, "/100")
	var bar := meter.get_child(1) as Control
	var tick := ColorRect.new()
	tick.color = Palette.DARK_MUTED
	tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tick.anchor_left = Hobbies.COMPETE_SKILL / 100.0
	tick.anchor_right = tick.anchor_left
	tick.anchor_bottom = 1.0
	tick.offset_right = 2
	tick.offset_top = -Palette.px(3)
	tick.offset_bottom = Palette.px(3)
	bar.add_child(tick)
	return meter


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


static func _new_tile(hobby: Dictionary, on_option: Callable) -> Button:
	var button := Button.new()
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	var content := UiKit.card_button(button, &"ChoiceButton", 60, 10, 10)
	content.add_theme_constant_override("separation", Palette.px(10))
	content.add_child(_icon(String(hobby["hobby"]), 36, 18))
	var text := UiKit.vbox(1)
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.add_child(UiKit.label(hobby["name"], &"Strong"))
	text.add_child(UiKit.label(hobby["price"], &"Small"))
	content.add_child(text)
	button.accessibility_name = "%s, %s" % [hobby["name"], hobby["price"]]
	button.disabled = not bool(hobby["enabled"])
	if button.disabled:
		button.modulate.a = 0.5
	button.pressed.connect(on_option.bind(String(hobby["id"])))
	return button


static func _icon(hobby_id: String, design_size: int, design_icon: int) -> PanelContainer:
	var tone: Array = Palette.tones[TONES.get(hobby_id, "fun")]
	var square := PanelContainer.new()
	square.mouse_filter = Control.MOUSE_FILTER_IGNORE
	square.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var box := StyleBoxFlat.new()
	box.bg_color = tone[0]
	box.set_corner_radius_all(Palette.px(design_size * 0.32))
	square.add_theme_stylebox_override("panel", box)
	square.custom_minimum_size = Vector2.ONE * Palette.px(design_size)
	var image := TextureRect.new()
	image.texture = Icons.named("hobbies/" + hobby_id)
	image.modulate = tone[1]
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size = Vector2.ONE * Palette.px(design_icon)
	image.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	image.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	square.add_child(image)
	return square
