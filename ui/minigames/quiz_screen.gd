class_name QuizScreen
extends PanelContainer
## Plays a quiz from Minigames.setup(): one question at a time, hints rule out wrong answers.
## Header with progress segments, a card with the question and lettered answers, a hint / next bar.
## Emits finished({"score": int}) when the player closes the score page.

signal finished(result: Dictionary)

const ANSWER_MIN_HEIGHT := 48
const BADGE := 28
const KEYS := "ABCD"

var _questions: Array = []
var _hints := 0
var _index := 0
var _score := 0
var _answered := false
var _ruled_out: Array[int] = []

@onready var _title: Label = %Title
@onready var _progress: Label = %Progress
@onready var _segments: HBoxContainer = %Segments
@onready var _hints_left: Label = %HintsLeft
@onready var _score_label: Label = %Score
@onready var _question: Label = %Question
@onready var _answers: VBoxContainer = %Answers
@onready var _answers_margin: Control = %AnswersMargin
@onready var _feedback: Label = %Feedback
@onready var _hint: Button = %HintButton
@onready var _next: Button = %NextButton


func _ready() -> void:
	UiKit.lead_icon(_hint, Icons.art("spark"), 22, false)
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
		_feedback.text = "✓ " + TextFormat.line("Correct!")
		_feedback.theme_type_variation = &"CardGood"
	else:
		var answers: Array = q["answers"]
		_feedback.text = "✕ " + TextFormat.line("Wrong. It was %s.") % answers[correct]
		_feedback.theme_type_variation = &"CardBad"
	_feedback.show()
	var buttons := _answer_buttons()
	for button: Button in buttons:
		button.disabled = true
	_set_look(buttons[correct], &"AnswerRight")
	if index == correct:
		_add_note(buttons[index], "✓ " + TextFormat.line("Your answer"), &"NodeOwnedText")
	else:
		_set_look(buttons[index], &"AnswerWrong")
		_add_note(buttons[index], "✕ " + TextFormat.line("Your answer"), &"Danger")
	_hint.disabled = true
	_next.disabled = false
	_next.text = TextFormat.line("Next question") if _index + 1 < _questions.size() \
			else TextFormat.line("See my score")
	_update_chips()


## Crosses out one wrong answer of the current question, if a hint is left.
func use_hint() -> void:
	if _hints <= 0 or _answered:
		return
	var q: Dictionary = _questions[_index]
	for i in Quiz.wrong_answers(q):
		if i not in _ruled_out:
			_rule_out(i)
			_hints -= 1
			break
	_update_hint()


func _show_question() -> void:
	_answered = false
	_ruled_out.clear()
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


# A letter badge, the answer, and room for a note ("Ruled out", "Your answer").
func _answer_button(i: int, text: String) -> Button:
	var button := Button.new()
	button.name = "Answer%d" % i
	button.accessibility_name = "%s. %s" % [KEYS[i], text]
	button.pressed.connect(answer.bind(i))
	var content := UiKit.card_button(button, &"Answer", ANSWER_MIN_HEIGHT, 12, 6)
	UiKit.fit_height(button, content, ANSWER_MIN_HEIGHT, 6)
	var badge := PanelContainer.new()
	badge.name = "Badge"
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.custom_minimum_size = Vector2.ONE * Palette.px(BADGE)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var letter := UiKit.label(KEYS[i], &"ChipLabel")
	letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_child(letter)
	content.add_child(badge)
	var label := UiKit.label(text, &"RowTitle", true)
	label.name = "Text"
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	content.add_child(label)
	_set_look(button, &"Answer")
	return button


# A wrong answer stays in place, crossed out.
func _rule_out(index: int) -> void:
	_ruled_out.append(index)
	var button := _answer_buttons()[index]
	button.disabled = true
	_set_look(button, &"AnswerOut")
	var label := button.get_node("Margin/Content/Text") as Label
	var crossed := RichTextLabel.new()
	crossed.theme_type_variation = &"CrossedOut"
	crossed.fit_content = true
	crossed.scroll_active = false
	crossed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crossed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	crossed.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	crossed.push_strikethrough()
	crossed.add_text(label.text)
	crossed.pop()
	label.add_sibling(crossed)
	label.hide()
	_add_note(button, TextFormat.line("Ruled out"), &"Caption")


static func _add_note(button: Button, text: String, look: StringName) -> void:
	var note := UiKit.label(text, look)
	note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.get_node("Margin/Content").add_child(note)
	button.accessibility_name += ", " + text


static func _set_look(button: Button, look: StringName) -> void:
	button.theme_type_variation = look
	# Badge colours: [background, letter].
	var colors: Array = {
		&"Answer": [Palette.primary_tint, Palette.accent_text],
		&"AnswerOut": [Palette.primary_tint, Palette.accent_text],
		&"AnswerRight": [Palette.positive, Palette.surface],
		&"AnswerWrong": [Palette.negative, Palette.surface],
	}[look]
	var badge := button.get_node("Margin/Content/Badge") as PanelContainer
	var style := StyleBoxFlat.new()
	style.bg_color = colors[0]
	style.set_corner_radius_all(JournalTheme.PILL)
	badge.add_theme_stylebox_override("panel", style)
	(badge.get_child(0) as Label).add_theme_color_override("font_color", colors[1] as Color)


# Segments: accent for answered, gold for the current question, track colour for the rest.
func _update_segments() -> void:
	for i in _segments.get_child_count():
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(Palette.px(3))
		style.bg_color = Palette.primary if i < _index else Palette.happiness if i == _index \
				else Palette.track
		(_segments.get_child(i) as Panel).add_theme_stylebox_override("panel", style)


func _update_chips() -> void:
	_hints_left.text = TextFormat.line("%d hints left") % _hints if _hints != 1 \
			else TextFormat.line("1 hint left")
	# Out of every question in the exam, not just the ones answered so far.
	_score_label.text = TextFormat.line("Score %d/%d") % [_score, _questions.size()]


func _update_hint() -> void:
	_hint.visible = true
	_hint.disabled = _answered or _hints <= 0 or _ruled_out.size() >= Quiz.ANSWERS - 2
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
	_answers_margin.hide()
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
