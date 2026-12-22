class_name HistoryRow
extends MarginContainer
## One thing done with a person, as a line in a small journal: the action's icon on the life
## log's rail, what happened, a heart for how closeness moved, and my age.

const SLOT := 28
const ART := 22
const GAP := 12

## The newest five are kept, so the rail ends at the oldest.
var last := false


## entry: {"icon", "text", "delta" (closeness), "age"}.
static func create(entry: Dictionary, is_last: bool) -> HistoryRow:
	var line := HistoryRow.new()
	line.last = is_last
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("margin_bottom", 0 if is_last else Palette.px(GAP))
	var row := UiKit.hbox(10)
	var icon := Icons.art_slot(String(entry["icon"]), ART, SLOT)
	icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(icon)
	var text := UiKit.label(String(entry["text"]), &"SheetText", true)
	text.name = &"What"
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(text)
	var side := UiKit.vbox(1)
	var delta := int(entry["delta"])
	if delta != 0:
		side.add_child(_closeness(delta))
	var age := UiKit.label(TextFormat.line("Age %d") % int(entry["age"]), &"Caption")
	age.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	side.add_child(age)
	row.add_child(side)
	line.add_child(row)
	return line


func _draw() -> void:
	if last:
		return
	var x := Palette.px(SLOT) / 2.0
	draw_line(Vector2(x, Palette.px(SLOT)), Vector2(x, size.y), Palette.line, Palette.px(2))


static func _closeness(delta: int) -> HBoxContainer:
	var row := UiKit.hbox(4)
	row.name = &"Closeness"
	row.alignment = BoxContainer.ALIGNMENT_END
	var heart := Icons.art_rect("heart" if delta > 0 else "broken", 16)
	heart.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(heart)
	row.add_child(UiKit.label("%+d" % delta,
			&"ChipPositiveText" if delta > 0 else &"ChipNegativeText"))
	return row
