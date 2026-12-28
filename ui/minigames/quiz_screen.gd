class_name QuizScreen
extends PanelContainer
## Plays an exam from Minigames.setup(): one question at a time on a sheet of paper. A right answer
## moves on by itself, a wrong one waits; hints rule out wrong answers. The final exam ends with a
## report card and can be left. Emits finished({"score": int}), or finished({"left": true}).

signal finished(result: Dictionary)

const SLIDE := 28
const SLIDE_SECONDS := 0.28
const UNDER_TILT := 0.7
const MODAL := preload("res://ui/event_modal.tscn")

var _questions: Array = []
var _reports: Array = []
var _name := ""
var _hints := 0
var _hints_at_start := 0
var _index := 0
var _score := 0
var _answered := false
var _ruled_out: Array[int] = []
var _paper: ExamPaper
var _card: ReportCard
var _confetti: FallingConfetti
var _leave_sheet: EventModal

@onready var _title: Label = %Title
@onready var _progress: Label = %Progress
@onready var _segments: HBoxContainer = %Segments
@onready var _leave: Button = %LeaveButton
@onready var _scroll: ScrollContainer = $VBox/Scroll
@onready var _stack: MarginContainer = %Stack
@onready var _feedback: Label = %Feedback
@onready var _hint: Button = %HintButton
@onready var _next: Button = %NextButton
@onready var _bottom: Control = $VBox/BottomBar
@onready var _timer: Timer = %WaitTimer


func _ready() -> void:
	UiKit.lead_icon(_hint, Icons.art("spark"), 22, false)
	_hint.pressed.connect(use_hint)
	_next.pressed.connect(_on_next)
	_leave.pressed.connect(ask_to_leave)
	_timer.timeout.connect(_on_next)
	_stack.draw.connect(_draw_under)


## data: from Minigames.setup() with kind "quiz". Call after adding to the tree.
func setup(data: Dictionary) -> void:
	_title.text = data.get("title", "")
	_questions = data.get("questions", [])
	_reports = data.get("reports", [])
	_name = data.get("name", "")
	_hints = int(data.get("hints", 0))
	_hints_at_start = _hints
	_leave.text = TextFormat.line("Leave")
	_leave.visible = bool(data.get("leave", false))
	_hint.visible = _hints > 0
	_index = 0
	_score = 0
	UiKit.clear(_segments)
	for i in _questions.size():
		var segment := Panel.new()
		segment.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_segments.add_child(segment)
	_show_question()


func answer(index: int) -> void:
	if _answered or index in _ruled_out:
		return
	_answered = true
	var correct := int((_questions[_index] as Dictionary)["correct"])
	var right := index == correct
	_score += int(right)
	_paper.mark_answer(index, correct, _score)
	if right:
		Haptics.success()
		_say(TextFormat.line("Correct! On to the next one…") if not _is_last()
				else TextFormat.line("Correct! That was the last one."), &"CardGood")
		_timer.start()
	else:
		Haptics.fail()
		_say(TextFormat.line("Not quite. It was %s.") % _paper.named(correct), &"RowTitleDanger")
	_next.disabled = false
	_update_hint()


## Strikes out one wrong answer of the current question, if a hint is left.
func use_hint() -> void:
	if _hints <= 0 or _answered:
		return
	for i in Quiz.wrong_answers(_questions[_index]):
		if i not in _ruled_out:
			_ruled_out.append(i)
			_paper.rule_out(i)
			_hints -= 1
			break
	_update_hint()


## Android back: closes the question about leaving, or asks it. The report card just closes; an
## entrance exam must be finished.
func go_back() -> void:
	if _is_asking():
		_stay()
	elif _card != null:
		_on_next()
	elif _leave.visible:
		ask_to_leave()


func ask_to_leave() -> void:
	_timer.stop()
	if _leave_sheet == null:
		_leave_sheet = MODAL.instantiate()
		add_child(_leave_sheet)
		_leave_sheet.choice_selected.connect(_on_leave_choice)
		_leave_sheet.outside_pressed.connect(_stay)
	var text := UiKit.label(TextFormat.line("Leave the exam? It counts as hitting the books, "
			+ "and my answers go in the bin."), &"EventText", true)
	_leave_sheet.show_sheet({"body": [text], "footer": CourseSheets.button_pair(
			TextFormat.line("Leave"), TextFormat.line("Keep going"))})


func _on_leave_choice(index: int) -> void:
	if index == 0:
		finished.emit({"left": true})
	else:
		_stay()


func _stay() -> void:
	_leave_sheet.hide()
	if _answered and _card == null \
			and _feedback.theme_type_variation == &"CardGood":
		_timer.start()  # it was about to move on


func _is_asking() -> bool:
	return _leave_sheet != null and _leave_sheet.visible


func _is_last() -> bool:
	return _index + 1 >= _questions.size()


func _show_question() -> void:
	_answered = false
	_ruled_out.clear()
	_progress.text = TextFormat.line("Question %d of %d") % [_index + 1, _questions.size()]
	UiKit.clear(_stack)
	_paper = ExamPaper.new(_questions[_index], _name, _questions.size())
	_paper.answered.connect(answer)
	_stack.add_child(_paper)
	if _index > 0:
		_paper.show_mark(_score, false)
	_scroll.scroll_vertical = 0
	_say(TextFormat.line("Take your time. Nobody is counting. Well, I am."), &"ExamNote")
	_next.text = TextFormat.line("Next question")
	if _is_last():
		_next.text = TextFormat.line("See my score") if not _reports.is_empty() \
				else TextFormat.line("Hand it in")
	_next.disabled = true
	_update_segments()
	_update_hint()
	if _index > 0:
		_slide_in(_paper)
	_cross_out()


# Photographic Memory: one wrong answer is crossed out already.
func _cross_out() -> void:
	var crossed := int((_questions[_index] as Dictionary).get("crossed", -1))
	if crossed < 0:
		return
	_ruled_out.append(crossed)
	await get_tree().process_frame  # the line goes through the words, which need a place first
	if is_instance_valid(_paper) and not _answered:
		_paper.rule_out(crossed)


# The next sheet comes in from the right.
func _slide_in(paper: Control) -> void:
	if Settings.reduce_motion or not is_inside_tree():
		return
	paper.modulate.a = 0.0
	await get_tree().process_frame
	if not is_instance_valid(paper) or not paper.is_inside_tree():
		return
	var tween := paper.create_tween().set_parallel().set_ease(Tween.EASE_OUT) \
			.set_trans(Tween.TRANS_QUAD)
	tween.tween_property(paper, "position:x", 0.0, SLIDE_SECONDS).from(float(Palette.px(SLIDE)))
	tween.tween_property(paper, "rotation_degrees", 0.0, SLIDE_SECONDS).from(1.5)
	tween.tween_property(paper, "modulate:a", 1.0, SLIDE_SECONDS)


# The rest of the exam's pages, peeking out under the current one.
func _draw_under() -> void:
	if _card != null:
		return
	var box := _stack.get_theme_stylebox("panel", "ExamUnder")
	var middle := _stack.size / 2.0
	_stack.draw_set_transform(middle + Vector2(Palette.px(1), Palette.px(4)),
			deg_to_rad(UNDER_TILT))
	_stack.draw_style_box(box, Rect2(-middle, _stack.size))
	_stack.draw_set_transform(Vector2.ZERO)


func _say(text: String, look: StringName) -> void:
	_feedback.text = text
	_feedback.theme_type_variation = look


# Segments: accent for answered, gold for the current question, track colour for the rest.
func _update_segments() -> void:
	for i in _segments.get_child_count():
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(Palette.px(3))
		style.bg_color = Palette.primary if i < _index else Palette.happiness if i == _index \
				else Palette.track
		(_segments.get_child(i) as Panel).add_theme_stylebox_override("panel", style)


func _update_hint() -> void:
	_hint.disabled = _answered or _hints <= 0 or _ruled_out.size() >= Quiz.ANSWERS - 2
	if _hints_at_start == 1:
		_hint.text = TextFormat.line("Use my hint") if _hints > 0 else TextFormat.line("Hint used")
	else:
		_hint.text = TextFormat.line("Use a hint (%d)") % _hints if _hints > 0 \
				else TextFormat.line("Hints used")


func _on_next() -> void:
	_timer.stop()
	if _card != null or (_is_last() and _reports.is_empty()):
		finished.emit({"score": _score})
	elif _is_last():
		_show_report()
	else:
		_index += 1
		_show_question()


func _show_report() -> void:
	_progress.text = TextFormat.line("My report card")
	_leave.hide()
	_hint.hide()
	_index = _questions.size()
	_update_segments()
	UiKit.clear(_stack)
	_card = ReportCard.new(_reports[_score])
	_stack.add_child(_card)
	_stack.queue_redraw()
	_feedback.hide()
	_scroll.scroll_vertical = 0
	_next.disabled = false
	_next.text = TextFormat.line("Back to school")
	_card.play()
	if _score >= _questions.size():
		_celebrate()


func _celebrate() -> void:
	_confetti = FallingConfetti.new()
	add_child(_confetti)
	await get_tree().process_frame
	await get_tree().process_frame  # the wrapped lines of the card need a second layout
	if not is_instance_valid(_confetti) or not is_inside_tree():
		return
	var origin := _confetti.get_global_rect().position
	var bottom := _bottom.get_global_rect().position.y - origin.y
	var under := _card.get_global_rect().end.y - origin.y + Palette.px(24)
	_confetti.burst(_card.mark_center() - origin, minf(under, bottom - Palette.px(60)), bottom)
