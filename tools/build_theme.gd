extends SceneTree
## Saves the default paper skin as ui/theme.tres, the project's theme for the editor and the
## first frame. The game builds the other skins itself (ui/journal_theme.gd). Run after
## changing the palette, skins or theme:
## godot --headless --path . -s tools/build_theme.gd

const OUT_PATH := "res://ui/theme.tres"


func _init() -> void:
	Palette.use(false)
	var err := ResourceSaver.save(JournalTheme.build(), OUT_PATH)
	if err != OK:
		push_error("build_theme: could not save %s (%s)" % [OUT_PATH, error_string(err)])
		quit(1)
		return
	print("build_theme: wrote ", OUT_PATH)
	quit()
