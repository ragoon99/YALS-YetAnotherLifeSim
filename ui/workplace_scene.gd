class_name WorkplaceScene
extends Control
## The picture on the Work tab of a full-time job or at school: where I am, with me and the people
## there. Bubbles at work show their mood. Also draws the chair of a promotion race. Only
## decoration.

const WIDTH := RoomScene.WIDTH
const HEIGHT := RoomScene.HEIGHT
const RACE := "race"
const SCHOOL := "school"
const PRISON := "laundry"
const OFFICE := "office"  # also for places without a picture of their own

var _picture: StickerPage
var _time := 0.0
var _since_frame := 0.0


func _init() -> void:
	custom_minimum_size.y = Palette.px(HEIGHT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	clip_contents = true  # people are cut off by the picture's edge
	resized.connect(func() -> void: custom_minimum_size.y = roundf(HEIGHT * size.x / WIDTH))


func _process(delta: float) -> void:
	if Settings.reduce_motion or not is_visible_in_tree():
		return
	_time += delta
	_since_frame += delta
	if _since_frame >= RoomScene.FRAME_SECONDS:
		_since_frame = 0.0
		queue_redraw()


func _draw() -> void:
	if _picture == null:
		return
	var k := size.x / WIDTH
	var page := Transform2D(0.0, Vector2(k, k), 0.0, Vector2.ZERO)
	draw_set_transform_matrix(page)
	_picture.draw_outside(self, _time)
	_picture.draw_inside(self, page, _time)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	draw_style_box(get_theme_stylebox("panel", "RoomFrame"), Rect2(Vector2.ZERO, size))


## place: an Office place, SCHOOL, PRISON or RACE. info: see LifeLook.room. people: see
## StickerPage.show_page; at work Crew.rows(), of which the first ones are in the picture, at
## school School.rows(), for a race only the rival.
func show_place(place: String, info: Dictionary, people: Array) -> void:
	_picture = StickerPage.new()
	_picture.show_page(OFFICE if place == Office.OTHER_PLACE else place, info, people, Palette.dark)
	queue_redraw()
