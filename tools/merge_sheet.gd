extends SceneTree
## Merges translations from the "YALS localization" Google Sheet into localization/strings.csv.
## Workflow: tools/extract_strings.gd updates the keys -> add new keys to the sheet and delete
## stale ones -> translators fill language columns -> export the sheet as CSV
## (File > Download > CSV) -> run this tool on it.
## Run: godot --headless --path . -s tools/merge_sheet.gd -- <exported.csv>
## Only keys already in strings.csv are kept; the English column always equals the key.
## Exits 1 if the sheet and strings.csv have different keys (both lists are printed).

const CSV_PATH := "res://localization/strings.csv"


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		printerr("usage: merge_sheet.gd -- <exported sheet.csv>")
		quit(2)
		return
	var sheet := _read(args[0])
	var repo := _read(CSV_PATH)
	if sheet.is_empty() or repo.is_empty():
		printerr("merge_sheet: can't read %s or %s" % [args[0], CSV_PATH])
		quit(2)
		return
	var sheet_header: PackedStringArray = sheet["header"]
	var sheet_rows: Dictionary = sheet["rows"]
	var repo_rows: Dictionary = repo["rows"]
	# Language columns come from the sheet, in its order; "keys" and "en" stay first.
	var header := PackedStringArray(["keys", "en"])
	for col in sheet_header:
		if not col in header and not col.is_empty():
			header.append(col)
	var missing: Array[String] = []
	var extra: Array[String] = []
	var keys: Array = repo_rows.keys()
	keys.sort()
	var f := FileAccess.open(CSV_PATH, FileAccess.WRITE)
	f.store_csv_line(header)
	for key: String in keys:
		if not sheet_rows.has(key):
			missing.append(key)
		var from_sheet: PackedStringArray = sheet_rows.get(key, PackedStringArray())
		var row := PackedStringArray([key, key])
		for i in range(2, header.size()):
			var col := sheet_header.find(header[i])
			row.append(from_sheet[col] if col >= 0 and col < from_sheet.size() else "")
		f.store_csv_line(row)
	f.close()
	for key: String in sheet_rows:
		if not repo_rows.has(key):
			extra.append(key)
	print("merge_sheet: %d keys, languages: %s" % [keys.size(), ", ".join(header.slice(1))])
	for key in missing:
		print("  missing in sheet: " + key.c_escape())
	for key in extra:
		print("  stale in sheet: " + key.c_escape())
	quit(0 if missing.is_empty() and extra.is_empty() else 1)


## {"header": PackedStringArray, "rows": {key: full row}}, or {} if unreadable.
func _read(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var header := f.get_csv_line()
	var rows := {}
	while not f.eof_reached():
		var row := f.get_csv_line()
		if row.size() > 0 and not row[0].is_empty():
			rows[row[0]] = row
	return {"header": header, "rows": rows}
