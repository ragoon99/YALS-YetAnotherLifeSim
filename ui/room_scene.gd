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
## The first and last age of the stages in which I grow.
const GROWTH := {"baby": [0, 4], "child": [5, 12], "teen": [13, 19]}
## What falls outside the window per season, as its colour.
const FALLING: Array[String] = ["#E88BB0", "", "#B5461A", "#FFFFFF"]
const FLAKES: Array[Vector3] = [Vector3(236, 34, 1.5), Vector3(268, 50, 1.2),
		Vector3(300, 40, 1.5), Vector3(326, 62, 1.2), Vector3(250, 66, 1.2),
		Vector3(284, 26, 1.5), Vector3(314, 74, 1.2)]
const DROPS: Array[Vector2] = [Vector2(232, 20), Vector2(248, 34), Vector2(262, 18),
		Vector2(276, 40), Vector2(290, 24), Vector2(304, 44), Vector2(318, 22),
		Vector2(240, 58), Vector2(268, 66), Vector2(298, 70), Vector2(326, 56)]
const WINDOW := Rect2(222, 12, 112, 82)
static var _cache: Dictionary = {}  # svg text -> Texture2D, the last used one at the end
static var _cache_size := 0  # in bytes

var _info: Dictionary = {}
var _visitor: LifeCharacter
var _visitor_closeness := 50.0
var _visitor_x := 0.0
var _reaction := 0  # closeness change after a choice; _reacted says whether one is shown
var _reacted := false
var _talking := false
var _asker: LifeCharacter  # whoever wants an answer, here or on the event card
var _lamp_on := true
var _time := 0.0
var _since_frame := 0.0
var _note_tween: Tween
var _lamp_button: Button
var _me_button: Button
var _cat_button: Button
var _stickers := StickerRoom.new()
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
	_visitor_x = lerpf(_visitor_x, _visitor_target(), minf(_since_frame * 5.0, 1.0))
	if not _stickers_held:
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
	_stickers.draw_outside(self, _time)
	if not _is_prison():
		_draw_weather()
	_stickers.draw_inside(self, page, _time, _visitor_x * STICKER_SHIFT)
	if _visitor == null or _stickers.is_coming("guest"):
		return
	# The old bubble's place, moved to beside the taller head at the desk.
	draw_set_transform_matrix(page * Transform2D(0.0, Vector2(3, -28) + _stickers.bubble_spot()))
	if _talking:
		_draw_bubble()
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


## page: which page it's on; this is the Life room, or my cell, on each (but see PageRoom).
## info: {"player": LifeCharacter, "skin", "happiness", "health", "season": 0-3, "cat": bool,
## "car": bool, "degree": bool, "wedding": bool, "people": [LifeCharacter for the wall],
## "spouse": LifeCharacter for the wedding photo, "memory": one who died, both if any,
## "home": bool, "keys": bool (to a home or a car)}.
func show_room(page: String, info: Dictionary) -> void:
	_info = info
	_cat_button.visible = bool(info["cat"]) and not _is_prison()
	_lamp_button.visible = not _is_prison()
	_lamp_on = _lamp_on or _is_prison()
	_stickers.show_life(info, Palette.dark, page == "life")
	_seat_visitor(false)
	_layout()
	queue_redraw()


## Someone has something to say: they come in and stand closer the closer we are.
func show_visitor(person: LifeCharacter, closeness: int) -> void:
	var arrived := _visitor != person
	_visitor = person
	_visitor_closeness = closeness
	_talking = true
	_asker = person
	_reacted = false
	_seat_visitor(arrived)
	if arrived:
		_visitor_x = _visitor_target()
	queue_redraw()


## How the visitor took my answer.
func show_reaction(person: LifeCharacter, closeness: int, change: int) -> void:
	if _visitor != person:
		show_visitor(person, closeness)
	_visitor_closeness = closeness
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


# They sit beside me. arrived: they've only just come in.
func _seat_visitor(arrived: bool) -> void:
	if _visitor == null:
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


func _draw_weather() -> void:
	var fall := FALLING[int(_info["season"]) % FALLING.size()]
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


func _draw_bubble() -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Color.WHITE
	box.set_corner_radius_all(7)
	box.border_color = Palette.line
	box.set_border_width_all(1)
	box.corner_detail = 12
	draw_colored_polygon(PackedVector2Array([Vector2(257, 65), Vector2(264, 65),
			Vector2(257, 72)]), Color.WHITE)
	draw_style_box(box, Rect2(247, 44, 44, 22))
	for i in 3:
		var beat := fmod(_time / 1.2 - i * 0.125 + 1.0, 1.0)
		var lift := 3.0 * sin(PI * beat / 0.6) if beat < 0.6 else 0.0
		draw_circle(Vector2(261 + i * 8, 55 - lift), 2.4, Palette.primary, true, -1.0, true)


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
	return Rect2() if _info.is_empty() else _stickers.my_area()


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
