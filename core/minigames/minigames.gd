class_name Minigames
extends RefCounted
## Optional minigames offered next to normal options. Their option ids look like
## "minigame:<kind>:<context>"; the UI asks setup() for what to show, plays the game, then
## finish() applies the result and returns the text for the feed.
## Every minigame option sits next to a normal option that rolls instead ("Just roll").

const PREFIX := "minigame:"
## Exam quiz: grade change per correct answer, around a middle score of 2.
const QUIZ_GRADES_PER_POINT := 3
const QUIZ_GRADES_PIVOT := 2
## Entrance exam: acceptance chance change per correct answer above/below the pivot.
const ENTRANCE_PER_POINT := 0.05


static func is_minigame(option_id: String) -> bool:
	return option_id.begins_with(PREFIX)


## "quiz" for "minigame:quiz:study".
static func kind_of(option_id: String) -> String:
	return option_id.trim_prefix(PREFIX).get_slice(":", 0)


static func context_of(option_id: String) -> String:
	var rest := option_id.trim_prefix(PREFIX)
	return rest.substr(rest.find(":") + 1) if ":" in rest else ""


## What the minigame screen needs to start: {"kind", "title", ...kind-specific data}.
static func setup(state: GameState, option_id: String) -> Dictionary:
	match kind_of(option_id):
		"quiz":
			var questions := state.quiz_data if state.quiz_data != null else Quiz.new()
			var quiz := questions.build(state)
			quiz["kind"] = "quiz"
			quiz["title"] = TextFormat.line("Entrance exam") \
					if context_of(option_id) == "entrance" else TextFormat.line("Practice exam")
			return quiz
	push_error("Minigames: unknown minigame " + option_id)
	return {}


## Applies a finished minigame. result is what the screen reported (e.g. {"score": 4}).
## Returns the text for the feed.
static func finish(state: GameState, careers: Careers, option_id: String,
		result: Dictionary) -> String:
	match kind_of(option_id):
		"quiz":
			var score := clampi(int(result.get("score", 0)), 0, Quiz.QUESTIONS)
			if context_of(option_id) == "entrance":
				return _entrance(state, score)
			return _practice_exam(state, careers, score)
	push_error("Minigames: unknown minigame " + option_id)
	return ""


## Acceptance chance change from this year's entrance exam (0 without one).
static func entrance_bonus(state: GameState) -> float:
	for a in state.applications:
		if a.begins_with("exam:"):
			return (int(a.trim_prefix("exam:")) - QUIZ_GRADES_PIVOT) * ENTRANCE_PER_POINT
	return 0.0


static func took_entrance_exam(state: GameState) -> bool:
	return state.applications.any(func(a: String) -> bool: return a.begins_with("exam:"))


static func _practice_exam(state: GameState, careers: Careers, score: int) -> String:
	var e := state.education
	e.studied_this_year = true
	for attr: String in EducationSystem.study_attrs(careers, e):
		Attributes.add_xp(state.player, attr,
				Work.STUDY_XP * Bonuses.xp_multiplier(state.bonuses, "study"))
	e.grades = clampi(e.grades + (score - QUIZ_GRADES_PIVOT) * QUIZ_GRADES_PER_POINT, 0, 100)
	if score >= Quiz.QUESTIONS:
		return TextFormat.line("I aced the practice exam, %d out of %d. Teachers fear me now.") \
				% [score, Quiz.QUESTIONS]
	if score <= 1:
		return TextFormat.line("I got %d out of %d on the practice exam. Back to the books.") \
				% [score, Quiz.QUESTIONS]
	return TextFormat.line("I got %d out of %d on the practice exam. Not bad, not great.") \
			% [score, Quiz.QUESTIONS]


static func _entrance(state: GameState, score: int) -> String:
	state.applications.append("exam:%d" % score)
	var bonus := roundi(entrance_bonus(state) * 100)
	return TextFormat.line("I scored %d out of %d on the entrance exam (%+d%% to get in).") \
			% [score, Quiz.QUESTIONS, bonus]
