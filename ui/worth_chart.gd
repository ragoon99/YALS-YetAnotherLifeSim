class_name WorthChart
extends Control
## My net worth from year to year: a line over a few round amounts, with a number at each year that
## moved it (see MoneyView.life).

const HEIGHT := 186
const AGES_ROOM := 26
const TOP := 16
const TICKS := 4
const AGE_LABELS := 5

var _line: Array[Dictionary] = []
var _marks := {}  # age -> number


func _init(line: Array[Dictionary], moves: Array[Dictionary]) -> void:
	name = "WorthChart"
	_line = line
	for i in moves.size():
		var age := int(moves[i]["age"])
		_marks[age] = "%s, %d" % [_marks[age], i + 1] if _marks.has(age) else str(i + 1)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size.y = Palette.px(HEIGHT)
	accessibility_name = TextFormat.line("My net worth: %s at %d, %s at %d") % [
			TextFormat.money(line[0]["worth"]), int(line[0]["age"]),
			TextFormat.money(line[-1]["worth"]), int(line[-1]["age"])]


## Round amounts from below the lowest to above the highest, 0 always among them.
static func ticks(low: int, high: int) -> Array[int]:
	low = mini(low, 0)
	high = maxi(high, 0)
	var least := maxf(float(high - low) / TICKS, 1.0)
	var step := pow(10.0, floorf(log(least) / log(10.0)))
	for times: int in [1, 2, 5, 10]:
		if step * times >= least * 0.999:
			step *= times
			break
	var size_of := maxi(roundi(step), 1)
	var out: Array[int] = []
	var at := floori(float(low) / size_of)
	while at * size_of < high or out.is_empty():
		out.append(at * size_of)
		at += 1
	out.append(at * size_of)
	return out


func _draw() -> void:
	var worths: Array[int] = []
	for point in _line:
		worths.append(int(point["worth"]))
	var amounts := ticks(worths.min(), worths.max())
	var font := get_theme_font("font", &"Small")
	var font_size := get_theme_font_size("font_size", &"Small")
	var right := 0.0
	for amount in amounts:
		right = maxf(right, font.get_string_size(TextFormat.money_short(amount),
				HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	var edge := float(Palette.px(8))
	var room := Rect2(edge, Palette.px(TOP), size.x - right - edge * 3.0,
			size.y - Palette.px(TOP + AGES_ROOM))
	var up := func(worth: float) -> float:
		return room.end.y - room.size.y * (worth - amounts[0]) / (amounts[-1] - amounts[0])
	for amount in amounts:
		var y: float = up.call(amount)
		draw_line(Vector2(0, y), Vector2(room.end.x + edge, y),
				Palette.control if amount == 0 else Palette.line, Palette.px(1))
		var text := TextFormat.money_short(amount)
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		draw_string(font, Vector2(size.x - width, y + font.get_ascent(font_size) * 0.36), text,
				HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Palette.muted)
	var first := int(_line[0]["age"])
	var span := maxi(int(_line[-1]["age"]) - first, 1)
	var points := PackedVector2Array()
	for point in _line:
		points.append(Vector2(room.position.x + room.size.x * (int(point["age"]) - first) / span,
				up.call(int(point["worth"]))))
	if points.size() > 1:
		draw_polyline(points, Palette.accent_text, Palette.px(2), true)
	var strong := get_theme_font("font", &"Strong")
	for i in points.size():
		var age := int(_line[i]["age"])
		if i < points.size() - 1 and not _marks.has(age):
			continue
		draw_circle(points[i], Palette.px(6.5), Palette.surface, true, -1.0, true)
		draw_circle(points[i], Palette.px(4.5), Palette.accent_text, true, -1.0, true)
		if _marks.has(age):
			# Above a peak and below a dip, where the line isn't.
			var before := points[maxi(i - 1, 0)].y
			var after := points[mini(i + 1, points.size() - 1)].y
			var is_dip := points[i].y >= (before + after) / 2.0 \
					and points[i].y + Palette.px(22) < room.end.y
			var text := String(_marks[age])
			var width := strong.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			draw_string(strong, Vector2(clampf(points[i].x - width / 2.0, 0.0, size.x - width),
					points[i].y + (Palette.px(20) if is_dip else -Palette.px(10))), text,
					HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Palette.ink)
	var steps := mini(AGE_LABELS - 1, span)
	for i in steps + 1:
		var age := first + roundi(float(span) * i / steps)
		var text := str(age)
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		draw_string(font, Vector2(room.position.x + room.size.x * (age - first) / span - width / 2.0,
				size.y - Palette.px(5)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Palette.muted)
