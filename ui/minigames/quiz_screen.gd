class_name QuizScreen
extends PanelContainer
## Plays a quiz from Minigames.setup(): one question at a time, hints remove wrong answers.
## Emits finished({"score": int}) when the player closes the score page.

signal finished(result: Dictionary)

const ANSWER_MIN_HEIGHT := 96
const ANSWER_FONT_SIZE := 30

var _questions: Array = []
var _hints := 0
var _index := 0
var _score := 0
var _answered := false

@onready var _title: Label = %Title
@onready var _progress: Label = %Progress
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
	var buttons := _answer_buttons()
	for button: Button in buttons:
		button.disabled = true
	buttons[correct].theme_type_variation = &"AnswerRight"
	if index != correct:
		buttons[index].theme_type_variation = &"AnswerWrong"
	_hint.visible = false
	_next.visible = true
	_next.text = TextFormat.line("Next") if _index + 1 < _questions.size() \
			else TextFormat.line("See my score")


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
	for child in _answers.get_children():
		_answers.remove_child(child)
		child.queue_free()
	var answers: Array = q["answers"]
	for i in answers.size():
		var button := Button.new()
		button.name = "Answer%d" % i
		button.text = answers[i]
		button.theme_type_variation = &"CardButton"
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size.y = ANSWER_MIN_HEIGHT
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.add_theme_font_size_override("font_size", ANSWER_FONT_SIZE)
		button.pressed.connect(answer.bind(i))
		_answers.add_child(button)
	_next.visible = false
	_update_hint()


func _update_hint() -> void:
	var hidden := _answer_buttons().filter(func(b: Button) -> bool: return not b.visible).size()
	_hint.visible = not _answered
	_hint.disabled = _hints <= 0 or hidden >= Quiz.ANSWERS - 2
	_hint.text = TextFormat.line("Hint (%d left)") % _hints


func _on_next() -> void:
	if _index + 1 < _questions.size():
		_index += 1
		_show_question()
	elif _answers.get_child_count() > 0:
		_show_score()
	else:
		finished.emit({"score": _score})


func _show_score() -> void:
	for child in _answers.get_children():
		_answers.remove_child(child)
		child.queue_free()
	_progress.text = ""
	_question.text = TextFormat.line("You got %d out of %d.") % [_score, _questions.size()]
	_feedback.text = ""
	_hint.visible = false
	_next.text = TextFormat.line("Done")


func _answer_buttons() -> Array[Button]:
	var out: Array[Button] = []
	for child in _answers.get_children():
		out.append(child as Button)
	return out
