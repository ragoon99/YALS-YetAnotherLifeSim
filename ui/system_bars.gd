class_name SystemBars
extends RefCounted
## Colour of the clock and icons Android draws over the game's paper (the game runs edge to
## edge). Android 11 and later; does nothing elsewhere.

const API_LEVEL := 30
# WindowInsetsController.APPEARANCE_LIGHT_STATUS_BARS | APPEARANCE_LIGHT_NAVIGATION_BARS
const DARK_ICONS := 8 | 16


## on: dark icons, for light paper.
static func use_dark_icons(on: bool) -> void:
	if not OS.has_feature("android") or not Engine.has_singleton("AndroidRuntime"):
		return
	var version := JavaClassWrapper.wrap("android.os.Build$VERSION")
	if int(version.get("SDK_INT")) < API_LEVEL:
		return
	var runtime := Engine.get_singleton("AndroidRuntime")
	var activity := runtime.call("getActivity") as Object
	if activity == null:
		return
	var change := func() -> void:
		var window := activity.call("getWindow") as Object
		var bars := window.call("getInsetsController") as Object
		if bars != null:
			bars.call("setSystemBarsAppearance", DARK_ICONS if on else 0, DARK_ICONS)
	activity.call("runOnUiThread", runtime.call("createRunnableFromGodotCallable", change))
