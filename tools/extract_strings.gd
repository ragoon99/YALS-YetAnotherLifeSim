extends SceneTree
## Collects player-facing strings into localization/strings.csv (columns: keys, en, ...).
## Keys are the English source text, which TextFormat passes to TranslationServer.
## Columns for other languages are kept; rows whose key is gone are dropped and listed.
## Run: godot --headless --path . -s tools/extract_strings.gd
## --check: write nothing, exit 1 if the CSV is out of date (used by CI).
## Strings built at runtime (e.g. "%s" % name, kind.capitalize()) can't be found here;
## test_localization.gd catches those by playing lives.

const CSV_PATH := "res://localization/strings.csv"
const CODE_DIRS: Array[String] = ["res://core", "res://ui", "res://autoload"]
const DATA_DIR := "res://data"
## Player names are proper nouns, not translated.
const SKIP_DATA_FILES: Array[String] = ["names.json", "option_scenes.json"]
## JSON keys whose values are code (conditions) or symbols, never shown as text.
const SKIP_DATA_KEYS: Array[String] = ["id", "when", "requires", "symbol", "flag", "unflag",
	"art", "maker", "jobs", "file", "icon", "contact", "by"]
## JSON keys whose values are shown even when they look like ids ("cat", "cancer").
const TEXT_DATA_KEYS: Array[String] = ["name", "charge", "death", "short"]
## Code files with no player-facing text (crash reporting setup: DSN, release name).
const SKIP_CODE_FILES: Array[String] = ["res://ui/crash_reports.gd"]
## Code lines with these are for developers, not players.
const SKIP_LINE_MARKERS: Array[String] = [
	"push_error(", "push_warning(", "assert(", "print(", "printerr(", "preload(", "load(",
	"res://", "user://", "theme_type_variation", "has_signal(", "get_node(", "Color(",
]

var _keys := {}
var _literal_regex := RegEx.create_from_string("(?<![&^])\"((?:[^\"\\\\]|\\\\.)*)\"")
var _identifier_regex := RegEx.create_from_string("^[a-z0-9_:./#-]*$")
var _camel_regex := RegEx.create_from_string("^[A-Z][a-z0-9]+[A-Z][A-Za-z0-9]*$")
var _placeholder_regex := RegEx.create_from_string("%[-+0-9.]*[sdfxX%]|\\{[a-z_]+\\}")
var _word_regex := RegEx.create_from_string("[A-Za-z]{2,}")
var _hex_color_regex := RegEx.create_from_string("^#(?:[0-9A-Fa-f]{3,4}|[0-9A-Fa-f]{6}|[0-9A-Fa-f]{8})$")
# "a " +\n "b" and "a "\n + "b".
var _concat_regex := RegEx.create_from_string(
		"\"[ \\t]*(\\+[ \\t]*\\\\?[ \\t]*\\n[ \\t]*|\\\\?[ \\t]*\\n[ \\t]*\\+[ \\t]*)\"")


func _init() -> void:
	var check := "--check" in OS.get_cmdline_user_args()
	for dir in CODE_DIRS:
		_scan_code_dir(dir)
	_scan_data_dir(DATA_DIR)
	var existing := _read_csv(CSV_PATH)
	var header: PackedStringArray = existing["header"]
	var rows: Dictionary = existing["rows"]
	var added: Array[String] = []
	for key: String in _keys:
		if not rows.has(key):
			added.append(key)
	var removed: Array[String] = []
	for key: String in rows:
		if not _keys.has(key):
			removed.append(key)
	var padded: Array[String] = []
	for key: String in _keys:
		if key != key.strip_edges():
			padded.append(key)
	for key in padded:
		print("  ! starts or ends with whitespace (Google Sheets trims it): " + key.c_escape())
	print("extract_strings: %d strings, %d new, %d stale" % [
		_keys.size(), added.size(), removed.size(),
	])
	for key: String in added.slice(0, 20):
		print("  + " + key.c_escape())
	for key: String in removed.slice(0, 20):
		print("  - " + key.c_escape())
	if check:
		if not padded.is_empty():
			quit(1)
			return
		if not (added.is_empty() and removed.is_empty()):
			print("extract_strings: CSV is out of date, run tools/extract_strings.gd")
		quit(0 if added.is_empty() and removed.is_empty() else 1)
		return
	_write_csv(CSV_PATH, header, rows)
	quit()


func _scan_code_dir(dir: String) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd") and dir.path_join(f) not in SKIP_CODE_FILES:
			_scan_code_file(dir.path_join(f))
		elif f.ends_with(".tscn"):
			_scan_scene_file(dir.path_join(f))
	for sub in DirAccess.get_directories_at(dir):
		_scan_code_dir(dir.path_join(sub))


func _scan_code_file(path: String) -> void:
	var in_validator := false
	# Join literals split over lines ("a " +\n "b") so they match the string the game uses.
	var source := _concat_regex.sub(FileAccess.get_file_as_string(path), "", true)
	# Open parentheses of a developer-only call (assert, push_error) that spans lines.
	var skip_depth := 0
	for line in source.split("\n"):
		var stripped := line.strip_edges()
		if line.begins_with("func ") or line.begins_with("static func "):
			# Data validators report problems to developers (lint, tests), not players.
			var fn := line.get_slice("(", 0)
			in_validator = "validate" in fn or fn.ends_with("_problems")
		if skip_depth > 0:
			skip_depth = maxi(skip_depth + line.count("(") - line.count(")"), 0)
			continue
		if _has_skip_marker(line):
			skip_depth = maxi(line.count("(") - line.count(")"), 0)
			continue
		if in_validator or stripped.begins_with("#"):
			continue
		for lit in _literals(line):
			# A literal followed by ":" is a dictionary key, not text.
			if line.substr(int(lit["end"])).strip_edges().begins_with(":"):
				continue
			# A literal passed straight to TextFormat.line() is text, even a single word
			# ("prison"), also as a ternary branch: line("girl" if female else "boy").
			var before := line.substr(0, int(lit["start"])).strip_edges(false, true)
			var forced := before.ends_with("TextFormat.line(") or (
					"TextFormat.line(" in before and before.ends_with(" else"))
			_add(String(lit["text"]), forced)


## Text typed into scenes (Label/Button "text" properties).
func _scan_scene_file(path: String) -> void:
	for line in FileAccess.get_file_as_string(path).split("\n"):
		for prop: String in ["text = \"", "placeholder_text = \"", "tooltip_text = \""]:
			if line.begins_with(prop):
				var m := _literal_regex.search(line)
				if m != null:
					_add(m.get_string(1).c_unescape())


func _scan_data_dir(dir: String) -> void:
	for f in DataLoader.json_files(dir):
		if not f.get_file() in SKIP_DATA_FILES:
			_scan_value(DataLoader.load_json(f), "")
	for sub in DirAccess.get_directories_at(dir):
		_scan_data_dir(dir.path_join(sub))


func _scan_value(value: Variant, key: String) -> void:
	match typeof(value):
		TYPE_DICTIONARY:
			var d: Dictionary = value
			for k: Variant in d:
				if not String(k) in SKIP_DATA_KEYS:
					_scan_value(d[k], String(k))
		TYPE_ARRAY:
			var a: Array = value
			for item: Variant in a:
				_scan_value(item, key)
		TYPE_STRING:
			_add(String(value), key in TEXT_DATA_KEYS, false)


## forced skips the checks that drop ids. camel_is_code drops "FeedSingle"-style names,
## which code uses for theme types; data has real names like that ("ClipClop").
func _add(text: String, forced: bool = false, camel_is_code: bool = true) -> void:
	var bare := _placeholder_regex.sub(text, "", true)
	if text.strip_edges().is_empty() or _word_regex.search(bare) == null:
		return
	if _hex_color_regex.search(text) != null:  # palette colours like "#7C9CBF"
		return
	if not forced and (_identifier_regex.search(bare) != null
			or (camel_is_code and _camel_regex.search(text) != null)):
		return
	_keys[text] = true


## String literals in a line of GDScript: [{"text", "start", "end"}], unescaped.
## StringNames (&"...") and NodePaths (^"...") are names, not text, so they are skipped.
func _literals(line: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var i := 0
	while i < line.length():
		var c := line[i]
		if c == "#":
			break
		if c != "\"":
			i += 1
			continue
		var start := i
		var j := i + 1
		while j < line.length() and line[j] != "\"":
			j += 2 if line[j] == "\\" else 1
		var is_name := start > 0 and line[start - 1] in ["&", "^"]
		if not is_name:
			out.append({
				"text": line.substr(start + 1, j - start - 1).c_unescape(),
				"start": start, "end": j + 1,
			})
		i = j + 1
	return out


func _has_skip_marker(line: String) -> bool:
	for marker in SKIP_LINE_MARKERS:
		if marker in line:
			return true
	return false


## {"header": ["keys", "en", ...], "rows": {key: PackedStringArray of the other columns}}.
func _read_csv(path: String) -> Dictionary:
	var header := PackedStringArray(["keys", "en"])
	var rows := {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"header": header, "rows": rows}
	header = f.get_csv_line()
	while not f.eof_reached():
		var row := f.get_csv_line()
		if row.size() < 1 or (row.size() == 1 and row[0].is_empty()):
			continue
		rows[row[0]] = row.slice(1)
	return {"header": header, "rows": rows}


func _write_csv(path: String, header: PackedStringArray, rows: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var keys: Array = _keys.keys()
	keys.sort()
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_csv_line(header)
	for key: String in keys:
		var row := PackedStringArray([key])
		var old: PackedStringArray = rows.get(key, PackedStringArray())
		for i in range(1, header.size()):
			var value := old[i - 1] if i - 1 < old.size() else ""
			# English is the source text itself.
			if header[i] == "en":
				value = key
			row.append(value)
		f.store_csv_line(row)
	f.close()
