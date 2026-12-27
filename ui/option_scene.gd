class_name OptionScene
extends Control
## The small picture on top of an option sheet: where I'd go, with me in front of it. It is drawn
## out to the sheet's edges, with the sheet's round corners and drag handle; the control itself
## only takes the room that is left inside the sheet's padding. Scenes: data/option_scenes.json.

const PATH := "res://data/option_scenes.json"
const SIZE := Vector2(350, 110)
const FLOOR := 98.0
## Where I stand, my size compared with my room, and where the sheet cuts me off.
const ME_X := 300.0
const ME_SCALE := 1.364
const ME_CUT := 111.0
const HANDLE := Vector2(36, 4)
const HANDLE_TOP := 8
const HANDLE_COLOR := Color(1, 1, 1, 0.75)
const NIGHT_SHADE := Color(0.56, 0.6, 0.72)

static var _data: Dictionary = {}

var _back: Texture2D
var _stuck: Array[Dictionary] = []  # "textures", "area"
var _me: Dictionary = {}  # see StickerRoom.draw_person
var _shade := Color.WHITE
var _time := 0.0
var _since_frame := 0.0
var _padding := Vector2.ZERO  # the sheet's, left and top
var _picture := Control.new()


static func has_scene(scene: String) -> bool:
	return _all().has(scene)


static func names() -> Array:
	return _all().keys()


## info: see RoomScene.show_room. padding: the sheet's own, which the picture covers.
func _init(scene: String, info: Dictionary, padding: Vector2) -> void:
	name = "OptionScene"
	_padding = padding
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.name = "ScenePicture"
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.clip_contents = true
	_picture.draw.connect(_draw_picture)
	add_child(_picture)
	var data: Dictionary = _all()[scene]
	if Palette.dark and not data.get("night", false):
		_shade = NIGHT_SHADE
	var wall: Array = data["wall"]
	var svg := '<rect width="350" height="112" fill="%s"/><rect y="%.0f" width="350" height="14" fill="%s"/>' % [
			wall[0], FLOOR, wall[1]]
	_back = StickerRoom.texture(svg + StickerRoom.drawing(data["behind"] as Array),
			Rect2(Vector2.ZERO, SIZE))
	for thing: Dictionary in data.get("stuck", []):
		var art := StickerArt.new(float(thing["edge"]))
		art.draw(thing["drawing"] as Array)
		var area: Array = thing["area"]
		var place := Rect2(area[0], area[1], area[2], area[3])
		_stuck.append({"textures": StickerRoom.pair(art, place), "area": place})
	_stand(info, String(data.get("mood", "")))


func _ready() -> void:
	resized.connect(_layout)
	_layout()


func _process(delta: float) -> void:
	if Settings.reduce_motion or not is_visible_in_tree():
		return
	_since_frame += delta
	if _since_frame >= RoomScene.FRAME_SECONDS:
		_time += _since_frame
		_since_frame = 0.0
		_picture.queue_redraw()


## What I wear: prison's clothes there, else those of my age. My size is always my age's.
static func clothes(info: Dictionary) -> Dictionary:
	var mine: Dictionary = StickerSets.stage_data(
			Skins.for_age((info["player"] as LifeCharacter).age))["me"]
	if info.get("skin", "") != Skins.PRISON:
		return mine
	return (StickerSets.stage_data(Skins.PRISON)["me"] as Dictionary).merged(mine)


# mood: how I look here at best (nobody grins at a break-in). info's "scene_mood" is how I look
# whatever my happiness says.
func _stand(info: Dictionary, mood: String) -> void:
	var player := info["player"] as LifeCharacter
	var stage_me := clothes(info)
	var look := StickerRoom.my_look(player, stage_me)
	var mine := StickerRoom.my_mood(info)
	if mine == "happy" and not mood.is_empty():
		mine = mood
	mine = String(info.get("scene_mood", mine))
	var size_here := StickerRoom.my_size(player, stage_me) * ME_SCALE
	_me = {
		"textures": StickerRoom.person(look, mine, size_here),
		"face": look["face"],
		"ink": StickerArt.ink_on(String(look["skin"])),
		"mood": mine,
		"area": StickerRoom.area_of(look),
		"hidden": StickerRoom.hides_eyes(look),
		"x": ME_X,
		"size": size_here,
		"cut": ME_CUT,
	}


func _layout() -> void:
	var width := size.x + 2.0 * _padding.x
	var height := roundf(width * SIZE.y / SIZE.x)
	_picture.position = -_padding
	_picture.size = Vector2(width, height)
	custom_minimum_size.y = maxf(height - _padding.y, 0.0)
	_picture.queue_redraw()


func _draw_picture() -> void:
	var scale_by := _picture.size.x / SIZE.x
	if scale_by <= 0.0:
		return
	var page := Transform2D(0.0, Vector2.ONE * scale_by, 0.0, Vector2.ZERO)
	_draw_back()
	for thing in _stuck:
		var textures: Array[Texture2D] = thing["textures"]
		StickerRoom.draw_sticker(_picture, page, textures, thing["area"] as Rect2,
				StickerRoom.SHADOW_FALL)
	StickerRoom.draw_person(_picture, page, _me, 1.006 - 0.006 * cos(_time * TAU / 3.8), _time)
	_picture.draw_set_transform_matrix(Transform2D.IDENTITY)
	var handle := Vector2(Palette.px(HANDLE.x), Palette.px(HANDLE.y))
	var bar := StyleBoxFlat.new()
	bar.bg_color = HANDLE_COLOR
	bar.set_corner_radius_all(roundi(handle.y / 2.0))
	_picture.draw_style_box(bar, Rect2(Vector2((_picture.size.x - handle.x) / 2.0,
			Palette.px(HANDLE_TOP)), handle))


# The wall and what stands there, with the sheet's round corners at the top.
func _draw_back() -> void:
	var radius := float(Palette.px(Paper.SHEET_RADIUS))
	var points := PackedVector2Array()
	for i in 9:
		var turn := PI + PI / 2.0 * i / 8.0
		points.append(Vector2(radius, radius) + Vector2.from_angle(turn) * radius)
	for i in 9:
		var turn := -PI / 2.0 + PI / 2.0 * i / 8.0
		points.append(Vector2(_picture.size.x - radius, radius) + Vector2.from_angle(turn) * radius)
	points.append(_picture.size)
	points.append(Vector2(0, _picture.size.y))
	var spots := PackedVector2Array()
	for point in points:
		spots.append(point / _picture.size)
	_picture.draw_colored_polygon(points, _shade, spots, _back)


static func _all() -> Dictionary:
	if _data.is_empty():
		_data = JsonFile.read_json(PATH)
	return _data
