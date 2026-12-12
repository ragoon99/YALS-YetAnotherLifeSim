extends GutTest
## Profile save/load, versioning, and the GameState v5 prestige fields and migration.

const PATH := "user://test_saves/profile.json"


func after_each() -> void:
	DirAccess.remove_absolute(PATH)


func test_round_trip() -> void:
	var p := Profile.new()
	p.pp = 17
	p.earned = {"mogul": 2, "starter_home": 1}
	p.unlocked.assign(["body_sturdy", "mind_curious"])
	p.pure_life = true
	p.lives_played = 12
	p.best_score = 88
	assert_eq(ProfileIO.save(p, PATH), OK)
	var loaded := ProfileIO.load_profile(PATH)
	assert_eq(loaded.to_dict(), p.to_dict())
	assert_eq(loaded.rank_of("mogul"), 2)
	assert_eq(loaded.rank_of("nothing"), 0)


func test_missing_file_gives_fresh_profile() -> void:
	var p := ProfileIO.load_profile("user://test_saves/no_such_profile.json")
	assert_not_null(p)
	assert_eq(p.pp, 0)
	assert_true(p.unlocked.is_empty())


func test_corrupt_or_newer_profile_is_refused() -> void:
	DirAccess.make_dir_recursive_absolute(PATH.get_base_dir())
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string("{not json")
	f.close()
	assert_null(ProfileIO.load_profile(PATH))
	assert_push_error("corrupt file")
	var newer := Profile.new().to_dict()
	newer["version"] = Profile.VERSION + 1
	assert_eq(SaveIO.write_json(newer, PATH), OK)
	assert_null(ProfileIO.load_profile(PATH))
	assert_push_error("newer than game")


func test_game_state_round_trips_prestige_fields() -> void:
	var s := GameState.new_life(5, 2000)
	s.bonuses = {"potential": {"logic": 5.0}, "tax_cut": 0.02, "prodigy": true}
	s.pure_life = true
	s.milestones_this_life.append(
			{"id": "x", "rank": 1, "name": "X", "reward": 2, "tier": "bronze"})
	s.peak_net_worth = 123456
	var copy := GameState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	assert_eq(copy.to_dict(), GameState.from_dict(s.to_dict()).to_dict())
	assert_eq(copy.peak_net_worth, 123456)
	assert_true(copy.pure_life)
	assert_eq(Bonuses.nested(copy.bonuses, "potential", "logic"), 5.0)
	assert_eq(copy.milestones_this_life[0]["reward"], 2)


func test_v4_save_migrates_without_bonuses() -> void:
	var d := GameState.new_life(5, 2000).to_dict()
	for key: String in ["bonuses", "pure_life", "milestones_this_life", "peak_net_worth"]:
		d.erase(key)
	d["version"] = 4
	var data: Dictionary = SaveIO.migrate(d)
	assert_eq(data["version"], GameState.SAVE_VERSION)
	var s := GameState.from_dict(data)
	assert_true(s.bonuses.is_empty())
	assert_false(s.pure_life)
	assert_true(s.milestones_this_life.is_empty())
	assert_eq(s.peak_net_worth, 0)
