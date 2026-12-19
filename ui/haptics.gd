class_name Haptics
extends RefCounted
## Short vibrations on phones, off when Settings.vibration is false. No-op on desktop.

const TICK_MS := 10
const SUCCESS_MS := 20
const FAIL_MS := 45
const MILESTONE_MS := 80


## A year goes by.
static func tick() -> void:
	_vibrate(TICK_MS)


static func success() -> void:
	_vibrate(SUCCESS_MS)


static func fail() -> void:
	_vibrate(FAIL_MS)


static func milestone() -> void:
	_vibrate(MILESTONE_MS)


static func _vibrate(ms: int) -> void:
	if Settings.vibration and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)
