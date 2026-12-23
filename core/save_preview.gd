class_name SavePreview
extends RefCounted
## What the menu shows of a saved life. Reads only that, so it works before the game has loaded.

const DEFAULT_PATH := "user://saves/current.json"
## The save version this game writes; newer saves aren't touched.
const VERSION := 17


## {"name", "person": LifeCharacter, "age", "generation"}, or {} without a usable save.
static func read(path: String) -> Dictionary:
	if not JsonFile.exists(path):
		return {}
	var data: Variant = JsonFile.read_json_or_backup(path)
	if data == null:
		return {}
	var save: Dictionary = data
	if int(save.get("version", 1)) > VERSION or not save.has("player"):
		return {}
	var person := LifeCharacter.from_dict(save["player"] as Dictionary)
	var dynasty: Dictionary = save.get("dynasty", {})
	return {
		"name": person.full_name(),
		"person": person,
		"age": person.age,
		"generation": int(dynasty.get("generation", 1)),
	}
