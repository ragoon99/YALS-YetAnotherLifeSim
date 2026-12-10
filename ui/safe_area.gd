class_name SafeArea
extends RefCounted
## Insets that keep the UI clear of notches, rounded corners and system bars.


## Insets in viewport units ({"left", "top", "right", "bottom"}) for a safe rect given in
## window pixels. viewport_size is the stretched canvas size; the window is scaled to it.
static func insets(safe: Rect2i, window_size: Vector2i, viewport_size: Vector2) -> Dictionary:
	var none := {"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0}
	if window_size.x <= 0 or window_size.y <= 0 or safe.size.x <= 0 or safe.size.y <= 0:
		return none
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
	if not OS.has_feature("mobile"):
		return
	var viewport_size := control.get_viewport().get_visible_rect().size
	var i := insets(DisplayServer.get_display_safe_area(), DisplayServer.window_get_size(),
			viewport_size)
	control.offset_left = i["left"]
	control.offset_top = i["top"]
	control.offset_right = -float(i["right"])
	control.offset_bottom = -float(i["bottom"])
