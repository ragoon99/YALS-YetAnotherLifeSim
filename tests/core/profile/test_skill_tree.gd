extends GutTest
## SkillTree: tier costs, prerequisites, unlocking, respec, bonus caps and validation.

var tree: SkillTree
var profile: Profile


func before_each() -> void:
	tree = SkillTree.new()
	tree.set_data({"tier_costs": [3, 6, 10], "branches": [
		{"id": "mind", "name": "Mind", "nodes": [
			{"id": "a", "name": "A", "tier": 1, "requires": [], "description": "d",
				"effects": {"potential": {"logic": 10}, "xp_bonus": {"study": 0.15}}},
			{"id": "b", "name": "B", "tier": 2, "requires": ["a"], "description": "d",
				"effects": {
					"potential": {"logic": 10}, "xp_bonus": {"study": 0.15}, "tax_cut": 0.02,
				}},
			{"id": "c", "name": "C", "tier": 3, "requires": ["b"], "capstone": true,
				"description": "d",
				"effects": {"prodigy": true, "trust_fund": 150000}},
		]},
	]})
	profile = Profile.new()


func test_cost_comes_from_tier() -> void:
	assert_eq(tree.cost("a"), 3)
	assert_eq(tree.cost("b"), 6)
	assert_eq(tree.cost("c"), 10)
	assert_eq(tree.total_cost(), 19)


func test_unlock_needs_points_and_prerequisites() -> void:
	assert_string_contains(tree.can_unlock(profile, "a"), "Needs 3 points")
	profile.pp = 20
	assert_string_contains(tree.can_unlock(profile, "b"), "Requires A")
	assert_false(tree.unlock(profile, "b"))
	assert_eq(profile.pp, 20, "a refused unlock costs nothing")
	assert_true(tree.unlock(profile, "a"))
	assert_eq(profile.pp, 17)
	assert_string_contains(tree.can_unlock(profile, "a"), "Already unlocked")
	assert_eq(tree.can_unlock(profile, "b"), "")
	assert_string_contains(tree.can_unlock(profile, "zzz"), "Unknown")


func test_respec_refunds_everything() -> void:
	profile.pp = 20
	tree.unlock(profile, "a")
	tree.unlock(profile, "b")
	assert_eq(profile.pp, 11)
	assert_eq(tree.respec(profile), 9)
	assert_eq(profile.pp, 20)
	assert_true(profile.unlocked.is_empty())


func test_bonuses_combine_and_cap() -> void:
	var b := tree.bonuses(["a", "b", "c"] as Array[String])
	assert_eq(Bonuses.nested(b, "potential", "logic"), 15.0, "capped at +15")
	assert_almost_eq(Bonuses.nested(b, "xp_bonus", "study"), 0.2, 0.0001, "capped at +20%")
	assert_almost_eq(Bonuses.number(b, "tax_cut"), 0.02, 0.0001)
	assert_eq(Bonuses.whole(b, "trust_fund"), 100000, "capped")
	assert_true(Bonuses.flag(b, "prodigy"))
	assert_true(tree.bonuses([] as Array[String]).is_empty())


func test_xp_multiplier_sources() -> void:
	var b := Bonuses.combine([{"xp_bonus": {"study": 0.1, "all": 0.05}}] as Array[Dictionary])
	assert_almost_eq(Bonuses.xp_multiplier(b, "study"), 1.15, 0.0001)
	assert_almost_eq(Bonuses.xp_multiplier(b, "work"), 1.05, 0.0001)
	assert_almost_eq(Bonuses.xp_multiplier(b), 1.05, 0.0001)
	assert_eq(Bonuses.xp_multiplier({}, "study"), 1.0)


func test_validate_reports_problems() -> void:
	var data := {"tier_costs": [3, 6], "branches": [{"id": "x", "name": "X", "nodes": [
		{"id": "n1", "name": "N1", "tier": 1, "requires": [], "description": "d",
			"effects": {"potential": {"luck": 5}, "wings": 1}},
		{"id": "n1", "name": "Dup", "tier": 3, "requires": ["ghost"], "description": "d",
			"effects": {"tax_cut": -1}, "capstone": true},
		{"id": "n2", "name": "N2", "tier": 1, "requires": ["n1"], "description": "",
			"effects": {"prodigy": 1}, "capstone": true},
	]}]}
	var problems := " | ".join(SkillTree.validate(data))
	assert_string_contains(problems, "unknown name 'luck'")
	assert_string_contains(problems, "unknown effect 'wings'")
	assert_string_contains(problems, "duplicate id")
	assert_string_contains(problems, "tier must be 1–2")
	assert_string_contains(problems, "tax_cut must be a positive number")
	assert_string_contains(problems, "prodigy must be true or false")
	assert_string_contains(problems, "missing description")
	assert_string_contains(problems, "at most one capstone")
	assert_string_contains(problems, "unknown requirement 'ghost'")
	assert_string_contains(problems, "must be a lower tier")


func test_real_data_is_valid() -> void:
	assert_eq(SkillTree.validate(DataLoader.load_dict("res://data/skill_tree.json")),
			[] as Array[String])
