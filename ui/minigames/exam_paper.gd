class_name ExamPaper
extends PanelContainer
## One question of an exam on a sheet of paper: my name and the running mark on top, the question,
## and the answers as ruled rows with a letter each. mark_answer() corrects it with a pen: a tick
## or a cross in the margin and rings round the letters. rule_out() strikes an answer through.

signal answered(index: int)

const KEYS := "ABCD"
## Design px: the red margin line, where the writing starts, and the parts of a row.
const MARGIN_LINE := 46
const TEXT_LEFT := 60
const ROW_HEIGHT := 56
const HEAD_HEIGHT := 62
const QUESTION_HEIGHT := 72
const BADGE := 28
const PEN := 44
const MARK := Vector2(74, 50)

var _rows: Array[Button] = []
var _mark: Control
var _total := 0


func _init(question: Dictionary, my_name: String, total: int) -> void:
	name = "ExamPaper"
	_total = total
	theme_type_variation = &"ExamSheet"
	var column := UiKit.vbox(0)
	add_child(column)
	column.add_child(_head(my_name))
	var text := UiKit.label(question["q"], &"ExamQuestion", true)
	text.name = "Question"
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.custom_minimum_size.y = Palette.px(QUESTION_HEIGHT - 16)
	column.add_child(_pad(text, 16, 4, 12))
	var answers: Array = question["answers"]
	for i in answers.size():
		var row := _row(i, answers[i])
		_rows.append(row)
		column.add_child(row)


func _draw() -> void:
	var x := float(Palette.px(MARGIN_LINE))
	draw_rect(Rect2(x, 1, 2, size.y - 2), margin_color())


## The red of the teacher's pen.
static func red() -> Color:
	return Palette.negative if Palette.dark else Color("#B02A2A")


static func margin_color() -> Color:
	return Palette.negative.darkened(0.45) if Palette.dark else Color("#E3A6A0")


func rows() -> Array[Button]:
	return _rows


## The answer's text, for the feedback line ("C: Wind").
func named(index: int) -> String:
	return "%s: %s" % [KEYS[index], (_rows[index].get_node("Margin/Content/Text") as Label).text]


## Marks my pick and locks the sheet. score: right answers so far.
func mark_answer(pick: int, correct: int, score: int) -> void:
	for row in _rows:
		row.disabled = true
	var right := pick == correct
	_ring(pick, Palette.accent_text)
	_in_margin(pick, PenMark.TICK if right else PenMark.CROSS, Palette.positive if right else red())
	_say(pick, TextFormat.line("my answer, right") if right
			else TextFormat.line("my answer, wrong"))
	if not right:
		_ring(correct, Palette.positive)
		_say(correct, TextFormat.line("the right one"))
	show_mark(score, true)


## A pencil line through a wrong answer.
func rule_out(index: int) -> void:
	var row := _rows[index]
	row.disabled = true
	var label := row.get_node("Margin/Content/Text") as Label
	label.theme_type_variation = &"ExamRuledOut"
	_say(index, TextFormat.line("ruled out"))
	var line := PenMark.new(PenMark.LINE, Palette.muted, 2)
	label.add_child(line)
	# Through the words themselves, not the whole width of the row.
	var words := minf(label.get_theme_font("font").get_string_size(label.text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x, label.size.x)
	line.position = Vector2(-Palette.px(4), label.size.y / 2.0 - Palette.px(4))
	line.size = Vector2(words + Palette.px(8), Palette.px(10))
	line.write()


## "1/3" in a red ring at the top right. Its place is kept free until the first answer.
func show_mark(score: int, animate: bool) -> void:
	UiKit.clear(_mark)
	fill_mark(_mark, score, _total, &"PenMarkSmall", animate)
	if animate and not Settings.reduce_motion:
		_mark.pivot_offset = _mark.custom_minimum_size / 2.0
		var tween := _mark.create_tween()
		tween.tween_property(_mark, "scale", Vector2.ONE * 1.2, 0.16)
		tween.tween_property(_mark, "scale", Vector2.ONE, 0.24)


## The ringed mark, also used by the report card.
static func fill_mark(box: Control, score: int, total: int, look: StringName,
		animate: bool) -> void:
	var text := UiKit.label("%d/%d" % [score, total], look)
	text.name = "Score"
	text.accessibility_name = TextFormat.line("Mark: %d out of %d") % [score, total]
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.add_child(text)
	var ring := PenMark.new(PenMark.RING, red(), 2)
	ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.add_child(ring)
	if animate:
		ring.write()


func _head(my_name: String) -> MarginContainer:
	var row := UiKit.hbox(8)
	row.custom_minimum_size.y = Palette.px(HEAD_HEIGHT)
	var title := UiKit.label(TextFormat.line("Name"), &"Caption")
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(title)
	var written := UiKit.label(my_name, &"PenName")
	written.name = "MyName"
	written.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	written.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	written.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(written)
	_mark = Control.new()
	_mark.name = "Mark"
	_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mark.custom_minimum_size = MARK * Palette.SCALE
	_mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_mark)
	return _pad(row, 10, 0, 0)


# The letter and the answer; the margin on the left stays free for the pen.
func _row(index: int, text: String) -> Button:
	var button := Button.new()
	button.name = "Answer%d" % index
	button.accessibility_name = "%s. %s" % [KEYS[index], text]
	button.mouse_filter = Control.MOUSE_FILTER_PASS  # drags scroll the sheet
	button.pressed.connect(answered.emit.bind(index))
	var content := UiKit.card_button(button, &"ExamRow", ROW_HEIGHT, 14, 6)
	(button.get_node("Margin") as MarginContainer).add_theme_constant_override("margin_left",
			Palette.px(TEXT_LEFT))
	content.add_theme_constant_override("separation", Palette.px(14))
	UiKit.fit_height(button, content, ROW_HEIGHT, 6)
	var badge := PanelContainer.new()
	badge.name = "Badge"
	badge.theme_type_variation = &"ExamLetter"
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.custom_minimum_size = Vector2.ONE * Palette.px(BADGE)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var letter := UiKit.label(KEYS[index], &"StatLabel")
	letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_child(letter)
	content.add_child(badge)
	var label := UiKit.label(text, &"RowTitle", true)
	label.name = "Text"
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	content.add_child(label)
	return button


func _say(index: int, words: String) -> void:
	_rows[index].accessibility_name += ", " + words


func _ring(index: int, color: Color) -> void:
	var badge := _rows[index].get_node("Margin/Content/Badge") as Control
	var ring := PenMark.new(PenMark.RING, color, 2.2)
	# A container would resize it, so it hangs on the letter's label.
	(badge.get_child(0) as Control).add_child(ring)
	_place(ring, Control.PRESET_CENTER, Vector2.ZERO, BADGE + 14)
	ring.write()


func _in_margin(index: int, shape: String, color: Color) -> void:
	var pen := PenMark.new(shape, color, 4.5)
	_rows[index].add_child(pen)
	_place(pen, Control.PRESET_CENTER_LEFT, Vector2(1 + PEN / 2.0, -1), PEN)
	pen.write()


# A square of design_side around a spot of its parent, wherever the layout puts that.
static func _place(mark: Control, spot: Control.LayoutPreset, offset: Vector2,
		design_side: int) -> void:
	mark.set_anchors_preset(spot)
	var half := design_side / 2.0
	mark.offset_left = (offset.x - half) * Palette.SCALE
	mark.offset_right = (offset.x + half) * Palette.SCALE
	mark.offset_top = (offset.y - half) * Palette.SCALE
	mark.offset_bottom = (offset.y + half) * Palette.SCALE


static func _pad(content: Control, right: int, top: int, bottom: int) -> MarginContainer:
	var box := MarginContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("margin_left", Palette.px(TEXT_LEFT))
	box.add_theme_constant_override("margin_right", Palette.px(right))
	box.add_theme_constant_override("margin_top", Palette.px(top))
	box.add_theme_constant_override("margin_bottom", Palette.px(bottom))
	box.add_child(content)
	return box
