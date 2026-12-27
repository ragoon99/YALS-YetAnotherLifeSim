class_name MemoryPhoto
extends RefCounted
## Photos on the cards of big moments: who died, in a dark frame with a black ribbon, and my picture
## with somebody who left, torn in two.

const FACE := 66  # design px
const SMALL_FACE := 42  # from two frames on
const MOST := 2
const WOOD := Color("#5B4A3C")
const RIBBON := Color("#2B2F3A")
const PAPER := Color("#DCE4EE")
const HALF := Vector2(44, 80)
const HALF_FACE := 54
const TILT := 5.0
## The torn edge of the left half, from the top down: how far across it reaches, as a share.
const EDGE: Array[float] = [0.92, 0.78, 0.96, 0.8, 0.97, 0.86]


static func framed(people: Array[LifeCharacter]) -> Control:
	var row := UiKit.hbox(6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for person: LifeCharacter in people.slice(0, MOST):
		row.add_child(_frame(person, FACE if people.size() == 1 else SMALL_FACE))
	return row


static func _frame(person: LifeCharacter, face: int) -> PanelContainer:
	var frame := PanelContainer.new()
	frame.clip_contents = true
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var wood := StyleBoxFlat.new()
	wood.bg_color = PAPER
	wood.border_color = WOOD
	wood.set_border_width_all(Palette.px(6))
	wood.set_corner_radius_all(Palette.px(3))
	wood.set_content_margin_all(Palette.px(6))
	wood.content_margin_top = Palette.px(6 + face / 5)  # the hair reaches above its place
	frame.add_theme_stylebox_override("panel", wood)
	var as_was := LifeCharacter.from_dict(person.to_dict())  # in colour, unlike on People
	as_was.alive = true
	frame.add_child(Portrait.cut(as_was, face, false, "calm"))
	var ribbon := Ribbon.new()
	frame.add_child(ribbon)
	return frame


static func torn(me: LifeCharacter, them: LifeCharacter) -> Control:
	var row := UiKit.hbox(3)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(Half.new(Portrait.texture(me, true, "calm"), true))
	row.add_child(Half.new(Portrait.texture(them, false, "calm"), false))
	return row


# Across the bottom right corner of the frame.
class Ribbon:
	extends Control

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE


	func _draw() -> void:
		var out := Palette.px(8)  # over the wood
		var far := size + Vector2(out, out)
		var reach := size.x * 0.62
		draw_line(Vector2(far.x - reach, far.y), Vector2(far.x, far.y - reach), RIBBON,
				Palette.px(10), true)


# One half of a small photo with a white border.
class Half:
	extends Control

	var _face: Texture2D
	var _left: bool


	func _init(face: Texture2D, left: bool) -> void:
		_face = face
		_left = left
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = HALF * Palette.SCALE


	func _draw() -> void:
		draw_set_transform(size / 2.0, deg_to_rad(-TILT if _left else TILT))
		var shadow := Vector2(0, Palette.px(1))
		draw_colored_polygon(_shape(0.0, shadow), Color(0.13, 0.19, 0.3, 0.25))
		draw_colored_polygon(_shape(0.0), Color.WHITE)
		var border := float(Palette.px(5))
		var photo := _shape(border)
		draw_colored_polygon(photo, PAPER)
		# The face fills the photo; what lies past the tear is cut off with it.
		var face := float(Palette.px(HALF_FACE))
		var whole := Vector2(face, face * _face.get_height() / _face.get_width())
		var bottom := size.y / 2.0 - border
		var middle := -size.x * 0.08 if _left else size.x * 0.08
		var place := Rect2(Vector2(middle - face / 2.0, bottom - whole.y * 0.9), whole)
		var cut := Geometry2D.intersect_polygons(photo, PackedVector2Array([place.position,
				Vector2(place.end.x, place.position.y), place.end, Vector2(place.position.x, place.end.y)]))
		for part in cut:
			var uvs := PackedVector2Array()
			for point in part:
				uvs.append((point - place.position) / place.size)
			draw_colored_polygon(part, Color.WHITE, uvs, _face)


	# Its outline around the middle, `inside` px in from the straight sides.
	func _shape(inside: float, offset := Vector2.ZERO) -> PackedVector2Array:
		var half := size / 2.0
		var straight := -half.x + inside
		var top := -half.y + inside
		var bottom := half.y - inside * (2.4 if inside > 0.0 else 1.0)
		var points := PackedVector2Array([Vector2(straight, bottom), Vector2(straight, top)])
		for i in EDGE.size():
			points.append(Vector2(-half.x + size.x * EDGE[i],
					lerpf(top, bottom, float(i) / (EDGE.size() - 1))))
		for i in points.size():
			points[i] = Vector2(points[i].x if _left else -points[i].x, points[i].y) + offset
		return points
