class_name FarewellScene
extends Control
## The picture in the obituary: my portrait with a ribbon, a candle and flowers, and as far as I
## had them a photo of us, my dearest piece and my pet.

const PAGE := "farewell"
## The portrait's place in its frame, and how a person's 100 grid is moved and scaled for it.
const FRAME := Rect2(151, 29, 48, 50)
const SITTER := Transform2D(0.0, Vector2(0.6, 0.6), 0.0, Vector2(145, 24))
const SITTER_EDGE := 4.0
## Where my things are: the middle and the size of each.
const PHOTO := Vector3(41, 60, 36)
const TREASURE := Vector3(84, 92, 38)
const PET := Vector3(272, 92, 42)

var _back: Texture2D
var _frame: Texture2D
var _sitter: Texture2D
var _near: Texture2D
var _things: Array[Dictionary] = []  # "textures": sticker and edge, "area"


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	resized.connect(_fit)


func _draw() -> void:
	if _back == null:
		return
	var page := Transform2D(0.0, Vector2.ONE * size.x / RoomScene.WIDTH, 0.0, Vector2.ZERO)
	draw_set_transform_matrix(page)
	draw_texture_rect(_back, StickerRoom.AREA, false)
	for thing in _things:
		var textures: Array[Texture2D] = thing["textures"]
		StickerRoom.draw_sticker(self, page, textures, thing["area"] as Rect2, StickerRoom.SHADOW_FALL)
	draw_texture_rect(_frame, StickerRoom.AREA, false)
	draw_texture_rect(_sitter, FRAME, false)
	draw_texture_rect(_near, StickerRoom.AREA, false)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	draw_style_box(get_theme_stylebox("panel", "RoomFrame"), Rect2(Vector2.ZERO, size))


## summary: see LifeSummary.build.
func show_farewell(summary: Dictionary) -> void:
	var data := StickerPage.page(PAGE)
	var dark := Palette.dark
	var walls: Array = (data["walls"] as Dictionary)["dark" if dark else "light"]
	_back = StickerRoom.texture(StickerRoom.walls_svg(walls,
			StickerRoom.drawing(StickerSets.steps(data, "behind", dark))))
	_frame = StickerRoom.texture(StickerRoom.drawing(data["frame"] as Array))
	_near = StickerRoom.texture(StickerRoom.drawing(StickerSets.steps(data, "in_front", dark)))
	var me := summary["person"] as LifeCharacter
	_sitter = _portrait(Obituary.at_age(me, me.age))
	_things.clear()
	var had: Dictionary = summary["keepsakes"]
	if had.has("photo"):
		_put("photo", PHOTO)
	if had.has("treasure"):
		_put(had["treasure"], TREASURE)
	if had.has("pet"):
		_put(had["pet"], PET)
	_fit()
	queue_redraw()


static func _portrait(me: LifeCharacter) -> Texture2D:
	var look := StickerRoom.my_look(me,
			StickerSets.stage_data(Skins.for_age(me.age))["me"] as Dictionary)
	var fit: Array = Portrait.SMALL.get(look["face"], [100.0, 1.0])
	var art := StickerArt.new(SITTER_EDGE)
	art.open("translate(%.1f %.1f) scale(%.2f) translate(50 100) scale(%.2f) translate(-50 -%.1f)" % [
			SITTER.origin.x, SITTER.origin.y, SITTER.x.x, fit[1], fit[0]])
	art.person(look, "happy", true)
	art.close()
	return StickerRoom.texture(art.svg(), FRAME)


func _put(icon: String, place: Vector3) -> void:
	var side := place.z * IconSticker.grown()
	_things.append({"textures": IconSticker.pair(icon),
			"area": Rect2(place.x - side / 2.0, place.y - side / 2.0, side, side)})


func _fit() -> void:
	custom_minimum_size.y = roundf(size.x * RoomScene.HEIGHT / RoomScene.WIDTH)
