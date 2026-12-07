extends GutTest

var state: GameState


func before_each() -> void:
	state = GameState.new()
	state.player.age = 16
	state.player.money = 500
	state.player.set_attr("charisma", 70)
	state.player.flags["in_school"] = true
	state.player.traits.append("nerd")


func test_empty_condition_is_true() -> void:
	assert_true(Conditions.evaluate("", state))


func test_variables_and_functions() -> void:
	assert_true(Conditions.evaluate("age >= 13 and age <= 17", state))
	assert_true(Conditions.evaluate("has_flag('in_school') and attr('charisma') > 60", state))
	assert_true(Conditions.evaluate("has_trait('nerd') and money == 500", state))
	assert_false(Conditions.evaluate("not has_flag('in_school')", state))
	assert_true(Conditions.evaluate("age > 20 || stat('health') == 50", state))


func test_seen_events() -> void:
	assert_false(Conditions.evaluate("seen('x')", state))
	state.seen_events["x"] = 1
	assert_true(Conditions.evaluate("seen('x')", state))


func test_validate_reports_problems() -> void:
	assert_eq(Conditions.validate("age >= 3 and has_flag('a')"), "")
	assert_ne(Conditions.validate("age >= "), "", "syntax error")
	assert_ne(Conditions.validate("no_such_func(1)"), "", "unknown function")
	assert_ne(Conditions.validate("age + 1"), "", "not a bool")


func test_bad_condition_evaluates_false() -> void:
	assert_false(Conditions.evaluate("age >=", state))
	assert_push_error("cannot parse")
