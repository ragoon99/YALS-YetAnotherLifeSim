class_name SocialSheets
extends RefCounted
## The social media sheets, for EventModal.show_sheet: my accounts, what to post on an app, the post
## with what people wrote under it, and brand deals. SocialDesk runs them.

const FACE := 54
const ICON := 34
const STRANGER := 30
const PICTURE_HEIGHT := 150
## Strangers have no face, only a colour.
const STRANGERS: Array[Color] = [Color("#D9808F"), Color("#7A5AA6"), Color("#4F9A8B"),
		Color("#C98A3C"), Color("#5B7FC0")]


## options: SocialDesk's, the extras among them.
static func home(state: GameState, options: Array[Dictionary], extras: Array[Dictionary],
		banner: Dictionary) -> Dictionary:
	var social := state.social_data
	var header := UiKit.hbox(14)
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(Portrait.cut(state.player, FACE, true))
	var words := UiKit.vbox(2)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var is_new := state.fame.platforms.is_empty()
	var title := UiKit.label(TextFormat.line("Social media") if is_new
			else "@" + Social.handle(state), &"CardTitle", true)
	title.name = "SheetTitle"
	words.add_child(title)
	words.add_child(UiKit.label(_standing(state), &"Caption", true))
	header.add_child(words)
	var body: Array[Control] = []
	if not banner.is_empty():
		body.append(FunSheets.told(banner))
	var topic := social.trend(state)
	if not topic.is_empty():
		body.append(_topic(topic))
	var buttons: Array[Control] = []
	for option in options:
		if option.has("platform"):
			buttons.append(_app_row(social.get_platform(option["platform"]), option))
		elif option.get("open", "") == SocialDesk.DATING:
			var maybe := GiftSheets.action("heart", TextFormat.line("Maybe"),
					TextFormat.line("The dating app for people who aren't sure"))
			maybe.name = "Dating"
			maybe.set_meta(ChoiceGrid.WHOLE_ROW, true)
			buttons.append(maybe)
	if not extras.is_empty():
		buttons.append(_heading(TextFormat.line("One of these a year")))
	for option in extras:
		option["picture"] = option["icon"]
		var card := OptionSheets.card(state, option, false)
		card.set_meta(ChoiceGrid.WHOLE_ROW, false)
		buttons.append(card)
	if not options.is_empty() and options[-1].get("open", "") == SocialDesk.ACCOUNTS:
		buttons.append(_link(TextFormat.line("Brand deals and my accounts")))
	return {"header": header, "body": body, "buttons": buttons, "grid": true, "fade": true,
			"footer": OptionSheets.not_now()}


# "12,400 followers · Known around town".
static func _standing(state: GameState) -> String:
	var fame := state.fame
	if fame.platforms.is_empty() and fame.followers == 0:
		return state.social_data.prompt(state)
	var known: String = {
		"Nobody": TextFormat.line("Known to my family"),
		"Local": TextFormat.line("Known around town"),
		"Known": TextFormat.line("Known around the country"),
		"Famous": TextFormat.line("Famous"),
		"Superstar": TextFormat.line("Superstar"),
	}[fame.tier()]
	return "%s · %s" % [TextFormat.line("1 follower") if fame.followers == 1
			else TextFormat.line("%s followers") % TextFormat.count(fame.followers), known]


static func _topic(topic: Dictionary) -> PanelContainer:
	var box := PanelContainer.new()
	box.name = "Topic"
	box.theme_type_variation = &"GoldNote"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := UiKit.hbox(10)
	row.add_child(Icons.art_slot("flame", 20, 22))
	var text := UiKit.label(TextFormat.line(String(topic["text"])), &"Gold", true)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	box.add_child(row)
	return box


static func _app_row(platform: Dictionary, option: Dictionary) -> Button:
	var joined := option.has("open")
	var off := bool(option.get("off", false))
	var name := TextFormat.line(String(platform["name"]))
	var note := TextFormat.line("Posted this year") if off \
			else TextFormat.line(String(platform["tagline"]))
	var end: Control = null
	if not joined:
		end = UiKit.label(TextFormat.line("Join"), &"SectionLabel")
	elif not off:
		end = Icons.line_rect("chevron", 16, Palette.accent_text)
	var button := Button.new()
	button.name = "App_" + String(platform["id"])
	button.accessibility_name = "%s, %s" % [name if joined else TextFormat.line("Join %s") % name, note]
	UiKit.list_row(button, Icons.art_slot(platform["id"], ICON, ICON + 4), name, note, end, 56)
	button.set_meta(ChoiceGrid.WHOLE_ROW, true)
	if off:
		button.disabled = true
		(button.get_node("Margin/Content") as Control).modulate.a = 0.55
	return button


static func _heading(text: String) -> Control:
	var space := MarginContainer.new()
	space.add_theme_constant_override("margin_top", Palette.px(8))
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	space.set_meta(ChoiceGrid.WHOLE_ROW, true)
	space.add_child(UiKit.section(text))
	return space


# A line of its own that leads on.
static func _link(text: String) -> Button:
	var button := Button.new()
	button.name = "Accounts"
	button.accessibility_name = text
	var content := UiKit.card_button(button, &"RowButton", 48, 0, 4)
	var label := UiKit.section(text)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	content.add_child(label)
	content.add_child(Icons.line_rect("chevron", 16, Palette.accent_text))
	button.set_meta(ChoiceGrid.WHOLE_ROW, true)
	return button


## lists: Social.ideas_for().
static func ideas(platform: Dictionary, lists: Dictionary, back: Callable) -> Dictionary:
	var header := UiKit.vbox(4)
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(UiKit.back_row(TextFormat.line("Social media"), back, null))
	var title := UiKit.label(TextFormat.line("What goes on %s?")
			% TextFormat.line(String(platform["name"])), &"CardTitle", true)
	title.name = "SheetTitle"
	header.add_child(title)
	header.add_child(UiKit.label(TextFormat.line(String(platform["prompt"])), &"Tagline", true))
	var buttons: Array[Control] = []
	for part: Array in [[TextFormat.line("From my year"), lists["mine"]],
			[TextFormat.line("Any year"), lists["any"]]]:
		if not (part[1] as Array).is_empty():
			buttons.append(_heading(part[0]))
		for idea: Dictionary in part[1]:
			buttons.append(_idea_row(idea))
	return {"header": header, "body": [] as Array[Control], "buttons": buttons, "fade": true,
			"footer": OptionSheets.not_now()}


static func _idea_row(idea: Dictionary) -> Button:
	var hint := OptionSheets.odds_hint(int(idea["odds"]))
	var button := Button.new()
	button.name = "Idea_" + String(idea["id"]).get_slice(":", 3)
	button.accessibility_name = "%s, %s" % [idea["name"], hint["text"]]
	var parts := UiKit.list_row(button, Icons.art_slot(idea["icon"], ICON, ICON + 4), idea["name"],
			hint["text"], Icons.line_rect("chevron", 16, Palette.accent_text), 56)
	var line := parts["sub"] as Label
	line.theme_type_variation = StringName("Hint" + String(hint["mood"]).capitalize())
	if idea["trending"]:
		button.accessibility_name += ", " + TextFormat.line("Trending")
		var row := UiKit.hbox(8)
		var column := line.get_parent()
		column.remove_child(line)
		line.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		row.add_child(line)
		row.add_child(UiKit.label(TextFormat.line("Trending"), &"SectionLabel"))
		column.add_child(row)
	return button


## My latest post (Fame.last_post), and chips for what it did.
static func post(state: GameState, chips: Array[Dictionary]) -> Dictionary:
	var shown := state.fame.last_post
	var under: Array[Control] = []  # scrolls when it doesn't fit
	var written: Array = shown["comments"]
	for i in written.size():
		under.append(_comment(state, written[i], i))
	under.append(FunSheets.pills(chips))
	var done := Button.new()
	done.name = "Done"
	done.text = TextFormat.line("Done")
	done.theme_type_variation = &"PrimaryButton"
	done.custom_minimum_size.y = Palette.px(48)
	return {"header": null, "body": [_card(state, shown)] as Array[Control],
			"buttons": [] as Array[Control], "more": under, "footer": done}


static func _card(state: GameState, shown: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	card.name = "Post"
	card.theme_type_variation = &"PostCard"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var column := UiKit.vbox(0)
	var top := UiKit.hbox(10)
	top.add_child(Portrait.cut(state.player, 28, true))
	var name := UiKit.label(Social.handle(state), &"RowTitle")
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top.add_child(name)
	top.add_child(Icons.art_slot(shown["platform"], 20, 22))
	column.add_child(_padded(top, 8, 0))
	column.add_child(PostPicture.new(state, shown, PICTURE_HEIGHT))
	var foot := UiKit.vbox(6)
	var likes := UiKit.hbox(7)
	likes.add_child(Icons.art_slot("heart", 18, 18))
	var count := UiKit.label(TextFormat.count(shown["likes"]), &"RowTitle")
	count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	likes.add_child(count)
	likes.add_child(UiKit.label(TextFormat.line("%s comments") % TextFormat.count(shown["count"]),
			&"Caption"))
	foot.add_child(likes)
	foot.add_child(UiKit.label(shown["text"], &"Body", true))
	column.add_child(_padded(foot, 8, 10))
	card.add_child(column)
	return card


static func _padded(content: Control, above: int, below: int) -> MarginContainer:
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, Palette.px(14))
	margin.add_theme_constant_override("margin_top", Palette.px(above))
	margin.add_theme_constant_override("margin_bottom", Palette.px(below))
	margin.add_child(content)
	return margin


# Who wrote it in bold, and what, in one text that wraps.
static func _comment(state: GameState, said: Dictionary, index: int) -> HBoxContainer:
	var row := UiKit.hbox(10)
	row.name = "Comment%d" % index
	var r := state.find_relation(int(said["person"]))
	if r != null:
		row.add_child(Portrait.cut(r.person, STRANGER))
	else:
		row.add_child(UiKit.dot(STRANGERS[posmod(hash(said["by"]), STRANGERS.size())], STRANGER))
	var text := RichTextLabel.new()
	text.theme_type_variation = &"ChosenLine"
	text.fit_content = true
	text.scroll_active = false
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.push_bold()
	text.push_color(Palette.ink)
	text.add_text(String(said["by"]))
	text.pop_all()
	text.add_text("  " + String(said["text"]))
	row.add_child(text)
	return row


static func accounts(state: GameState, options: Array[Dictionary], back: Callable) -> Dictionary:
	var header := UiKit.vbox(4)
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(UiKit.back_row(TextFormat.line("Social media"), back, null))
	var title := UiKit.label(TextFormat.line("Brand deals and my accounts"), &"CardTitle", true)
	title.name = "SheetTitle"
	header.add_child(title)
	var income := FameSystem.sponsor_income(state)
	var line := TextFormat.line("Brands call from %s followers on.") \
			% TextFormat.count(Social.SPONSOR_MIN)
	if state.fame.followers >= Social.SPONSOR_MIN:
		line = TextFormat.line("Brand deals bring in %s a year.") % TextFormat.money(income) \
				if income > 0 else TextFormat.line("No brand deals right now.")
	header.add_child(UiKit.label(line, &"Tagline", true))
	var buttons: Array[Control] = []
	for option in options:
		buttons.append(OptionSheets.card(state, option, options.size() == 1))
	return {"header": header, "body": [] as Array[Control], "buttons": buttons,
			"gap": Palette.px(OptionSheets.GAP), "footer": OptionSheets.not_now()}
