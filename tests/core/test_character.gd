extends GutTest


func test_defaults_cover_all_stats_and_attributes() -> void:
	var c := LifeCharacter.new()
	assert_eq(c.stats.keys().size(), LifeConst.BASIC_STATS.size())
	assert_eq(c.attributes.keys().size(), LifeConst.ATTRIBUTES.size())


func test_stats_and_attributes_clamp() -> void:
	var c := LifeCharacter.new()
	c.add_stat("health", 500)
	assert_eq(c.get_stat("health"), 100)
	c.add_attr("logic", -500)
	assert_eq(c.get_attr("logic"), 0)


func test_round_trip_through_json() -> void:
	var c := LifeCharacter.new()
	c.id = 3
	c.first_name = "Ada"
	c.last_name = "Vance"
	c.age = 34
	c.money = 12_500
	c.set_stat("smarts", 88)
	c.set_attr("charisma", 71)
	c.traits.append("Ambitious")
	c.flags["in_school"] = true
	var back := LifeCharacter.from_dict(
			JSON.parse_string(JSON.stringify(c.to_dict(), "", true, true)))
	assert_eq(back.to_dict(), c.to_dict())
	assert_typeof(back.age, TYPE_INT)
	assert_eq(back.full_name(), "Ada Vance")
