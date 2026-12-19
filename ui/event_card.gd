class_name EventCard
extends PanelContainer
## "This year" on the Life page: an event with its answers, something that just happened, the
## answer already given, or a quiet year. Built once and refilled; it never leaves the page, so
## the layout doesn't jump.

signal choice_pressed(index: int)
signal notice_acknowledged
## The answered event again: what happened.
signal outcome_pressed
signal next_pressed

var _waiting := false
var _top: HBoxContainer
var _text: Label
var _chips: HFlowContainer
var _body: VBoxContainer
var _decoration: Control


func _init() -> void:
	theme_type_variation = &"FocalCard"
	mouse_filter = Control.MOUSE_FILTER_PASS
	var column := UiKit.vbox(8)
	add_child(column)
	_top = UiKit.hbox(10)
	column.add_child(_top)
	_text = UiKit.label("", &"CardText", true)
	_text.name = "EventText"
	column.add_child(_text)
	_chips = HFlowContainer.new()
	_chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chips.add_theme_constant_override("h_separation", Palette.px(6))
	_chips.add_theme_constant_override("v_separation", Palette.px(6))
	column.add_child(_chips)
	_body = UiKit.vbox(5)
	column.add_child(_body)


## True while an answer is needed before the next year.
func needs_answer() -> bool:
	return _waiting


## The answer buttons, in order (empty unless needs_answer()).
func choices() -> Array[Button]:
	var out: Array[Button] = []
	if _waiting:
		for child in _body.get_children():
			out.append(child as Button)
	return out


## event: {"text", "kicker": over the text without a person, "person": LifeCharacter or null,
## "who": "Lena, friend", "closeness", "choices": [{"label", "hint"}], "position", "total"}.
func show_event(event: Dictionary) -> void:
	_fill(event)
	_waiting = true
	var answers: Array = event["choices"]
	for i in answers.size():
		var answer: Dictionary = answers[i]
		var button := UiKit.choice(answer["label"], answer.get("hint", {}),
				UiKit.label("%02d" % (i + 1), &"ChoiceNumber"), &"ChoiceButton", 44)
		button.pressed.connect(choice_pressed.emit.bind(i))
		_body.add_child(button)


## Something that happened without asking: the same event without choices, plus "chips".
func show_notice(event: Dictionary) -> void:
	_fill(event)
	var chips: Array[Dictionary] = event["chips"]
	UiKit.chips(_chips, chips)
	var button := Button.new()
	button.text = TextFormat.line("OK")
	button.custom_minimum_size.y = Palette.px(44)
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.pressed.connect(notice_acknowledged.emit)
	_body.add_child(button)


## The event again with the answer given. choice: "" for a notice. next: what the next one is
## about ("" when the year has nothing more to answer, then ready says so).
func show_done(event: Dictionary, choice: String, next: String, ready: String) -> void:
	_fill(event)
	if choice.is_empty():
		var row := UiKit.hbox(8)
		row.add_child(Icons.line_rect("check", 16, Palette.positive))
		row.add_child(UiKit.label(TextFormat.line("Added to your life log"), &"Caption"))
		_body.add_child(row)
	else:
		var button := Button.new()
		button.mouse_filter = Control.MOUSE_FILTER_PASS
		button.accessibility_name = TextFormat.line("%s · see what happened") % choice
		var content := UiKit.card_button(button, &"DoneButton", 44, 10, 4)
		content.add_child(Icons.line_rect("check", 18, Palette.positive))
		var label := UiKit.label(choice, &"ChoiceText")
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		content.add_child(label)
		content.add_child(UiKit.label(TextFormat.line("See what happened"), &"Small"))
		button.pressed.connect(outcome_pressed.emit)
		_body.add_child(button)
	if next.is_empty():
		_body.add_child(UiKit.label(ready, &"Caption", true))
		return
	var go := Button.new()
	go.theme_type_variation = &"PrimaryButton"
	go.text = TextFormat.line("Next: %s") % next
	go.custom_minimum_size.y = Palette.px(44)
	go.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	go.mouse_filter = Control.MOUSE_FILTER_PASS
	go.pressed.connect(next_pressed.emit)
	_body.add_child(go)


## A calm line instead of an event.
func show_quiet(title: String, note: String) -> void:
	_clear()
	_text.hide()
	_top.add_theme_constant_override("separation", Palette.px(12))
	var moon := Icons.art_rect("moon", 30)
	moon.custom_minimum_size.x = Palette.px(36)
	_top.add_child(moon)
	var column := UiKit.vbox(2)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	column.add_child(UiKit.label(title, &"QuietTitle"))
	column.add_child(UiKit.label(note, &"Caption", true))
	_top.add_child(column)


## The stage's one ornament on the card: "tape" (childhood), "ribbon" (midlife) or "".
func decorate(kind: String) -> void:
	if _decoration != null:
		_decoration.queue_free()
		_decoration = null
	if kind.is_empty():
		return
	_decoration = Ornament.new(kind)
	add_child(_decoration)


func _fill(event: Dictionary) -> void:
	_clear()
	_top.add_theme_constant_override("separation", Palette.px(10))
	var person := event.get("person") as LifeCharacter
	if person == null:
		var kicker := UiKit.section(event["kicker"])
		kicker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		kicker.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_top.add_child(kicker)
	else:
		_top.add_child(Portrait.rect(person, 30))
		_top.add_child(_who(event))
	if int(event["total"]) > 1:
		_top.add_child(_queue(int(event["position"]), int(event["total"])))
	_text.text = event["text"]
	_text.show()


func _who(event: Dictionary) -> VBoxContainer:
	var column := UiKit.vbox(0)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title := UiKit.label(event["who"], &"CardPerson")
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	column.add_child(title)
	var closeness := int(event["closeness"])
	var row := UiKit.hbox(0)
	if closeness >= 70:
		row.add_child(UiKit.label(TextFormat.line("Close"), &"CardNoteGood"))
	elif closeness < 40:
		row.add_child(UiKit.label(TextFormat.line("Distant"), &"CardNoteBad"))
	else:
		row.add_child(UiKit.label(TextFormat.line("Friendly"), &"CardNotePlain"))
	row.add_child(UiKit.label(" · " + TextFormat.line("closeness %d") % closeness, &"CardNote"))
	column.add_child(row)
	return column


# Dots and "1 of 3" when the year has more than one event.
func _queue(position: int, total: int) -> HBoxContainer:
	var row := UiKit.hbox(4)
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for i in total:
		var color := Palette.line
		if i == position - 1:
			color = Palette.primary
		elif i < position - 1:
			color = Palette.muted
		row.add_child(UiKit.dot(color, 6))
	row.add_child(UiKit.label(TextFormat.line("%d of %d") % [position, total], &"CardNotePlain"))
	return row


func _clear() -> void:
	_waiting = false
	UiKit.clear(_top)
	UiKit.clear(_chips)
	_chips.hide()
	UiKit.clear(_body)


# Drawn over the card's top edge; the card lays it out like its content, so it draws outside.
class Ornament:
	extends Control

	const TAPE := Color("#F6B6C1D9")

	var _kind := ""


	func _init(kind: String) -> void:
		_kind = kind
		mouse_filter = Control.MOUSE_FILTER_IGNORE


	func _draw() -> void:
		var right := size.x + Palette.px(12)
		var top := -float(Palette.px(12))
		if _kind == "tape":
			draw_set_transform(Vector2(right - Palette.px(46), top), deg_to_rad(6.0))
			var tape := Vector2(Palette.px(56), Palette.px(18))
			draw_rect(Rect2(-tape / 2.0, tape), TAPE)
			return
		var left := right - Palette.px(38)
		var width := float(Palette.px(16))
		var height := float(Palette.px(34))
		draw_colored_polygon(PackedVector2Array([Vector2(left, top), Vector2(left + width, top),
				Vector2(left + width, top + height), Vector2(left + width / 2.0, top + height * 0.8),
				Vector2(left, top + height)]), Palette.primary)
