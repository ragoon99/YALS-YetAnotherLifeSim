extends GutTest


func _char_with(attr_values: Dictionary, potential := 50) -> LifeCharacter:
	var c := LifeCharacter.new()
	for a: String in LifeConst.ATTRIBUTES:
		c.potentials[a] = potential
	for k: String in attr_values:
		c.set_attr(k, attr_values[k])
	return c


func test_inherit_stays_in_bounds_and_tracks_parents() -> void:
	var rng := LifeRng.new(5)
	var high := {}
	var low := {}
	for a: String in LifeConst.ATTRIBUTES:
		high[a] = 95
		low[a] = 10
	var sum_high := 0
	var sum_low := 0
	for i in 200:
		var h := Attributes.inherit(rng, high, high)
		var l := Attributes.inherit(rng, low, low)
		for a: String in LifeConst.ATTRIBUTES:
			assert_between(h[a], Attributes.POTENTIAL_MIN, Attributes.POTENTIAL_MAX)
			sum_high += h[a]
			sum_low += l[a]
	assert_gt(sum_high, sum_low * 3, "children of gifted parents average much higher")


func test_newborn_starts_at_birth_share() -> void:
	var c := _char_with({}, 80)
	Attributes.init_newborn(c)
	assert_eq(c.get_attr("logic"), 12)


func test_xp_accumulates_fractions() -> void:
	var c := _char_with({"logic": 50})
	for i in 10:
		Attributes.add_xp(c, "logic", 0.5)
	assert_gt(c.get_attr("logic"), 50)


func test_xp_has_diminishing_returns() -> void:
	var low := _char_with({"logic": 20})
	var high := _char_with({"logic": 90})
	Attributes.add_xp(low, "logic", 10)
	Attributes.add_xp(high, "logic", 10)
	assert_gt(low.get_attr("logic") - 20, high.get_attr("logic") - 90)


func test_high_potential_learns_faster() -> void:
	var gifted := _char_with({"logic": 30}, 100)
	var average := _char_with({"logic": 30}, 20)
	Attributes.add_xp(gifted, "logic", 10)
	Attributes.add_xp(average, "logic", 10)
	assert_gt(gifted.get_attr("logic"), average.get_attr("logic"))


func test_childhood_growth_reaches_adult_share() -> void:
	var c := _char_with({}, 80)
	Attributes.init_newborn(c)
	for age in range(1, 19):
		c.age = age
		Attributes.yearly_drift(c)
	assert_almost_eq(c.get_attr("strength"), roundi(80 * Attributes.ADULT_SHARE), 4)


func test_physical_declines_in_old_age_but_charisma_does_not() -> void:
	var c := _char_with({"strength": 70, "charisma": 70})
	for age in range(40, 81):
		c.age = age
		Attributes.yearly_drift(c)
	assert_lt(c.get_attr("strength"), 70)
	assert_eq(c.get_attr("charisma"), 70)


func test_check_chance_scales_and_caps() -> void:
	assert_almost_eq(Attributes.check_chance(50, 50), 0.5, 0.001)
	assert_almost_eq(Attributes.check_chance(60, 50), 0.7, 0.001)
	assert_almost_eq(Attributes.check_chance(100, 0), 0.95, 0.001)
	assert_almost_eq(Attributes.check_chance(0, 100), 0.05, 0.001)


func test_career_fit_weighted_and_minimums() -> void:
	var c := _char_with({"logic": 80, "perception": 60})
	c.set_stat("looks", 40)
	var weights := {"logic": 0.5, "perception": 0.3, "looks": 0.2}
	assert_eq(Attributes.career_fit(c, weights), 66)
	assert_eq(Attributes.career_fit(c, weights, {"perception": 70}), Attributes.MIN_UNMET_FIT_CAP)


func test_fit_stars() -> void:
	assert_eq(Attributes.fit_stars(0), 1)
	assert_eq(Attributes.fit_stars(45), 3)
	assert_eq(Attributes.fit_stars(100), 5)
