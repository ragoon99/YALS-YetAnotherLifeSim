class_name SafeArea
extends RefCounted
## Insets that keep the UI clear of notches, rounded corners and system bars. Content stays
## inside them; paper, dims, sheets and the tab bar bleed over them to the screen's edges.

const NONE := {"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0}
const FILL_GROUP := &"safe_area_fill"
const DOWN_GROUP := &"safe_area_down"
const BASE_META := &"safe_area_base"

## Insets in use, in viewport units.
static var current := NONE
## Design px insets to pretend a phone has, for screenshots on a computer ({} = off).
static var preview := {}


## Insets in viewport units ({"left", "top", "right", "bottom"}) for a safe rect given in
## window pixels. viewport_size is the stretched canvas size; the window is scaled to it.
static func insets(safe: Rect2i, window_size: Vector2i, viewport_size: Vector2) -> Dictionary:
	if window_size.x <= 0 or window_size.y <= 0 or safe.size.x <= 0 or safe.size.y <= 0:
		return NONE
	var scale := Vector2(viewport_size.x / window_size.x, viewport_size.y / window_size.y)
	return {
		"left": maxf(safe.position.x, 0) * scale.x,
		"top": maxf(safe.position.y, 0) * scale.y,
		"right": maxf(window_size.x - safe.end.x, 0) * scale.x,
		"bottom": maxf(window_size.y - safe.end.y, 0) * scale.y,
	}


## Moves a full-rect Control's edges inside the device's safe area. Only mobile devices
## report a meaningful safe area (on desktop it's the whole display, not the window).
static func apply(control: Control) -> void:
	if not preview.is_empty():
		current = NONE.duplicate()
		for side: String in preview:
			current[side] = float(Palette.px(preview[side]))
	elif OS.has_feature("mobile"):
		current = insets(DisplayServer.get_display_safe_area(), DisplayServer.window_get_size(),
				control.get_viewport().get_visible_rect().size)
	control.offset_left = current["left"]
	control.offset_top = current["top"]
	control.offset_right = -float(current["right"])
	control.offset_bottom = -float(current["bottom"])
	for node in control.get_tree().get_nodes_in_group(FILL_GROUP):
		_fill(node as Control)
	for node in control.get_tree().get_nodes_in_group(DOWN_GROUP):
		_extend_down(node as PanelContainer)


## Keeps a full-rect Control inside the safe area covering the whole display.
static func fill(control: Control) -> void:
	control.add_to_group(FILL_GROUP)
	_fill(control)


## Keeps a bottom panel's background reaching the display's bottom edge, under its content.
static func extend_down(panel: PanelContainer) -> void:
	panel.add_to_group(DOWN_GROUP)
	panel.theme_changed.connect(_extend_down.bind(panel), CONNECT_DEFERRED)
	_extend_down(panel)


static func _fill(control: Control) -> void:
	control.offset_left = -float(current["left"])
	control.offset_top = -float(current["top"])
	control.offset_right = current["right"]
	control.offset_bottom = current["bottom"]


static func _extend_down(panel: PanelContainer) -> void:
	# From the theme, not the last override: the skin may have changed.
	var base := panel.get_theme_stylebox("panel", panel.theme_type_variation)
	var theme := panel.get_tree().root.theme if panel.is_inside_tree() else null
	if theme != null:
		base = theme.get_stylebox("panel", panel.theme_type_variation)
	var flat := base as StyleBoxFlat
	if flat == null:
		return
	# Setting the override reports a theme change, which lands here again: stop when it's done.
	var now := panel.get_theme_stylebox("panel") as StyleBoxFlat
	if now != null and is_equal_approx(now.expand_margin_bottom, float(current["bottom"])) \
			and (now == flat or (panel.has_meta(BASE_META) and panel.get_meta(BASE_META) == flat)):
		return
	var box := flat.duplicate() as StyleBoxFlat
	box.expand_margin_bottom = current["bottom"]
	panel.set_meta(BASE_META, flat)  # before the override, which reports back at once
	panel.add_theme_stylebox_override("panel", box)
