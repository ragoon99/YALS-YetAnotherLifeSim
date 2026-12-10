class_name Quiz
extends RefCounted
## Exam quiz minigame: multiple-choice questions from quiz.json plus one generated arithmetic
## question. Smarts give hints (each removes a wrong answer). The UI plays it and reports the
## score; Minigames applies it.
##
## Question data: {"q", "answers": [correct, wrong, wrong, wrong], "min_age"?}.

const QUESTIONS := 5
const ANSWERS := 4
const SMARTS_PER_HINT := 30

var questions: Array[Dictionary] = []


## A missing or malformed file leaves the list empty (DataLoader reports the error).
func load_file(path: String) -> void:
	set_data(DataLoader.load_dict(path))


func set_data(data: Dictionary) -> void:
	questions.clear()
	var list: Array = data.get("questions", [])
	for q: Dictionary in list:
		questions.append(q)


static func hints_for(state: GameState) -> int:
	return state.player.get_stat("smarts") / SMARTS_PER_HINT


## {"questions": [{"q", "answers": [4 Strings], "correct": int}], "hints": int}, shuffled
## with the life's RNG. The last question is arithmetic, harder with age.
func build(state: GameState, count: int = QUESTIONS) -> Dictionary:
	var rng := state.rng
	var age := state.player.age
	var pool := questions.filter(func(q: Dictionary) -> bool:
		return age >= int(q.get("min_age", 0)))
	var picked: Array[Dictionary] = []
	while picked.size() < count - 1 and not pool.is_empty():
		var q: Dictionary = pool.pop_at(rng.randi_range(0, pool.size() - 1))
		var answers: Array = q["answers"]
		picked.append(_shuffled(rng, String(q["q"]), answers))
	picked.append(arithmetic(rng, age))
	return {"questions": picked, "hints": hints_for(state)}


## A generated sum or product with three close wrong answers.
static func arithmetic(rng: LifeRng, age: int) -> Dictionary:
	var top := 10 if age < 10 else (20 if age < 14 else 40)
	var a := rng.randi_range(2, top)
	var b := rng.randi_range(2, top)
	var multiply := age >= 9 and rng.chance(0.5)
	var right := a * b if multiply else a + b
	var text := TextFormat.line("What is %d × %d?") if multiply \
			else TextFormat.line("What is %d + %d?")
	var answers: Array = [str(right)]
	var offsets := [-10, -2, -1, 1, 2, 10]
	while answers.size() < ANSWERS:
		var wrong := str(right + int(rng.pick(offsets)))
		if wrong not in answers:
			answers.append(wrong)
	return _shuffled(rng, text % [a, b], answers)


## Correct answers among picks (one index per question; -1 = no answer).
static func score(quiz: Dictionary, picks: Array) -> int:
	var list: Array = quiz["questions"]
	var total := 0
	for i in mini(list.size(), picks.size()):
		total += int(int(picks[i]) == int(list[i]["correct"]))
	return total


## Wrong answer indexes a hint may remove for one question (the UI hides one per hint).
static func wrong_answers(question: Dictionary) -> Array[int]:
	var out: Array[int] = []
	for i in (question["answers"] as Array).size():
		if i != int(question["correct"]):
			out.append(i)
	return out


## Problems in quiz.json data, for the content linter.
static func validate(data: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	var list: Array = data.get("questions", [])
	if list.size() < QUESTIONS * 4:
		problems.append("need at least %d questions" % (QUESTIONS * 4))
	var seen := {}
	for q: Dictionary in list:
		var text := String(q.get("q", ""))
		if text.is_empty() or seen.has(text):
			problems.append("missing or duplicate question '%s'" % text)
		seen[text] = true
		var answers: Array = q.get("answers", [])
		if answers.size() != ANSWERS:
			problems.append("'%s': needs %d answers (correct first)" % [text, ANSWERS])
		var unique := {}
		for a: Variant in answers:
			unique[String(a)] = true
		if unique.size() != answers.size():
			problems.append("'%s': duplicate answers" % text)
	return problems


static func _shuffled(rng: LifeRng, text: String, answers: Array) -> Dictionary:
	var order: Array[int] = []
	for i in answers.size():
		order.insert(rng.randi_range(0, order.size()), i)
	var shown: Array[String] = []
	var correct := 0
	for i in order.size():
		shown.append(TextFormat.line(String(answers[order[i]])))
		if order[i] == 0:
			correct = i
	return {"q": TextFormat.line(text), "answers": shown, "correct": correct}
