class_name EventCard
extends PanelContainer
## "This year" on the Life page's timeline: an event with its answers, what my answer led to,
## something that just happened, or a quiet year. Built once and refilled; it never leaves the
## page, so the layout doesn't jump.

signal choice_pressed(index: int)
signal notice_acknowledged
signal next_pressed

var _waiting := false
var _done := false
var _told: Array[String] = []
var _question: PanelContainer
var _top: HBoxContainer
var _text: Label
var _margin: MarginContainer
var _body: VBoxContainer


func _init() -> void:
	theme_type_variation = &"EventCard"
	mouse_filter = Control.MOUSE_FILTER_PASS
	var column := UiKit.vbox(0)
	add_child(column)
	_question = PanelContainer.new()
	_question.theme_type_variation = &"QuestionBlock"
	_question.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_question)
	var asked := UiKit.vbox(5)
	_question.add_child(asked)
	_top = UiKit.hbox(8)
	asked.add_child(_top)
	_text = UiKit.label("", &"CardText", true)
	_text.name = "EventText"
	asked.add_child(_text)
	_margin = MarginContainer.new()
	_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_margin)
	_body = UiKit.vbox(8)
	_margin.add_child(_body)


## True while an answer is needed before the next year.
func needs_answer() -> bool:
	return _waiting


## True when the year has nothing more to show here.
func is_year_done() -> bool:
	return _done


## The texts on the card, which the log under it leaves out.
func told() -> Array[String]:
	return _told


## The answer buttons, in order (empty unless needs_answer()).
func choices() -> Array[Button]:
	var out: Array[Button] = []
	if _waiting:
		for child in _body.get_children():
			out.append(child as Button)
	return out


## event: {"text", "kicker": shown without a person ("" for none), "person": LifeCharacter or
## null, "relation": "Close friend", "choices": [{"label", "hint"}], "position", "total"}.
func show_event(event: Dictionary) -> void:
	_fill(event)
	_pad(10, 8, 10)
	_waiting = true
	var answers: Array = event["choices"]
	for i in answers.size():
		var answer: Dictionary = answers[i]
		var button := UiKit.choice(answer["label"], answer.get("hint", {}), null, &"AnswerTile", 48)
		button.pressed.connect(choice_pressed.emit.bind(i))
		_body.add_child(button)


## Something that happened without asking: the same event without choices, plus "chips".
func show_notice(event: Dictionary) -> void:
	_fill(event)
	_pad(16, 12, 14)
	_add_chips(event["chips"])
	var button := _wide_button(TextFormat.line("OK"))
	button.pressed.connect(notice_acknowledged.emit)
	_body.add_child(button)


## What my answer led to, under the event. info: {"event", "choice" ("" for a notice), "text",
## "tag" ("Success!", "Failed" or ""), "good", "chips", "next": more to come this year}.
func show_done(info: Dictionary) -> void:
	_fill(info["event"])
	_pad(16, 10, 14)
	_done = not info["next"]
	if String(info["choice"]).is_empty():
		var row := UiKit.hbox(6)
		row.add_child(Icons.line_rect("check", 16, Palette.positive))
		row.add_child(UiKit.label(TextFormat.line("Added to your life log"), &"Caption"))
		_body.add_child(row)
	else:
		_body.add_child(_chosen(info["choice"], info["tag"], info["good"]))
		_told.append(String(info["text"]))
		_body.add_child(UiKit.label(info["text"], &"CardText", true))
		_add_chips(info["chips"])
	if _done:
		return
	var button := _wide_button("")
	button.accessibility_name = TextFormat.line("Next event")
	var content := UiKit.card_button(button, &"PrimaryButton", 48, 16, 0)
	var label := UiKit.label(TextFormat.line("Next event"), &"OnAccentButton")
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	content.add_child(label)
	content.add_child(Icons.line_rect("arrow_right", 18, Palette.on_accent))
	button.pressed.connect(next_pressed.emit)
	_body.add_child(button)


## A calm line instead of an event.
func show_quiet(title: String, note: String) -> void:
	_clear()
	_question.hide()
	_pad(16, 14, 14)
	_done = true
	var row := UiKit.hbox(12)
	row.add_child(Icons.art_slot("moon", 30, 36))
	var column := UiKit.vbox(2)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	column.add_child(UiKit.label(title, &"QuietTitle", true))
	column.add_child(UiKit.label(note, &"Caption", true))
	row.add_child(column)
	_body.add_child(row)


func _fill(event: Dictionary) -> void:
	_clear()
	_question.show()
	var person := event.get("person") as LifeCharacter
	var who := person.first_name if person != null else String(event.get("kicker", ""))
	if not who.is_empty():
		var title := UiKit.label(who, &"CardPerson")
		_top.add_child(title)
	if person != null:
		var relation := UiKit.label(event["relation"], &"Caption")
		relation.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		relation.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_top.add_child(relation)
	if int(event["total"]) > 1:
		var count := UiKit.label(TextFormat.line("Event %d of %d")
				% [int(event["position"]), int(event["total"])], &"CardCount")
		if not who.is_empty():
			count.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END \
					if person == null else Control.SIZE_SHRINK_END
		_top.add_child(count)
	_top.visible = _top.get_child_count() > 0
	_text.text = event["text"]
	_told.append(String(event["text"]))


# "You chose “Wrestle for it”" with "✓ Success!" or "✕ Failed" at its right for a roll.
func _chosen(choice: String, tag: String, good: bool) -> HBoxContainer:
	var row := UiKit.hbox(12)
	var line := RichTextLabel.new()
	line.theme_type_variation = &"ChosenLine"
	line.fit_content = true
	line.scroll_active = false
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_text(TextFormat.line("You chose") + " ")
	line.push_bold_italics()
	line.push_color(Palette.ink)
	line.add_text("“%s”" % choice)
	line.pop_all()
	row.add_child(line)
	if tag.is_empty():
		return row
	var verdict := UiKit.hbox(4)
	verdict.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	verdict.add_child(Icons.line_rect("check" if good else "close", 18,
			Palette.positive if good else Palette.stamp))
	verdict.add_child(UiKit.label(tag, &"CardGood" if good else &"CardBad"))
	row.add_child(verdict)
	return row


func _add_chips(list: Array[Dictionary]) -> void:
	if list.is_empty():
		return
	var flow := HFlowContainer.new()
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flow.add_theme_constant_override("h_separation", Palette.px(6))
	flow.add_theme_constant_override("v_separation", Palette.px(6))
	UiKit.chips(flow, list)
	_body.add_child(flow)


static func _wide_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = Palette.px(48)
	button.mouse_filter = Control.MOUSE_FILTER_PASS  # drags scroll the page
	return button


# Space around the part under the question, in design px.
func _pad(sides: int, top: int, bottom: int) -> void:
	_margin.add_theme_constant_override("margin_left", Palette.px(sides))
	_margin.add_theme_constant_override("margin_right", Palette.px(sides))
	_margin.add_theme_constant_override("margin_top", Palette.px(top))
	_margin.add_theme_constant_override("margin_bottom", Palette.px(bottom))


func _clear() -> void:
	_waiting = false
	_done = false
	_told = []
	UiKit.clear(_top)
	UiKit.clear(_body)
