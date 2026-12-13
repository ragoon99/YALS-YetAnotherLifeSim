extends GutTest
## Every country has a flag in the atlas.


func test_every_country_has_a_flag() -> void:
	var countries := Countries.new()
	countries.load_file("res://data/countries.json")
	for id in countries.ids():
		var flag := Flags.texture(id)
		assert_not_null(flag, "flag for %s" % id)
		if flag != null:
			assert_eq(flag.get_size(), Vector2(64, 48), id)


func test_unknown_country_has_no_flag() -> void:
	assert_null(Flags.texture("atlantis"))


func test_flag_textures_are_shared() -> void:
	assert_same(Flags.texture("jp"), Flags.texture("jp"))
