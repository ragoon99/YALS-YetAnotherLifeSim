class_name QuizScreen
extends PanelContainer
## Plays a quiz from Minigames.setup(): one question at a time, hints remove wrong answers.
## Header with progress segments, lettered answers, a feedback card and a hint / next bar.
## Emits finished({"score": int}) when the player closes the score page.

signal finished(result: Dictionary)

const ANSWER_MIN_HEIGHT := 56
const BADGE := 30
const KEYS := "ABCD"
## Answer badge colours: [background, letter].
const BADGE_COLORS := {
	&"Answer": [Palette.BG, Palette.DARK_SURFACE_ALT],
	&"AnswerRight": [Palette.HEALTH, Palette.SURFACE],
	&"AnswerWrong": [Palette.DANGER, Palette.SURFACE],
}
const SEGMENT_DONE := Palette.HEALTH
const SEGMENT_NOW := Palette.PRIMARY

var _questions: Array = []
var _hints := 0
var _index := 0
var _score := 0
var _answered := false

@onready var _title: Label = %Title
@onready var _progress: Label = %Progress
@onready var _segments: HBoxContainer = %Segments
@onready var _hints_left: Label = %HintsLeft
@onready var _score_label: Label = %Score
@onready var _question: Label = %Question
@onready var _answers: VBoxContainer = %Answers
@onready var _feedback: Label = %Feedback
@onready var _hint: Button = %HintButton
@onready var _next: Button = %NextButton


func _ready() -> void:
	_hint.pressed.connect(use_hint)
	_next.pressed.connect(_on_next)


## data: from Minigames.setup() with kind "quiz". Call after adding to the tree.
func setup(data: Dictionary) -> void:
	_title.text = data.get("title", "")
	_questions = data.get("questions", [])
	_hints = int(data.get("hints", 0))
	_index = 0
	_score = 0
	UiKit.clear(_segments)
	for i in _questions.size():
		var segment := Panel.new()
		segment.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_segments.add_child(segment)
	_show_question()


func answer(index: int) -> void:
	if _answered:
		return
	_answered = true
	var q: Dictionary = _questions[_index]
	var correct := int(q["correct"])
	if index == correct:
		_score += 1
		_feedback.text = TextFormat.line("Correct!")
	else:
		var answers: Array = q["answers"]
		_feedback.text = TextFormat.line("Wrong. It was %s.") % answers[correct]
	_feedback.show()
	var buttons := _answer_buttons()
	for button: Button in buttons:
		button.disabled = true
	_set_look(buttons[correct], &"AnswerRight")
	if index != correct:
		_set_look(buttons[index], &"AnswerWrong")
	_hint.disabled = true
	_next.disabled = false
	_next.text = TextFormat.line("Next question") if _index + 1 < _questions.size() \
			else TextFormat.line("See my score")
	_update_chips()


## Hides one wrong answer of the current question, if a hint is left.
func use_hint() -> void:
	if _hints <= 0 or _answered:
		return
	var q: Dictionary = _questions[_index]
	var buttons := _answer_buttons()
	for i in Quiz.wrong_answers(q):
		if buttons[i].visible:
			buttons[i].visible = false
			_hints -= 1
			break
	_update_hint()


func _show_question() -> void:
	_answered = false
	var q: Dictionary = _questions[_index]
	_progress.text = TextFormat.line("Question %d of %d") % [_index + 1, _questions.size()]
	_question.text = q["q"]
	_feedback.text = ""
	_feedback.hide()
	UiKit.clear(_answers)
	var answers: Array = q["answers"]
	for i in answers.size():
		_answers.add_child(_answer_button(i, answers[i]))
	_next.text = TextFormat.line("Next question")
	_next.disabled = true
	_update_segments()
	_update_chips()
	_update_hint()


# The button's text is the answer; its letter badge sits in the left padding.
func _answer_button(i: int, text: String) -> Button:
	var button := Button.new()
	button.name = "Answer%d" % i
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size.y = Palette.px(ANSWER_MIN_HEIGHT)
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.pressed.connect(answer.bind(i))
	var badge := PanelContainer.new()
	badge.name = "Badge"
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.custom_minimum_size = Vector2.ONE * Palette.px(BADGE)
	badge.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	badge.position = Vector2(Palette.px(14), -Palette.px(BADGE) / 2.0)
	var letter := UiKit.label(KEYS[i], &"BadgeLabel")
	letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_child(letter)
	button.add_child(badge)
	_set_look(button, &"Answer")
	return button


static func _set_look(button: Button, look: StringName) -> void:
	button.theme_type_variation = look
	var colors: Array = BADGE_COLORS[look]
	var badge := button.get_node("Badge") as PanelContainer
	var style := StyleBoxFlat.new()
	style.bg_color = colors[0]
	style.set_corner_radius_all(Palette.px(9))
	badge.add_theme_stylebox_override("panel", style)
	(badge.get_child(0) as Label).add_theme_color_override("font_color", colors[1] as Color)


# Segments: green for answered, sage for the current question, track colour for the rest.
func _update_segments() -> void:
	for i in _segments.get_child_count():
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(Palette.px(3))
		style.bg_color = SEGMENT_DONE if i < _index else SEGMENT_NOW if i == _index \
				else Palette.TRACK
		(_segments.get_child(i) as Panel).add_theme_stylebox_override("panel", style)


func _update_chips() -> void:
	_hints_left.text = TextFormat.line("%d hints left") % _hints if _hints != 1 \
			else TextFormat.line("1 hint left")
	# Out of every question in the exam, not just the ones answered so far.
	_score_label.text = TextFormat.line("Score %d/%d") % [_score, _questions.size()]


func _update_hint() -> void:
	var hidden := _answer_buttons().filter(func(b: Button) -> bool: return not b.visible).size()
	_hint.visible = true
	_hint.disabled = _answered or _hints <= 0 or hidden >= Quiz.ANSWERS - 2
	_update_chips()


func _on_next() -> void:
	if _index + 1 < _questions.size():
		_index += 1
		_show_question()
	elif _answers.get_child_count() > 0:
		_show_score()
	else:
		finished.emit({"score": _score})


func _show_score() -> void:
	UiKit.clear(_answers)
	_progress.text = TextFormat.line("Results")
	_index = _questions.size()
	_update_segments()
	_question.text = TextFormat.line("You got %d out of %d.") % [_score, _questions.size()]
	_feedback.hide()
	_hint.visible = false
	_next.disabled = false
	_next.text = TextFormat.line("Done")


func _answer_buttons() -> Array[Button]:
	var out: Array[Button] = []
	for child in _answers.get_children():
		out.append(child as Button)
	return out
