class_name Settings
extends RefCounted
## Device preferences (not part of a life or the profile), stored in a small config file.

const DEFAULT_PATH := "user://settings.cfg"

static var path := DEFAULT_PATH
static var vibration := true
## Start new lives in time-slot mode (seasons and needs).
static var time_slots := false


static func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		vibration = true
		time_slots = false
		return
	vibration = bool(cfg.get_value("feedback", "vibration", true))
	time_slots = bool(cfg.get_value("game", "time_slots", false))


static func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("feedback", "vibration", vibration)
	cfg.set_value("game", "time_slots", time_slots)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var err := cfg.save(path)
	if err != OK:
		push_error("Settings: save failed (%s)" % error_string(err))


static func set_time_slots(on: bool) -> void:
	time_slots = on
	save_settings()


static func set_vibration(on: bool) -> void:
	vibration = on
	save_settings()
