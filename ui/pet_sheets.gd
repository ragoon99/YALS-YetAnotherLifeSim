class_name PetSheets
extends RefCounted
## The sheets about my pets, for EventModal.show_sheet: a pet's page, teaching a trick, the pet show,
## one more good year, getting a pet or asking for one, naming it, and what they all cost. PetDesk
## runs them. banner: {"text", "chips"} of what just happened, {} for none.

const FACE := 74
const NEW_FACE := 96
const ROW_ICON := 40
const NAMES_GAP := 8


## view: Pets.view(). back: null on the page itself, else the way back to where it was opened.
static func page(state: GameState, view: Dictionary, banner: Dictionary, back: Array) -> Dictionary:
	var about := HFlowContainer.new()
	about.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for gap: String in ["h_separation", "v_separation"]:
		about.add_theme_constant_override(gap, Palette.px(6))
	var age := UiKit.label(age_line(view), &"Caption")
	age.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	about.add_child(age)
	if view["old"]:
		about.add_child(_chip(TextFormat.line("Old")))
	var chip := _left(view)
	if Settings.text_size > 0:  # no room beside the name
		about.add_child(chip)
		chip = null
	var column := _column(back, null)
	column.add_child(_title(view["art"], view["name"], about, chip))
	column.add_child(UiKit.label(view["habit"], &"Tagline", true))
	var meters := UiKit.hbox(20)
	var bond := int(view["bond"])
	var health := int(view["health"])
	meters.add_child(UiKit.meter(TextFormat.line("Closeness"), bond, PeoplePage.closeness_bar(bond), 5))
	meters.add_child(UiKit.meter(TextFormat.line("Health"), health,
			&"StatBar_low" if view["ill"] else &"StatBar_high", 5))
	column.add_child(meters)
	var known: Array[String] = view["known"]
	if not known.is_empty() or int(view["ribbons"]) > 0:
		column.add_child(_known(TextFormat.line("Knows"), known, int(view["ribbons"])))
	var buttons: Array[Control] = []
	for option: Dictionary in view["cards"]:
		var card := OptionSheets.card(state, option, false)
		(card.get_node("Margin/Content/Chevron") as Control).hide()
		buttons.append(card)
	if Pets.can_rehome(state, view):
		buttons.append(_leave_row(view["name"]))
	var sheet := {"header": column, "body": _told(banner), "buttons": buttons, "grid": true,
			"fade": true, "footer": _close()}
	return sheet


static func age_line(view: Dictionary) -> String:
	var age := int(view["age"])
	var years := TextFormat.line("less than a year old") if age == 0 \
			else TextFormat.line("1 year old") if age == 1 else TextFormat.line("%d years old") % age
	return "%s · %s" % [TextFormat.upper_first(view["kind_name"]), years]


## lessons: Pets.lessons().
static func tricks(view: Dictionary, lessons: Array[Dictionary], back: Array) -> Dictionary:
	var column := _column(back, _left(view))
	column.add_child(_title(view["art"], TextFormat.line("Teach a trick"), _thought(
			TextFormat.line("%s is listening. Or it's the treats.") % view["name"]), null))
	var buttons: Array[Control] = []
	for lesson in lessons:
		var odds := OptionSheets.odds_hint(int(lesson["odds"]))
		var end := UiKit.hbox(8)
		end.add_child(UiKit.label(odds["text"], StringName("Hint" + String(odds["mood"]).capitalize())))
		end.add_child(Icons.line_rect("chevron", 16, Palette.accent_text))
		var button := Button.new()
		button.name = "Trick_" + String(lesson["id"]).get_slice(":", 3)
		button.accessibility_name = "%s, %s, %s" % [lesson["name"], lesson["note"], odds["text"]]
		UiKit.list_row(button, Control.new(), lesson["name"], lesson["note"], end, 56)
		var content := button.get_node("Margin/Content")
		content.get_child(0).free()  # no picture
		button.set_meta(ChoiceGrid.WHOLE_ROW, true)
		buttons.append(button)
	var known: Array[String] = view["known"]
	if not known.is_empty():
		buttons.append(_known(TextFormat.line("Knows already"), known, 0))
	return {"header": column, "body": [] as Array[Control], "buttons": buttons, "fade": true,
			"footer": OptionSheets.not_now()}


## facts: Pets.show_facts().
static func pet_show(view: Dictionary, facts: Dictionary, back: Array) -> Dictionary:
	var odds := OptionSheets.odds_hint(int(facts["odds"]))
	var column := _column(back, null)
	column.add_child(_title(view["art"], TextFormat.line("The pet show"), UiKit.label(odds["text"],
			StringName("Hint" + String(odds["mood"]).capitalize())), Icons.art_slot("medal", 40, 44)))
	var list := UiKit.vbox(0)
	var free := int(facts["cost"]) == 0
	for fact: Array in [
			[TextFormat.line("We show"), TextFormat.line("%d tricks") % int(facts["tricks"])],
			[TextFormat.line("It costs"), TextFormat.line("Free") if free
					else TextFormat.money(facts["cost"])],
			[TextFormat.line("If we win"), TextFormat.line("%s and a ribbon")
					% TextFormat.money(facts["prize"])],
			[TextFormat.line("If we don't"), TextFormat.line("A nice day out")]]:
		list.add_child(HobbySheet.fact(fact[0], fact[1]))
	(list.get_child(2).find_children("*", "Label", true, false)[-1] as Label) \
			.add_theme_color_override("font_color", Palette.positive)
	return {"header": column, "body": [list, UiKit.label(
			TextFormat.line("Every trick and every bit of closeness helps."), &"EventText", true)],
			"buttons": [], "footer": CourseSheets.button_pair(TextFormat.line("Not now"),
			TextFormat.line("Sign us up"))}


## ways: PetMoments.good_year_options().
static func good_year(state: GameState, view: Dictionary, ways: Array[Dictionary],
		banner: Dictionary, back: Array) -> Dictionary:
	var column := _column(back, null)
	# The vet's own words are on the banner.
	column.add_child(_title(view["art"], TextFormat.line("One more good year"), _thought(
			TextFormat.line("The vet said to cherish the time we have left. So we will.")
			if banner.is_empty() else TextFormat.line("So we will.")), null))
	var buttons: Array[Control] = []
	for way in ways:
		var cost := int(way["cost"])
		var note := "%s · %s" % [TextFormat.line("Free") if cost == 0 else TextFormat.money(cost),
				way["note"]]
		var button := Button.new()
		button.accessibility_name = "%s, %s" % [way["name"], note]
		UiKit.list_row(button, Icons.art_slot(way["picture"], 36, 40), way["name"], note,
				Icons.line_rect("chevron", 16, Palette.accent_text))
		if not state.player.can_pay(cost):
			button.accessibility_name += ", " + TextFormat.line("I can't afford it")
			(button.get_node("Margin/Content") as Control).modulate.a = OptionSheets.FADE
		buttons.append(button)
	return {"header": column, "body": _told(banner), "buttons": buttons, "fade": true,
			"footer": OptionSheets.not_now()}


static func new_home(view: Dictionary, back: Array) -> Dictionary:
	var column := _column(back, null)
	column.add_child(_title(view["art"], TextFormat.line("Find %s a new home?") % view["name"],
			_thought(TextFormat.line("%s is looking at me. This can't be undone.") % view["name"]), null))
	return {"header": column, "body": [] as Array[Control], "buttons": [],
			"footer": CourseSheets.button_pair(TextFormat.line("Yes, a good one"),
			TextFormat.line("%s stays") % view["name"])}


## The shelter and the breeder. options: Pets.new_options().
static func get_one(state: GameState, prompt: String, options: Array[Dictionary],
		banner: Dictionary) -> Dictionary:
	var sheet := OptionSheets.build(state, "pets", TextFormat.line("Get a pet"), prompt, "paw", options,
			LifeLook.room(state))
	sheet["body"] = _told(banner)
	return sheet


## options: PetMoments.ask_options().
static func ask(state: GameState, options: Array[Dictionary], banner: Dictionary) -> Dictionary:
	var parents := UiKit.hbox(4)
	for r in state.living(PetMoments.PARENTS):
		parents.add_child(Portrait.rect(r.person, 52))
	var row := UiKit.hbox(12)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_words(TextFormat.line("Ask for a pet"),
			_thought(TextFormat.line("I made a slideshow. It has music."))))
	row.add_child(parents)
	var buttons: Array[Control] = []
	for option in options:
		buttons.append(OptionSheets.card(state, option, false))
	if banner.is_empty():
		var note := UiKit.label(TextFormat.line(
				"I can ask once a year. Being close to them helps, and so do good grades."), &"Small", true)
		note.set_meta(ChoiceGrid.WHOLE_ROW, true)
		buttons.append(note)
	return {"header": row, "body": _told(banner), "buttons": buttons, "grid": true, "fade": true,
			"footer": OptionSheets.not_now() if banner.is_empty() else _close()}


## A new pet needs a name: one of names or my own. told: how it came to me, "" when I know that
## already. on_name: called with the name picked so far, "" for none.
static func name_it(view: Dictionary, names: Array[String], told: String,
		on_name: Callable) -> Dictionary:
	var column := UiKit.vbox(10)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(IconSticker.rect(view["art"], NEW_FACE))
	if not told.is_empty():
		var line := UiKit.label(told, &"SheetText", true)
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(line)
	var ask := UiKit.label(TextFormat.line("What's my new %s called?") % view["kind_name"], &"CardTitle",
			true)
	ask.name = "SheetTitle"
	ask.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(ask)
	var flow := HFlowContainer.new()
	flow.name = "Names"
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for gap: String in ["h_separation", "v_separation"]:
		flow.add_theme_constant_override(gap, Palette.px(NAMES_GAP))
	var hello := PastimeSheets.main_button("")[0] as Button
	hello.name = "Hello"
	var field := PanelContainer.new()
	field.theme_type_variation = &"SearchField"
	var input := LineEdit.new()
	input.name = "OwnName"
	input.theme_type_variation = &"SearchInput"
	input.placeholder_text = TextFormat.line("Or a name of my own")
	input.accessibility_name = input.placeholder_text
	input.max_length = Pets.MAX_NAME
	input.custom_minimum_size.y = Palette.px(48)
	field.add_child(input)
	field.add_child(KeyboardRoom.new(input, 84))
	var chips: Array[Button] = []
	var pick := func(name: String) -> void:
		for chip in chips:
			chip.set_pressed_no_signal(chip.text == name and input.text.is_empty())
		hello.text = TextFormat.line("Hello, %s") % name
		hello.disabled = name.is_empty()
		on_name.call(name)
	for name in names:
		var chip := Button.new()
		chip.theme_type_variation = &"Chip"
		chip.toggle_mode = true
		chip.text = name
		chip.custom_minimum_size.y = Palette.px(48)
		chip.toggled.connect(func(_on: bool) -> void:
			input.text = ""
			input.release_focus()
			pick.call(name))
		chips.append(chip)
		flow.add_child(chip)
	input.text_changed.connect(func(text: String) -> void:
		var own := Pets.clean_name(text)
		pick.call(own if not own.is_empty() else names[0]))
	input.text_submitted.connect(func(_text: String) -> void: input.release_focus())
	pick.call(names[0])
	return {"header": column, "body": [flow, field] as Array[Control], "buttons": [], "footer": hello}


## costs: Pets.costs().
static func costs(list: Dictionary) -> Dictionary:
	var row := UiKit.hbox(12)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title := UiKit.label(TextFormat.line("My pets"), &"CardTitle", true)
	title.name = "SheetTitle"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	var total := UiKit.label(TextFormat.line("%s a year") % TextFormat.money(list["total"]), &"Caption")
	total.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(total)
	var buttons: Array[Control] = []
	for pet: Dictionary in list["pets"]:
		var end := UiKit.hbox(8)
		end.add_child(UiKit.label(TextFormat.money(pet["cost"]), &"Strong"))
		end.add_child(Icons.line_rect("chevron", 16, Palette.accent_text))
		var button := Button.new()
		button.accessibility_name = "%s, %s, %s" % [pet["name"], pet["line"],
				TextFormat.line("%s a year") % TextFormat.money(pet["cost"])]
		UiKit.list_row(button, IconSticker.rect(pet["art"], ROW_ICON), pet["name"], pet["line"], end)
		buttons.append(button)
	return {"header": row, "body": [] as Array[Control], "buttons": buttons, "footer": _close()}


# Parts -------------------------------------------------------------------------------------------

static func _column(back: Array, end: Control) -> VBoxContainer:
	var column := UiKit.vbox(8)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not back.is_empty():
		var row := UiKit.back_row(back[0], back[1], end)
		if end != null:  # a long name makes room for it
			var link := row.get_child(0) as Button
			link.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			link.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			link.alignment = HORIZONTAL_ALIGNMENT_LEFT
			end.size_flags_horizontal = Control.SIZE_SHRINK_END
		column.add_child(row)
	return column


# The pet, a title over a line, and maybe something at the top right.
static func _title(art: String, text: String, line: Control, end: Control) -> HBoxContainer:
	var row := UiKit.hbox(14)
	row.add_child(IconSticker.rect(art, FACE))
	row.add_child(_words(text, line))
	if end != null:
		end.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(end)
	return row


static func _words(text: String, line: Control) -> VBoxContainer:
	var words := UiKit.vbox(2)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var title := UiKit.label(text, &"CardTitle", true)
	title.name = "SheetTitle"
	words.add_child(title)
	words.add_child(line)
	return words


static func _thought(text: String) -> Label:
	return UiKit.label(text, &"Tagline", true)


static func _left(view: Dictionary) -> PanelContainer:
	var left := int(view["left"])
	return FunSheets.left_chip(left, TextFormat.line("1 time left") if int(view["times"]) == 1
			else TextFormat.line("%d of %d times left") % [left, int(view["times"])],
			TextFormat.line("No times left"))


static func _chip(text: String) -> PanelContainer:
	var box := PanelContainer.new()
	box.theme_type_variation = &"Pill"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_child(UiKit.label(text, &"ChipLabel"))
	return box


static func _known(title: String, known: Array[String], ribbons: int) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.name = "Known"
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flow.set_meta(ChoiceGrid.WHOLE_ROW, true)
	for gap: String in ["h_separation", "v_separation"]:
		flow.add_theme_constant_override(gap, Palette.px(6))
	if not known.is_empty():
		var label := UiKit.label(title, &"Caption")
		label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		flow.add_child(label)
	for trick in known:
		flow.add_child(_chip(trick))
	if ribbons > 0:
		flow.add_child(OptionSheets.pill("medal", TextFormat.line("1 ribbon") if ribbons == 1
				else TextFormat.line("%d ribbons") % ribbons, &"ChipGold", &"ChipGoldText"))
	return flow


static func _leave_row(name: String) -> Button:
	var button := UiKit.choice(TextFormat.line("Find %s a new home") % name, {}, null, &"RowButton",
			48, true)
	button.name = "NewHome"
	button.set_meta(ChoiceGrid.WHOLE_ROW, true)
	return button


static func _told(banner: Dictionary) -> Array[Control]:
	var out: Array[Control] = []
	if not banner.is_empty():
		out.append(FunSheets.told(banner))
	return out


static func _close() -> Button:
	var button := OptionSheets.not_now()
	button.text = TextFormat.line("Close")
	return button
