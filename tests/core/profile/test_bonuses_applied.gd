extends GutTest
## Each skill tree bonus changes the game where it should, and empty bonuses change nothing.

var generator: LifeGenerator
var careers: Careers
var assets: Assets


func before_all() -> void:
	generator = LifeGenerator.new()
	generator.load_data("res://data/names.json", "res://data/traits.json")
	careers = Careers.new()
	careers.load_files("res://tests/fixtures/careers.json", "res://tests/fixtures/majors.json")
	assets = Assets.new()
	assets.load_file("res://tests/fixtures/assets.json")


func test_empty_bonuses_change_nothing() -> void:
	var plain := generator.create(42, 2000)
	var with_empty := generator.create(42, 2000, {"bonuses": {}})
	assert_eq(with_empty.to_dict(), plain.to_dict())


func test_birth_bonuses() -> void:
	var plain := generator.create(42, 2000)
	var bonuses := Bonuses.combine([{
		"potential": {"strength": 10},
		"start_stat": {"health": 5, "looks": 15},
	}] as Array[Dictionary])
	var boosted := generator.create(42, 2000, {"bonuses": bonuses, "pure_life": false})
	assert_eq(boosted.bonuses, bonuses, "kept with the life")
	assert_eq(int(boosted.player.potentials["strength"]),
			mini(int(plain.player.potentials["strength"]) + 10, Attributes.POTENTIAL_MAX))
	assert_eq(boosted.player.get_stat("looks"), mini(plain.player.get_stat("looks") + 15, 100))


func test_trait_slot_bonus() -> void:
	var plain := generator.create(42, 2000)
	var boosted := generator.create(42, 2000, {"bonuses": {"trait_slots": 1}})
	assert_eq(boosted.player.traits.size(), plain.player.traits.size() + 1)


func test_prodigy() -> void:
	var life := generator.create(7, 2000, {"bonuses": {"prodigy": true}})
	var prodigies := Attributes.MENTAL.filter(func(a: String) -> bool:
		return life.player.get_attr(a) == LifeGenerator.PRODIGY_START)
	assert_eq(prodigies.size(), 1)
	assert_gte(int(life.player.potentials[prodigies[0]]), LifeGenerator.PRODIGY_POTENTIAL)


func test_pure_life_is_recorded() -> void:
	assert_true(generator.create(1, 2000, {"pure_life": true}).pure_life)


func test_study_and_work_xp_bonus() -> void:
	var plain := _adult(10)
	var boosted := _adult(10)
	boosted.bonuses = {"xp_bonus": {"study": 0.2}}
	for s: GameState in [plain, boosted]:
		s.education.stage = "secondary"
		Work.do_option(s, careers, "study")
	assert_gt(_progress(boosted, "logic"), _progress(plain, "logic"))


func test_physical_decline_bonus() -> void:
	var plain := _adult(70)
	var boosted := _adult(70)
	boosted.bonuses = {"physical_decline": 0.5}
	for s: GameState in [plain, boosted]:
		s.player.set_attr("strength", 60)
		AgingSystem.new().on_year(s)
	assert_gt(_progress(boosted, "strength"), _progress(plain, "strength"))


func test_longevity_bonus() -> void:
	var old := _adult(90).player
	var normal := AgingSystem.death_chance(old)
	assert_almost_eq(AgingSystem.death_chance(old, 0.6), normal * 0.6, 0.0001)


func test_grades_and_extra_repeats() -> void:
	var s := _adult(20)
	var target := EducationSystem.grade_target(s)
	s.bonuses = {"grades": 5}
	assert_eq(EducationSystem.grade_target(s), target + 5)
	# With one extra repeat, a failing student stays one more year before expulsion.
	s.bonuses = {"extra_repeats": 1}
	s.education.stage = "university"
	s.education.major = "computer_science"
	s.education.grades = 0
	s.player.set_stat("smarts", 0)
	s.player.set_attr("logic", 0)
	s.education.years_in_stage = EducationSystem.BACHELOR_YEARS + EducationSystem.MAX_REPEATS - 1
	var system := EducationSystem.new(careers)
	system.on_year(s)
	assert_eq(s.education.stage, "university", "the extra repeat")
	system.on_year(s)
	assert_false(s.education.in_school())


func test_first_impression_bonus() -> void:
	var plain := _adult(25)
	var boosted := _adult(25)
	boosted.bonuses = {"first_impression": 10}
	for s: GameState in [plain, boosted]:
		s.rng = LifeRng.new(3)
		Activities.do_option(s, generator.people, "meet")
	var friend_plain := plain.living(["friend"])
	var friend_boosted := boosted.living(["friend"])
	assert_eq(friend_plain.size(), 1, "this seed makes a friend")
	assert_eq(friend_boosted.size(), 1)
	assert_eq(friend_boosted[0].closeness, friend_plain[0].closeness + 10)


func test_decay_bonus() -> void:
	var plain := _adult(30)
	var boosted := _adult(30)
	boosted.bonuses = {"decay": 0.5}
	for s: GameState in [plain, boosted]:
		var c := LifeCharacter.new()
		c.id = s.take_person_id()
		c.age = 30
		s.add_relation(Relationship.create(c, "friend", 80, 30))
		RelationshipSystem.new(generator.people).on_year(s)
	assert_eq(80 - plain.living(["friend"])[0].closeness, 3)
	assert_eq(80 - boosted.living(["friend"])[0].closeness, 2)


func test_trust_fund_paid_at_18() -> void:
	var s := _adult(17)
	s.bonuses = {"trust_fund": 10000}
	var system := FinanceSystem.new(assets)
	system.on_year(s)
	assert_eq(s.player.money, 0, "not before 18")
	s.player.age = 18
	system.on_year(s)
	# Jobless adults also get the benefit each year.
	var yearly := FinanceSystem.UNEMPLOYMENT_BENEFIT - FinanceSystem.lifestyle_cost(0)
	assert_eq(s.player.money, 10000 + yearly)
	s.player.age = 19
	system.on_year(s)
	assert_eq(s.player.money, 10000 + 2 * yearly, "only once")


func test_tax_and_loan_rate_cuts() -> void:
	assert_eq(FinanceSystem.net_salary(50000), 40000)
	assert_eq(FinanceSystem.net_salary(50000, 0.05), 42500)
	var s := _adult(30)
	s.bonuses = {"tax_cut": 0.05, "loan_rate_cut": 0.01}
	s.job = Job.new()
	s.job.salary = 50000
	assert_eq(FinanceSystem.net_income(s), 42500)
	assert_almost_eq(FinanceSystem.loan_rate(650, FinanceSystem.rate_cut(s)), 0.05, 0.0001)
	assert_almost_eq(FinanceSystem.loan_rate(850, 0.01), 0.02, 0.0001, "below the normal 3% floor")
	assert_lt(FinanceSystem.mortgage_quote(200000, 650, 0.01),
			FinanceSystem.mortgage_quote(200000, 650))


func test_investment_return_bonus() -> void:
	var plain := _adult(40)
	var boosted := _adult(40)
	boosted.bonuses = {"investment_return": 0.01}
	for s: GameState in [plain, boosted]:
		s.rng = LifeRng.new(9)
		s.finances.investments["index_fund"] = 100000
		AssetSystem.grow_investments(s, assets)
	assert_gt(int(boosted.finances.investments["index_fund"]),
			int(plain.finances.investments["index_fund"]))


func _adult(age: int) -> GameState:
	var s := GameState.new_life(11, 2000)
	s.assets = assets
	s.careers = careers
	s.player.age = age
	for attr: String in LifeConst.ATTRIBUTES:
		s.player.potentials[attr] = 60
		s.player.set_attr(attr, 30)
		s.player.attr_progress[attr] = 0
	return s


func _progress(s: GameState, attr: String) -> int:
	return s.player.get_attr(attr) * Attributes.PROGRESS_UNITS + int(s.player.attr_progress[attr])
