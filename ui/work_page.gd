class_name WorkPage
extends ScrollContainer
## Dark job/school card (title, salary, performance bar, actions), and a light card for a job
## held while still in school. Emits work_action_selected.

signal work_action_selected(action_id: String)

## Actions that belong to the job; with a side job they go in its card instead.
const JOB_ACTIONS: Array[String] = ["work_hard", "quit", "retire"]

@onready var _kicker: Label = %Kicker
@onready var _title: Label = %Title
@onready var _figure: Control = %Figure
@onready var _figure_label: Label = %FigureLabel
@onready var _figure_value: Label = %FigureValue
@onready var _meter: VBoxContainer = %Meter
@onready var _lines: Label = %Lines
@onready var _list: GridContainer = %List
@onready var _job_section: Control = %JobSection
@onready var _job_title: Label = %JobTitle
@onready var _job_pay: Label = %JobPay
@onready var _job_meter: VBoxContainer = %JobMeter
@onready var _job_list: GridContainer = %JobList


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
	var side_job: Dictionary = summary.get("side_job", {})
	var main_actions: Array[Dictionary] = []
	var job_actions: Array[Dictionary] = []
	for a in actions:
		if not side_job.is_empty() and String(a["id"]) in JOB_ACTIONS:
			job_actions.append(a)
		else:
			main_actions.append(a)
	UiKit.clear(_list)
	for i in main_actions.size():
		var variation := &"LightSmallButton" if i == 0 else &"DarkSmallButton"
		_list.add_child(_action_button(main_actions[i], variation))
	_list.visible = not main_actions.is_empty()
	_show_side_job(side_job, job_actions)


func _show_side_job(job: Dictionary, actions: Array[Dictionary]) -> void:
	_job_section.visible = not job.is_empty()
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
