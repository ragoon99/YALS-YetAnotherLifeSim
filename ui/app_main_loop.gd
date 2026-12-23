class_name AppMainLoop
extends SceneTree
## The game's main loop (application/run/main_loop_type): starts crash reporting before any
## scene loads. Tools and tests run with -s, which replaces this main loop, so they never report.


func _initialize() -> void:
	CrashReports.start(self)
