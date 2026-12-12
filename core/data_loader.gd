class_name DataLoader
extends RefCounted
## Reads JSON data files from res://data. Reports errors instead of crashing.


static func load_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		push_error("DataLoader: missing file " + path)
		return null
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		push_error("DataLoader: %s line %d: %s" % [
				path, json.get_error_line(), json.get_error_message(),
		])
		return null
	return json.data


## Like load_json, for files whose top level must be an object. Returns {} on any problem.
static func load_dict(path: String) -> Dictionary:
	var data: Variant = load_json(path)
	if data == null:
		return {}
	if typeof(data) != TYPE_DICTIONARY:
		push_error("DataLoader: %s must contain a JSON object" % path)
		return {}
	return data


## Sorted list of *.json files in a directory, as full paths.
static func json_files(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".json"):
			out.append(dir.path_join(f))
	out.sort()
	return out


## Copy of a {String: number} dictionary with int values (JSON numbers load as floats).
static func int_values(src: Dictionary) -> Dictionary:
	var out := {}
	for k: String in src:
		out[k] = int(src[k])
	return out
