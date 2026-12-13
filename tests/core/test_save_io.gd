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


func test_life_log_keeps_the_newest_lines() -> void:
	var s := GameState.new()
	for i in GameState.MAX_LOG_ENTRIES + 10:
		s.log_entry("line %d" % i)
	assert_eq(s.life_log.size(), GameState.MAX_LOG_ENTRIES)
	assert_eq(s.log_dropped, 10)
	assert_eq(s.life_log[0]["text"], "line 10")
	var loaded := GameState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	assert_eq(loaded.log_dropped, 10)
	assert_eq(loaded.life_log.size(), GameState.MAX_LOG_ENTRIES)


func test_old_long_log_is_trimmed_on_load() -> void:
	var d := GameState.new().to_dict()
	var lines: Array = []
	for i in GameState.MAX_LOG_ENTRIES + 5:
		lines.append({"age": 1, "text": "line %d" % i})
	d["life_log"] = lines
	d.erase("log_dropped")
	var loaded := GameState.from_dict(d)
	assert_eq(loaded.life_log.size(), GameState.MAX_LOG_ENTRIES)
	assert_eq(loaded.log_dropped, 5)
	assert_eq(loaded.life_log[0]["text"], "line 5")


func test_missing_file_returns_null() -> void:
	assert_null(SaveIO.load_state(DIR + "/nope.json"))


func test_corrupt_file_returns_null() -> void:
	_write(path, "{not json")
	assert_null(SaveIO.load_state(path))
	assert_push_error("corrupt file")


func test_second_save_keeps_backup() -> void:
	var s := _sample_state()
	SaveIO.save(s, path)
	assert_false(FileAccess.file_exists(SaveIO.backup_path(path)), "no backup on first save")
	s.player.age = 21
	SaveIO.save(s, path)
	var backup: Dictionary = SaveIO.read_json(SaveIO.backup_path(path))
	assert_eq(int(backup["player"]["age"]), 20, "backup holds the previous save")


func test_corrupt_file_falls_back_to_backup() -> void:
	var s := _sample_state()
	SaveIO.save(s, path)
	SaveIO.save(s, path)
	_write(path, "{\"version\": 12, \"play")
	var loaded := SaveIO.load_state(path)
	assert_not_null(loaded)
	assert_eq(loaded.player.first_name, "Rin")


func test_corrupt_file_is_not_backed_up() -> void:
	var s := _sample_state()
	SaveIO.save(s, path)
	SaveIO.save(s, path)
	_write(path, "garbage")
	s.player.age = 30
	SaveIO.save(s, path)
	var backup: Dictionary = SaveIO.read_json(SaveIO.backup_path(path))
	assert_eq(int(backup["player"]["age"]), 20, "good backup kept")


func test_delete_removes_backup() -> void:
	var s := _sample_state()
	SaveIO.save(s, path)
	SaveIO.save(s, path)
	assert_true(SaveIO.exists(path))
	SaveIO.delete(path)
	assert_false(SaveIO.exists(path))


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


func _write(file_path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(file_path.get_base_dir())
	var f := FileAccess.open(file_path, FileAccess.WRITE)
	f.store_string(text)
	f.close()
