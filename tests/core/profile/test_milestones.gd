extends GutTest
## Milestones: paid once per account, ranks in order, hidden names, check moments, validation.

var milestones: Milestones
var profile: Profile
var state: GameState


func before_each() -> void:
	milestones = Milestones.new()
	milestones.add({"id": "rich", "name": "Rich", "tier": "silver", "reward": 4, "check": "year",
		"when": "money >= 1000", "description": "d"})
	milestones.add({"id": "young_rich", "name": "Young Rich", "tier": "bronze", "reward": 2,
		"check": "year", "when": "money >= 1000 and age < 30", "description": "d"})
	milestones.add({"id": "old", "name": "???", "hidden": true, "reveal_name": "Old Timer",
		"hint": "Patience.", "tier": "gold", "reward": 10, "check": "death", "when": "age >= 90",
		"description": "d"})
	milestones.add({"id": "mogul", "name": "Mogul", "check": "year", "description": "d", "ranks": [
		{"tier": "bronze", "reward": 1, "when": "money >= 10"},
		{"tier": "silver", "reward": 3, "when": "money >= 100"},
		{"tier": "gold", "reward": 8, "when": "money >= 1000"},
	]})
	milestones.add({"id": "veteran", "name": "Veteran", "tier": "bronze", "reward": 2,
		"check": "death", "when": "lives_played() >= 2", "description": "d"})
	profile = Profile.new()
	state = GameState.new_life(1, 2000)
	state.player.age = 20


func test_nothing_earned_when_conditions_fail() -> void:
	assert_true(milestones.check(state, profile, "year").is_empty())
	assert_eq(profile.pp, 0)


func test_milestone_pays_once_per_account() -> void:
	state.player.money = 5000
	var earned := milestones.check(state, profile, "year")
	var ids: Array = earned.map(func(m: Dictionary) -> String: return m["id"])
	assert_has(ids, "rich")
	assert_has(ids, "young_rich")
	assert_eq(profile.rank_of("rich"), 1)
	var pp := profile.pp
	assert_true(milestones.check(state, profile, "year").is_empty(), "already earned")
	var next_life := GameState.new_life(2, 2000)
	next_life.player.money = 5000
	assert_true(milestones.check(next_life, profile, "year").is_empty(), "once per account")
	assert_eq(profile.pp, pp)


func test_deadline_in_condition() -> void:
	state.player.age = 30
	state.player.money = 5000
	var ids: Array = milestones.check(state, profile, "year").map(
			func(m: Dictionary) -> String: return m["id"])
	assert_has(ids, "rich")
	assert_does_not_have(ids, "young_rich")


func test_reaching_a_high_rank_earns_lower_ranks_in_order() -> void:
	state.player.money = 50
	var first := milestones.check(state, profile, "year")
	assert_eq(first.size(), 1)
	assert_eq(first[0]["name"], "Mogul I")
	state.player.money = 1000
	var mogul := milestones.check(state, profile, "year").filter(
			func(m: Dictionary) -> bool: return m["id"] == "mogul")
	assert_eq(mogul.map(func(m: Dictionary) -> int: return m["rank"]), [2, 3])
	assert_eq(mogul.map(func(m: Dictionary) -> String: return m["name"]), ["Mogul II", "Mogul III"])
	assert_eq(profile.rank_of("mogul"), 3)
	# rich (4) + young_rich (2) + mogul 1 + 3 + 8
	assert_eq(profile.pp, 18)


func test_death_milestones_only_checked_at_death() -> void:
	state.player.age = 95
	assert_true(milestones.check(state, profile, "year").is_empty())
	var earned := milestones.check(state, profile, "death")
	assert_eq(earned.size(), 1)
	assert_eq(earned[0]["id"], "old")


func test_hidden_milestone_reveals_when_earned() -> void:
	var def := milestones.get_def("old")
	assert_eq(milestones.display_name(def, profile), "???")
	assert_eq(milestones.display_description(def, profile), "Patience.")
	state.player.age = 95
	var earned := milestones.check(state, profile, "death")
	assert_eq(earned[0]["name"], "Old Timer")
	assert_eq(milestones.display_name(def, profile), "Old Timer")
	assert_eq(milestones.display_description(def, profile), "d")


func test_lives_played_comes_from_profile() -> void:
	profile.lives_played = 1
	assert_true(milestones.check(state, profile, "death").is_empty())
	profile.lives_played = 2
	assert_eq(milestones.check(state, profile, "death")[0]["id"], "veteran")


func test_earned_milestones_are_logged_and_kept_with_the_life() -> void:
	milestones.currency_short = "XP"
	state.player.money = 5000
	var earned := milestones.check(state, profile, "year")
	assert_eq(state.milestones_this_life.size(), earned.size())
	var texts: Array = state.life_log.map(func(e: Dictionary) -> String: return e["text"])
	assert_has(texts, "Milestone: Rich (+4 XP)")


func test_validate_reports_problems() -> void:
	var data := {"milestones": [
		{"id": "a", "name": "A", "description": "d", "tier": "bronze", "reward": 5, "check": "year",
			"when": "age > 1"},
		{"id": "a", "name": "B", "description": "d", "tier": "mythic", "reward": 1, "check": "week",
			"when": "nonsense("},
		{"id": "h", "name": "???", "description": "d", "hidden": true, "tier": "gold", "reward": 9,
			"check": "death", "when": "age > 1"},
		{"id": "r", "name": "R", "description": "d", "check": "year", "tier": "gold",
			"ranks": [{"tier": "bronze", "reward": 1, "when": "age > 1"}]},
	]}
	var problems := " | ".join(Milestones.validate(data))
	assert_string_contains(problems, "bronze reward must be 1–2")
	assert_string_contains(problems, "duplicate id")
	assert_string_contains(problems, "tier must be one of")
	assert_string_contains(problems, "check must be one of")
	assert_string_contains(problems, "when 'nonsense('")
	assert_string_contains(problems, "hidden milestones need hint")
	assert_string_contains(problems, "ranks needs 2–5 entries")
	assert_string_contains(problems, "'tier' belongs inside ranks")


func test_real_data_is_valid() -> void:
	assert_eq(Milestones.validate(DataLoader.load_dict("res://data/milestones.json")),
			[] as Array[String])
