class_name PageRoom
extends RoomScene
## My room on top of the People, Assets and Activities tabs, and what is there instead in prison.
## Apart from RoomScene, because the menu doesn't need these pictures.

## Where each tab is in prison: names in StickerPage's data.
const PRISON := {"people": "visit", "assets": "storeroom", "activities": "yard"}

var _picture: StickerPage  # null before the first show_room


func show_room(page: String, info: Dictionary) -> void:
	_info = info
	_picture = StickerPage.new()
	var visitors: Array[Dictionary] = []
	if _is_prison():
		page = PRISON[page]
		visitors.append({"person": info.get("closest")})
	_picture.show_page(page, info, visitors, Palette.dark)
	_cat_button.visible = _picture.has_cat(info)
	_lamp_button.visible = _picture.has_lamp()
	_lamp_on = _lamp_on or not _picture.has_lamp()
	_layout()
	_me_button.visible = _picture.my_area().has_area()
	queue_redraw()


func _draw_picture(page: Transform2D) -> void:
	_picture.draw_outside(self, _time)
	if not _is_prison():
		_draw_weather()
	_picture.draw_inside(self, page, _time)


func _my_area() -> Rect2:
	return Rect2() if _picture == null else _picture.my_area()


func _cat_area() -> Rect2:
	var area := super()
	if _picture != null:
		area.position += _picture.cat_shift()
	return area
