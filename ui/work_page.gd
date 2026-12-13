class_name WorkPage
extends ScrollContainer
## The School/Work tab in two sections. While school leads (school age, or still studying),
## Education comes first: the dark school card with chips (club, title, teacher) and its
## actions, then Career: a part-time job's card and Find a job. Once out of school, Career leads with the job card and Find a
## job, and Education holds university and grad school applications. Emits
## work_action_selected.

signal work_action_selected(action_id: String)

## Actions that belong to the job (on the job card).
const JOB_ACTIONS: Array[String] = ["work_hard", "quit", "retire"]
const FIND_JOB := "find_job"

@onready var _primary_label: Label = %PrimaryLabel
@onready var _kicker: Label = %Kicker
@onready var _title: Label = %Title
@onready var _figure: Control = %Figure
@onready var _figure_label: Label = %FigureLabel
@onready var _figure_value: Label = %FigureValue
@onready var _meter: VBoxContainer = %Meter
@onready var _lines: Label = %Lines
@onready var _chips: HFlowContainer = %Chips
@onready var _list: GridContainer = %List
@onready var _primary_rows: VBoxContainer = %PrimaryRows
@onready var _job_section: Control = %JobSection
@onready var _secondary_label: Label = %SecondaryLabel
@onready var _job_card: Control = %JobCard
@onready var _job_title: Label = %JobTitle
@onready var _job_pay: Label = %JobPay
@onready var _job_meter: VBoxContainer = %JobMeter
@onready var _job_list: GridContainer = %JobList
@onready var _secondary_rows: VBoxContainer = %SecondaryRows


## summary: from Work.summary(); actions: [{"id", "label"}], both from LifeSession.
func show_work(summary: Dictionary, actions: Array[Dictionary]) -> void:
	_title.text = summary["title"]
	_kicker.text = summary.get("kicker", "")
	_kicker.visible = not _kicker.text.is_empty()
	_figure_label.text = summary.get("figure_label", "")
	_figure_value.text = summary.get("figure", "")
	_figure.visible = not _figure_value.text.is_empty()
	UiKit.clear(_meter)
	var meter := int(summary.get("meter", -1))
	if meter >= 0:
		_meter.add_child(UiKit.meter(summary["meter_label"], meter, &"DarkBar", 8, "%", true))
	_meter.visible = meter >= 0
	var notes: Array = summary.get("notes", summary["lines"])
	_lines.text = "\n".join(notes)
	_lines.visible = not notes.is_empty()
	var chips: Array = summary.get("chips", [])
	_show_chips(chips)
	var school := bool(summary.get("school", false))
	var job_actions: Array[Dictionary] = []
	var education: Array[Dictionary] = []
	var find_job: Array[Dictionary] = []
	for a in actions:
		var id := String(a["id"])
		if id == FIND_JOB:
			find_job.append(a)
		elif id in JOB_ACTIONS:
			job_actions.append(a)
		else:
			education.append(a)
	_primary_label.text = TextFormat.line("Education") if school else TextFormat.line("Career")
	_secondary_label.text = TextFormat.line("Career") if school else TextFormat.line("Education")
	_fill_card(education if school else job_actions)
	var none: Array[Dictionary] = []
	_fill_rows(_primary_rows, none if school else find_job, &"")
	var side_job: Dictionary = summary.get("side_job", {}) if school else {}
	_show_side_job(side_job, job_actions)
	if school:
		_fill_rows(_secondary_rows, find_job, &"")
	else:
		_fill_rows(_secondary_rows, education, &"ChoiceButton")
	_job_section.visible = _job_card.visible or _secondary_rows.visible


func _show_side_job(job: Dictionary, actions: Array[Dictionary]) -> void:
	_job_card.visible = not job.is_empty()
	if job.is_empty():
		return
	_job_title.text = job["title"]
	_job_pay.text = job["pay"]
	UiKit.clear(_job_meter)
	_job_meter.add_child(UiKit.meter(TextFormat.line("Performance"), int(job["performance"]),
			&"ProgressBar", 7, "%"))
	UiKit.clear(_job_list)
	for a in actions:
		_job_list.add_child(_action_button(a, &"ChoiceButton"))
	_job_list.visible = not actions.is_empty()


# School card chips (club, title, teacher): dark pills with a muted icon, not buttons.
func _show_chips(chips: Array) -> void:
	UiKit.clear(_chips)
	for chip: Dictionary in chips:
		var pill := Button.new()
		pill.text = String(chip["text"])
		pill.theme_type_variation = &"ChipDark"
		pill.icon = Icons.named(String(chip["icon"]))
		pill.add_theme_constant_override("icon_max_width", Palette.px(14))
		pill.add_theme_color_override("icon_normal_color", Palette.DARK_MUTED)
		pill.custom_minimum_size.y = Palette.px(28)
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.focus_mode = Control.FOCUS_NONE
		_chips.add_child(pill)
	_chips.visible = not chips.is_empty()


func _fill_card(actions: Array[Dictionary]) -> void:
	UiKit.clear(_list)
	for i in actions.size():
		var variation := &"LightSmallButton" if i == 0 else &"DarkSmallButton"
		_list.add_child(_action_button(actions[i], variation))
	_list.visible = not actions.is_empty()


# Full-width rows under a section: Find a job (icon and chevron) or plain choice buttons.
func _fill_rows(rows: VBoxContainer, actions: Array[Dictionary], variation: StringName) -> void:
	UiKit.clear(rows)
	for a in actions:
		if variation.is_empty():
			rows.add_child(_find_job_row(a))
		else:
			var button := _action_button(a, variation)
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			button.custom_minimum_size.y = Palette.px(52)
			rows.add_child(button)
	rows.visible = not actions.is_empty()


func _find_job_row(action: Dictionary) -> Button:
	var button := _action_button(action, &"CardButton")
	button.custom_minimum_size.y = Palette.px(52)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.icon = Icons.named("work")
	button.add_theme_constant_override("icon_max_width", Palette.px(20))
	for key: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color",
			"icon_hover_pressed_color", "icon_focus_color"]:
		button.add_theme_color_override(key, Palette.primary_pressed)
	var chevron := TextureRect.new()
	chevron.texture = Icons.named("chevron")
	chevron.modulate = Palette.muted
	chevron.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	chevron.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	chevron.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chevron.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	var side := Palette.px(18)
	chevron.offset_left = -side - Palette.px(16)
	chevron.offset_right = -Palette.px(16)
	chevron.offset_top = -side / 2.0
	chevron.offset_bottom = side / 2.0
	button.add_child(chevron)
	return button


func _action_button(action: Dictionary, variation: StringName) -> Button:
	var button := Button.new()
	button.mouse_filter = Control.MOUSE_FILTER_PASS  # drags scroll the list
	button.text = action["label"]
	button.theme_type_variation = variation
	button.custom_minimum_size.y = Palette.px(44)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.pressed.connect(work_action_selected.emit.bind(action["id"]))
	return button
