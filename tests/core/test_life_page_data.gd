extends GutTest
## Data behind the Life page: how a year went, choice hints and automatic events.


func test_year_score_compares_birthdays() -> void:
	var state := _state()
	state.year_marks.assign([200, 206, 206, 190])
	state.player.age = 3
	assert_gt(state.year_score(0), 2, "good year")
	assert_eq(state.year_score(1), 0, "quiet year")
	assert_lt(state.year_score(2), -2, "hard year")


func test_year_marks_survive_saving_and_old_saves_have_none() -> void:
	var state := _state()
	state.mark_year()
	var saved := state.to_dict()
	assert_eq(GameState.from_dict(saved).year_marks, state.year_marks)
	saved.erase("year_marks")
	assert_eq(GameState.from_dict(saved).year_score(0), 0, "unknown years are quiet")


func test_choice_hint_names_the_check_and_the_cost() -> void:
	var state := _state()
	state.player.set_attr("logic", 90)
	var hint := EventEngine.choice_hint(state, {"check": {"attr": "logic", "dc": 30}})
	assert_eq(hint["mood"], "good")
	assert_string_contains(String(hint["text"]), "Logic check")
	assert_eq(hint["short"], "Logic · likely")
	state.player.set_attr("logic", 5)
	assert_eq(EventEngine.choice_hint(state, {"check": {"attr": "logic", "dc": 80}})["mood"], "bad")
	assert_eq(EventEngine.choice_hint(state, {"chance": 0.5})["mood"], "risky")
	assert_eq(EventEngine.choice_hint(state, {"chance": 0.5})["short"], "Chance · 50/50")
	assert_eq(EventEngine.choice_hint(state, {"chance": 0.7})["short"], "Chance · probably")
	assert_eq(EventEngine.choice_hint(state, {"chance": 0.3})["short"], "Chance · unlikely")
	var paid := EventEngine.choice_hint(state, {"label": "Buy it", "effects": [{"money": -50}]})
	assert_string_contains(String(paid["text"]), "Costs")
	assert_true(EventEngine.choice_hint(state, {"label": "Shrug"}).is_empty())


func test_portrait_grows_up_with_the_same_colours() -> void:
	var girl := LifeCharacter.new()
	girl.id = 7
	girl.first_name = "Luana"
	girl.gender = "female"
	var looks: Array[Dictionary] = []
	for age: int in [2, 8, 30]:
		girl.age = age
		looks.append(Portrait.look(girl))
	assert_eq(looks.map(func(l: Dictionary) -> String: return l["face"]), ["baby", "child", "grown"])
	assert_eq(looks[0]["style"], "short")
	assert_eq(looks[1]["style"], "pigtails")
	for l in looks:
		assert_eq(l["hair"], looks[2]["hair"])
		assert_eq(l["coat"], looks[2]["coat"])


func _state() -> GameState:
	var state := GameState.new()
	state.player = LifeCharacter.new()
	for key in LifeConst.BASIC_STATS:
		state.player.set_stat(key, 50)
	return state
