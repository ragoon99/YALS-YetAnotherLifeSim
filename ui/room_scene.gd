class_name RoomScene
extends Control
## The picture at the top of a page: my room at my stage of life, with me in it, the things
## I own, the season outside and whoever this year's event is about. Decoration over the game
## state: tapping the lamp, me or the cat changes nothing.

## The headline tag was tapped.
signal news_pressed

## The picture is drawn on a WIDTH x HEIGHT grid, stretched to the control's width.
const WIDTH := 350.0
const HEIGHT := 132.0
## Pixels per grid unit the drawings are rasterised at.
const RASTER := 3.0
## How much of the visitor's distance shows when they sit at my desk.
const STICKER_SHIFT := 0.13
const FRAME_SECONDS := 1.0 / 30.0
const LOW_STAT := 30
const PURR_SECONDS := 1.6
const THOUGHT_SECONDS := 4.0
## How long the birthday tag stays when there is a headline to show after it.
const TURNED_SECONDS := 4.0
## How long the headline tag stays on screen. News keeps its dot until the headline is read.
const NEWS_SECONDS := 8.0
## Design px of the headline tag's dot and the gap after it.
const NEWS_DOT := 8
const NEWS_GAP := 7
## Seconds a note takes to fade in.
const POP_SECONDS := 0.4
## Drawings kept in memory, in bytes: all tabs of one life fit twice.
const MAX_CACHE := 96 * 1024 * 1024
## How big I am per stage: size at the first and last age, and where my feet stay.
const GROWTH := {
	"baby": [0, 4, 0.52, 0.68, Vector2(136, 112)],
	"child": [5, 12, 0.74, 0.9, Vector2(137, 101)],
	"teen": [13, 19, 0.9, 1.0, Vector2(133, 97)],
}
## My size when standing by the window on the other pages, in prison.
const STAND_SIZES := {"baby": 0.55, "child": 0.75, "teen": 0.88}
## Window per season: sky, city, sun, sun height, sun size, clouds, lit windows, falling dots.
const SKIES := [
	["#C3E2EE", "#8DB0BF", "#FFE08A", 30, 8, true, false, "#E88BB0"],
	["#9CCDEC", "#6C99B8", "#FFD24D", 26, 9, true, false, ""],
	["#EBAA75", "#7C4B46", "#FFE0A6", 48, 9, false, true, "#B5461A"],
	["#2B3A5C", "#1E2A44", "#F3E6C4", 28, 7, false, true, "#FFFFFF"],
]
const NIGHT := ["#1B2438", "#111829", "#F3E6C4", 28, 7, false, true]
const FLAKES: Array[Vector3] = [Vector3(236, 34, 1.5), Vector3(268, 50, 1.2),
		Vector3(300, 40, 1.5), Vector3(326, 62, 1.2), Vector3(250, 66, 1.2),
		Vector3(284, 26, 1.5), Vector3(314, 74, 1.2)]
const DROPS: Array[Vector2] = [Vector2(232, 20), Vector2(248, 34), Vector2(262, 18),
		Vector2(276, 40), Vector2(290, 24), Vector2(304, 44), Vector2(318, 22),
		Vector2(240, 58), Vector2(268, 66), Vector2(298, 70), Vector2(326, 56)]
const WINDOW := Rect2(222, 12, 112, 82)
const ME := Rect2(100, 24, 72, 78)
## A portrait head (36 grid) to the room: eyes 5.4 apart there, 8 here.
const HEAD_SCALE := 1.48
const VISITOR := Rect2(222, 56, 42, 62)
const TAIL := Rect2(270, 82, 26, 22)
const EYE := "#33231B"
const MOUTHS := ["M132 56.5q4 -3 8 0", "M132 54.5q4 2.5 8 0", "M131 53q5 5 10 0"]
const PRISON_PROPS := '<rect x="18" y="92" width="80" height="10" rx="2" fill="#7D8088"/><rect x="22" y="102" width="4" height="10" fill="#5E6168"/><rect x="90" y="102" width="4" height="10" fill="#5E6168"/><rect x="22" y="86" width="22" height="8" rx="3" fill="#E9E8E4"/>'
const DESK := '<rect x="96" y="96" width="112" height="7" rx="2" fill="#8F6E4B"/><rect x="104" y="103" width="5" height="18" fill="#8F6E4B"/><rect x="196" y="103" width="5" height="18" fill="#8F6E4B"/>'
const LAPTOP := '<path d="M158 96l7-18h32l-5 18z" fill="#3D4452"/><path d="M162 93l5-13h26l-4 13z" fill="#9FD3C6"/>'
const CAT := '<path d="M282 93c0-9 4-14 9-14s9 5 9 14z" fill="#2A2522"/><circle cx="291" cy="76" r="5.5" fill="#2A2522"/><path d="M287 72l1-5 3 3z M295 72l-1-5-3 3z" fill="#2A2522"/>'
const CAT_TAIL := '<path d="M290 88c-10 2-14 8-9 10" fill="none" stroke="#2A2522" stroke-width="3" stroke-linecap="round"/>'

static var _cache: Dictionary = {}  # svg text -> Texture2D, the last used one at the end
static var _cache_size := 0  # in bytes

var _info: Dictionary = {}
var _page := "life"
var _back: Texture2D  # wall, sky and sun
var _front: Texture2D  # window frame, floor and everything behind me
var _city: Texture2D
var _me: Texture2D
var _cat: Texture2D
var _tail: Texture2D
var _visitor: LifeCharacter
var _visitor_texture: Texture2D
var _visitor_closeness := 50.0
var _visitor_x := 0.0
var _visitor_in := 1.0  # 0 just coming in, 1 arrived
var _reaction := 0  # closeness change after a choice; _reacted says whether one is shown
var _reacted := false
var _talking := false
var _asker: LifeCharacter  # whoever wants an answer, here or on the event card
var _sky: Array = SKIES[0]
var _lamp_on := true
var _time := 0.0
var _since_frame := 0.0
var _note_tween: Tween
var _lamp_button: Button
var _me_button: Button
var _cat_button: Button
var _stickers := StickerRoom.new()
var _sticker_style := false  # the Life room is drawn by _stickers
var _stickers_held := false
var _low_note: PanelContainer
var _news := ""
var _news_tag: Button  # the headline, in the low note's place while there is none
var _news_text: Label
var _news_left := 0.0  # seconds the headline still has on screen this year
var _news_fade: Tween
var _purr: PanelContainer


func _init() -> void:
	custom_minimum_size.y = Palette.px(HEIGHT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	clip_contents = true  # the lamp's glow is wider than the wall is high
	_lamp_button = _tap_area(TextFormat.line("Lamp"), _on_lamp)
	_me_button = _tap_area(TextFormat.line("What am I thinking?"), _on_me)
	_cat_button = _tap_area(TextFormat.line("Pet the cat"), _on_cat)
	_build_news_tag()
	resized.connect(_layout)


func _process(delta: float) -> void:
	_count_news_down(delta)
	if Settings.reduce_motion or not is_visible_in_tree():
		return
	_time += delta
	_since_frame += delta
	if _since_frame < FRAME_SECONDS:
		return
	_visitor_in = minf(_visitor_in + _since_frame / 0.6, 1.0)
	_visitor_x = lerpf(_visitor_x, _visitor_target(), minf(_since_frame * 5.0, 1.0))
	if _sticker_style and not _stickers_held:
		_stickers.tick(_since_frame)
	_since_frame = 0.0
	queue_redraw()


func _draw() -> void:
	if _info.is_empty():
		return
	var k := size.x / WIDTH
	var page := Transform2D(0.0, Vector2(k, k), 0.0, Vector2.ZERO)
	draw_set_transform_matrix(page)
	_draw_picture(page)
	_draw_frame()


func _draw_picture(page: Transform2D) -> void:
	if _sticker_style:
		_draw_stickers(page)
	else:
		_draw_cell(page)


# Behind bars everything keeps the plain old look.
func _draw_cell(page: Transform2D) -> void:
	var full := Rect2(0, 0, WIDTH, HEIGHT)
	draw_texture_rect(_back, full, false)
	if _sky[5]:
		_draw_clouds()
	draw_texture_rect(_city, full, false)
	_draw_weather()
	_draw_lamp_light()
	draw_texture_rect(_front, full, false)
	_draw_me(page)
	draw_set_transform_matrix(page)
	if _visitor != null:
		_draw_visitor(page)
		draw_set_transform_matrix(page)
	if _cat != null:
		draw_texture_rect(_cat, full, false)
		var swing := deg_to_rad(7.0 - 7.0 * cos(_time * TAU / 2.6))
		var root := Vector2(290, 88)
		draw_set_transform_matrix(page * Transform2D(swing, root) * Transform2D(0.0, -root))
		draw_texture_rect(_tail, TAIL, false)


func _draw_stickers(page: Transform2D) -> void:
	_stickers.draw_outside(self, _time)
	_draw_weather()
	_stickers.draw_inside(self, page, _time, _visitor_x * STICKER_SHIFT)
	if _visitor == null or _stickers.is_coming("guest"):
		return
	# The old bubble's place, moved to beside the taller head at the desk.
	draw_set_transform_matrix(page * Transform2D(0.0, Vector2(3, -28) + _stickers.bubble_spot()))
	if _talking:
		_draw_bubble(Color.WHITE)
	elif _reacted:
		_draw_reaction()


# The border, and the dark when the lamp is off.
func _draw_frame() -> void:
	draw_set_transform_matrix(Transform2D.IDENTITY)
	var frame := get_theme_stylebox("panel", "RoomFrame")
	if not _lamp_on:
		var shade := StyleBoxFlat.new()
		shade.bg_color = Color(0.078, 0.094, 0.157, 0.34)
		shade.set_corner_radius_all(Palette.px(14))
		draw_style_box(shade, Rect2(Vector2.ZERO, size))
	draw_style_box(frame, Rect2(Vector2.ZERO, size))


## A sunny room for someone without a life behind them (the menu, About).
static func cover(person: LifeCharacter) -> Dictionary:
	var nobody: Array[LifeCharacter] = []
	return {"player": person, "skin": Palette.skin, "happiness": 80, "health": 80, "season": 0,
			"cat": true, "car": false, "degree": false, "wedding": false, "home": false, "keys": false,
			"people": nobody}


## page: which page it's on; outside prison this is the Life room on each (but see PageRoom).
## info: {"player": LifeCharacter, "skin", "happiness", "health", "season": 0-3, "cat": bool,
## "car": bool, "degree": bool, "wedding": bool, "people": [LifeCharacter for the wall],
## "spouse": LifeCharacter for the wedding photo, "memory": one who died, both if any,
## "home": bool, "keys": bool (to a home or a car)}.
func show_room(page: String, info: Dictionary) -> void:
	_page = page
	_info = info
	_sky = sky_of(info["season"])
	var has_cat: bool = info["cat"]
	_cat_button.visible = has_cat
	_sticker_style = not _is_prison()
	if _sticker_style:
		_stickers.show_life(info, Palette.dark, page == "life")
		_seat_visitor(false)
		_layout()
		queue_redraw()
		return
	_back = texture_of(_back_svg(), Rect2(0, 0, WIDTH, HEIGHT))
	_city = texture_of(city_svg(_sky), Rect2(0, 0, WIDTH, HEIGHT))
	_front = texture_of(_front_svg(), Rect2(0, 0, WIDTH, HEIGHT))
	_me = texture_of(_me_svg(), ME)
	_cat = texture_of(CAT, Rect2(0, 0, WIDTH, HEIGHT)) if has_cat else null
	_tail = texture_of(CAT_TAIL, TAIL) if has_cat else null
	_layout()
	queue_redraw()


## Someone has something to say: they come in and stand closer the closer we are.
func show_visitor(person: LifeCharacter, closeness: int) -> void:
	var arrived := _visitor != person
	_visitor = person
	_visitor_closeness = closeness
	_visitor_texture = texture_of(_visitor_svg(person), VISITOR)
	_talking = true
	_asker = person
	_reacted = false
	_seat_visitor(arrived)
	if arrived:
		_visitor_x = _visitor_target()
		_visitor_in = 1.0 if Settings.reduce_motion else 0.0
	queue_redraw()


## How the visitor took my answer.
func show_reaction(person: LifeCharacter, closeness: int, change: int) -> void:
	if _visitor != person:
		show_visitor(person, closeness)
	_visitor_closeness = closeness
	_visitor_texture = texture_of(_visitor_svg(person, change < 0), VISITOR)
	_talking = false
	_asker = null
	_reacted = change != 0
	_reaction = change
	_seat_visitor(false)
	if Settings.reduce_motion:
		_visitor_x = _visitor_target()
	queue_redraw()


## asker: someone who still waits for an answer on the event card.
func clear_visitor(asker: LifeCharacter = null) -> void:
	_visitor = null
	_asker = asker
	_stickers.clear_guest()
	queue_redraw()


## held: new things wait with landing, because something covers the room.
func hold_stickers(held: bool) -> void:
	_stickers_held = held


# In the sticker room they sit beside me. arrived: they've only just come in.
func _seat_visitor(arrived: bool) -> void:
	if not _sticker_style or _visitor == null:
		return
	var mood := "calm"
	if _reacted:
		mood = "happy" if _reaction > 0 else "sad"
	_stickers.seat_guest(_visitor, mood, arrived)


## The "Turned 35" tag with last year's biggest changes (chips: [{"text", "kind"}]).
func show_turned(age: int, chips: Array[Dictionary]) -> void:
	_news_left = NEWS_SECONDS
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", Palette.px(6))
	var badge := PanelContainer.new()
	badge.theme_type_variation = &"GlobeBadge"
	badge.custom_minimum_size = Vector2.ONE * Palette.px(20)
	badge.add_child(Icons.line_rect("ageup", 13, Palette.on_accent))
	row.add_child(badge)
	row.add_child(UiKit.label(TextFormat.line("Turned %d") % age, &"RoomTagText"))
	for chip in chips:
		var look := "Mini" + String(chip["kind"]).capitalize()
		var box := PanelContainer.new()
		box.theme_type_variation = StringName(look)
		box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		box.add_child(UiKit.label(chip["text"], StringName(look + "Text")))
		row.add_child(box)
	_show_low_note(&"RoomTag", row, 0.0 if _news.is_empty() else TURNED_SECONDS)


func clear_turned() -> void:
	_end_low_note()


## This year's headline, until it's read ("" for none). It waits for the birthday tag.
func set_news(headline: String) -> void:
	if headline == _news:
		return
	_news = headline
	_news_left = NEWS_SECONDS
	_news_text.text = _news
	_news_tag.accessibility_name = TextFormat.line("World news: %s") % _news
	_place_news_tag()
	_news_tag.hide()
	if _low_note == null:
		_show_news_tag()


func _visitor_target() -> float:
	return 60.0 - _visitor_closeness


func _is_prison() -> bool:
	return _info["skin"] == Skins.PRISON


# My stage, also in prison (where the room has its own skin).
func _stage() -> String:
	return Skins.for_age((_info["player"] as LifeCharacter).age)


func _at_desk() -> bool:
	return _page in ["life", "work", "school"]


func _draw_clouds() -> void:
	var drift := 7.0 * sin(_time * TAU / 28.0)
	var white := Color(1, 1, 1, 0.8)
	for puff: Vector4 in [Vector4(246, 32, 12, 4.5), Vector4(253, 28, 7, 4.5),
			Vector4(296, 46, 10, 3.5)]:
		var shape := PackedVector2Array()
		for i in 20:
			var angle := TAU * i / 20.0
			shape.append(Vector2(puff.x + drift + cos(angle) * puff.z,
					puff.y + sin(angle) * puff.w))
		draw_colored_polygon(shape, white)


func _draw_weather() -> void:
	var fall := String(_sky[7])
	if int(_info["happiness"]) < LOW_STAT:
		draw_rect(WINDOW, Color(0.231, 0.29, 0.388, 0.6))
		var t := fmod(_time / 0.7, 1.0)
		for drop in DROPS:
			var from := drop + Vector2(-6.0 * t, 40.0 * t - 20.0)
			if WINDOW.has_point(from) and WINDOW.has_point(from + Vector2(-3, 8)):
				draw_line(from, from + Vector2(-3, 8), Color(0.725, 0.784, 0.863, 0.8), 1.2, true)
	elif not fall.is_empty():
		for i in FLAKES.size():
			var flake := FLAKES[i]
			var shift := 24.0 * fmod(_time / (5.0 if i < 4 else 7.0), 1.0) - 24.0
			var at := Vector2(flake.x, flake.y + shift)
			if WINDOW.grow(-2).has_point(at):
				draw_circle(at, flake.z, Color(Color(fall), 0.9), true, -1.0, true)


func _draw_lamp_light() -> void:
	if not _lamp_on:
		return
	var happy := float(_info["happiness"])
	var glow := 0.25 + happy * 0.004
	if Palette.dark:
		glow *= 0.45
	glow *= 0.875 + 0.125 * cos(_time * TAU / 4.0)
	draw_circle(Vector2(166, 26), 46.0,
			Color(Color("#F6D9A0") if happy >= 55 else Color("#C9D6E6"), glow), true, -1.0, true)


func _draw_me(page: Transform2D) -> void:
	var scale_by := 1.0
	var move := Vector2.ZERO
	var stage := _stage()
	if not _at_desk():
		scale_by = float(STAND_SIZES.get(stage, 0.95))
		move = Vector2(243.0 - 136.0 * scale_by, 113.0 - 96.0 * scale_by)
	elif GROWTH.has(stage):
		var grow: Array = GROWTH[stage]
		var share := float((_info["player"] as LifeCharacter).age - int(grow[0])) \
				/ float(int(grow[1]) - int(grow[0]))
		scale_by = lerpf(grow[2], grow[3], clampf(share, 0.0, 1.0))
		var feet: Vector2 = grow[4]
		move = Vector2(feet.x - 136.0 * scale_by, feet.y - 96.0 * scale_by)
	else:
		move.y = 16.0  # no desk to sit at: down to the floor
	var breath := 1.009 - 0.009 * cos(_time * TAU / 3.8)
	var body := page * Transform2D(0.0, Vector2(scale_by, scale_by * breath), 0.0,
			move + Vector2(0, 96.0 * scale_by * (1.0 - breath)))
	draw_set_transform_matrix(body)
	draw_texture_rect(_me, ME, false)
	var look := 1.0 if _visitor != null else 0.0
	_draw_eyes(body, Vector2(132 + look, 48.5), Vector2(140 + look, 48.5), 1.4, _time,
			_info["player"] as LifeCharacter)


func _draw_eyes(at: Transform2D, left: Vector2, right: Vector2, radius: float,
		clock: float, person: LifeCharacter) -> void:
	var skin: String = StickerArt.SKINS[int(Looks.of(person)["skin"])]
	var ink := Color(StickerArt.DARK_INK if StickerArt.is_dark(skin) else EYE)
	var beat := fmod(clock / 4.6, 1.0)
	var open := 1.0 if beat < 0.94 else maxf(absf(beat - 0.97) / 0.03, 0.1)
	draw_set_transform_matrix(at * Transform2D(0.0, Vector2(1, open), 0.0,
			Vector2(0, left.y * (1.0 - open))))
	draw_circle(left, radius, ink, true, -1.0, true)
	draw_circle(right, radius, ink, true, -1.0, true)


func _draw_visitor(page: Transform2D) -> void:
	var eased := 1.0 - pow(1.0 - _visitor_in, 2.0)
	var grown := _visitor_size()
	var feet := Vector2(243, 113)
	var at := page * Transform2D(0.0, Vector2.ONE * grown, 0.0,
			feet * (1.0 - grown) + Vector2(_visitor_x + 40.0 * (1.0 - eased), 0))
	var tint := Color(1, 1, 1, eased)
	draw_set_transform_matrix(at)
	draw_texture_rect(_visitor_texture, VISITOR, false, tint)
	var ring := Palette.line
	if _visitor_closeness >= 70:
		ring = Palette.gold
	elif _visitor_closeness < 40:
		ring = Color("#8FA3B8")
	draw_arc(Vector2(243, 74), 13.5, 0.0, TAU, 40, Color(ring, 0.9 * eased), 2.0, true)
	if eased >= 1.0:
		_draw_eyes(at, Vector2(238.5, 74.5), Vector2(244.5, 74.5), 1.2, _time + 2.0,
				_visitor)
	draw_set_transform_matrix(at)
	if _talking:
		_draw_bubble(tint)
	elif _reacted:
		_draw_reaction()


func _draw_bubble(tint: Color) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Color.WHITE * tint
	box.set_corner_radius_all(7)
	box.border_color = Palette.line * tint
	box.set_border_width_all(1)
	box.corner_detail = 12
	draw_colored_polygon(PackedVector2Array([Vector2(257, 65), Vector2(264, 65),
			Vector2(257, 72)]), Color.WHITE * tint)
	draw_style_box(box, Rect2(247, 44, 44, 22))
	for i in 3:
		var beat := fmod(_time / 1.2 - i * 0.125 + 1.0, 1.0)
		var lift := 3.0 * sin(PI * beat / 0.6) if beat < 0.6 else 0.0
		draw_circle(Vector2(261 + i * 8, 55 - lift), 2.4, Palette.primary * tint, true, -1.0, true)


func _draw_reaction() -> void:
	var at := Vector2(259, 56)
	draw_circle(at, 10.0, Color.WHITE, true, -1.0, true)
	draw_arc(at, 10.0, 0.0, TAU, 32, Palette.line, 1.0, true)
	if _reaction > 0:
		draw_texture_rect(Icons.art("heart"), Rect2(at - Vector2(6.5, 6), Vector2(13, 13)), false)
		return
	var grey := Color("#7D8794")
	for x: float in [-2.6, 2.6]:
		draw_circle(at + Vector2(x, -2.5), 1.1, grey, true, -1.0, true)
	draw_line(at + Vector2(-3.5, 3), at + Vector2(3.5, 3), grey, 1.4, true)


func _back_svg() -> String:
	return ('<clipPath id="r"><rect width="350" height="132" rx="14"/></clipPath>'
			+ '<g clip-path="url(#r)"><rect width="350" height="132" fill="%s"/></g>' % _hex(Palette.wall)
			+ '<rect x="222" y="12" width="112" height="82" rx="3" fill="%s"/>' % _sky[0]
			+ '<circle cx="314" cy="%d" r="%d" fill="%s"/>' % [_sky[3], _sky[4], _sky[2]])


static func city_svg(sky: Array) -> String:
	var svg := '<path d="M222 94v-18h12v-7h7v7h10l5-12 5 12h9v-10a7 7 0 0 1 14 0v10h10v-22l4-9 4 9v22h14v-8h10v26z" fill="%s"/>' % sky[1]
	if sky[6]:
		svg += '<g fill="#F6C66B"><rect x="227" y="81" width="2.5" height="3"/><rect x="236" y="75" width="2.5" height="3"/><rect x="236" y="84" width="2.5" height="3"/><rect x="265" y="82" width="2.5" height="3"/><rect x="321" y="80" width="2.5" height="3"/></g>'
	return svg


func _front_svg() -> String:
	var frame := _hex(Palette.frame)
	var svg := ('<rect x="218" y="8" width="120" height="90" rx="5" fill="none" stroke="%s" stroke-width="5"/>' % frame
			+ '<path d="M278 10v86" stroke="%s" stroke-width="3.5"/>' % frame)
	svg += '<path d="M234 10v86 M252 10v86 M270 10v86 M288 10v86 M306 10v86 M324 10v86" stroke="#4A4D55" stroke-width="4"/>'
	svg += '<rect x="214" y="93" width="128" height="7" rx="2" fill="%s"/>' % frame
	svg += '<path d="M0 110h350v8a14 14 0 0 1-14 14H14a14 14 0 0 1-14-14z" fill="%s"/>' % _hex(Palette.floor)
	svg += ('<path d="M166 0v14" stroke="#6B5A48" stroke-width="1.5"/><path d="M156 24l4-10h12l4 10z" fill="%s"/>' % _hex(Palette.primary)
			+ '<circle cx="166" cy="26" r="3" fill="#FFF3D6"/>')
	return svg + PRISON_PROPS


func _me_svg() -> String:
	var player := _info["player"] as LifeCharacter
	var stage := _stage()
	var look := Portrait.look(player, true)
	var hair := String(look["hair"])
	var svg := '<path d="M112 96c0-20 9-30 24-30s24 10 24 30z" fill="%s"/><rect x="130" y="54" width="12" height="14" rx="5" fill="%s"/>' % [look["coat"], Portrait.neck_of(look)]
	if look["face"] != "grown":
		# The portrait's baby or child head, placed so its eyes sit where the room draws them.
		svg += '<g transform="translate(%.2f %.2f) scale(%.2f)">%s</g>' % [
			136.0 - 18.0 * HEAD_SCALE, 48.5 - 16.5 * HEAD_SCALE, HEAD_SCALE, Portrait.head_svg(look)]
	else:
		match Portrait.old_style(look):
			"bun":
				svg += '<circle cx="136" cy="32" r="6" fill="%s"/>' % hair
			"long":
				svg += '<path d="M121 50c0-13 7-20 15-20s15 7 15 20v11c-3 1-5 0-6-2V48h-18v11c-1 2-3 3-6 2z" fill="%s"/>' % hair
		svg += '<ellipse cx="136" cy="48" rx="10" ry="11" fill="%s"/><path d="M126 44c3-7 14-8 20-1-6-1-13-1-20 1z" fill="%s"/>' % [look["skin"], hair]
	if look["glasses"]:
		svg += '<g fill="none" stroke="#3A2E24" stroke-width="1.3"><circle cx="132" cy="48" r="3.2"/><circle cx="140" cy="48" r="3.2"/></g>'
	var happy := int(_info["happiness"])
	var mouth: String = MOUTHS[2 if happy >= 65 else (1 if happy >= 35 else 0)]
	svg += '<path d="%s" fill="none" stroke="%s" stroke-width="1.4" stroke-linecap="round"/>' % [
			mouth, Portrait.mouth_of(look)]
	if stage == "teen":
		svg += '<path d="M124 46a12 12 0 0 1 24 0" fill="none" stroke="#2C2F45" stroke-width="3"/>'
	return svg


func _visitor_svg(person: LifeCharacter, upset := false) -> String:
	var look := Portrait.look(person)
	var style := Portrait.old_style(look)
	var svg := '<ellipse cx="243" cy="113" rx="17" ry="3" fill="#000000" opacity="0.1"/><path d="M227 112c0-17 7-25 16-25s16 8 16 25z" fill="%s"/>' % look["coat"]
	if style == "long":
		svg += '<path d="M232 76c0-10 5-15 11-15s11 5 11 15v10c-2 1-4 0-5-1h-12c-1 1-3 2-5 1z" fill="%s"/>' % look["hair"]
	elif style == "pigtails":
		svg += '<path d="M234 72c-6 1-8 6-7 11 4-1 6-4 7-8z M252 72c6 1 8 6 7 11-4-1-6-4-7-8z" fill="%s"/>' % look["hair"]
	elif style == "bun":
		svg += '<circle cx="243" cy="61" r="4" fill="%s"/>' % look["hair"]
	svg += '<rect x="239" y="80" width="8" height="9" rx="3" fill="%s"/><ellipse cx="243" cy="74" rx="8.5" ry="9.5" fill="%s"/><path d="M234 72c1-8 6-11 10-11s8 3 8 9c-4-3-11-3-18 2z" fill="%s"/>' % [
			Portrait.neck_of(look), look["skin"], look["hair"]]
	return svg + '<path d="%s" fill="none" stroke="%s" stroke-width="1.3" stroke-linecap="round"/>' % [
			"M239 81q3 -2.5 6 0" if upset else "M239 79q3 2.5 6 0", Portrait.mouth_of(look)]


func _visitor_size() -> float:
	if _visitor.age < 5:
		return 0.6
	return 0.78 if _visitor.age < 13 else 1.0


## The sky outside for a season (see SKIES), or the night in dark mode.
static func sky_of(season: int) -> Array:
	var sky: Array = SKIES[season % SKIES.size()]
	return NIGHT + [sky[7]] if Palette.dark else sky.duplicate()


static func _hex(color: Color) -> String:
	return "#" + color.to_html(false)


## A drawing cropped to region, rasterised once and kept. smooth: also looks good smaller.
static func texture_of(svg: String, region: Rect2, raster := RASTER, smooth := false) -> Texture2D:
	var key := "%s%s%s" % [raster, region, svg]
	var texture: Texture2D = _cache.get(key)
	if texture == null:
		var image := Image.new()
		image.load_svg_from_string(
				'<svg xmlns="http://www.w3.org/2000/svg" width="%s" height="%s" viewBox="%s %s %s %s">%s</svg>' % [
					region.size.x, region.size.y, region.position.x, region.position.y,
					region.size.x, region.size.y, svg], raster)
		if smooth:
			image.generate_mipmaps()
		texture = ImageTexture.create_from_image(image)
		_cache_size += _bytes_of(texture)
	_cache.erase(key)
	_cache[key] = texture
	while _cache_size > MAX_CACHE and _cache.size() > 1:
		var oldest: String = _cache.keys()[0]
		_cache_size -= _bytes_of(_cache[oldest] as Texture2D)
		_cache.erase(oldest)
	return texture


# Four bytes a pixel, and a third more for the smaller versions of it.
static func _bytes_of(texture: Texture2D) -> int:
	return texture.get_width() * texture.get_height() * 16 / 3


func _layout() -> void:
	var k := size.x / WIDTH
	if k <= 0.0:
		return
	custom_minimum_size.y = roundf(HEIGHT * k)
	_place(_lamp_button, Rect2(144, 0, 44, 44), k)
	_place(_me_button, _my_area(), k)
	_place(_cat_button, _cat_area(), k)
	_place_news_tag()


func _my_area() -> Rect2:
	if _sticker_style:
		return _stickers.my_area()
	return Rect2(108, 45, 56, 66) if _at_desk() else Rect2(215, 45, 56, 68)


func _cat_area() -> Rect2:
	return Rect2(268, 60, 46, 46)


static func _place(button: Button, area: Rect2, k: float) -> void:
	# At least 44 design px, however narrow the picture gets.
	var wanted := area.size * k
	button.size = wanted.max(Vector2.ONE * Palette.px(48))
	button.position = area.get_center() * k - button.size / 2.0


func _tap_area(label: String, action: Callable) -> Button:
	var button := Button.new()
	button.flat = true
	button.focus_mode = Control.FOCUS_NONE
	button.theme_type_variation = &"IconButton"
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.accessibility_name = label
	button.pressed.connect(action)
	add_child(button)
	return button


func _on_lamp() -> void:
	_lamp_on = not _lamp_on
	queue_redraw()


func _on_me() -> void:
	if _info.is_empty():
		return
	_show_low_note(&"RoomThought", UiKit.label(_thought(), &"ThoughtText"), THOUGHT_SECONDS)


func _thought() -> String:
	var happy := int(_info["happiness"])
	if int(_info["health"]) < LOW_STAT:
		return TextFormat.line("Everything aches today.")
	if happy < LOW_STAT:
		return TextFormat.line("Not my best year.")
	if _asker != null:
		return TextFormat.line("What do I tell %s?") % _asker.first_name
	if (_info["player"] as LifeCharacter).age < 3:
		return TextFormat.line("Everything is new.")
	if happy >= 65:
		return TextFormat.line("This is a good year.")
	return TextFormat.line("An ordinary year. I'll take it.")


func _on_cat() -> void:
	_clear_note(_purr)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", Palette.px(4))
	row.add_child(Icons.art_rect("heart", 12))
	row.add_child(UiKit.label(TextFormat.line("Purr"), &"RoomTagText"))
	_purr = _note(&"RoomTag", row)
	var k := size.x / WIDTH
	_purr.position = Vector2(272, 40) * k
	var tween := _purr.create_tween()
	if not Settings.reduce_motion:
		tween.tween_property(_purr, "position:y", 26.0 * k, PURR_SECONDS)
		tween.parallel().tween_property(_purr, "modulate:a", 0.0, 0.5).set_delay(PURR_SECONDS - 0.5)
	else:
		tween.tween_interval(PURR_SECONDS)
	tween.tween_callback(_purr.queue_free)


# seconds: how long it stays, 0 = until something else happens.
func _show_low_note(look: StringName, content: Control, seconds: float) -> void:
	_clear_note(_low_note)
	_news_tag.hide()
	_low_note = _note(look, content)
	_low_note.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT,
			Control.PRESET_MODE_MINSIZE, Palette.px(10))
	_low_note.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_pop(_low_note)
	if seconds > 0.0:
		var tween := _low_note.create_tween()
		tween.tween_interval(seconds)
		tween.tween_callback(_end_low_note)


func _end_low_note() -> void:
	_clear_note(_low_note)
	_low_note = null
	if not _news_tag.visible:
		_show_news_tag()


func _show_news_tag() -> void:
	if _news.is_empty() or _news_left <= 0.0:
		return
	if _news_fade != null:
		_news_fade.kill()
	_news_tag.modulate.a = 1.0
	_news_tag.show()
	_pop(_news_tag)


# Only while it can be seen, and not under someone's keyboard focus.
func _count_news_down(delta: float) -> void:
	if _news_left <= 0.0 or not _news_tag.is_visible_in_tree() or _news_tag.has_focus():
		return
	_news_left -= delta
	if _news_left > 0.0:
		return
	if Settings.reduce_motion:
		_news_tag.hide()
		return
	_news_fade = _news_tag.create_tween()
	_news_fade.tween_property(_news_tag, "modulate:a", 0.0, POP_SECONDS)
	_news_fade.tween_callback(_news_tag.hide)


# A finger-sized button along the bottom of the picture with the tag drawn in it.
func _build_news_tag() -> void:
	_news_tag = _tap_area("", news_pressed.emit)
	_news_tag.name = "NewsTag"
	_news_tag.hide()
	var box := PanelContainer.new()
	box.theme_type_variation = &"RoomTag"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := UiKit.hbox(NEWS_GAP)
	row.add_child(UiKit.dot(Palette.stamp, NEWS_DOT))
	_news_text = UiKit.label("", &"StatLabel")
	_news_text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(_news_text)
	box.add_child(row)
	_news_tag.add_child(box)


# As wide as the headline, cut off where the picture ends.
func _place_news_tag() -> void:
	if not is_inside_tree():
		return
	var box := _news_tag.get_child(0) as PanelContainer
	var pad := Palette.px(10)
	var around := box.get_theme_stylebox("panel").get_minimum_size().x \
			+ Palette.px(NEWS_DOT) + Palette.px(NEWS_GAP)
	var words := _news_text.get_theme_font("font").get_string_size(_news,
			HORIZONTAL_ALIGNMENT_LEFT, -1, _news_text.get_theme_font_size("font_size")).x
	# One px spare, so rounding never cuts off a headline that fits.
	_news_text.custom_minimum_size.x = clampf(ceilf(words) + 1.0, 0.0,
			maxf(size.x - 2 * pad - around, 0.0))
	var tall := box.get_combined_minimum_size().y
	var height := maxf(Palette.px(48), tall)
	var width := _news_text.custom_minimum_size.x + around
	_news_tag.size = Vector2(width, height)
	_news_tag.position = Vector2(pad, size.y - pad - (height + tall) / 2.0)
	box.position = Vector2(0, (height - tall) / 2.0)
	box.size = Vector2(width, tall)


func _note(look: StringName, content: Control) -> PanelContainer:
	var box := PanelContainer.new()
	box.theme_type_variation = look
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(content)
	add_child(box)
	return box


func _pop(note: Control) -> void:
	if Settings.reduce_motion or not is_inside_tree():
		return
	note.modulate.a = 0.0
	note.create_tween().tween_property(note, "modulate:a", 1.0, POP_SECONDS)


# Untyped on purpose: the note may already be freed.
func _clear_note(note: Variant) -> void:
	if is_instance_valid(note):
		(note as Control).queue_free()
