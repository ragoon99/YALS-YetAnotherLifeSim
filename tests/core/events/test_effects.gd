extends GutTest

var state: GameState


func before_each() -> void:
	state = GameState.new()
	state.player.first_name = "Kai"


func test_apply_basic_effects() -> void:
	Effects.apply_all(state, [
		{"stat": "happiness", "add": 10},
		{"attr": "logic", "add": 5},
		{"money": 250},
		{"flag": "broke_arm"},
		{"trait": "hothead"},
		{"trait": "hothead"},
		{"log": "{first_name} did a thing."},
	])
	var p := state.player
	assert_eq(p.get_stat("happiness"), 60)
	assert_eq(p.get_attr("logic"), 15)
	assert_eq(p.money, 250)
	assert_true(p.has_flag("broke_arm"))
	assert_eq(p.traits, ["hothead"] as Array[String])
	assert_eq(state.life_log[-1]["text"], "Kai did a thing.")


func test_unflag_and_die() -> void:
	state.player.flags["x"] = true
	Effects.apply_all(state, [{"unflag": "x"}, {"die": "a piano"}])
	assert_false(state.player.has_flag("x"))
	assert_false(state.player.alive)
	assert_eq(state.player.flags["death_cause"], "a piano")


func test_validate() -> void:
	assert_eq(Effects.validate({"stat": "health", "add": 1}), "")
	assert_eq(Effects.validate({"xp": "logic", "amount": 2}), "")
	assert_ne(Effects.validate({"stat": "wisdom", "add": 1}), "")
	assert_ne(Effects.validate({"attr": "luck", "add": 1}), "")
	assert_ne(Effects.validate({"xp": "logic", "amount": -1}), "")
	assert_ne(Effects.validate({"teleport": true}), "")
