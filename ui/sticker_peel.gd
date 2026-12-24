class_name StickerPeel
extends RefCounted
## A sticker that is partly off the page: flat up to a line, then rolled up towards me, so its
## white back shows once it bends past upright. Moving the line sticks it on or peels it off.

## Strips each half of the roll is made of.
const STRIPS := 6
## The angle at which the loose part disappears into the roll.
const ROLLED := PI * 1.5
## The share of the way to upright from which a roll looks steep.
const STEEP := 0.7
## Narrower than this, what is loose would only be a line.
const THIN := 0.4
## From this angle on, a roll is seen edge-on or from below: not drawn.
const UNDER := PI * 1.25
## How fast the straight end disappears into the roll between PI and there.
const ROLL_IN := 300.0
const BACK := Color("#F7F8FB")
const BACK_SHADE := Color("#A9B4C8")
const SHADOW_STRENGTH := 0.75
## How much higher a lifted point is drawn, and how far its shadow falls, per unit of height.
const RISE := Vector2(0, -0.22)
const CAST := Vector2(0.1, 0.24)

## Nothing of it is drawn below this height, where something stands in front.
var bottom := INF

var _way: Vector2
var _stuck: float
var _line := 0.0
var _angle: float
var _radius: float
var _layers: Array[Dictionary] = []


## way: the direction, one unit long, in which it gets stuck on. stuck: how much of it is,
## 0 to 1. angle: how far the loose part bends back, from 0 (flat) over PI (folded over) to
## ROLLED. radius: of the roll.
func _init(way: Vector2, stuck: float, angle: float, radius: float) -> void:
	_way = way
	_stuck = stuck
	_angle = clampf(angle, 0.01, ROLLED)
	_radius = maxf(radius, 0.01)


## The first layer added is the one the line moves across. textures: [sticker, its white shape]. at: from the texture's area to the page.
func add(textures: Array[Texture2D], area: Rect2, at: Transform2D) -> void:
	var corners: Array[Vector2] = [area.position, Vector2(area.end.x, area.position.y), area.end,
			Vector2(area.position.x, area.end.y)]
	var outline: Array[Vector2] = []
	for corner in corners:
		outline.append(at * corner)
	if _layers.is_empty():
		var from := INF
		var to := -INF
		for point in outline:
			from = minf(from, point.dot(_way))
			to = maxf(to, point.dot(_way))
		_line = lerpf(from, to, _stuck)
	_layers.append({"textures": textures, "outline": outline,
			"uv": Transform2D(0.0, area.size, 0.0, area.position).affine_inverse() * at.affine_inverse()})


## The flat part and the start of the roll: everything that still shows the drawing.
func draw_front(canvas: CanvasItem, shadow: Color, shadow_fall: float) -> void:
	var shade := shadow
	for layer in _layers:
		_draw_part(canvas, layer, 1, -INF, 0.0, shade, Vector2(0, shadow_fall))
	for layer in _layers:
		_draw_part(canvas, layer, 0, -INF, 0.0, Color.WHITE)
	if _radius < THIN:
		return
	var bend := _angle * _radius
	shade.a *= SHADOW_STRENGTH
	for layer in _layers:
		_draw_part(canvas, layer, 1, minf(bend, _radius * PI * 0.5),
				INF if _angle < PI else bend, shade, Vector2(0, shadow_fall), true)
	_draw_roll(canvas, false)


## The part that is bent over, white side up; it covers what lies under it.
func draw_back(canvas: CanvasItem) -> void:
	_draw_roll(canvas, true)


# The strips up to upright show the drawing, the others the back. Once it is bent over, the
# steepest part counts as back too, or the drawing shows as dark specks along the fold.
func _draw_roll(canvas: CanvasItem, backs: bool) -> void:
	if _radius < THIN:
		return
	var upright := _radius * PI * 0.5
	var bend := _angle * _radius
	var turn := upright * STEEP if bend > upright else bend
	var start := turn if backs else 0.0
	var end := minf(bend, UNDER * _radius) if backs else turn
	if end <= start:
		return
	for step in STRIPS + 1:
		var from := lerpf(start, end, float(step) / STRIPS)
		var to := lerpf(start, end, float(step + 1) / STRIPS)
		if step == STRIPS:
			# The rest is straight. Bent past folded over, more and more of it is in the roll.
			if end < bend:
				return
			to = INF if _angle <= PI else end + ROLL_IN * maxf(-cos(_angle) + cos(UNDER), 0.0)
			if to <= end:
				return
		var light := absf(cos(minf((from + minf(to, bend)) * 0.5 / _radius, _angle)))
		var colour := BACK_SHADE.lerp(BACK, light) if backs \
				else Color.WHITE.lerp(BACK_SHADE, (1.0 - light) * 0.8)
		for layer in _layers:
			_draw_part(canvas, layer, 1 if backs else 0, from, to, colour)


## Where a point of the flat sticker is now.
func place(point: Vector2) -> Vector2:
	var past := point.dot(_way) - _line
	if past <= 0.0:
		return point
	return point + _way * (_reach(past) - past) + RISE * _height(past)


## Whether this point's printed side can still be seen well.
func faces_me(point: Vector2) -> bool:
	return minf((point.dot(_way) - _line) / _radius, _angle) < PI * 0.2


func _reach(past: float) -> float:
	var bend := minf(past, _angle * _radius)
	return _radius * sin(bend / _radius) + (past - bend) * cos(_angle)


func _height(past: float) -> float:
	if past <= 0.0:
		return 0.0
	var bend := minf(past, _angle * _radius)
	return maxf(_radius * (1.0 - cos(bend / _radius)) + (past - bend) * sin(_angle), 0.0)


# The part of a layer between two distances past the line, bent into place.
func _draw_part(canvas: CanvasItem, layer: Dictionary, texture: int, from: float, to: float,
		colour: Color, shift := Vector2.ZERO, cast := false) -> void:
	var outline: Array[Vector2] = layer["outline"]
	var part := _cut(_cut(outline, _line + from, 1.0), _line + to, -1.0)
	if part.size() < 3:
		return
	var uv: Transform2D = layer["uv"]
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	var colours := PackedColorArray()
	var corners := PackedInt32Array()
	for i in part.size():
		var lift := _height(part[i].dot(_way) - _line)
		points.append(place(part[i]) + shift + (CAST - RISE) * lift * float(cast))
		uvs.append(uv * part[i])
	_cut_bottom(points, uvs)
	for i in points.size():
		colours.append(colour)
		if i >= 2:
			corners.append_array([0, i - 1, i])
	if corners.is_empty():
		return
	var picture: Texture2D = (layer["textures"] as Array)[texture]
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), corners, points,
			colours, uvs, PackedInt32Array(), PackedFloat32Array(), picture.get_rid())


# Takes away what is below the bottom.
func _cut_bottom(points: PackedVector2Array, uvs: PackedVector2Array) -> void:
	if is_inf(bottom):
		return
	var all := points.duplicate()
	var all_uvs := uvs.duplicate()
	points.clear()
	uvs.clear()
	for i in all.size():
		var next := (i + 1) % all.size()
		var a := bottom - all[i].y
		var b := bottom - all[next].y
		if a >= 0.0:
			points.append(all[i])
			uvs.append(all_uvs[i])
		if (a > 0.0 and b < 0.0) or (a < 0.0 and b > 0.0):
			points.append(all[i].lerp(all[next], a / (a - b)))
			uvs.append(all_uvs[i].lerp(all_uvs[next], a / (a - b)))


# What is left of a convex outline beyond (side 1) or before (side -1) a line.
func _cut(outline: Array[Vector2], line: float, side: float) -> Array[Vector2]:
	if is_inf(line):
		return outline
	var kept: Array[Vector2] = []
	for i in outline.size():
		var here := outline[i]
		var next := outline[(i + 1) % outline.size()]
		var a := (here.dot(_way) - line) * side
		var b := (next.dot(_way) - line) * side
		if a >= 0.0:
			kept.append(here)
		if (a > 0.0 and b < 0.0) or (a < 0.0 and b > 0.0):
			kept.append(here.lerp(next, a / (a - b)))
	return kept
