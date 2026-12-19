class_name AppMainLoop
extends SceneTree
## The game's main loop (application/run/main_loop_type): starts Sentry crash and error
## reporting before any scene loads. Tools and tests run with -s, which replaces this main
## loop, so they never report.
## The repo holds the addon's Android and iOS libraries only, so on a desktop checkout
## without the rest (addons/sentry/.gitignore) the game runs without Sentry.

const DSN := "https://5020e9c58e93e5e4a7e8a879ce39dbf5@o4512591198289920.ingest.de.sentry.io/4512591219654736"
## Share of sessions traced: all of them in debug builds, a sample in release.
const DEBUG_TRACES := 1.0
const RELEASE_TRACES := 0.1


func _initialize() -> void:
	# Looked up by name: a script naming SentrySDK would not compile without the addon.
	if not Engine.has_singleton("SentrySDK"):
		return
	Engine.get_singleton("SentrySDK").call("init", _configure)


func _configure(options: Object) -> void:
	# SENTRY_DSN, when set, points a dev build at another project.
	if OS.get_environment("SENTRY_DSN").is_empty():
		options.set("dsn", DSN)
	options.set("release", "yals@{app_version}")
	options.set("traces_sample_rate", DEBUG_TRACES if OS.is_debug_build() else RELEASE_TRACES)
	options.set("attach_scene_tree", true)
	options.set("attach_log", false)  # file logging is off, so there is none
