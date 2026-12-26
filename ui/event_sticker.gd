class_name EventSticker
extends Control
## Whoever an event is about, as a sticker beside its words, with an object that belongs to the
## story in front of them; the object alone when it's about nobody. They're stuck on once, when the
## event comes up. How they take my answer shows on their face, and somebody who liked it gets a
## heart stuck on.

## How much closer or further away an answer has to bring us before it shows.
const LIKED := 4
const HURT := -3
## Design px: the room kept free beside the words, as a share of the line and at least and most,
## how far the picture reaches past it, and how tall it gets.
const SHARE := 0.22
const WIDTH := Vector2(50, 78)
const OVER_RIGHT := 8
const OVER_TOP := 18
const TALL := Vector2(56, 90)
## Head and shoulders on the 100 grid, cut off by the line under the words.
const AREA := Rect2(-6, -4, 102, 104)
const CUT := 100.0
## Children on that grid: where their body ends, and their size.
const SMALL := {"child": [87.0, 1.0], "baby": [81.0, 1.15]}
const EDGE := 4.6
const THING := Rect2(-4, 62, 38, 38)
const THING_TILT := -8.0
## An object alone: design px at most and what the words' row is tall at least, its area on a grid
## of its own, and how crooked it sits, before my answer and how much more after it.
const ALONE := 74
const ALONE_ROW := 60
const ALONE_AREA := Rect2(0, 0, 100, 100)
const ALONE_TILTS: Array[float] = [-7.0, 5.0, -4.0, 7.0]
const ANSWERED_TILT := 9.0
const HEART := Rect2(66, -2, 28, 26)
const HEART_SECONDS := 0.55
const HEART_WAIT := 0.35

## Whether the top line leaves room above the words.
var can_reach_up := true:
	set(value):
		can_reach_up = value
		queue_redraw()
## Pixels from under the words to the line below them.
var reach_down := 0.0

var _key := ""  # which event it is
var _mood := ""
var _held := false
var _tilt := 0.0  # of an object alone
var _person: Array[Texture2D] = []  # sticker, edge
var _thing: Array[Texture2D] = []
var _heart: Array[Texture2D] = []
var _since := INF  # seconds since they began to be stuck on
var _heart_since := INF


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)
	hide()


func _process(delta: float) -> void:
	if _held or not is_visible_in_tree():
		return
	_since += delta
	_heart_since += delta
	if _since > StickerRoom.STICK_SECONDS:
		_since = INF
	if _heart_since > HEART_SECONDS:
		_heart_since = INF
	set_process(is_finite(_since) or is_finite(_heart_since))
	queue_redraw()


func _draw() -> void:
	if _since < 0.0:
		return
	if _person.is_empty():
		_draw_alone()
		return
	var tall := clampf(size.y + reach_down + (Palette.px(OVER_TOP) if can_reach_up else 0),
			Palette.px(int(TALL.x)), minf(Palette.px(int(TALL.y)), size.x + Palette.px(OVER_RIGHT)))
	var zoom := tall / CUT
	var page := Transform2D(0.0, Vector2.ONE * zoom, 0.0,
			Vector2(size.x + Palette.px(OVER_RIGHT) - AREA.end.x * zoom, size.y + reach_down - tall))
	var stuck := _stuck()
	_draw_sticker(page, _person, AREA, stuck, StickerRoom.SHADOW)
	if not _thing.is_empty():
		var middle := THING.get_center()
		var tilt := Transform2D(deg_to_rad(THING_TILT), middle) * Transform2D(0.0, -middle)
		_draw_sticker(page * tilt, _thing, THING, stuck, Color.TRANSPARENT)
	if not _heart.is_empty() and _heart_since >= 0.0:
		_draw_sticker(page, _heart, HEART, minf(_heart_since / HEART_SECONDS, 1.0),
				StickerRoom.SHADOW)


func _draw_alone() -> void:
	if _thing.is_empty():
		return
	var side := minf(size.x, Palette.px(ALONE))
	var middle := ALONE_AREA.get_center()
	var page := Transform2D(deg_to_rad(_tilt), Vector2.ONE * side / ALONE_AREA.size.x, 0.0,
			Vector2(size.x - side / 2.0, size.y / 2.0)) * Transform2D(0.0, -middle)
	_draw_sticker(page, _thing, ALONE_AREA, _stuck(), StickerRoom.SHADOW)


# How much of it is on the page, 0 to 1.
func _stuck() -> float:
	if is_inf(_since):
		return 1.0
	return pow(minf(_since / (StickerRoom.STICK_SECONDS * StickerRoom.PRESS_FROM), 1.0), 1.4)


## Shows an object alone. key: which event it is, answered: whether that is over, moving: it is
## stuck on instead of just there.
func show_object(key: String, art: String, answered: bool, moving := false) -> void:
	if key != _key:
		_since = -StickerRoom.WAIT if moving else INF
	_person = []
	_heart = []
	_heart_since = INF
	_thing = IconSticker.pair(art)
	_tilt = ALONE_TILTS[absi(key.hash()) % ALONE_TILTS.size()]
	if answered:
		_tilt += ANSWERED_TILT * signf(_tilt)
	_key = key
	_mood = ""
	set_process(is_finite(_since))
	show()
	queue_redraw()


## Shows someone, or what changed about them. key: which event it is, art: the object's icon or
## "", change: in how close we are. moving: something new is stuck on instead of just there.
func show_person(person: LifeCharacter, key: String, art := "", change := 0,
		moving := false) -> void:
	var fresh := key != _key
	var mood := "happy" if change >= LIKED else ("sad" if change <= HURT else "calm")
	if not person.alive:
		mood = "tired"
	if fresh or mood != _mood:
		_person = _picture_of(person, mood)
	if fresh:
		_thing = _object(art)
		_since = -StickerRoom.WAIT if moving else INF
	if mood != "happy":
		_heart = []
	elif fresh or _heart.is_empty():
		_heart = _heart_picture()
		_heart_since = INF
		if moving:
			_heart_since = -HEART_WAIT - (StickerRoom.STICK_SECONDS if fresh else 0.0)
	_key = key
	_mood = mood
	set_process(is_finite(_since) or is_finite(_heart_since))
	show()
	queue_redraw()


## held: they wait with being stuck on, because something covers the page.
func hold(held: bool) -> void:
	_held = held


## Whether something is still being stuck on.
func is_moving() -> bool:
	return is_processing()


# stuck: how much of it is on the page, 0 to 1. Nothing goes over the line below.
func _draw_sticker(at: Transform2D, textures: Array[Texture2D], area: Rect2, stuck: float,
		shadow: Color) -> void:
	draw_set_transform_matrix(at)
	var fall := StickerRoom.SHADOW_FALL
	if stuck < 1.0:
		var peel := StickerRoom.bend(stuck, area.size)
		peel.bottom = CUT
		peel.add(textures, area, Transform2D.IDENTITY)
		peel.draw_front(self, shadow, fall)
		peel.draw_back(self)
		return
	if shadow.a > 0.0:
		var shown := Vector2(area.size.x, minf(area.size.y, CUT - fall - area.position.y))
		var texels := textures[1].get_size()
		draw_texture_rect_region(textures[1], Rect2(area.position + Vector2(0, fall), shown),
				Rect2(0, 0, texels.x, texels.y * shown.y / area.size.y), shadow)
	draw_texture_rect(textures[0], area, false)


static func _picture_of(person: LifeCharacter, mood: String) -> Array[Texture2D]:
	var look := StickerRoom.look_of(person)
	var art := StickerArt.new(EDGE)
	var fit: Array = SMALL.get(look["face"], [CUT, 1.0])
	art.open("translate(50 %.1f) scale(%.2f) translate(-50 -%.1f)" % [CUT, fit[1], fit[0]])
	art.person(look, mood, true)
	art.close()
	var pictures := StickerRoom.pair(art, AREA)
	if not person.alive:
		var grey := pictures[0].get_image()
		grey.adjust_bcs(1.0, 1.0, 0.0)
		pictures[0] = ImageTexture.create_from_image(grey)
	return pictures


# The icon, and its shape in white for the back.
static func _object(art: String) -> Array[Texture2D]:
	if art.is_empty():
		return []
	var picture := Icons.art(art)
	var image := picture.get_image()
	if image.is_compressed():
		image.decompress()
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGBA8)
	var white := Image.create_empty(image.get_width(), image.get_height(), false, Image.FORMAT_RGBA8)
	var paper := white.duplicate() as Image
	paper.fill(Color.WHITE)
	white.blit_rect_mask(paper, image, Rect2i(Vector2i.ZERO, image.get_size()), Vector2i.ZERO)
	return [picture, ImageTexture.create_from_image(white)]


static func _heart_picture() -> Array[Texture2D]:
	var art := StickerArt.new(2.4)
	art.open("translate(%.1f %.1f)" % [HEART.position.x + 2.0, HEART.position.y + 1.0])
	art.part("M12 20.5C6 16.5 2.8 12.8 2.8 8.9 2.8 5.9 5 3.8 7.7 3.8 9.5 3.8 11.1 4.8"
			+ " 12 6.4 12.9 4.8 14.5 3.8 16.3 3.8 19 3.8 21.2 5.9 21.2 8.9 21.2 12.8 18 16.5 12 20.5z",
			"#D0667A", 3, 21)
	art.line("M6 9.3C6 8 6.8 7.1 8 7", "#FFFFFF", 1.3)
	art.close()
	return StickerRoom.pair(art, HEART)
