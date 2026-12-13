extends GutTest
## Exam quiz: data, building, scoring, and how practice and entrance exams apply.

var quiz: Quiz
var careers: Careers
var state: GameState


func before_all() -> void:
	quiz = Quiz.new()
	quiz.load_file("res://data/quiz.json")
	careers = Careers.new()
	careers.load_files("res://data/careers.json", "res://data/majors.json")


func before_each() -> void:
	state = GameState.new_life(7, 2000)
	state.player.age = 12
	state.quiz_data = quiz


func test_data_is_valid() -> void:
	assert_eq(Quiz.validate(DataLoader.load_dict("res://data/quiz.json")), [] as Array[String])
	assert_gte(quiz.questions.size(), 60)


func test_validate_reports_bad_data() -> void:
	var problems := " ".join(Quiz.validate({"questions": [
		{"q": "A?", "answers": ["1", "2", "3"]},
		{"q": "A?", "answers": ["1", "1", "2", "3"]},
	]}))
	for needle: String in ["need at least", "needs 4 answers", "duplicate question",
			"duplicate answers"]:
		assert_string_contains(problems, needle)


func test_build_is_deterministic_and_age_gated() -> void:
	state.player.age = 7
	state.player.set_stat("smarts", 65)
	var built := quiz.build(state)
	var list: Array = built["questions"]
	assert_eq(list.size(), Quiz.QUESTIONS)
	assert_eq(built["hints"], 2)
	var young := quiz.questions.filter(func(q: Dictionary) -> bool:
		return int(q.get("min_age", 0)) <= 7).map(func(q: Dictionary) -> String: return q["q"])
	for i in Quiz.QUESTIONS - 1:
		assert_has(young, list[i]["q"])
	var again := GameState.new_life(7, 2000)
	again.player.age = 7
	assert_eq(quiz.build(again)["questions"], list)


func test_arithmetic_has_one_right_answer() -> void:
	var rng := LifeRng.new(3)
	for i in 50:
		var q := Quiz.arithmetic(rng, 15)
		var answers: Array = q["answers"]
		var parts := String(q["q"]).split(" ")
		var a := int(parts[2])
		var b := int(parts[4].trim_suffix("?"))
		var right := a * b if parts[3] == "×" else a + b
		assert_eq(answers[q["correct"]], str(right))
		assert_eq(Quiz.wrong_answers(q).size(), 3)


func test_score_counts_correct_picks() -> void:
	var built := quiz.build(state)
	var list: Array = built["questions"]
	var picks := list.map(func(q: Dictionary) -> int: return q["correct"])
	assert_eq(Quiz.score(built, picks), Quiz.QUESTIONS)
	picks[0] = (int(picks[0]) + 1) % Quiz.ANSWERS
	picks[1] = -1
	assert_eq(Quiz.score(built, picks), Quiz.QUESTIONS - 2)


func test_option_ids() -> void:
	assert_true(Minigames.is_minigame("minigame:quiz:study"))
	assert_false(Minigames.is_minigame("study"))
	assert_eq(Minigames.kind_of("minigame:quiz:study"), "quiz")
	assert_eq(Minigames.context_of("minigame:quiz:entrance"), "entrance")
	var setup := Minigames.setup(state, "minigame:quiz:study")
	assert_eq(setup["kind"], "quiz")
	assert_eq((setup["questions"] as Array).size(), Quiz.QUESTIONS)


func test_practice_exam_moves_grades() -> void:
	state.education.stage = "secondary"
	state.education.grades = 50
	Minigames.finish(state, careers, "minigame:quiz:study", {}, {"score": 5})
	assert_eq(state.education.grades, 59)
	assert_true(state.education.studied_this_year)
	Minigames.finish(state, careers, "minigame:quiz:study", {}, {"score": 0})
	assert_eq(state.education.grades, 53)
	assert_true(Work.options(state, careers, "study").is_empty(), "one exam per year")


func test_entrance_exam_changes_university_odds() -> void:
	state.player.age = 18
	state.education.degrees.append("high_school")
	state.education.grades = 70
	var base := Work.university_chance(state)
	var ids := Work.options(state, careers, "university").map(
			func(o: Dictionary) -> String: return o["id"])
	assert_has(ids, "minigame:quiz:entrance")
	var text := Minigames.finish(state, careers, "minigame:quiz:entrance", {}, {"score": 5})
	assert_string_contains(text, "+15%")
	assert_almost_eq(Work.university_chance(state), base + 0.15, 0.001)
	ids = Work.options(state, careers, "university").map(
			func(o: Dictionary) -> String: return o["id"])
	assert_does_not_have(ids, "minigame:quiz:entrance")
	state.applications.clear()
	Minigames.finish(state, careers, "minigame:quiz:entrance", {}, {"score": 0})
	assert_almost_eq(Work.university_chance(state), base - 0.10, 0.001)
