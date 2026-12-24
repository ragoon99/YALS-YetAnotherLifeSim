class_name RoomScene
extends Control
## The picture at the top of every page: my room at my stage of life, with me in it, the things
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
const MAX_CACHE := 60
## How big I am per stage: size at the first and last age, and where my feet stay.
const GROWTH := {
	"baby": [0, 4, 0.52, 0.68, Vector2(136, 112)],
	"child": [5, 12, 0.74, 0.9, Vector2(137, 101)],
	"teen": [13, 19, 0.9, 1.0, Vector2(133, 97)],
}
## My size when standing by the window on the other pages.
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
const EYE := Color("#33231B")
const MOUTHS := ["M132 56.5q4 -3 8 0", "M132 54.5q4 2.5 8 0", "M131 53q5 5 10 0"]
const STAGE_PROPS := {
	"baby": '<circle cx="44" cy="40" r="16" fill="#F4C542" opacity="0.8"/><path d="M30 22l6 10M58 22l-6 10" stroke="#8F6E4B" stroke-width="1.5"/><rect x="22" y="94" width="14" height="14" rx="2" fill="#E86A3A"/><rect x="38" y="98" width="12" height="10" rx="2" fill="#3F68C8"/><circle cx="62" cy="103" r="6" fill="#6DBA7E"/>',
	"child": '<rect x="24" y="16" width="56" height="44" fill="#FFFFFF" transform="rotate(-4 52 38)"/><circle cx="40" cy="30" r="7" fill="#F4C542"/><path d="M30 54l12-12 10 8 12-14 12 18z" fill="#6DBA7E"/><rect x="20" y="96" width="16" height="14" fill="#E86A3A"/><rect x="36" y="100" width="14" height="10" fill="#3F68C8"/><rect x="26" y="84" width="14" height="12" fill="#F4C542"/>',
	"teen": '<rect x="20" y="12" width="48" height="64" fill="#2C2F45" transform="rotate(3 44 44)"/><path d="M44 26l4 9 10 1-7 7 2 10-9-5-9 5 2-10-7-7 10-1z" fill="#F2A3C4"/><rect x="22" y="80" width="40" height="5" fill="#8F6E4B"/><rect x="26" y="70" width="8" height="10" fill="#E86A3A"/><rect x="36" y="66" width="8" height="14" fill="#3F68C8"/>',
	"adult": "",
	"midlife": '<rect x="14" y="14" width="66" height="96" fill="#8F6E4B"/><rect x="18" y="18" width="58" height="26" fill="#6B5240"/><rect x="18" y="48" width="58" height="26" fill="#6B5240"/><rect x="18" y="78" width="58" height="28" fill="#6B5240"/><rect x="22" y="22" width="6" height="22" fill="#C9506A"/><rect x="30" y="24" width="7" height="20" fill="#3F68C8"/><rect x="39" y="22" width="5" height="22" fill="#F4C542"/><rect x="24" y="52" width="8" height="22" fill="#4E9A5F"/><rect x="34" y="54" width="6" height="20" fill="#E9DCC8"/><rect x="56" y="82" width="14" height="24" fill="#D88A22"/>',
	"elder": '<path d="M40 110v-12h-6v-8h12v-6h10v6h12v8h-6v12z" fill="#A86F4B"/><path d="M42 84c-4-12 2-24 10-28 2 8-2 18-10 28z M54 84c2-14 10-22 18-22-1 10-8 18-18 22z" fill="#4E9A5F"/>',
	"prison": '<rect x="18" y="92" width="80" height="10" rx="2" fill="#7D8088"/><rect x="22" y="102" width="4" height="10" fill="#5E6168"/><rect x="90" y="102" width="4" height="10" fill="#5E6168"/><rect x="22" y="86" width="22" height="8" rx="3" fill="#E9E8E4"/>',
}
const DESK := '<rect x="96" y="96" width="112" height="7" rx="2" fill="#8F6E4B"/><rect x="104" y="103" width="5" height="18" fill="#8F6E4B"/><rect x="196" y="103" width="5" height="18" fill="#8F6E4B"/>'
const ARMCHAIR := '<path d="M98 120V70a18 18 0 0 1 18-18h40a18 18 0 0 1 18 18v50h-8V94h-60v26z" fill="#9C5B3A"/>'
const CRIB := '<g fill="none" stroke="#C9A77C" stroke-width="3" stroke-linecap="round"><path d="M104 120V78 M196 120V78 M104 112h92"/></g>'
const LAPTOP := '<path d="M158 96l7-18h32l-5 18z" fill="#3D4452"/><path d="M162 93l5-13h26l-4 13z" fill="#9FD3C6"/>'
const BOOK := '<path d="M160 96l14-6 14 6v-3l-14-6-14 6z" fill="#E86A3A"/>'
const MUG := '<rect x="172" y="84" width="12" height="12" rx="2" fill="#F7F5F0"/><path d="M184 87h3a2.5 2.5 0 0 1 0 5h-3" fill="none" stroke="#F7F5F0" stroke-width="1.5"/><path d="M176 80c0-3 2-3 2-6 M180 80c0-3 2-3 2-6" fill="none" stroke="#B9AA8E" stroke-width="1.2" stroke-linecap="round"/>'
const CAT := '<path d="M282 93c0-9 4-14 9-14s9 5 9 14z" fill="#2A2522"/><circle cx="291" cy="76" r="5.5" fill="#2A2522"/><path d="M287 72l1-5 3 3z M295 72l-1-5-3 3z" fill="#2A2522"/>'
const CAT_TAIL := '<path d="M290 88c-10 2-14 8-9 10" fill="none" stroke="#2A2522" stroke-width="3" stroke-linecap="round"/>'
const CAR := '<path d="M308 90v-5l5-6h16l5 6v5z" fill="%s"/><circle cx="314" cy="90" r="2.4" fill="#111"/><circle cx="328" cy="90" r="2.4" fill="#111"/><rect x="315" y="80.5" width="11" height="4" rx="1" fill="#9FD3E6" opacity="0.8"/>'
const DEGREE := '<rect x="186" y="30" width="22" height="17" rx="1" fill="#FFFDF6" stroke="#8F6E4B" stroke-width="2"/><path d="M190 36h14 M190 40h9" stroke="#B9AA8E" stroke-width="1.2"/><circle cx="203" cy="43" r="2.2" fill="#C9861A"/>'
const WEDDING := '<rect x="98" y="28" width="20" height="24" rx="1" fill="#F7F1E8" stroke="#C9A77C" stroke-width="2"/><circle cx="104" cy="37" r="3" fill="#6B4226"/><circle cx="112" cy="37" r="3" fill="#6B5A48"/><path d="M100 50c0-6 2-9 4-9s4 3 4 9z" fill="#FFFFFF"/><path d="M108 50c0-6 2-9 4-9s4 3 4 9z" fill="#45505F"/>'
## What stands in the room on the other pages (behind me, then in front of the desk).
const PAGE_PROPS := {
	"work": ["", DESK + LAPTOP + '<rect x="98" y="84" width="12" height="12" rx="2" fill="#F7F5F0"/><path d="M110 87h3a2.5 2.5 0 0 1 0 5h-3" fill="none" stroke="#F7F5F0" stroke-width="1.5"/><rect x="36" y="30" width="22" height="17" rx="1" fill="#FFFDF6" stroke="#8F6E4B" stroke-width="2"/><path d="M40 36h14 M40 40h9" stroke="#B9AA8E" stroke-width="1.2"/><circle cx="53" cy="43" r="2.2" fill="#C9861A"/>'],
	"school": ['<rect x="20" y="12" width="48" height="64" fill="#2C2F45" transform="rotate(3 44 44)"/><path d="M44 26l4 9 10 1-7 7 2 10-9-5-9 5 2-10-7-7 10-1z" fill="#F2A3C4"/>', DESK + '<path d="M140 96l14-6 14 6v-3l-14-6-14 6z" fill="#E86A3A"/><rect x="178" y="84" width="9" height="12" fill="#3F68C8"/><rect x="188" y="80" width="8" height="16" fill="#F4C542"/><path d="M60 112c0-12 4-18 12-18s12 6 12 18z" fill="#C9506A"/><rect x="66" y="100" width="12" height="6" rx="2" fill="#A43E56"/>'],
	"people": ['<rect x="30" y="100" width="170" height="8" rx="2" fill="#8F6E4B"/><path d="M170 100v-10h-5v-6h12v-4h8v4h12v6h-5v10z" fill="#A86F4B"/><path d="M172 82c-4-10 2-20 8-23 2 7-2 15-8 23z" fill="#4E9A5F"/>', ""],
	"assets": ['<rect x="40" y="22" width="40" height="30" rx="1" fill="#FFFDF6" stroke="#8F6E4B" stroke-width="2.5"/><path d="M48 46V36l12-8 12 8v10z" fill="#C9506A"/><rect x="57" y="39" width="6" height="7" fill="#FFFDF6"/><g stroke="#8F6E4B" stroke-width="2" fill="none"><path d="M100 30h26"/><circle cx="106" cy="38" r="3"/><circle cx="120" cy="38" r="3"/></g>' + DESK + '<path d="M120 96v-5l5-6h16l5 6v5z" fill="#C9506A"/><circle cx="126" cy="96" r="2.4" fill="#111"/><circle cx="140" cy="96" r="2.4" fill="#111"/><path d="M168 96c0-8 4-12 10-12s10 4 10 12z" fill="#E7A9B8"/><rect x="175" y="82" width="6" height="2" fill="#8F6E4B"/>', ""],
	"activities": ['<rect x="34" y="104" width="40" height="5" rx="2" fill="#5E6168"/><rect x="30" y="98" width="8" height="16" rx="2" fill="#3D4452"/><rect x="70" y="98" width="8" height="16" rx="2" fill="#3D4452"/><g transform="rotate(-14 120 80)"><ellipse cx="120" cy="96" rx="12" ry="14" fill="#D88A22"/><circle cx="120" cy="92" r="4" fill="#5A3A1A"/><rect x="117" y="44" width="6" height="40" fill="#8F6E4B"/></g><path d="M176 110v-12h-6v-8h12v-6h10v6h12v8h-6v12z" fill="#A86F4B"/><path d="M178 84c-4-12 2-24 10-28 2 8-2 18-10 28z M190 84c2-14 10-22 18-22-1 10-8 18-18 22z" fill="#4E9A5F"/><path d="M300 118h22l2-6-10-2-4-4h-8z" fill="#C9506A"/>', ""],
}
const PHOTO := '<g transform="translate(%d %d)"><rect width="30" height="36" rx="2" fill="#FFFDF6" stroke="#8F6E4B" stroke-width="2.5"/><path d="M5 34c0-8 4-12 10-12s10 4 10 12z" fill="%s"/><circle cx="15" cy="15" r="6" fill="#E2AE8A"/><path d="M9 15c0-6 3-8 6-8s6 2 6 7c-3-2-8-2-12 1z" fill="%s"/></g>'
const PHOTO_SPOTS: Array[Vector2i] = [Vector2i(36, 22), Vector2i(78, 14), Vector2i(120, 26),
		Vector2i(160, 18)]

static var _cache: Dictionary = {}  # svg text -> Texture2D

var _info: Dictionary = {}
var _page := "life"
var _back: Texture2D  # wall, sky and sun
var _front: Texture2D  # window frame, floor and everything behind me
var _near: Texture2D  # what stands in front of me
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
var _sky: Array = SKIES[0]
var _lamp_on := true
var _time := 0.0
var _since_frame := 0.0
var _note_tween: Tween
var _lamp_button: Button
var _me_button: Button
var _cat_button: Button
var _stickers := StickerRoom.new()
var _sticker_style := false  # my grown-up Life room is drawn by _stickers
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
	if _back == null and not _sticker_style:
		return
	var k := size.x / WIDTH
	var page := Transform2D(0.0, Vector2(k, k), 0.0, Vector2.ZERO)
	var full := Rect2(0, 0, WIDTH, HEIGHT)
	draw_set_transform_matrix(page)
	if _sticker_style:
		_draw_stickers(page)
		_draw_frame()
		return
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
	if _near != null:
		draw_texture_rect(_near, full, false)
	if _cat != null:
		draw_texture_rect(_cat, full, false)
		var swing := deg_to_rad(7.0 - 7.0 * cos(_time * TAU / 2.6))
		var root := Vector2(290, 88)
		draw_set_transform_matrix(page * Transform2D(swing, root) * Transform2D(0.0, -root))
		draw_texture_rect(_tail, TAIL, false)
	_draw_frame()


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
			"cat": true, "car": false, "degree": false, "wedding": false, "people": nobody}


## page: "life", "work", "school", "people", "assets" or "activities".
## info: {"player": LifeCharacter, "skin", "happiness", "health", "season": 0-3, "cat": bool,
## "car": bool, "degree": bool, "wedding": bool, "people": [LifeCharacter for the wall],
## "spouse": LifeCharacter for the wedding photo, if any}.
func show_room(page: String, info: Dictionary) -> void:
	_page = page
	_info = info
	_sky = sky_of(info["season"])
	var has_cat: bool = info["cat"] and page != "assets" and page != "activities"
	_cat_button.visible = has_cat
	_sticker_style = page == "life" and _stage() == "adult" and not _is_prison()
	if _sticker_style:
		_stickers.show_life(info, Palette.dark)
		_seat_visitor(false)
		_layout()
		queue_redraw()
		return
	_back = texture_of(_back_svg(), Rect2(0, 0, WIDTH, HEIGHT))
	_city = texture_of(city_svg(_sky), Rect2(0, 0, WIDTH, HEIGHT))
	_front = texture_of(_front_svg(), Rect2(0, 0, WIDTH, HEIGHT))
	var near := _near_svg()
	_near = null if near.is_empty() else texture_of(near, Rect2(0, 0, WIDTH, HEIGHT))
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
	_reacted = change != 0
	_reaction = change
	_seat_visitor(false)
	if Settings.reduce_motion:
		_visitor_x = _visitor_target()
	queue_redraw()


func clear_visitor() -> void:
	_visitor = null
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
	elif _is_prison():
		move.y = 16.0  # no desk to sit at: down to the floor
	elif stage == "elder":
		move.y = 8.0
	var breath := 1.009 - 0.009 * cos(_time * TAU / 3.8)
	var body := page * Transform2D(0.0, Vector2(scale_by, scale_by * breath), 0.0,
			move + Vector2(0, 96.0 * scale_by * (1.0 - breath)))
	draw_set_transform_matrix(body)
	draw_texture_rect(_me, ME, false)
	var look := 1.0 if _visitor != null else 0.0
	_draw_eyes(body, Vector2(132 + look, 48.5), Vector2(140 + look, 48.5), 1.4, _time)


func _draw_eyes(at: Transform2D, left: Vector2, right: Vector2, radius: float,
		clock: float) -> void:
	var beat := fmod(clock / 4.6, 1.0)
	var open := 1.0 if beat < 0.94 else maxf(absf(beat - 0.97) / 0.03, 0.1)
	draw_set_transform_matrix(at * Transform2D(0.0, Vector2(1, open), 0.0,
			Vector2(0, left.y * (1.0 - open))))
	draw_circle(left, radius, EYE, true, -1.0, true)
	draw_circle(right, radius, EYE, true, -1.0, true)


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
		_draw_eyes(at, Vector2(238.5, 74.5), Vector2(244.5, 74.5), 1.2, _time + 2.0)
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
	if _is_prison():
		svg += '<path d="M234 10v86 M252 10v86 M270 10v86 M288 10v86 M306 10v86 M324 10v86" stroke="#4A4D55" stroke-width="4"/>'
	svg += '<rect x="214" y="93" width="128" height="7" rx="2" fill="%s"/>' % frame
	svg += '<path d="M0 110h350v8a14 14 0 0 1-14 14H14a14 14 0 0 1-14-14z" fill="%s"/>' % _hex(Palette.floor)
	svg += ('<path d="M166 0v14" stroke="#6B5A48" stroke-width="1.5"/><path d="M156 24l4-10h12l4 10z" fill="%s"/>' % _hex(Palette.primary)
			+ '<circle cx="166" cy="26" r="3" fill="#FFF3D6"/>')
	if _is_prison():
		return svg + String(STAGE_PROPS["prison"])
	if _page != "life":
		svg += String((PAGE_PROPS[_page] as Array)[0])
		if _page == "people":
			var people: Array = _info["people"]
			for i in mini(people.size(), PHOTO_SPOTS.size()):
				var look := Portrait.look(people[i] as LifeCharacter)
				svg += PHOTO % [PHOTO_SPOTS[i].x, PHOTO_SPOTS[i].y, look["coat"], look["hair"]]
		return svg
	var stage := _stage()
	svg += String(STAGE_PROPS[stage])
	if _info["car"]:
		svg += CAR % ("#7A4E2D" if (_info["player"] as LifeCharacter).age >= 50 else "#C9506A")
	if _info["degree"]:
		svg += DEGREE
	if _info["wedding"]:
		svg += WEDDING
	if stage == "elder":
		svg += ARMCHAIR
	elif stage == "baby":
		svg += CRIB
	return svg


# The desk hides my lower half, so it comes after me.
func _near_svg() -> String:
	if _is_prison():
		return ""
	if _page != "life":
		return String((PAGE_PROPS[_page] as Array)[1])
	match _stage():
		"child", "teen":
			return DESK + BOOK
		"adult":
			return DESK + LAPTOP
		"midlife":
			return DESK + MUG
	return ""


func _me_svg() -> String:
	var player := _info["player"] as LifeCharacter
	var stage := _stage()
	var look := Portrait.look(player, true)
	var hair := String(look["hair"])
	var svg := '<path d="M112 96c0-20 9-30 24-30s24 10 24 30z" fill="%s"/><rect x="130" y="54" width="12" height="14" rx="5" fill="#D9A27F"/>' % look["coat"]
	if look["face"] != "grown":
		# The portrait's baby or child head, placed so its eyes sit where the room draws them.
		svg += '<g transform="translate(%.2f %.2f) scale(%.2f)">%s</g>' % [
			136.0 - 18.0 * HEAD_SCALE, 48.5 - 16.5 * HEAD_SCALE, HEAD_SCALE, Portrait.head_svg(look)]
	else:
		if player.gender == "female":
			if stage == "elder":
				svg += '<circle cx="136" cy="32" r="6" fill="%s"/>' % hair
			else:
				svg += '<path d="M121 50c0-13 7-20 15-20s15 7 15 20v11c-3 1-5 0-6-2V48h-18v11c-1 2-3 3-6 2z" fill="%s"/>' % hair
		svg += '<ellipse cx="136" cy="48" rx="10" ry="11" fill="#E2AE8A"/><path d="M126 44c3-7 14-8 20-1-6-1-13-1-20 1z" fill="%s"/>' % hair
	if look["glasses"]:
		svg += '<g fill="none" stroke="#3A2E24" stroke-width="1.3"><circle cx="132" cy="48" r="3.2"/><circle cx="140" cy="48" r="3.2"/></g>'
	var happy := int(_info["happiness"])
	var mouth: String = MOUTHS[2 if happy >= 65 else (1 if happy >= 35 else 0)]
	svg += '<path d="%s" fill="none" stroke="#7A4A33" stroke-width="1.4" stroke-linecap="round"/>' % mouth
	if int(_info["health"]) < LOW_STAT and not _is_prison():
		svg += '<path d="M108 98c2-16 10-24 28-24s26 8 28 24z" fill="#8FA3B8"/><path d="M114 86h44 M111 93h50" stroke="#7D90A6" stroke-width="1.5"/>'
	if stage == "teen":
		svg += '<path d="M124 46a12 12 0 0 1 24 0" fill="none" stroke="#2C2F45" stroke-width="3"/>'
	return svg


func _visitor_svg(person: LifeCharacter, upset := false) -> String:
	var look := Portrait.look(person)
	var svg := '<ellipse cx="243" cy="113" rx="17" ry="3" fill="#000000" opacity="0.1"/><path d="M227 112c0-17 7-25 16-25s16 8 16 25z" fill="%s"/>' % look["coat"]
	if look["style"] == "long":
		svg += '<path d="M232 76c0-10 5-15 11-15s11 5 11 15v10c-2 1-4 0-5-1h-12c-1 1-3 2-5 1z" fill="%s"/>' % look["hair"]
	elif look["style"] == "pigtails":
		svg += '<path d="M234 72c-6 1-8 6-7 11 4-1 6-4 7-8z M252 72c6 1 8 6 7 11-4-1-6-4-7-8z" fill="%s"/>' % look["hair"]
	elif look["style"] == "bun":
		svg += '<circle cx="243" cy="61" r="4" fill="%s"/>' % look["hair"]
	svg += '<rect x="239" y="80" width="8" height="9" rx="3" fill="#D9A27F"/><ellipse cx="243" cy="74" rx="8.5" ry="9.5" fill="#E2AE8A"/><path d="M234 72c1-8 6-11 10-11s8 3 8 9c-4-3-11-3-18 2z" fill="%s"/>' % look["hair"]
	return svg + '<path d="%s" fill="none" stroke="#7A4A33" stroke-width="1.3" stroke-linecap="round"/>' % (
			"M239 81q3 -2.5 6 0" if upset else "M239 79q3 2.5 6 0")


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
	if not _cache.has(key):
		if _cache.size() >= MAX_CACHE:
			_cache.clear()
		var image := Image.new()
		image.load_svg_from_string(
				'<svg xmlns="http://www.w3.org/2000/svg" width="%s" height="%s" viewBox="%s %s %s %s">%s</svg>' % [
					region.size.x, region.size.y, region.position.x, region.position.y,
					region.size.x, region.size.y, svg], raster)
		if smooth:
			image.generate_mipmaps()
		_cache[key] = ImageTexture.create_from_image(image)
	return _cache[key]


func _layout() -> void:
	var k := size.x / WIDTH
	if k <= 0.0:
		return
	custom_minimum_size.y = roundf(HEIGHT * k)
	_place(_lamp_button, Rect2(144, 0, 44, 44), k)
	var me := Rect2(108, 45, 56, 66) if _at_desk() else Rect2(215, 45, 56, 68)
	if _sticker_style:
		me = Rect2(110, 32, 56, 64)
	_place(_me_button, me, k)
	_place(_cat_button, Rect2(268, 60, 46, 46), k)
	_place_news_tag()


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
	if _visitor != null and _talking:
		return TextFormat.line("What do I tell %s?") % _visitor.first_name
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
