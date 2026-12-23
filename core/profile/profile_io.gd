class_name ProfileIO
extends RefCounted
## Reads/writes the Profile as versioned JSON, like SaveIO does for lives.

const DEFAULT_PATH := "user://profile.json"


static func save(profile: Profile, path: String) -> Error:
	return JsonFile.write_json(profile.to_dict(), path)


## A fresh Profile if the file is missing. Falls back to the backup; null if both are corrupt or from a newer version,
## so the caller can refuse to overwrite it.
static func load_profile(path: String) -> Profile:
	if not JsonFile.exists(path):
		return Profile.new()
	var data: Variant = JsonFile.read_json_or_backup(path)
	if data == null:
		return null
	data = migrate(data)
	if data == null:
		return null
	return Profile.from_dict(data)


static func migrate(data: Dictionary) -> Variant:
	var v := int(data.get("version", 1))
	if v > Profile.VERSION:
		push_error("ProfileIO: profile version %d is newer than game (%d)" % [v, Profile.VERSION])
		return null
	while v < Profile.VERSION:
		var upgraded: Variant = _migrate_step(v, data)
		if upgraded == null:
			push_error("ProfileIO: no migration from version %d" % v)
			return null
		data = upgraded
		v += 1
		data["version"] = v
	return data


## Upgrades data from from_version to from_version + 1. Add a case whenever
## Profile.VERSION is bumped. Returns null if there is no migration.
static func _migrate_step(from_version: int, data: Dictionary) -> Variant:
	match from_version:
		1:
			# v2: ribbons. None collected yet.
			data["ribbons"] = {}
			return data
	return null
