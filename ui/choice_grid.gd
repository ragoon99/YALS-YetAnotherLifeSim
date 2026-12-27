class_name ChoiceGrid
extends Container
## A sheet's buttons, in one column or (paired) two to a row. In pairs every button is as tall
## as the tallest, and one takes a whole row when its words don't fit in half of one, or when it
## would sit alone. The buttons keep their order as children; only their places change.
## In order, the places keep it too: headings may stand between the buttons, and every row is only
## as tall as it needs.

## Without a hint a label may wrap once: this much of two full lines, as words don't break evenly.
const TWO_LINES := 1.7
## Meta on a button: other hints it can have, which must fit in half a row as well.
const ROOM_FOR := &"room_for"
## Meta on a button, in order: it always takes a whole row.
const WHOLE_ROW := &"whole_row"

var paired := false:
	set(value):
		paired = value
		_refresh()
## Paired: the button that starts a new group on its own row (the unkind actions), or -1.
var split := -1:
	set(value):
		split = value
		_refresh()
## Paired: see above.
var in_order := false:
	set(value):
		in_order = value
		_refresh()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_SORT_CHILDREN:
			_sort()
		NOTIFICATION_RESIZED, NOTIFICATION_THEME_CHANGED:
			update_minimum_size()  # which buttons fit half a row depends on the width


func _get_minimum_size() -> Vector2:
	var buttons := _buttons()
	var least := Vector2.ZERO
	for button in buttons:
		least.x = maxf(least.x, button.get_combined_minimum_size().x)
	if buttons.is_empty():
		return least
	if paired:
		var rows := _rows(buttons)
		for row: Array[Control] in rows:
			least.y += _tallest(row if in_order else buttons)
		least.y += _gap("v_separation") * (rows.size() - 1)
		return least
	for button in buttons:
		least.y += button.get_combined_minimum_size().y
	least.y += _gap("v_separation") * (buttons.size() - 1)
	return least


func _sort() -> void:
	var buttons := _buttons()
	var y := 0.0
	if not paired:
		for button in buttons:
			var height := button.get_combined_minimum_size().y
			fit_child_in_rect(button, Rect2(0, y, size.x, height))
			y += height + _gap("v_separation")
		return
	var half := _half()
	for row: Array[Control] in _rows(buttons):
		var height := _tallest(row if in_order else buttons)
		for i in row.size():
			var width := half if row.size() == 2 else size.x
			var x := size.x - half if i == 1 else 0.0
			if is_layout_rtl():
				x = size.x - width - x
			fit_child_in_rect(row[i], Rect2(x, y, width, height))
		y += height + _gap("v_separation")


# Rows of one or two buttons: in each group the pairs come first, then the wide ones.
func _rows(buttons: Array[Control]) -> Array[Array]:
	if in_order:
		return _rows_in_order(buttons)
	var rows: Array[Array] = []
	var cut := split if split >= 0 else buttons.size()
	for group: Array[Control] in [buttons.slice(0, cut), buttons.slice(cut)]:
		var halves: Array[Control] = []
		var wide: Array[Control] = []
		for button in group:
			if _fits_half(button):
				halves.append(button)
			else:
				wide.append(button)
		for i in range(0, halves.size(), 2):
			rows.append(halves.slice(i, i + 2))
		for button in wide:
			rows.append([button] as Array[Control])
	return rows


func _rows_in_order(buttons: Array[Control]) -> Array[Array]:
	var rows: Array[Array] = []
	var waiting := false  # the last row has room for another button
	for button in buttons:
		if split >= 0 and button == buttons[split]:
			waiting = false
		var half: bool = button is Button and not button.get_meta(WHOLE_ROW, false) \
				and _fits_half(button)
		if waiting and half:
			rows[-1].append(button)
			waiting = false
		else:
			rows.append([button] as Array[Control])
			waiting = half
	return rows


# Whether a UiKit.choice button's words fit in half a row.
func _fits_half(button: Control) -> bool:
	var content := button.get_node_or_null("Margin/Content") as HBoxContainer
	if content == null or size.x <= 0.0:
		return true
	var margin := content.get_parent() as MarginContainer
	var room := _half() - margin.get_theme_constant("margin_left") \
			- margin.get_theme_constant("margin_right")
	var words := content.get_node("Words")
	for child: Control in content.get_children():
		if child != words and child.visible:
			room -= child.get_combined_minimum_size().x + content.get_theme_constant("separation")
	var title_room := room * TWO_LINES if in_order or words.get_child_count() == 1 else room
	if _line_width(words.get_child(0) as Label) > title_room:
		return false
	if words.get_child_count() == 1:
		return true
	var others: Array = button.get_meta(ROOM_FOR, [])
	var hint := words.get_child(-1) as Label
	return _line_width(hint) <= room \
			and others.all(func(text: String) -> bool: return _text_width(hint, text) <= room)


static func _line_width(line: Label) -> float:
	return _text_width(line, line.text)


static func _text_width(line: Label, text: String) -> float:
	return line.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			line.get_theme_font_size("font_size")).x


func _buttons() -> Array[Control]:
	var out: Array[Control] = []
	for child in get_children():
		var control := child as Control
		if control != null and control.visible and not control.is_set_as_top_level():
			out.append(control)
	return out


func _tallest(buttons: Array[Control]) -> float:
	var height := 0.0
	for button in buttons:
		height = maxf(height, button.get_combined_minimum_size().y)
	return height


func _half() -> float:
	return floorf((size.x - _gap("h_separation")) / 2.0)


func _gap(which: StringName) -> int:
	return get_theme_constant(which) if has_theme_constant_override(which) \
			else get_theme_constant(which, &"GridContainer")


func _refresh() -> void:
	update_minimum_size()
	queue_sort()
