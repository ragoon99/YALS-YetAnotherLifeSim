class_name JsonFile
extends RefCounted
## JSON files that survive a crash while being written: a backup is kept next to each.

static var _written: Dictionary[String, int] = {}  # path -> hash of the text last saved there


## Writes data to a temp file then renames it, so a crash mid-write can't corrupt the file.
## The previous file is kept as backup_path(path), for read_json_or_backup().
static func write_json(data: Dictionary, path: String) -> Error:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	# full_precision keeps XP fractions exact, so a loaded life plays out like an unsaved one.
	var text := JSON.stringify(data, "\t", true, true)
	f.store_string(text)
	var write_err := f.get_error()
	f.close()
	if write_err != OK:
		DirAccess.remove_absolute(tmp)
		return write_err
	# Only a file that still parses becomes the backup, so a bad save can't replace a good one.
	if _is_intact(path):
		DirAccess.copy_absolute(path, backup_path(path))
	var err := DirAccess.rename_absolute(tmp, path)
	if err == OK:
		_written[path] = text.hash()
	return err


# Still the text saved last time, or else JSON that parses (slower).
static func _is_intact(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	if _written.has(path) and FileAccess.get_file_as_string(path).hash() == _written[path]:
		return true
	return read_json(path, true) != null


static func backup_path(path: String) -> String:
	return path + ".bak"


## True if the file or its backup exists.
static func exists(path: String) -> bool:
	return FileAccess.file_exists(path) or FileAccess.file_exists(backup_path(path))


## Removes the file and its backup.
static func delete(path: String) -> void:
	for p: String in [path, backup_path(path), path + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


## Parsed JSON object from path, or null if the file is missing or not a JSON object.
## quiet skips the error for a corrupt file.
static func read_json(path: String, quiet: bool = false) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK \
			or typeof(json.data) != TYPE_DICTIONARY:
		if not quiet:
			push_error("JsonFile: corrupt file at %s (%s)" % [path, json.get_error_message()])
		return null
	return json.data


## Like read_json, but falls back to the backup when the file is missing or corrupt.
static func read_json_or_backup(path: String) -> Variant:
	var data: Variant = read_json(path, true)
	if data != null:
		return data
	data = read_json(backup_path(path), true)
	if data != null:
		push_warning("JsonFile: %s missing or corrupt, loaded the backup" % path)
	elif FileAccess.file_exists(path):
		push_error("JsonFile: corrupt file at %s and no usable backup" % path)
	return data
