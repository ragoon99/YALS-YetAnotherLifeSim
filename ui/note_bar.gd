class_name NoteBar
extends Control
## A $100 note cut into what I spent it on, the biggest piece first, and what I kept as an empty one.
## Whatever I spent on top of what I made sticks out of the note on the right, in red.

const HEIGHT := 106
const PAD := 7
const GAP := 2
const ROUND := 4
## What sticks out takes this share of the width at most.
const MOST_OVER := 0.35
const LEAST_PIECE := 5  # design px

var _pieces: Array[Dictionary] = []
var _over := 0


## pieces: [{"of_note", "color"}], an empty one without a colour; over: dollars on top of $100.
func _init(pieces: Array[Dictionary], over: int, spoken: String) -> void:
	name = "Note"
	_pieces = pieces
	_over = over
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size.y = Palette.px(HEIGHT)
	accessibility_name = spoken


## Where each piece goes: [{"rect", "at" (its index, -1 for what sticks out)}].
func layout() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var pad := float(Palette.px(PAD))
	var gap := float(Palette.px(GAP))
	var inner := Rect2(pad, pad, note_width() - pad * 2.0, size.y - pad * 2.0)
	var shown: Array[Dictionary] = []
	var room := MoneyView.NOTE
	for i in _pieces.size():
		var share := mini(int(_pieces[i]["of_note"]), room)
		if share > 0 or _over == 0:
			shown.append({"at": i, "share": share})
			room -= share
	if shown.is_empty():
		return out
	var least := float(Palette.px(LEAST_PIECE))
	var free := inner.size.x - gap * (shown.size() - 1) - least * shown.size()
	var total := 0
	for piece in shown:
		total += int(piece["share"])
	var x := inner.position.x
	for piece in shown:
		var width := least + free * int(piece["share"]) / maxi(total, 1)
		out.append({"at": piece["at"], "rect": Rect2(x, inner.position.y, width, inner.size.y)})
		x += width + gap
	if _over > 0:
		var from := note_width() + gap
		out.append({"at": -1, "rect": Rect2(from, inner.position.y, size.x - from, inner.size.y)})
	return out


func note_width() -> float:
	return size.x * (1.0 - minf(float(_over) / (MoneyView.NOTE + _over), MOST_OVER))


func _draw() -> void:
	var paper := StyleBoxFlat.new()
	paper.bg_color = Palette.NOTE_PAPER
	paper.border_color = Palette.NOTE_LINE
	paper.set_border_width_all(Palette.px(1))
	paper.set_corner_radius_all(Palette.px(8))
	paper.shadow_color = Color(Palette.dim, 0.14)
	paper.shadow_size = Palette.px(3)
	paper.shadow_offset = Vector2(0, Palette.px(1))
	draw_style_box(paper, Rect2(0, 0, note_width(), size.y))
	for piece in layout():
		var at := int(piece["at"])
		var rect: Rect2 = piece["rect"]
		var share := _over if at < 0 else int(_pieces[at]["of_note"])
		var is_kept := at >= 0 and not _pieces[at].has("color")
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(Palette.px(ROUND))
		if is_kept:
			box.draw_center = false
			box.border_color = Palette.NOTE_KEPT
			box.set_border_width_all(Palette.px(1.5))
		else:
			box.bg_color = Palette.NOTE_OVER if at < 0 else _pieces[at]["color"]
		draw_style_box(box, rect)
		var font := get_theme_font("font", &"Strong")
		var font_size := get_theme_font_size("font_size", &"Strong")
		var text := TextFormat.money(share)
		if share > 0 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x \
				+ Palette.px(12) <= rect.size.x:
			draw_string(font, rect.position + Vector2(Palette.px(7), Palette.px(8)
					+ font.get_ascent(font_size)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size,
					Palette.NOTE_KEPT if is_kept else Color.WHITE)
