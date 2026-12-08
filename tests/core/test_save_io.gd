extends GutTest

const DIR := "user://test_saves"
var path := DIR + "/slot.json"


func after_each() -> void:
	for f in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + "/" + f)


func test_save_and_load_round_trip() -> void:
	var s := _sample_state()
	assert_eq(SaveIO.save(s, path), OK)
	var loaded := SaveIO.load_state(path)
	assert_not_null(loaded)
	assert_eq(loaded.to_dict(), s.to_dict())
	assert_eq(loaded.rng.randf(), s.rng.randf(), "rng resumes at the same point")


func test_missing_file_returns_null() -> void:
	assert_null(SaveIO.load_state(DIR + "/nope.json"))


func test_corrupt_file_returns_null() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("{not json")
	f.close()
	assert_null(SaveIO.load_state(path))
	assert_push_error("corrupt file")


func test_newer_version_rejected() -> void:
	var d := _sample_state().to_dict()
	d["version"] = GameState.SAVE_VERSION + 1
	assert_null(SaveIO.migrate(d))
	assert_push_error("newer than game")


func test_migrates_v1_save() -> void:
	var v1 := {
		"version": 1, "year": 2010, "player": LifeCharacter.new().to_dict(),
		"rng": {"seed": "1", "state": "1"}, "life_log": [],
		"pending_events": ["crayon_wall"],
	}
	var migrated: Dictionary = SaveIO.migrate(v1)
	assert_eq(migrated["version"], GameState.SAVE_VERSION)
	assert_eq(migrated["pending_events"], [{"id": "crayon_wall", "target": 0}])
	var s := GameState.from_dict(migrated)
	assert_eq(s.relations.size(), 0)
	assert_eq(s.pending_events[0]["id"], "crayon_wall")


func _sample_state() -> GameState:
	var s := GameState.new_life(12345, 1990)
	s.player.first_name = "Rin"
	s.player.age = 20
	s.player.set_attr("agility", 64)
	s.log_entry("Born.")
	s.log_entry("Got a job.")
	s.rng.randf()
	return s
