class_name DoorScene
extends Control
## The bedroom door from the hallway: closed, with a sign on it and the cat in front.

const HEIGHT := 178
const DOOR := Rect2(-58, 16, 116, 140)  # x from the middle (design px)
const PANELS: Array[Rect2] = [Rect2(-44, 30, 88, 48), Rect2(-44, 92, 88, 50)]
const KNOB := Vector2(45, 89)
const FLOOR := 26
const WALL := Color("#DDE4EF")
const WALL_DARK := Color("#2B3648")
const WOOD := Color("#8A6142")
const WOOD_DEEP := Color("#7A5438")
const FLOORBOARDS := Color("#C8A982")
const FLOORBOARDS_DARK := Color("#6F5A42")
const BRASS := Color("#F2C65A")
const SIGN := Rect2(18, 98, 62, 32)
const TILT := -5.0
const CAT := 58
const CAT_AT := Vector2(-126, 106)


func _init() -> void:
	name = "Door"
	custom_minimum_size.y = Palette.px(HEIGHT)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	accessibility_name = TextFormat.line("A closed door. The sign says: not now.")
	var sign_ := PanelContainer.new()
	sign_.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color.WHITE
	paper.set_corner_radius_all(Palette.px(4))
	paper.shadow_color = Color(0, 0, 0, 0.25)
	paper.shadow_size = Palette.px(2)
	paper.set_content_margin_all(Palette.px(4))
	sign_.add_theme_stylebox_override("panel", paper)
	var words := UiKit.label(TextFormat.line("NOT NOW"), &"Tiny")
	words.add_theme_color_override("font_color", Color("#B23A48"))
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sign_.add_child(words)
	sign_.rotation_degrees = TILT
	add_child(sign_)
	var cat := IconSticker.rect("cat", CAT)
	add_child(cat)
	resized.connect(func() -> void:
		sign_.position = _at(SIGN.position)
		sign_.size = SIGN.size * Palette.SCALE
		cat.position = _at(CAT_AT))


func _draw() -> void:
	var wall := StyleBoxFlat.new()
	wall.bg_color = WALL_DARK if Palette.dark else WALL
	wall.set_corner_radius_all(Palette.px(16))
	draw_style_box(wall, Rect2(Vector2.ZERO, size))
	var boards := StyleBoxFlat.new()
	boards.bg_color = FLOORBOARDS_DARK if Palette.dark else FLOORBOARDS
	boards.corner_radius_bottom_left = Palette.px(16)
	boards.corner_radius_bottom_right = Palette.px(16)
	var floor_height := Palette.px(FLOOR)
	draw_style_box(boards, Rect2(0, size.y - floor_height, size.x, floor_height))
	draw_rect(_place(DOOR), WOOD)
	for panel in PANELS:
		draw_rect(_place(panel), WOOD_DEEP)
	draw_circle(_at(KNOB), Palette.px(5), BRASS, true, -1.0, true)


func _at(point: Vector2) -> Vector2:
	return Vector2(size.x / 2.0, 0) + point * Palette.SCALE


func _place(rect: Rect2) -> Rect2:
	return Rect2(_at(rect.position), rect.size * Palette.SCALE)
