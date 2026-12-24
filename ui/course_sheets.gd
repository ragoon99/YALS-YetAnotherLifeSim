class_name CourseSheets
extends RefCounted
## Choosing a degree, for EventModal.show_sheet: the list of courses, and one course's page with
## the jobs it opens and what it takes. Applying happens on the page only.

const ROW_HEIGHT := 56
const FACT_HEIGHT := 48
const BUTTON_HEIGHT := 48


## The courses from Work.options("university" or "grad_school"), and the entrance exam on top.
static func list(state: GameState, action_id: String, options: Array[Dictionary]) -> Dictionary:
	var bachelor := action_id == "university"
	var rows: Array[Control] = []
	var group := "-"
	if bachelor:
		rows.append(_exam_row(state))
	for option in options:
		if not option.has("course"):
			continue
		if option["group"] != group:
			group = option["group"]
			rows.append(_section(group if not group.is_empty() else TextFormat.line("Programs"),
					TextFormat.line("Fee a year"), not rows.is_empty()))
		rows.append(_course_row(option))
	var caption := TextFormat.line("About %d%% to get in") % _odds(state) if bachelor \
			else TextFormat.line("My grades got me this list")
	var header := WorkSheets.header(Icons.art_rect("school" if bachelor else "scroll", 40),
			TextFormat.line("Choose a course") if bachelor else TextFormat.line("Choose a program"),
			caption)
	_add_stamp(header, state, bachelor)
	return {"header": header, "body": [], "buttons": rows, "fade": true, "tall": true}


## One course: "Other courses" (0) and "Apply" (1).
static func page(state: GameState, option: Dictionary) -> Dictionary:
	var bachelor := String(option["id"]).begins_with("uni:")
	var header := WorkSheets.header(Icons.art_rect(Icons.course(option["course"]), 40),
			option["name"], TextFormat.line("%s, %d years") % [option["degree"], option["years"]])
	_add_stamp(header, state, bachelor)
	var rows: Array[Control] = [_section(TextFormat.line("Jobs it opens"),
			TextFormat.line("Starting pay a year"), false)]
	var jobs: Array = option["jobs"]
	for job: Dictionary in jobs:
		rows.append(_fact(job["name"], TextFormat.money(job["salary"])))
	var fee := int(option["fee"])
	var full := int(option["full_fee"])
	rows.append(_section(TextFormat.line("What it takes"), "", true))
	rows.append(_fact(TextFormat.line("Trains"), option["trains"]))
	rows.append(_fact(TextFormat.line("Fee a year"), Courses.fee_text(fee),
			TextFormat.money(full) if full != fee else ""))
	rows.append(_fact(TextFormat.line("Student debt after %d years") % option["years"],
			TextFormat.money(fee * int(option["years"]))))
	var footer := UiKit.vbox(12)
	footer.add_child(UiKit.label(TextFormat.line("I can only apply once a year."), &"Caption", true))
	var apply := TextFormat.line("Apply · %d%% odds") % _odds(state) if bachelor \
			else TextFormat.line("Apply")
	footer.add_child(button_pair(TextFormat.line("Other courses") if bachelor
			else TextFormat.line("Other programs"), apply))
	return {"header": header, "body": [], "buttons": rows, "footer": footer, "fade": true,
			"tall": true}


## Two buttons side by side, the second one filled.
static func button_pair(left: String, right: String) -> HBoxContainer:
	var row := UiKit.hbox(8)
	for spec: Array in [[left, &"ChoiceButton"], [right, &"PrimaryButton"]]:
		var button := Button.new()
		button.text = spec[0]
		button.theme_type_variation = spec[1]
		button.custom_minimum_size.y = Palette.px(BUTTON_HEIGHT)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(button)
	return row


## A green ink stamp, slightly tilted: "✓ Half price".
static func stamp(text: String) -> Control:
	var box := PanelContainer.new()
	box.name = "InkStamp"
	box.theme_type_variation = &"InkStamp"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := UiKit.hbox(4)
	row.add_child(UiKit.label("✓", &"NodeOwnedText"))  # the serif's own tick looks like a root sign
	row.add_child(UiKit.label(text, &"InkStampText"))
	box.add_child(row)
	var holder := LifeLog.tilted(box, -4.0)
	holder.name = "StampHolder"
	holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return holder


static func _add_stamp(header: HBoxContainer, state: GameState, bachelor: bool) -> void:
	if bachelor and state.education.scholarship:
		header.add_child(stamp(TextFormat.line("Half price")))


static func _odds(state: GameState) -> int:
	return roundi(100.0 * Work.university_chance(state))


# A button while I can still take it, then a plain row with how it went.
static func _exam_row(state: GameState) -> Control:
	var title := TextFormat.line("Entrance exam")
	var score := Minigames.entrance_score(state)
	var lead := Icons.art_slot("pen", 26, 30)
	if score < 0:
		return UiKit.choice(title, {"text": TextFormat.line("Can raise or lower my odds"),
				"mood": "plain"}, lead, &"RowButton", ROW_HEIGHT)
	var change := roundi(Minigames.entrance_bonus(state) * 100)
	var note := TextFormat.line("%d out of %d: my odds went up %d%%") if change > 0 \
			else TextFormat.line("%d out of %d: my odds went down %d%%")
	var text := note % [score, Quiz.QUESTIONS, absi(change)] if change != 0 \
			else TextFormat.line("%d out of %d: my odds stay the same") % [score, Quiz.QUESTIONS]
	var words := UiKit.vbox(1)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_child(UiKit.label(title, &"ChoiceText", true))
	words.add_child(UiKit.label(text, &"HintPlain", true))
	var row := _ruled(ROW_HEIGHT)
	row.name = "ExamDone"
	(row.get_child(0) as HBoxContainer).add_child(lead)
	(row.get_child(0) as HBoxContainer).add_child(words)
	return row


# "Computer Science" over its best paid job, and the fee over the one I no longer pay.
static func _course_row(option: Dictionary) -> Button:
	var fee := Courses.fee_text(int(option["fee"]))
	var button := UiKit.choice(option["name"], {"text": option["leads"], "mood": "plain"},
			Icons.art_slot(Icons.course(option["course"]), 28, 30), &"RowButton", ROW_HEIGHT)
	button.accessibility_name = TextFormat.line("%s, %s, %s a year") \
			% [option["name"], option["leads"], fee]
	var column := UiKit.vbox(1)
	column.name = &"Fee"
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var now := UiKit.label(fee, &"Strong")
	now.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	column.add_child(now)
	if option["full_fee"] != option["fee"]:
		var old := _struck(TextFormat.money(option["full_fee"]))
		old.size_flags_horizontal = Control.SIZE_SHRINK_END
		column.add_child(old)
	var content := button.get_node("Margin/Content") as HBoxContainer
	content.add_child(column)
	content.move_child(column, content.get_node("Chevron").get_index())
	return button


static func _struck(text: String) -> Label:
	var label := UiKit.label(text, &"Caption")
	label.accessibility_name = TextFormat.line("instead of %s") % text
	label.draw.connect(func() -> void:
		var y := label.size.y * 0.55
		label.draw_line(Vector2(0, y), Vector2(label.size.x, y), Palette.muted, 2.0))
	return label


static func _section(title: String, caption: String, later: bool) -> MarginContainer:
	var box := MarginContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("margin_top", Palette.px(14 if later else 2))
	box.add_theme_constant_override("margin_bottom", Palette.px(6))
	var row := UiKit.hbox(8)
	var label := UiKit.section(title)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	if not caption.is_empty():
		row.add_child(UiKit.label(caption, &"Caption"))
	box.add_child(row)
	return box


static func _fact(what: String, value: String, old := "") -> PanelContainer:
	var box := _ruled(FACT_HEIGHT)
	var row := box.get_child(0) as HBoxContainer
	var label := UiKit.label(what, &"SheetText", true)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(label)
	if not old.is_empty():
		var before := _struck(old)
		before.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(before)
	var amount := UiKit.label(value, &"Strong")
	amount.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(amount)
	return box


# An open row with a rule above it, holding an HBox.
static func _ruled(design_height: int) -> PanelContainer:
	var box := PanelContainer.new()
	box.theme_type_variation = &"RuledRow"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.custom_minimum_size.y = Palette.px(design_height)
	box.add_child(UiKit.hbox(8))
	return box
