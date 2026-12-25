class_name PageRoom
extends RoomScene
## My room on top of the People, Assets and Activities tabs. In prison it's the cell, as
## everywhere. Apart from RoomScene, because the menu doesn't need these pictures.

var _picture: StickerPage  # null in prison


func show_room(page: String, info: Dictionary) -> void:
	if info["skin"] == Skins.PRISON:
		_picture = null
		_lamp_button.show()
		super(page, info)
		return
	_page = page
	_info = info
	_sky = sky_of(info["season"])
	_picture = StickerPage.new()
	_picture.show_page(page, info, [], Palette.dark)
	_cat_button.visible = _picture.has_cat(info)
	_lamp_button.visible = _picture.has_lamp()
	_lamp_on = _lamp_on or not _picture.has_lamp()
	_layout()
	queue_redraw()


func _draw_picture(page: Transform2D) -> void:
	if _picture == null:
		super(page)
		return
	_picture.draw_outside(self, _time)
	_draw_weather()
	_picture.draw_inside(self, page, _time)


func _my_area() -> Rect2:
	return super() if _picture == null else _picture.my_area()


func _cat_area() -> Rect2:
	var area := super()
	if _picture != null:
		area.position += _picture.cat_shift()
	return area
