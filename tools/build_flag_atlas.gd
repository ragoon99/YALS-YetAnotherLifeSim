extends SceneTree
## Packs one flag per country in data/countries.json into assets/flags/flags.png,
## and writes assets/flags/flags.json: {"size": [w, h], "flags": {id: [x, y]}}.
## Source: 4:3 SVGs from lipis/flag-icons (MIT, see assets/flags/LICENSE-flag-icons.txt).
## Run: godot --headless --path . -s tools/build_flag_atlas.gd -- --src <flag-icons>/flags/4x3

const COUNTRIES_PATH := "res://data/countries.json"
const OUT_PNG := "res://assets/flags/flags.png"
const OUT_JSON := "res://assets/flags/flags.json"
const FLAG_W := 64
const FLAG_H := 48
## Empty pixels around each flag so filtering never bleeds a neighbour in.
const PAD := 2
const COLUMNS := 16


func _init() -> void:
	var src := _arg("--src")
	if src.is_empty():
		printerr("Usage: -- --src <flag-icons>/flags/4x3")
		quit(1)
		return
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(COUNTRIES_PATH))
	var ids: Array[String] = []
	for country: Dictionary in data["countries"]:
		ids.append(String(country["id"]))
	ids.sort()
	var cell := Vector2i(FLAG_W + PAD * 2, FLAG_H + PAD * 2)
	var rows := ceili(ids.size() / float(COLUMNS))
	var atlas := Image.create_empty(cell.x * COLUMNS, cell.y * rows, false, Image.FORMAT_RGBA8)
	var rects := {}
	var failed := 0
	for i in ids.size():
		var id := ids[i]
		var flag := _render(src.path_join(id + ".svg"))
		if flag == null:
			printerr("Can't render flag for ", id)
			failed += 1
			continue
		var at := Vector2i(i % COLUMNS * cell.x + PAD, i / COLUMNS * cell.y + PAD)
		atlas.blit_rect(flag, Rect2i(Vector2i.ZERO, flag.get_size()), at)
		rects[id] = [at.x, at.y]
	if failed > 0:
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_PNG.get_base_dir()))
	atlas.save_png(OUT_PNG)
	var out := FileAccess.open(OUT_JSON, FileAccess.WRITE)
	out.store_string(JSON.stringify({"size": [FLAG_W, FLAG_H], "flags": rects}, "\t", true) + "\n")
	print("Packed %d flags into %s" % [rects.size(), OUT_PNG])
	quit(0)


func _render(path: String) -> Image:
	if not FileAccess.file_exists(path):
		return null
	var svg := FileAccess.get_file_as_bytes(path)
	var probe := Image.new()
	if probe.load_svg_from_buffer(svg, 1.0) != OK:
		return null
	# Render at the scale that fits the cell, then resize to its exact size.
	var scale := maxf(FLAG_W / float(probe.get_width()), FLAG_H / float(probe.get_height()))
	var image := Image.new()
	if image.load_svg_from_buffer(svg, scale * 2.0) != OK:
		return null
	image.convert(Image.FORMAT_RGBA8)
	image.resize(FLAG_W, FLAG_H, Image.INTERPOLATE_LANCZOS)
	return image


func _arg(name: String) -> String:
	var args := OS.get_cmdline_user_args()
	var i := args.find(name)
	return args[i + 1] if i >= 0 and i + 1 < args.size() else ""
