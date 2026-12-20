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
## Pass the same dictionary back to finish().
static func setup(state: GameState, option_id: String, people: People = null) -> Dictionary:
	match kind_of(option_id):
		"date":
			return _date_setup(state, people, context_of(option_id))
		"heist":
			var crime := state.crimes.get_crime(context_of(option_id))
			var plan := state.heist_data.plan(state, crime)
			plan["kind"] = "heist"
			plan["title"] = TextFormat.line(String(crime.get("name", "")))
			return plan
		"escape":
			var yard := EscapeGrid.build(state)
			yard["kind"] = "escape"
			yard["title"] = TextFormat.line("Lights out")
			yard["status"] = state.legal.status()
			return yard
		"quiz":
			var questions := state.quiz_data if state.quiz_data != null else Quiz.new()
			var quiz := questions.build(state)
			quiz["kind"] = "quiz"
			quiz["title"] = TextFormat.line("Entrance exam") \
					if context_of(option_id) == "entrance" else TextFormat.line("Practice exam")
			return quiz
	push_error("Minigames: unknown minigame " + option_id)
	return {}


## Applies a finished minigame. data is setup()'s result; result is what the screen
## reported (e.g. {"score": 4}). Returns the text for the feed.
static func finish(state: GameState, careers: Careers, option_id: String, data: Dictionary,
		result: Dictionary) -> String:
	match kind_of(option_id):
		"date":
			return _date_finish(state, data, result)
		"heist":
			return _heist_finish(state, data, result)
		"escape":
			return _escape_finish(state, data, result.get("moves", []))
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


## Date chat: each line carries its hidden "feeling" and "reaction" so the screen can react.
static func _date_setup(state: GameState, people: People, gender: String) -> Dictionary:
	var dating := state.dating_data
	var person := Activities.make_date(state, people, gender)
	var data := dating.build(state, person)
	var rounds: Array = data["rounds"]
	for i in rounds.size():
		var options: Array = rounds[i]["lines"]
		for line: Dictionary in options:
			line["feeling"] = Dating.feeling(data["personality"], line["style"])
			line["shift"] = Dating.SHIFT[line["feeling"]]
			line["reaction"] = dating.reaction(line["feeling"], i)
	data["kind"] = "date"
	data["title"] = TextFormat.line("Date with %s, %d") % [person.first_name, person.age]
	data["success"] = Dating.SUCCESS
	return data


# {"cancel": true} means I left before the end: it counts as a date gone wrong.
static func _date_finish(state: GameState, data: Dictionary, result: Dictionary) -> String:
	var person: LifeCharacter = data["person"]
	if result.get("cancel", false):
		state.player.add_stat("happiness", -4)
		return TextFormat.line("I left my date with %s through the kitchen. The chef waved.") \
				% person.first_name
	var interest := Dating.interest_after(data, result.get("picks", []))
	Attributes.add_xp(state.player, "charisma", Bonuses.xp_multiplier(state.bonuses))
	if interest < Dating.SUCCESS:
		state.player.add_stat("happiness", -4)
		return TextFormat.line("%s said it was nice meeting me. It was not nice meeting me.") \
				% person.first_name
	return Activities.start_dating(state, person, (interest - Dating.SUCCESS) / 4)


## Pays for the plan, then rolls the crime once with its changes. {"cancel": true} or an
## incomplete or unaffordable plan calls it off.
static func _heist_finish(state: GameState, plan: Dictionary, result: Dictionary) -> String:
	var picks: Dictionary = result.get("picks", {})
	var summary := Heist.summarize(plan, picks)
	var p := state.player
	if result.get("cancel", false) or not summary["complete"] or summary["cost"] > p.money:
		return TextFormat.line("I called off the heist. Wisdom or cowardice, who's to say.")
	p.money -= int(summary["cost"])
	var text := state.crimes.commit(state, String(plan["crime"]), summary["mods"])
	if int(summary["cost"]) > 0:
		text = TextFormat.line("I spent %s getting ready.") % TextFormat.money(summary["cost"]) \
				+ " " + text
	return text


## Replays the moves; anything short of the gap counts as getting caught.
static func _escape_finish(state: GameState, yard: Dictionary, moves: Array) -> String:
	if not state.legal.in_prison() or "escape" in state.legal.used_this_year:
		push_error("Minigames: no escape possible now")
		return ""
	state.legal.used_this_year.append("escape")
	if EscapeGrid.play(yard, moves)["outcome"] == "escaped":
		return Prison.escaped(state)
	return Prison.caught_escaping(state)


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
