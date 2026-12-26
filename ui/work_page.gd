class_name WorkPage
extends ScrollContainer
## The School/Work tab: a card for what leads right now (school, job, retirement or prison)
## over open rows of everything to do about it. A part-time job held while in school gets its
## own section under them. A full-time job also has its workplace, this year's news, the people
## there with their moods, and how I work.

signal work_action_selected(action_id: String)
signal work_style_selected(style: String)
signal person_selected(person_id: int)
signal company_selected(company_id: String)

## Actions that belong to the job.
const JOB_ACTIONS: Array[String] = ["quit", "retire"]
const FIND_JOB := "find_job"
## Actions shown in red: they end something.
const ENDINGS: Array[String] = ["quit", "drop_out"]
const ICON := 24
const ICON_SLOT := 28
const ACTION_HEIGHT := 48
const PERSON_HEIGHT := 56
const PORTRAIT := 40
const BAR_WIDTH := 48
const MASCOT := 38
const STUDY := "study"
const STAMP_FROM := 2.4
const STAMP_SECONDS := 0.19
const GAIN_DELAY := 0.25

@onready var _room: RoomScene = %Room
@onready var _place: WorkplaceScene = %Workplace
@onready var _news: PanelContainer = %News
@onready var _crew: VBoxContainer = %Crew
@onready var _style: VBoxContainer = %Style
@onready var _job_style: VBoxContainer = %JobStyle
@onready var _icon: TextureRect = %Icon
@onready var _kicker: Label = %Kicker
@onready var _title: Label = %Title
@onready var _figure: Control = %Figure
@onready var _figure_label: Label = %FigureLabel
@onready var _figure_value: Label = %FigureValue
@onready var _meter: VBoxContainer = %Meter
@onready var _lines: Label = %Lines
@onready var _chips: HFlowContainer = %Chips
@onready var _employer: VBoxContainer = %Employer
@onready var _rows: VBoxContainer = %Rows
@onready var _job_section: Control = %JobSection
@onready var _job_title: Label = %JobTitle
@onready var _job_pay: Label = %JobPay
@onready var _job_meter: VBoxContainer = %JobMeter
@onready var _job_rows: VBoxContainer = %JobRows


## summary: from Work.summary(); actions: [{"id", "label"}], both from LifeSession.
func show_work(summary: Dictionary, actions: Array[Dictionary]) -> void:
	_title.text = summary["title"]
	_icon.texture = Icons.art(Icons.work_tab(String(summary.get("tab", ""))))
	_kicker.text = summary.get("kicker", "")
	_kicker.visible = not _kicker.text.is_empty()
	_figure_label.text = summary.get("figure_label", "")
	_figure_value.text = summary.get("figure", "")
	_figure.visible = not _figure_value.text.is_empty()
	UiKit.clear(_meter)
	var meter := int(summary.get("meter", -1))
	var study: Dictionary = summary.get("study", {})
	if meter >= 0:
		_meter.add_child(UiKit.meter(summary["meter_label"], meter, &"ProgressBar", 5, "%"))
		if int(study.get("gain", 0)) > 0:
			_show_gain(int(study["gain"]))
	_meter.visible = meter >= 0
	var notes: Array = summary.get("notes", summary["lines"])
	_lines.text = "\n".join(notes)
	_lines.visible = not notes.is_empty()
	var chips: Array = summary.get("chips", [])
	_show_chips(chips)
	var employer: Dictionary = summary.get("employer", {})
	_show_employer(employer)
	var side_job: Dictionary = summary.get("side_job", {})
	_show_side_job(side_job)
	var news: Dictionary = summary.get("news", {})
	_show_news(news)
	var crew: Array = summary.get("crew", [])
	_show_crew(crew)
	var style: Dictionary = summary.get("style", {})
	_show_style(_style, style if side_job.is_empty() else {})
	_show_style(_job_style, {} if side_job.is_empty() else style)
	UiKit.clear(_rows)
	UiKit.clear(_job_rows)
	if not String(study.get("stamp", "")).is_empty():
		_rows.add_child(_studied_row(study))
	for a in _in_order(actions, bool(summary.get("school", false))):
		var id := String(a["id"])
		var about_job := id == FIND_JOB or id in JOB_ACTIONS
		var rows := _job_rows if about_job and not side_job.is_empty() else _rows
		rows.add_child(_row(a))
		if id == STUDY and bool(study.get("final", false)):
			_note_final(rows.get_child(-1) as Button)


## The study row's stamp lands, and the grades grow by what studying brought. Shown as they end up
## with reduce motion on.
func play_study() -> void:
	var stamp := _rows.find_child("InkStamp", true, false) as Control
	if stamp == null:
		return
	if Settings.reduce_motion or not is_inside_tree():
		Haptics.success()
		return
	stamp.modulate.a = 0.0
	stamp.scale = Vector2.ONE * STAMP_FROM
	var turned := stamp.rotation_degrees
	stamp.rotation_degrees = turned - 10.0
	var land := stamp.create_tween().set_parallel()
	land.tween_property(stamp, "scale", Vector2.ONE * 0.9, STAMP_SECONDS)
	land.tween_property(stamp, "rotation_degrees", turned, STAMP_SECONDS)
	land.tween_property(stamp, "modulate:a", 1.0, STAMP_SECONDS)
	land.chain().tween_callback(Haptics.success)
	land.chain().tween_property(stamp, "scale", Vector2.ONE, STAMP_SECONDS * 0.8)
	var gain := _meter.find_child("Gain", true, false) as Label
	var bar := _meter.find_children("*", "ProgressBar", true, false)[0] as ProgressBar
	if gain == null:
		return
	var grades := bar.value
	bar.value = grades - gain.text.to_int()
	bar.create_tween().tween_property(bar, "value", grades, 0.6).set_delay(GAIN_DELAY) \
			.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	gain.modulate.a = 0.0
	var rise := gain.create_tween().set_parallel().set_ease(Tween.EASE_OUT)
	rise.tween_property(gain, "modulate:a", 1.0, 0.3).set_delay(GAIN_DELAY)
	rise.tween_property(gain, "position:y", 0.0, 0.3).from(float(Palette.px(10))) \
			.set_delay(GAIN_DELAY)


## The picture on top: my workplace or class with the people there, the laundry in prison, or my
## own room without any.
## info: see LifeLook.room.
func show_place(state: GameState, info: Dictionary) -> void:
	var place := ""
	var people: Array[Dictionary] = []
	if Crew.works_here(state) and state.job.crew:
		place = state.office_data.place(state.job.career_id)
		people = Crew.rows(state)
	elif LifeLook.for_state(state) == Skins.PRISON:
		place = WorkplaceScene.PRISON
	else:
		people = School.rows(state)
		if not people.is_empty():
			place = WorkplaceScene.SCHOOL
	_room.visible = place.is_empty()
	_place.visible = not place.is_empty()
	if _place.visible:
		_place.show_place(place, info, people)


func _show_news(news: Dictionary) -> void:
	UiKit.clear(_news)
	_news.visible = not news.is_empty()
	if news.is_empty():
		return
	var row := UiKit.hbox(10)
	var person := news["person"] as LifeCharacter
	row.add_child(Portrait.rect(person, PORTRAIT) if person != null
			else Icons.art_slot("news", 28, PORTRAIT))
	var text := UiKit.label(news["text"], &"CardText", true)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(text)
	_news.add_child(row)


# The company on the market I work for: its year, and what that means for me.
func _show_employer(company: Dictionary) -> void:
	UiKit.clear(_employer)
	_employer.visible = not company.is_empty()
	if company.is_empty():
		return
	var button := Button.new()
	button.name = "EmployerRow"
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	var percent := int(company["percent"])
	button.accessibility_name = "%s, %s, %s, %s" % [company["name"], company["owned"],
			company["text"], MarketSheet.spoken(percent, "%d%%" % absi(percent))]
	var content := UiKit.card_button(button, &"RowButton", PERSON_HEIGHT, 0, 6)
	UiKit.fit_height(button, content, PERSON_HEIGHT, 6)
	content.add_child(Icons.company(company["id"], company["mood"], MASCOT))
	content.add_child(_name_and_mood(company["name"], company["owned"], company["text"],
			company["tone"]))
	var change := MarketSheet.percent(percent)
	change.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	content.add_child(change)
	content.add_child(Icons.line_rect("chevron", 16, Palette.accent_text))
	button.pressed.connect(company_selected.emit.bind(String(company["id"])))
	_employer.add_child(button)


func _show_crew(crew: Array) -> void:
	UiKit.clear(_crew)
	_crew.visible = not crew.is_empty()
	if crew.is_empty():
		return
	var title := UiKit.section(TextFormat.line("At work"))
	title.custom_minimum_size.y = Palette.px(24)
	_crew.add_child(title)
	for member: Dictionary in crew:
		_crew.add_child(_person_row(member))


# Portrait, "Timur Coworker" over their mood, how close we are and a chevron.
func _person_row(member: Dictionary) -> Button:
	var button := Button.new()
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.accessibility_name = "%s, %s, %s" % [member["name"], member["role"], member["text"]]
	var content := UiKit.card_button(button, &"RowButton", PERSON_HEIGHT, 0, 6)
	content.add_theme_constant_override("separation", Palette.px(10))
	UiKit.fit_height(button, content, PERSON_HEIGHT, 6)
	content.add_child(Portrait.rect(member["person"] as LifeCharacter, PORTRAIT, false,
			Portrait.mood_of(String(member["tone"]))))
	content.add_child(_name_and_mood(member["name"], member["role"], member["text"],
			member["tone"]))
	var closeness := int(member["closeness"])
	var bar := UiKit.bar(closeness, PeoplePage.closeness_bar(closeness), 5)
	bar.custom_minimum_size.x = Palette.px(BAR_WIDTH)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	content.add_child(bar)
	content.add_child(Icons.line_rect("chevron", 16, Palette.accent_text))
	button.pressed.connect(person_selected.emit.bind(int(member["id"])))
	return button


# "Timur Coworker" over how it's going, in the tone's colour. The small part moves to its own line
# when there's no room beside the name.
static func _name_and_mood(title: String, small: String, text: String, tone: String) -> Control:
	var column := UiKit.vbox(1)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var line := HFlowContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("h_separation", Palette.px(5))
	line.add_child(UiKit.label(title, &"RowTitle"))
	line.add_child(UiKit.label(small, &"Small"))
	column.add_child(line)
	column.add_child(UiKit.label(text, StringName("Hint" + tone.capitalize()), true))
	return column


# style: Work.summary()'s "style", {} hides it.
func _show_style(box: VBoxContainer, style: Dictionary) -> void:
	UiKit.clear(box)
	box.visible = not style.is_empty()
	if style.is_empty():
		return
	box.add_child(UiKit.section(TextFormat.line("How I work")))
	var track := PanelContainer.new()
	track.theme_type_variation = &"SegmentBar"
	var row := UiKit.hbox(4)
	track.add_child(row)
	var group := ButtonGroup.new()
	for option: Array in style["options"]:
		var button := Button.new()
		button.theme_type_variation = &"StyleSegment"
		button.text = option[1]
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = option[0] == style["on"]
		button.custom_minimum_size.y = Palette.px(ACTION_HEIGHT)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.mouse_filter = Control.MOUSE_FILTER_PASS
		button.pressed.connect(work_style_selected.emit.bind(String(option[0])))
		row.add_child(button)
	box.add_child(track)
	var look := "Hint" + String(style["mood"]).capitalize()
	box.add_child(UiKit.label(style["note"], StringName(look), true))


# School actions lead while school does; otherwise Find a job and the job's actions do.
func _in_order(actions: Array[Dictionary], school: bool) -> Array[Dictionary]:
	var find_job: Array[Dictionary] = []
	var job: Array[Dictionary] = []
	var education: Array[Dictionary] = []
	for a in actions:
		var id := String(a["id"])
		if id == FIND_JOB:
			find_job.append(a)
		elif id in JOB_ACTIONS:
			job.append(a)
		else:
			education.append(a)
	return education + job + find_job if school else find_job + job + education


func _show_side_job(job: Dictionary) -> void:
	_job_section.visible = not job.is_empty()
	if job.is_empty():
		return
	_job_title.text = job["title"]
	_job_pay.text = job["pay"]
	UiKit.clear(_job_meter)
	_job_meter.add_child(UiKit.meter(TextFormat.line("Performance"), int(job["performance"]),
			&"ProgressBar", 5, "%"))


# School card chips: club and teacher tinted, a title in gold.
func _show_chips(chips: Array) -> void:
	UiKit.clear(_chips)
	for chip: Dictionary in chips:
		var gold := String(chip["icon"]) == "star"
		var pill := PanelContainer.new()
		pill.theme_type_variation = &"GoldPill" if gold else &"Pill"
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.add_child(UiKit.label(String(chip["text"]), &"GoldChip" if gold else &"ChipLabel"))
		_chips.add_child(pill)
	_chips.visible = not chips.is_empty()


# "+4" beside the grades: what studying brought this year.
func _show_gain(gain: int) -> void:
	var row := _meter.get_child(0).get_child(0) as HBoxContainer
	row.add_theme_constant_override("separation", Palette.px(8))
	var label := UiKit.label("+%d" % gain, &"NodeOwnedText")
	label.name = "Gain"
	row.add_child(label)
	row.move_child(label, 1)


# "Study harder" once it's done: in the same place and as tall, stamped.
func _studied_row(study: Dictionary) -> Button:
	var button := Button.new()
	button.name = "StudiedRow"
	var title := TextFormat.line("Study harder")
	button.accessibility_name = "%s, %s" % [title, study["stamp"]]
	var parts := UiKit.list_row(button, Icons.art_slot(Icons.WORK[STUDY], ICON, ICON_SLOT), title, "",
			CourseSheets.stamp(study["stamp"]), ACTION_HEIGHT)
	(parts["title"] as Label).theme_type_variation = &"ChoiceText"
	button.disabled = true
	return button


# "Final exam" before the chevron of the study row.
func _note_final(button: Button) -> void:
	var text := TextFormat.line("Final exam")
	button.accessibility_name += ", " + text
	var content := button.get_node("Margin/Content") as HBoxContainer
	var note := UiKit.label(text, &"Gold")
	note.name = "FinalExam"
	note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	content.add_child(note)
	content.move_child(note, content.get_child_count() - 2)


func _row(action: Dictionary) -> Button:
	var id := String(action["id"])
	var button := Button.new()
	button.accessibility_name = action["label"]  # the visible name is a child label
	var parts := UiKit.list_row(button, Icons.art_slot(Icons.WORK.get(id, Icons.ART_FALLBACK),
			ICON, ICON_SLOT), action["label"], "",
			Icons.line_rect("chevron", 16, Palette.accent_text), ACTION_HEIGHT)
	(parts["title"] as Label).theme_type_variation = &"ChoiceTextDanger" if id in ENDINGS \
			else &"ChoiceText"
	button.pressed.connect(work_action_selected.emit.bind(id))
	return button
