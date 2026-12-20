extends GutTest
## Dating chat: data, personality, interest math and how a played date applies.

var dating: Dating
var people: People
var state: GameState


func before_all() -> void:
	dating = Dating.new()
	dating.load_file("res://data/dating.json")
	people = People.new()
	people.load_names("res://data/names.json")


func before_each() -> void:
	state = GameState.new_life(11, 2000)
	state.player.age = 25
	state.dating_data = dating


func test_dates_respect_age_lines() -> void:
	assert_eq(Activities.date_ages(16), Vector2i(16, 17))
	assert_eq(Activities.date_ages(17), Vector2i(16, 17))
	assert_eq(Activities.date_ages(18), Vector2i(18, 26))
	assert_eq(Activities.date_ages(40), Vector2i(27, 48))
	for player_age: int in [16, 17, 18, 19, 25, 60]:
		state.player.age = player_age
		var span := Activities.date_ages(player_age)
		for i in 30:
			var date := Activities.make_date(state, people, "male")
			assert_between(date.age, span.x, span.y, "date for a %d-year-old" % player_age)


func test_data_is_valid() -> void:
	assert_eq(Dating.validate(DataLoader.load_dict("res://data/dating.json")),
			[] as Array[String])
	assert_true(dating.is_ready())


func test_validate_reports_bad_data() -> void:
	var problems := " ".join(Dating.validate({"personalities": [
		{"id": "x", "attrs": ["magic"], "loves": "funny", "likes": "funny", "hates": "nope"},
	], "prompts": [{"text": "Hi?", "lines": {"funny": "Hello."}}, {"lines": {}}]}))
	for needle: String in ["unknown attribute", "missing tell", "different style",
			"need at least", "no line for style 'bold'", "prompt 1: missing text",
			"no reactions"]:
		assert_string_contains(problems, needle)


func test_personality_follows_best_attribute() -> void:
	var person := LifeCharacter.new()
	for attr in LifeConst.ATTRIBUTES:
		person.set_attr(attr, 20)
	person.set_attr("logic", 80)
	assert_eq(dating.personality_for(person)["id"], "bookworm")
	person.set_attr("agility", 90)
	assert_eq(dating.personality_for(person)["id"], "jock")
	var jock := dating.personality_for(person)
	assert_eq(Dating.feeling(jock, "bold"), "loves")
	assert_eq(Dating.feeling(jock, "weird"), "hates")
	assert_eq(Dating.feeling(jock, "sweet"), "neutral")


func test_charisma_reveals_tell_and_meter() -> void:
	var person := people.make(state, "female", 25)
	state.player.set_attr("charisma", 10)
	var plain := dating.build(state, person)
	assert_eq(plain["tell"], "")
	assert_false(plain["show_interest"])
	state.player.set_attr("charisma", 80)
	var smooth := dating.build(state, person)
	assert_ne(smooth["tell"], "")
	assert_true(smooth["show_interest"])
	var rounds: Array = smooth["rounds"]
	assert_eq(rounds.size(), Dating.ROUNDS)
	for r: Dictionary in rounds:
		var styles := (r["lines"] as Array).map(func(l: Dictionary) -> String: return l["style"])
		assert_eq(styles.size(), Dating.LINES_PER_ROUND)
		for style: String in styles:
			assert_eq(styles.count(style), 1, "distinct")
		var prompt: Dictionary = dating.prompts.filter(func(p: Dictionary) -> bool:
			return p["text"] == r["prompt"])[0]
		for line: Dictionary in r["lines"]:
			assert_eq(line["text"], prompt["lines"][line["style"]], "reply answers its prompt")


func test_interest_after_picks() -> void:
	var date := {
		"interest": 40,
		"personality": {"loves": "bold", "likes": "funny", "hates": "weird"},
		"rounds": [
			{"lines": [{"style": "bold"}, {"style": "weird"}]},
			{"lines": [{"style": "funny"}, {"style": "sweet"}]},
		],
	}
	assert_eq(Dating.interest_after(date, [0, 0]), 75)
	assert_eq(Dating.interest_after(date, [1, 1]), 20)
	assert_eq(Dating.interest_after(date, [9]), 40, "bad picks are ignored")


func test_played_date_success_and_failure() -> void:
	state.player.set_attr("charisma", 50)
	var data := Minigames.setup(state, "minigame:date:male", people)
	assert_eq(data["kind"], "date")
	var person: LifeCharacter = data["person"]
	assert_eq(person.gender, "male")
	assert_string_contains(String(data["title"]), person.first_name)
	var best: Array[int] = []
	var worst: Array[int] = []
	for r: Dictionary in data["rounds"]:
		var shifts := (r["lines"] as Array).map(func(l: Dictionary) -> int: return l["shift"])
		best.append(shifts.find(shifts.max()))
		worst.append(shifts.find(shifts.min()))
	var careers := Careers.new()
	if Dating.interest_after(data, worst) < Dating.SUCCESS:
		var text := Minigames.finish(state, careers, "minigame:date:male", data, {"picks": worst})
		assert_string_contains(text, "nice meeting me")
		assert_true(state.living(["partner"]).is_empty())
	if Dating.interest_after(data, best) >= Dating.SUCCESS:
		Minigames.finish(state, careers, "minigame:date:male", data, {"picks": best})
		assert_eq(state.living(["partner"])[0].person, person)


func test_leaving_a_date_early_ends_it_alone() -> void:
	state.player.set_attr("charisma", 100)
	state.player.set_stat("happiness", 50)
	var data := Minigames.setup(state, "minigame:date:male", people)
	data["interest"] = 100
	var text := Minigames.finish(state, Careers.new(), "minigame:date:male", data, {"cancel": true})
	assert_string_contains(text, (data["person"] as LifeCharacter).first_name)
	assert_true(state.living(["partner"]).is_empty())
	assert_lt(state.player.get_stat("happiness"), 50)


func test_date_options_offer_the_chat() -> void:
	var ids := Activities.options(state, "date").map(func(o: Dictionary) -> String:
		return o["id"])
	assert_eq(ids, ["date_male", "date_female", "minigame:date:male", "minigame:date:female"])
	state.dating_data = null
	assert_eq(Activities.options(state, "date").size(), 2)
