class_name WorkSheets
extends RefCounted
## Builds the sheets of people at work, raises, job offers and their outcomes for
## EventModal.show_sheet.

const FACE := 56
const BIG_FACE := 88
const CHOICE_HEIGHT := 52
const LABEL_WIDTH := 84
## A row of the job offer that is worse, the same or better than my job.
const OFFER_LOOKS: Array[StringName] = [&"CardBad", &"SheetText", &"CardGood"]
const JOB_HEIGHT := 56


## What I can do with someone at work this year, or that it's done. actions: person actions with
## "icon" and "danger".
static func person(state: GameState, r: Relationship, actions: Array[Dictionary],
		history: Array[Dictionary]) -> Dictionary:
	var name := r.person.first_name
	var body: Array[Control] = []
	var saying := Crew.saying(state, r)
	if not saying.is_empty():
		body.append(speech(saying))
	body.append(UiKit.meter(TextFormat.line("Closeness"), r.closeness,
			PeoplePage.closeness_bar(r.closeness), 5))
	var chips := Crew.chips(state, r)
	if Kindness.is_unhappy(r):
		chips.append({"text": TextFormat.line("Unhappy"), "kind": "negative"})
	body.append(_pills(chips))
	var buttons: Array[Button] = []
	if actions.is_empty():
		body.append(_done_row(TextFormat.line("That's it with %s until I turn %d.")
				% [name, state.player.age + 1]))
	else:
		body.append(UiKit.section(TextFormat.line("One thing with %s this year") % name))
		for a in actions:
			buttons.append(UiKit.choice(a["label"], a["hint"],
					Icons.art_slot(String(a["icon"]), 24, 28), &"RowButton", 48, a["danger"]))
	var role := TextFormat.line("My boss · %d") if r.kind == Crew.BOSS \
			else TextFormat.line("Coworker · %d")
	var top := header(Portrait.rect(r.person, FACE, false, _mood(state, r)),
			r.person.full_name(), role % r.person.age)
	top.add_child(PersonStats.block(r.person))
	PersonStats.fit_name(top.find_child("PersonName", true, false) as Label)
	return {
		"header": top,
		"body": body,
		"buttons": buttons,
		"history": history,
		"history_title": TextFormat.line("%s remembers") % name,
	}


## Asking the boss for more money: my odds, why, and how much.
static func raise_talk(state: GameState, boss: Relationship, shares: Array[float]) -> Dictionary:
	var chance := Advancement.raise_chance(state, 0.0)
	var reasons := UiKit.vbox(0)
	for reason in Advancement.raise_reasons(state):
		var good: bool = reason["good"]
		reasons.add_child(rule())
		var row := UiKit.hbox(10)
		row.custom_minimum_size.y = Palette.px(38)
		var text := UiKit.label(reason["text"], &"SheetText", true)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(text)
		var verdict := UiKit.label(TextFormat.line("Helps") if good else TextFormat.line("Hurts"),
				&"CardGood" if good else &"CardBad")
		verdict.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(verdict)
		reasons.add_child(row)
	var percent := roundi(chance * 100)
	var body: Array[Control] = [
		UiKit.meter(TextFormat.line("My chances"), percent, PeoplePage.closeness_bar(percent), 5, "%"),
		reasons,
		UiKit.section(TextFormat.line("How do I ask?")),
	]
	var high := {"text": "+%d%%" % roundi(shares[1] * 100), "mood": "risky"}
	if Advancement.raise_chance(state, shares[1]) < 0.35:
		high = {"text": TextFormat.line("+%d%% · a long shot") % roundi(shares[1] * 100), "mood": "bad"}
	var buttons: Array[Button] = [
		_choice(TextFormat.line("Show my results"),
				{"text": TextFormat.line("+%d%% if they agree") % roundi(shares[0] * 100),
				"mood": "plain"}, "chart"),
		_choice(TextFormat.line("Aim high"), high, "flame"),
		_choice(TextFormat.line("Not this year"),
				{"text": TextFormat.line("Keeps my chance for later"), "mood": "plain"}, "clock"),
	]
	return {
		"header": header(Portrait.rect(boss.person, FACE, false, _mood(state, boss)),
				TextFormat.line("Ask %s for a raise") % boss.person.first_name,
				TextFormat.line("Next chance after this: age %d")
				% (state.player.age + Advancement.RAISE_YEARS)),
		"body": body,
		"buttons": buttons,
		"gap": Palette.px(8),
	}


## The waiting job offer beside my job. labels: what I can answer.
static func offer(state: GameState, labels: Array[String]) -> Dictionary:
	var company := String(state.job.offer["company"])
	var table := UiKit.vbox(0)
	table.add_child(_table_row(["", TextFormat.line("Now"), company], &"SectionLabel",
			&"SectionLabel"))
	for row in Advancement.offer_rows(state):
		table.add_child(rule())
		table.add_child(_table_row(row.slice(0, 3), &"SheetText",
				OFFER_LOOKS[int(row[3]) + 1]))
	var boss := Crew.boss(state)
	var hears := boss.person.first_name if boss != null else TextFormat.line("My boss")
	var hints: Array[Dictionary] = [
		{"text": TextFormat.line("New boss, new coworkers"), "mood": "plain"},
		{"text": TextFormat.line("I can ask %s now, with better odds") % hears, "mood": "good"},
		{"text": TextFormat.line("%s will hear I stayed") % hears, "mood": "plain"},
	]
	var buttons: Array[Button] = []
	for i in labels.size():
		buttons.append(_choice(labels[i], hints[i], Icons.OFFER[i]))
	return {
		"header": header(Icons.art_rect("letter", 48), TextFormat.line("%s wants me") % company,
				TextFormat.line("The offer ends this year")),
		"body": [table],
		"buttons": buttons,
		"gap": Palette.px(8),
	}


## The jobs I can apply for, from Work.options("find_job"): by kind of work, best match first.
static func find_job(caption: String, jobs: Array[Dictionary]) -> Dictionary:
	var buttons: Array[Control] = []
	var kind := ""
	for job in jobs:
		var name := TextFormat.line("From my hobbies") if job.has("skill") \
				else TextFormat.line("Part time") if job["part_time"] else TextFormat.line("Full time")
		if name != kind:
			buttons.append(_job_section(name, not kind.is_empty()))
			kind = name
		buttons.append(_job_row(job))
	return {
		"header": header(Icons.art_rect("search", 40), TextFormat.line("Find a job"), caption),
		"body": [],
		"buttons": buttons,
		"fade": true,
	}


## The last year of a school: the exam or the books, and Cancel. options: from Study.options().
static func final_year(prompt: String, options: Array[Dictionary]) -> Dictionary:
	var buttons: Array[Button] = []
	for option in options:
		var button := UiKit.choice(option["label"], {"text": option["hint"], "mood": option["mood"]},
				null, &"ChoiceButton", 60)
		(button.get_node("Margin/Content/Chevron") as Control).hide()
		buttons.append(button)
	var cancel := Button.new()
	cancel.theme_type_variation = &"TextButton"
	cancel.text = TextFormat.line("Cancel")
	cancel.custom_minimum_size.y = Palette.px(48)
	return {
		"body": [UiKit.label(prompt, &"EventText", true)],
		"buttons": buttons,
		"gap": Palette.px(12),
		"footer": cancel,
	}


static func _job_section(name: String, later: bool) -> MarginContainer:
	var box := MarginContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("margin_top", Palette.px(16 if later else 0))
	box.add_theme_constant_override("margin_bottom", Palette.px(6))
	var row := UiKit.hbox(8)
	var title := UiKit.section(name)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	row.add_child(UiKit.label(TextFormat.line("Pay a year"), &"Caption"))
	box.add_child(row)
	return box


# "Fry Cook" over its stars, and the pay.
static func _job_row(job: Dictionary) -> Button:
	var button := UiKit.choice(job["title"], {"text": Work.stars(job["stars"]), "mood": "star"},
			Icons.art_slot(Icons.career(job["career"]), 28, 32), &"RowButton", JOB_HEIGHT)
	button.accessibility_name = TextFormat.line("%s, %s a year, suits me %d of 5") \
			% [job["title"], job["pay"], job["stars"]]
	var content := button.get_node("Margin/Content") as HBoxContainer
	if job.has("skill"):
		var hobby := "%s · %s" % [job["hobby_name"],
				TextFormat.lower_first(TextFormat.line(Hobbies.level(int(job["skill"]))))]
		button.accessibility_name += ", " + hobby
		var stars := content.get_node("Words").get_child(1) as Label
		stars.autowrap_mode = TextServer.AUTOWRAP_OFF
		var line := UiKit.hbox(8)
		content.get_node("Words").add_child(line)
		stars.reparent(line, false)
		line.add_child(UiKit.label(hobby, &"Caption"))
	var pay := UiKit.label(job["pay"], &"Strong")
	pay.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	content.add_child(pay)
	content.move_child(pay, content.get_node("Chevron").get_index())
	return button


## How a big moment ended: a face, a title and what changed. face: whose, me: it's mine.
static func outcome(face: LifeCharacter, me: bool, result: Dictionary, chips: Array[Dictionary],
		button: String) -> Dictionary:
	var column := UiKit.vbox(10)
	column.add_child(Portrait.rect(face, BIG_FACE, me,
			"happy" if result["success"] else "sad"))
	for part: Array in [[result["title"], &"ChosenTitle"], [result["text"], &"CardText"]]:
		var label := UiKit.label(String(part[0]), part[1], true)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(label)
	var pills := _pills(chips)
	pills.alignment = FlowContainer.ALIGNMENT_CENTER
	var close := Button.new()
	close.theme_type_variation = &"PrimaryButton"
	close.text = button
	close.custom_minimum_size.y = Palette.px(CHOICE_HEIGHT)
	close.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return {"body": [column, pills], "buttons": [close], "result": true}


static func header(lead: Control, title: String, caption: String) -> HBoxContainer:
	var row := UiKit.hbox(14)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lead)
	var text := UiKit.vbox(2)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var name_label := UiKit.label(title, &"StatValue", true)
	name_label.name = "PersonName"
	text.add_child(name_label)
	text.add_child(UiKit.label(caption, &"Caption", true))
	row.add_child(text)
	return row


static func speech(text: String) -> PanelContainer:
	var box := PanelContainer.new()
	box.theme_type_variation = &"Speech"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(UiKit.label(text, &"SheetText", true))
	return box


static func _pills(list: Array[Dictionary]) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flow.add_theme_constant_override("h_separation", Palette.px(8))
	flow.add_theme_constant_override("v_separation", Palette.px(8))
	UiKit.chips(flow, list)
	return flow


static func _done_row(text: String) -> VBoxContainer:
	var box := UiKit.vbox(10)
	box.add_child(rule())
	var row := UiKit.hbox(10)
	row.add_child(Icons.art_rect("moon", 28))
	var label := UiKit.label(text, &"SheetText", true)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(label)
	box.add_child(row)
	box.add_child(rule())
	return box


static func rule() -> ColorRect:
	var line := ColorRect.new()
	line.color = Palette.line
	line.custom_minimum_size.y = 2
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


static func _table_row(cells: Array, now: StringName, then: StringName) -> HBoxContainer:
	var row := UiKit.hbox(8)
	row.custom_minimum_size.y = Palette.px(38)
	var looks: Array[StringName] = [&"Caption", now, then]
	for i in 3:
		var label := UiKit.label(String(cells[i]), looks[i], true)
		label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if i == 0:
			label.custom_minimum_size.x = Palette.px(LABEL_WIDTH)
		else:
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
	return row


static func _choice(text: String, hint: Dictionary, icon: String) -> Button:
	return UiKit.choice(text, hint, Icons.art_slot(icon, 24, 28), &"ChoiceButton", CHOICE_HEIGHT)


static func _mood(state: GameState, r: Relationship) -> String:
	return Portrait.mood_of(String(Crew.mood_line(state, r)["tone"]))
