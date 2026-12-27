class_name Settings
extends RefCounted
## Device preferences (not part of a life or the profile), stored in a small config file.

const DEFAULT_PATH := "user://settings.cfg"
## UI scale per text size step. Kept small enough that the widest fixed layout (the escape
## grid) still fits a 720 px wide phone.
const TEXT_SCALES: Array[float] = [1.0, 1.1, 1.2]
const TEXT_SIZE_NAMES: Array[String] = ["Default", "Large", "Larger"]
## Appearance: follow the phone, or always light or dark.
const APPEARANCE_SYSTEM := 0
const APPEARANCE_LIGHT := 1
const APPEARANCE_DARK := 2
const APPEARANCE_NAMES: Array[String] = ["System", "Light", "Dark"]
## Used when the phone's language has no translation.
const FALLBACK_LOCALE := "en"

static var path := DEFAULT_PATH
static var vibration := true
## Start new lives in time-slot mode (seasons and needs).
static var time_slots := false
## Index into TEXT_SCALES.
static var text_size := 0
## Skip slides, fades and bar animations.
static var reduce_motion := false
## One of the APPEARANCE_* values.
static var appearance := APPEARANCE_SYSTEM
## Locale code such as "en", or "" to follow the phone.
static var language := ""
## Grown-up themes: their events, activities and new addictions.
static var gambling := true
static var drugs := true
static var after_dark := true
## Activities on top of the Activities page, in the order they were added (see
## ActivitiesPage.LOOKS).
static var favorites: Array[String] = []
## The last open tab of My things, see ThingsSheets.mine ("" = none yet).
static var things_tab := ""
## Send crash and error reports by themselves.
static var crash_reports := true
## A bug report was sent while crash reports are off: it may still wait for the internet.
static var report_waiting := false
## The newest version whose changes the player has seen ("" = none yet).
static var seen_version := ""


static func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		vibration = true
		time_slots = false
		text_size = 0
		reduce_motion = false
		appearance = APPEARANCE_SYSTEM
		language = ""
		_read_play(cfg)
		_read_reporting(cfg)
		return
	vibration = bool(cfg.get_value("feedback", "vibration", true))
	time_slots = bool(cfg.get_value("game", "time_slots", false))
	text_size = clampi(int(cfg.get_value("display", "text_size", 0)), 0, TEXT_SCALES.size() - 1)
	reduce_motion = bool(cfg.get_value("display", "reduce_motion", false))
	appearance = clampi(int(cfg.get_value("display", "appearance", APPEARANCE_SYSTEM)),
			APPEARANCE_SYSTEM, APPEARANCE_DARK)
	language = String(cfg.get_value("display", "language", ""))
	if not language.is_empty() and not language in languages():
		language = ""
	_read_play(cfg)
	_read_reporting(cfg)


## Only what CrashReports needs, before translations are loaded.
static func load_reporting() -> void:
	var cfg := ConfigFile.new()
	cfg.load(path)
	_read_reporting(cfg)


static func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("feedback", "vibration", vibration)
	cfg.set_value("game", "time_slots", time_slots)
	cfg.set_value("game", "gambling", gambling)
	cfg.set_value("game", "drugs", drugs)
	cfg.set_value("game", "after_dark", after_dark)
	cfg.set_value("game", "favorites", favorites)
	cfg.set_value("game", "things_tab", things_tab)
	cfg.set_value("display", "text_size", text_size)
	cfg.set_value("display", "reduce_motion", reduce_motion)
	cfg.set_value("display", "appearance", appearance)
	cfg.set_value("display", "language", language)
	cfg.set_value("reports", "crash_reports", crash_reports)
	cfg.set_value("reports", "waiting", report_waiting)
	cfg.set_value("game", "seen_version", seen_version)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var err := cfg.save(path)
	if err != OK:
		push_error("Settings: save failed (%s)" % error_string(err))


static func set_time_slots(on: bool) -> void:
	time_slots = on
	save_settings()


static func set_gambling(on: bool) -> void:
	gambling = on
	save_settings()


static func set_drugs(on: bool) -> void:
	drugs = on
	save_settings()


static func set_after_dark(on: bool) -> void:
	after_dark = on
	save_settings()


## The themes that are switched off (see GameState.shows).
static func hidden_topics() -> Array[String]:
	var out: Array[String] = []
	if not gambling:
		out.append("gambling")
	if not drugs:
		out.append("drugs")
	if not after_dark:
		out.append("afterdark")
	return out


static func set_favorite(activity_id: String, on: bool) -> void:
	favorites.erase(activity_id)
	if on:
		favorites.append(activity_id)
	save_settings()


static func set_things_tab(tab: String) -> void:
	things_tab = tab
	save_settings()


static func set_crash_reports(on: bool) -> void:
	crash_reports = on
	save_settings()


static func set_report_waiting(on: bool) -> void:
	_change_quietly("reports", "waiting", on)
	report_waiting = on


static func set_seen_version(version: String) -> void:
	seen_version = version
	save_settings()


static func set_vibration(on: bool) -> void:
	vibration = on
	save_settings()


static func set_text_size(index: int) -> void:
	text_size = clampi(index, 0, TEXT_SCALES.size() - 1)
	save_settings()


static func set_appearance(index: int) -> void:
	appearance = clampi(index, APPEARANCE_SYSTEM, APPEARANCE_DARK)
	save_settings()


## Whether to draw in dark mode: the setting, or the phone's own mode for System.
static func is_dark() -> bool:
	if appearance == APPEARANCE_SYSTEM:
		return DisplayServer.is_dark_mode_supported() and DisplayServer.is_dark_mode()
	return appearance == APPEARANCE_DARK


static func text_scale() -> float:
	return TEXT_SCALES[text_size]


static func set_reduce_motion(on: bool) -> void:
	reduce_motion = on
	save_settings()


## Locale codes the game has translations for, sorted.
static func languages() -> Array[String]:
	var out: Array[String] = []
	for code in TranslationServer.get_loaded_locales():
		if not code in out:
			out.append(code)
	out.sort()
	return out


static func set_language(code: String) -> void:
	language = code if code in languages() else ""
	save_settings()


## The locale to show: the setting, else the phone's language if translated, else English.
static func locale() -> String:
	if not language.is_empty():
		return language
	var phone := OS.get_locale_language()
	return phone if phone in languages() else FALLBACK_LOCALE


static func apply_language() -> void:
	TranslationServer.set_locale(locale())


static func _read_play(cfg: ConfigFile) -> void:
	gambling = bool(cfg.get_value("game", "gambling", true))
	drugs = bool(cfg.get_value("game", "drugs", true))
	after_dark = bool(cfg.get_value("game", "after_dark", true))
	favorites.clear()
	for id: Variant in cfg.get_value("game", "favorites", []):
		favorites.append(String(id))
	things_tab = String(cfg.get_value("game", "things_tab", ""))
	if things_tab not in ["wear", "shelves", "stuff"]:
		things_tab = ""


static func _read_reporting(cfg: ConfigFile) -> void:
	crash_reports = bool(cfg.get_value("reports", "crash_reports", true))
	report_waiting = bool(cfg.get_value("reports", "waiting", false))
	seen_version = String(cfg.get_value("game", "seen_version", ""))


# Changes one value in the file: at launch the others aren't loaded yet.
static func _change_quietly(section: String, key: String, value: Variant) -> void:
	var cfg := ConfigFile.new()
	cfg.load(path)
	cfg.set_value(section, key, value)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	cfg.save(path)
