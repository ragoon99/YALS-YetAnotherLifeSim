class_name Shelf
extends HBoxContainer
## Up to five things standing on a wooden shelf, each with a line below it. drop_in() lets them
## land one after the other, with confetti.

const PLACES := 5
const PICTURE := 58
const PLANK := 6
const WOOD := Color("#C9A06A")
const WOOD_EDGE := Color("#A67C46")
const DROP := 46.0
const DROP_SECONDS := 0.45
const DROP_GAP := 0.09
const CONFETTI := 14
const CONFETTI_SECONDS := 1.6

var _pictures: Array[Control] = []
var _t := 1.0  # how far the confetti has fallen


## items: {"icon", "text", "color"?, "extra"? (a line under the text), "extra_color"?, "spoken"?,
## "pick"? ("" or none = not pressed)}.
func _init(items: Array[Dictionary], on_pick := Callable(), centered := false) -> void:
	name = "Shelf"
	add_theme_constant_override("separation", Palette.px(6))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var free := PLACES - items.size()
	_add_room(free / 2.0 if centered else 0.0)
	for item in items:
		add_child(_stand(item, on_pick))
	_add_room(free / 2.0 if centered else float(free))


func _draw() -> void:
	var top := float(Palette.px(PICTURE))
	var plank := float(Palette.px(PLANK))
	draw_rect(Rect2(0, top, size.x, plank * 0.6), WOOD)
	draw_rect(Rect2(0, top + plank * 0.6, size.x, plank * 0.4), WOOD_EDGE)
	if _t >= 1.0:
		return
	for i in CONFETTI:
		var x := size.x * (0.5 + i) / CONFETTI
		var y := lerpf(-DROP - i * 37 % 60, float(PICTURE), clampf(_t * (0.7 + 0.15 * (i % 5)), 0.0, 1.0))
		draw_set_transform(Vector2(x, Palette.px(1) * y), i * 1.3 + _t * 7.0)
		draw_rect(Rect2(Vector2(-3, -4) * Palette.px(1), Vector2(6, 8) * Palette.px(1)),
				Color(Celebration.COLORS[i % Celebration.COLORS.size()], 1.0 - ease(_t, 3.0)))
	draw_set_transform(Vector2.ZERO)


func drop_in() -> void:
	if Settings.reduce_motion:
		return
	for i in _pictures.size():
		var picture := _pictures[i]
		picture.modulate.a = 0.0
		_lift(DROP, picture)
		var tween := picture.create_tween().set_parallel()
		tween.tween_property(picture, "modulate:a", 1.0, 0.15).set_delay(i * DROP_GAP)
		tween.tween_method(_lift.bind(picture), DROP, 0.0, DROP_SECONDS) \
				.set_delay(i * DROP_GAP).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	create_tween().tween_method(_fall, 0.0, 1.0, CONFETTI_SECONDS)


# Empty places, as wide as the ones in use.
func _add_room(places: float) -> void:
	if places <= 0.0:
		return
	var room := Control.new()
	room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room.size_flags_stretch_ratio = places
	room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(room)


# By its offsets: setting its position before the first layout would also fix its width.
func _lift(height: float, picture: Control) -> void:
	picture.offset_top = -height * Palette.px(1)
	picture.offset_bottom = picture.offset_top + Palette.px(PICTURE)


func _fall(share: float) -> void:
	_t = share
	queue_redraw()


func _stand(item: Dictionary, on_pick: Callable) -> Control:
	var pick := String(item.get("pick", ""))
	var column := UiKit.vbox(0)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var place := Control.new()  # not a container, so the picture can move
	place.custom_minimum_size.y = Palette.px(PICTURE + PLANK + 3)
	place.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var picture := Icons.valuable(item["icon"], PICTURE)
	picture.set_anchors_preset(Control.PRESET_TOP_WIDE)
	picture.offset_bottom = Palette.px(PICTURE)
	place.add_child(picture)
	_pictures.append(picture)
	column.add_child(place)
	var text := UiKit.label(String(item["text"]), &"Small", true)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.add_theme_color_override("font_color", item.get("color", Palette.ink) as Color)
	column.add_child(text)
	var spoken := String(item.get("spoken", item["text"]))
	if item.has("extra"):
		var extra := UiKit.label(item["extra"], &"StatLabel", true)
		extra.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		extra.add_theme_color_override("font_color", item["extra_color"] as Color)
		column.add_child(extra)
		spoken += ", " + String(item["extra"])
	if pick.is_empty():
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		return column
	var button := Button.new()
	button.name = "Stand_" + String(item["icon"])
	button.accessibility_name = spoken
	button.theme_type_variation = &"RowButton"
	for state: String in ["normal", "disabled"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_child(column)
	UiKit.fit_height(button, column, PICTURE + PLANK, 0)
	button.pressed.connect(on_pick.bind(pick))
	return button
