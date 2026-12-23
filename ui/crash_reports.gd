class_name CrashReports
extends RefCounted
## Sentry: automatic crash reports (when Settings.crash_reports is on) and the bug reports
## players write themselves. Everything is looked up by name, because a script naming SentrySDK
## would not compile without the addon. On a desktop checkout without its libraries
## (addons/sentry/.gitignore) the game runs without Sentry and is_available() is false.

const DSN := "https://5020e9c58e93e5e4a7e8a879ce39dbf5@o4512591198289920.ingest.de.sentry.io/4512591219654736"
## Share of sessions traced: all of them in debug builds, a sample in release.
const DEBUG_TRACES := 1.0
const RELEASE_TRACES := 0.1
## With crash reports off, how long Sentry stays on to send a bug report.
const SENDING_SECONDS := 20.0

# False in tools and tests, which skip start(): they never send anything.
static var _started := false
static var _running := false


static func is_available() -> bool:
	return _started and Engine.has_singleton("SentrySDK")


## At launch. A bug report still unsent with crash reports off is tried again.
static func start(tree: SceneTree) -> void:
	_started = true
	Settings.load_reporting()
	if Settings.crash_reports:
		_open()
	elif Settings.report_waiting:
		_open_for_a_moment(tree)


## The player flipped the switch.
static func apply_setting() -> void:
	if Settings.crash_reports:
		_close()  # may be open just for a bug report, without tracing
		_open()
	else:
		_close()


## False when it can't be sent from this build.
static func send_bug(message: String, email: String, tree: SceneTree) -> bool:
	if not is_available():
		return false
	if not Settings.crash_reports:
		Settings.set_report_waiting(true)
		_open_for_a_moment(tree)
	var feedback := ClassDB.instantiate(&"SentryFeedback") as Object
	if feedback == null:
		return false
	feedback.set("message", message)
	feedback.set("contact_email", email)
	Engine.get_singleton("SentrySDK").call("capture_feedback", feedback)
	return true


static func _open_for_a_moment(tree: SceneTree) -> void:
	_open()
	tree.create_timer(SENDING_SECONDS).timeout.connect(func() -> void:
		if not Settings.crash_reports:
			_close()
			Settings.set_report_waiting(has_unsent(OS.get_cache_dir().path_join("sentry"))))


## Sentry keeps each report as an .envelope file under its cache folder until it is sent.
static func has_unsent(folder: String) -> bool:
	if not DirAccess.dir_exists_absolute(folder):
		return false
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".envelope"):
			return true
	for inner in DirAccess.get_directories_at(folder):
		if has_unsent(folder.path_join(inner)):
			return true
	return false


static func _open() -> void:
	if _running or not is_available():
		return
	_running = true
	Engine.get_singleton("SentrySDK").call("init", _configure)


static func _close() -> void:
	if not _running:
		return
	_running = false
	Engine.get_singleton("SentrySDK").call("close")


static func _configure(options: Object) -> void:
	# SENTRY_DSN, when set, points a dev build at another project.
	if OS.get_environment("SENTRY_DSN").is_empty():
		options.set("dsn", DSN)
	options.set("release", "yals@{app_version}")
	var traces := DEBUG_TRACES if OS.is_debug_build() else RELEASE_TRACES
	options.set("traces_sample_rate", traces if Settings.crash_reports else 0.0)
	options.set("attach_scene_tree", Settings.crash_reports)
	# Sessions tell Sentry that the game was opened and closed.
	options.set("auto_session_tracking", Settings.crash_reports)
	options.set("attach_log", false)  # file logging is off, so there is none
	if not Settings.crash_reports:
		options.set("before_send", func(_event: Object) -> Object: return null)
