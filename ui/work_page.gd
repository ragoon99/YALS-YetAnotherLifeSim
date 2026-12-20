class_name WorkPage
extends ScrollContainer
## The School/Work tab: a card for what leads right now (school, job, retirement or prison)
## over open rows of everything to do about it. A part-time job held while in school gets its
## own section under them. Emits work_action_selected.

signal work_action_selected(action_id: String)

## Actions that belong to the job.
const JOB_ACTIONS: Array[String] = ["work_hard", "quit", "retire"]
const FIND_JOB := "find_job"
## Actions shown in red: they end something.
const ENDINGS: Array[String] = ["quit", "drop_out"]
const ICON := 24
const ICON_SLOT := 28
const ACTION_HEIGHT := 48

@onready var _icon: TextureRect = %Icon
@onready var _kicker: Label = %Kicker
@onready var _title: Label = %Title
@onready var _figure: Control = %Figure
@onready var _figure_label: Label = %FigureLabel
@onready var _figure_value: Label = %FigureValue
@onready var _meter: VBoxContainer = %Meter
@onready var _lines: Label = %Lines
@onready var _chips: HFlowContainer = %Chips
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
	if meter >= 0:
		_meter.add_child(UiKit.meter(summary["meter_label"], meter, &"ProgressBar", 5, "%"))
	_meter.visible = meter >= 0
	var notes: Array = summary.get("notes", summary["lines"])
	_lines.text = "\n".join(notes)
	_lines.visible = not notes.is_empty()
	var chips: Array = summary.get("chips", [])
	_show_chips(chips)
	var side_job: Dictionary = summary.get("side_job", {})
	_show_side_job(side_job)
	UiKit.clear(_rows)
	UiKit.clear(_job_rows)
	for a in _in_order(actions, bool(summary.get("school", false))):
		var id := String(a["id"])
		var about_job := id == FIND_JOB or id in JOB_ACTIONS
		var rows := _job_rows if about_job and not side_job.is_empty() else _rows
		rows.add_child(_row(a))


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
