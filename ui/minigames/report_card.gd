class_name ReportCard
extends PanelContainer
## The final exam's result on paper: what the teacher and a relative write, the mark in a red ring,
## what it did to my grades, and a scholarship. report: see Study.report().

const MARK := Vector2(104, 78)
const TILT := -5.0
const GROW_SECONDS := 0.7
const CAP_SLOT := 32

var _mark: Control
var _bar: Control
var _before := 0
var _after := 0
var _grown := 1.0


func _init(report: Dictionary) -> void:
	name = "ReportCard"
	theme_type_variation = &"ExamSheet"
	_before = int(report["before"])
	_after = int(report["after"])
	var column := UiKit.vbox(0)
	add_child(column)
	column.add_child(_teacher(report))
	column.add_child(_section(_grades(int(report["gain"]))))
	if not String(report["says"]).is_empty():
		var closer := int(report["closeness"])
		var words := _said(report["says"], report["words"])
		var row := UiKit.hbox(12)
		row.add_child(words)
		if closer > 0:
			var bond := UiKit.label(TextFormat.line("+%d closeness") % closer, &"NodeOwnedText")
			bond.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(bond)
		column.add_child(_section(row))
	if not String(report["prize"]).is_empty():
		column.add_child(_section(_prize(report["prize"])))


## The mark's ring is drawn and the grades grow. Call once it's on the screen.
func play() -> void:
	(_mark.get_node("PenMark") as PenMark).write()
	if Settings.reduce_motion:
		return
	_set_grown(0.0)
	var tween := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_method(_set_grown, 0.0, 1.0, GROW_SECONDS).set_delay(0.3)


## Where the confetti bursts from.
func mark_center() -> Vector2:
	return _mark.get_global_rect().get_center()


func _teacher(report: Dictionary) -> PanelContainer:
	var box := PanelContainer.new()
	box.theme_type_variation = &"ReportTop"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := UiKit.hbox(14)
	row.add_child(_said(report["from"], report["comment"]))
	_mark = Control.new()
	_mark.name = "Mark"
	_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mark.custom_minimum_size = MARK * Palette.SCALE
	ExamPaper.fill_mark(_mark, int(report["score"]), Study.EXAM_QUESTIONS, &"PenMarkBig", false)
	var tilted := LifeLog.tilted(_mark, TILT)
	tilted.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(tilted)
	box.add_child(row)
	return box


# "Ms. Novak writes" over their words in handwriting.
static func _said(who: String, words: String) -> VBoxContainer:
	var column := UiKit.vbox(2)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	column.add_child(UiKit.label(who, &"SectionLabel", true))
	column.add_child(UiKit.label(words, &"PenWords", true))
	return column


func _grades(gain: int) -> VBoxContainer:
	var column := UiKit.vbox(6)
	var row := UiKit.hbox(8)
	var title := UiKit.label(TextFormat.line("Grades"), &"RowTitle")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	if gain > 0:
		row.add_child(UiKit.label("+%d" % gain, &"CardGood"))
	row.add_child(UiKit.label("%d%%" % _after, &"RowTitle"))
	column.add_child(row)
	_bar = Control.new()
	_bar.name = "GradesBar"
	_bar.custom_minimum_size.y = Palette.px(6)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.draw.connect(_draw_bar)
	column.add_child(_bar)
	column.add_child(UiKit.label(TextFormat.line("Before: %d%%") % _before, &"Caption"))
	return column


# What I had in the accent colour, what the exam added in green after it.
func _draw_bar() -> void:
	var share := lerpf(_before, _after, _grown) / 100.0
	var height := _bar.size.y
	for part: Array in [[1.0, Palette.track], [share, Palette.close],
			[_before / 100.0, Palette.primary]]:
		var width := _bar.size.x * float(part[0])
		if width >= height:
			var style := StyleBoxFlat.new()
			style.bg_color = part[1]
			style.set_corner_radius_all(ceili(height / 2.0))
			_bar.draw_style_box(style, Rect2(0, 0, width, height))


func _set_grown(share: float) -> void:
	_grown = share
	_bar.queue_redraw()


static func _prize(text: String) -> HBoxContainer:
	var row := UiKit.hbox(12)
	row.name = "Prize"
	row.add_child(Icons.art_slot("school", CAP_SLOT, CAP_SLOT))
	var column := UiKit.vbox(1)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	column.add_child(UiKit.label(TextFormat.line("I won a scholarship!"), &"RowTitle", true))
	column.add_child(UiKit.label(text, &"Caption", true))
	row.add_child(column)
	return row


static func _section(content: Control) -> PanelContainer:
	var box := PanelContainer.new()
	box.theme_type_variation = &"ReportSection"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(content)
	return box
