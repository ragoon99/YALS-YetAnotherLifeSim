extends GutTest
## Crimes data, committing crimes, court verdicts and what a record changes.

var crimes: Crimes
var countries: Countries
var state: GameState


func before_all() -> void:
	crimes = Crimes.new()
	crimes.load_file("res://data/crimes.json")
	countries = Countries.new()
	countries.load_file("res://data/countries.json")


func before_each() -> void:
	state = _new_state(1)


func after_each() -> void:
	TextFormat.currency_symbol = "$"


func test_data_is_valid() -> void:
	assert_eq(Crimes.validate(DataLoader.load_dict("res://data/crimes.json")), [] as Array[String])
	assert_false(crimes.defs.is_empty())


func test_validate_reports_problems() -> void:
	var problems := Crimes.validate({"crimes": [
		{"id": "x", "attrs": ["luck"], "payout": [5, 1], "sentence": [0, 1], "caught": 2.0,
			"success": "no money placeholder", "escape": ""},
	], "murder": {"sentence": [1, 2]}})
	var text := "\n".join(problems)
	assert_string_contains(text, "unknown attribute 'luck'")
	assert_string_contains(text, "payout must be 0 <= min <= max")
	assert_string_contains(text, "caught must be 0–1")
	assert_string_contains(text, "success text needs %s")
	assert_string_contains(text, "missing escape text")


func test_available_respects_min_age() -> void:
	state.player.age = 11
	var ids := crimes.available(state).map(func(d: Dictionary) -> String: return d["id"])
	assert_has(ids, "shoplift")
	assert_does_not_have(ids, "heist")
	state.player.age = 30
	ids = crimes.available(state).map(func(d: Dictionary) -> String: return d["id"])
	assert_has(ids, "heist")


func test_success_chance_averages_attrs_and_adds_bonus() -> void:
	var def := crimes.get_crime("burglary")  # agility + perception, dc 50
	state.player.attributes["agility"] = 70
	state.player.attributes["perception"] = 50
	assert_almost_eq(Crimes.success_chance(state, def), Attributes.check_chance(60, 50), 0.001)
	state.bonuses = {"crime_success": 0.1}
	var expected := Attributes.check_chance(60, 50) + 0.1
	assert_almost_eq(Crimes.success_chance(state, def), expected, 0.001)
	state.player.attributes["agility"] = 100
	state.player.attributes["perception"] = 100
	assert_eq(Crimes.success_chance(state, def), Crimes.MAX_SUCCESS)


func test_success_pays_and_adds_heat() -> void:
	var found := false
	for seed_value in 40:
		var s := _new_state(seed_value)
		s.player.attributes["agility"] = 100
		s.player.attributes["perception"] = 100
		var text := crimes.commit(s, "burglary")
		if s.legal.crimes_done == 0:
			continue
		found = true
		var gained := s.player.money - 100000
		assert_gt(gained, 0)
		assert_eq(s.legal.heat, 20)
		assert_eq(s.legal.unsolved, ["burglary"] as Array[String])
		assert_string_contains(text, TextFormat.money(gained))
		break
	assert_true(found, "some seed succeeds")


func test_failed_crime_can_end_in_arrest() -> void:
	var arrested := 0
	for seed_value in 40:
		var s := _new_state(seed_value)
		s.player.attributes["agility"] = 0
		s.player.attributes["perception"] = 0
		crimes.commit(s, "burglary")
		if Court.has_case(s):
			arrested += 1
			assert_eq(Court.case_crime(s), "burglary")
			assert_eq(s.legal.crimes_done, 0)
	assert_gt(arrested, 10)
	assert_lt(arrested, 40, "some failures get away")


func test_violent_crime_can_become_murder() -> void:
	var custom := Crimes.new()
	custom.set_data({"crimes": [{"id": "brawl", "name": "Brawl", "attrs": ["strength"], "dc": 50,
		"payout": [0, 0], "heat": 10, "caught": 0.5, "sentence": [1, 2], "violent": true,
		"murder_chance": 1.0, "success": "won", "escape": "ran", "murder": "oh no"}],
		"murder": {"name": "Murder", "sentence": [15, 35]}})
	var charged := 0
	for seed_value in 20:
		var s := _new_state(seed_value)
		s.crimes = custom
		var text := custom.commit(s, "brawl")
		assert_string_contains(text, "oh no")
		if Court.case_crime(s) == Crimes.MURDER:
			charged += 1
		else:
			assert_has(s.legal.unsolved, Crimes.MURDER)
	assert_gt(charged, 10)
	assert_true(custom.is_violent(Crimes.MURDER))


func test_guilty_plea_imprisons_and_ends_outside_life() -> void:
	state.job = Job.new()
	var home := Home.new()
	home.rented = true
	state.home = home
	state.education.stage = "university"
	state.legal.case = {"crime": "burglary"}
	var text := Court.resolve(state, "court:guilty")
	assert_false(Court.has_case(state))
	assert_true(state.legal.in_prison())
	assert_between(state.legal.prison_years, 1, 3, "plea cuts 1–4 years by 40%")
	assert_eq(state.legal.record.size(), 1)
	assert_null(state.job)
	assert_null(state.home)
	assert_eq(state.education.stage, "")
	assert_string_contains(text, "prison")


func test_zero_year_sentence_is_a_fine() -> void:
	var fined := false
	for seed_value in 20:
		var s := _new_state(seed_value)
		s.legal.case = {"crime": "shoplift"}
		var text := Court.resolve(s, "court:guilty")
		assert_eq(s.legal.record.size(), 1)
		if s.legal.prison_years == 0:
			fined = true
			assert_false(s.legal.in_prison())
			assert_lt(s.player.money, 100000)
			assert_string_contains(text, "fine")
	assert_true(fined)


func test_minors_get_juvenile_detention() -> void:
	state.player.age = 15
	state.legal.case = {"crime": "car_theft"}
	var text := Court.resolve(state, "court:guilty")
	if state.legal.prison_years > 0:
		assert_string_contains(text, "juvenile detention")
	assert_lte(state.legal.prison_years, 2, "5 × 0.6 × 0.5 rounds to at most 2")


func test_repeat_offenders_get_longer_sentences() -> void:
	var s1 := _new_state(3)
	var s2 := _new_state(3)
	for i in 3:
		s2.legal.record.append({"crime": "shoplift", "age": 20, "years": 0})
	assert_eq(Court.sentence_years(s2, "burglary", false),
			Court.sentence_years(s1, "burglary", false) + 3)


func test_murder_at_trial_in_death_penalty_country_means_death_row() -> void:
	var dp_country := _death_penalty_country()
	assert_false(dp_country.is_empty(), "data has a death-penalty country")
	var convicted := false
	for seed_value in 20:
		var s := _new_state(seed_value)
		s.country = dp_country
		s.legal.case = {"crime": Crimes.MURDER}
		assert_string_contains(Court.prompt(s), "death penalty")
		Court.resolve(s, "court:public")
		if s.legal.has_record():
			convicted = true
			assert_true(s.legal.death_row)
			assert_true(s.legal.in_prison())
	assert_true(convicted)


func test_murder_plea_avoids_death_row() -> void:
	state.country = _death_penalty_country()
	state.legal.case = {"crime": Crimes.MURDER}
	Court.resolve(state, "court:guilty")
	assert_false(state.legal.death_row)
	assert_gte(state.legal.prison_years, 9)


func test_lawyer_options_need_money_and_scale_with_country() -> void:
	state.legal.case = {"crime": "fraud"}
	state.player.money = 0
	var ids := Court.options(state).map(func(o: Dictionary) -> String: return o["id"])
	assert_eq(ids, ["court:guilty", "court:public"])
	state.player.money = 10000000
	ids = Court.options(state).map(func(o: Dictionary) -> String: return o["id"])
	assert_eq(ids, ["court:guilty", "court:public", "court:lawyer", "court:top"])
	var fee := Court.lawyer_fee(state, 2)
	state.bonuses = {"lawyer_discount": 0.5}
	assert_eq(Court.lawyer_fee(state, 2), roundi(fee * 0.5))
	assert_lt(Court.conviction_chance(state, 2), Court.conviction_chance(state, 0))


func test_acquittal_sets_flag_and_charges_fee() -> void:
	var acquitted := false
	for seed_value in 40:
		var s := _new_state(seed_value)
		s.player.money = 1000000
		s.legal.case = {"crime": "shoplift"}
		var fee := Court.lawyer_fee(s, 2)
		Court.resolve(s, "court:top")
		assert_lte(s.player.money, 1000000 - fee)
		if not s.legal.has_record():
			acquitted = true
			assert_true(s.player.has_flag("acquitted"))
	assert_true(acquitted)


func test_record_lowers_hiring_and_visas() -> void:
	assert_eq(Court.hire_factor(state), 1.0)
	var before := Relocation.visa_chance(state, "baguettia")
	state.legal.record.append({"crime": "fraud", "age": 25, "years": 2})
	assert_eq(Court.hire_factor(state), Court.RECORD_HIRE)
	assert_almost_eq(Relocation.visa_chance(state, "baguettia"), before * Relocation.RECORD_VISA,
			0.001)
	assert_eq(Relocation.visa_problem(state, "baguettia"), "")
	state.legal.record.append({"crime": "assault", "age": 26, "years": 1})
	assert_eq(Court.hire_factor(state), Court.VIOLENT_HIRE)
	assert_string_contains(Relocation.visa_problem(state, "baguettia"), "violent")


func test_conviction_can_end_relationships() -> void:
	var left := 0
	for seed_value in 30:
		var s := _new_state(seed_value)
		var person := LifeCharacter.new()
		person.id = s.take_person_id()
		var partner := s.add_relation(Relationship.create(person, "partner", 70, 30))
		s.legal.case = {"crime": "burglary"}
		Court.resolve(s, "court:guilty")
		if partner.kind == "ex":
			left += 1
	assert_between(left, 3, 20)


func _new_state(seed_value: int) -> GameState:
	var s := GameState.new_life(seed_value, 2000)
	s.crimes = crimes
	s.countries = countries
	# No death penalty here, so sentences aren't scaled up.
	s.country = "maplestan"
	s.city = "toronta"
	s.player.country = "maplestan"
	s.player.age = 30
	s.player.money = 100000
	return s


func _death_penalty_country() -> String:
	for id in countries.ids():
		var laws: Dictionary = countries.get_country(id).get("laws", {})
		if bool(laws.get("death_penalty", false)):
			return id
	return ""
