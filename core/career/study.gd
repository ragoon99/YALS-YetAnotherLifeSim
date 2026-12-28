class_name Study
extends RefCounted
## Studying harder, once a year: grades go up at once, and about one year in four brings a small
## surprise. The last year of a school can have a final exam instead, which ends in a report card
## and, for a perfect one in secondary school, a scholarship.

## What the study row's stamp remembers (Education.study_stamp). Exams are "exam:<right>".
const STUDIED := "studied"
const CLICKED := "clicked"
const BUDDY := "buddy"
const ASLEEP := "asleep"
const EXAM := "exam:"
const GRADES := 4
const CLICKED_GRADES := 8
## Chance of each surprise in a normal year.
const SURPRISES := {CLICKED: 0.10, BUDDY: 0.08, ASLEEP: 0.07}
const BUDDY_CLOSENESS := 5
const EXAM_QUESTIONS := 3
const EXAM_HINTS := 1
const PERFECT_CLOSENESS := 3
## Share of a bachelor's degree a scholarship pays.
const SCHOLARSHIP_SHARE := 0.5
## Cash (default country's prices) instead of a scholarship where university is free.
const GRANT := 1000
## Relatives younger than this don't comment on a report card.
const MIN_COMMENT_AGE := 8
const EXAM_OPTION := "minigame:quiz:final"
const BOOKS_OPTION := "books"
const TEACHER_LINES: Array[String] = [
	"Bold guesses. All of them.",
	"One right! The pen worked.",
	"Good work. Nearly great work.",
	"Flawless. I checked twice.",
]
const RELATIVE_LINES: Array[String] = [
	"You spelled your name right!",
	"That one was a very good one.",
	"I told the whole stairwell.",
	"This is going on the fridge!",
]
const EXAM_LOGS: Array[String] = [
	"I got 0 out of 3 on my final exam. My name was spelled right, though.",
	"I got 1 out of 3 on my final exam. It was a very good one.",
	"I got 2 out of 3 on my final exam. Nearly great work, they say.",
	"I got 3 out of 3 on my final exam. Teachers fear me now.",
]
const FINAL_PROMPTS := {
	"primary": "My last year of primary school. There is a final exam, and I own several pens.",
	"secondary": "My last year of secondary school. There is a final exam, and I own several pens.",
	"university": "My last year of university. There is a final exam, and I own several pens.",
	"grad_school": "My last year of grad school. There is a final exam, and I own several pens.",
}


## Whether this school year is the last of its stage (a repeated final year too).
static func is_final_year(state: GameState, careers: Careers) -> bool:
	var e := state.education
	match e.stage:
		"primary":
			return state.player.age + 1 >= EducationSystem.SECONDARY_AGE
		"secondary":
			return state.player.age + 1 >= EducationSystem.SECONDARY_END_AGE
		"university":
			return e.years_in_stage + 1 \
					>= EducationSystem.degree_years(state, EducationSystem.BACHELOR_YEARS)
		"grad_school":
			return e.years_in_stage + 1 \
					>= EducationSystem.degree_years(state,
							int(careers.get_program(e.program).get("years", 3)))
	return false


## For the School page's study row: {"stamp": what it says this year ("" before studying),
## "gain": grades it brought, "final": there is an exam to choose}.
static func row(state: GameState, careers: Careers) -> Dictionary:
	var e := state.education
	return {
		"stamp": _stamp_text(e) if e.studied_this_year else "",
		"gain": e.study_gain if e.studied_this_year else 0,
		"final": not e.studied_this_year and is_final_year(state, careers),
	}


## [{"id", "label", "hint", "mood"}]: one way to study in a normal year, the exam or the books in
## a final one, none once it's done.
static func options(state: GameState, careers: Careers) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if state.education.studied_this_year:
		return out
	if not is_final_year(state, careers):
		out.append({"id": "study", "label": TextFormat.line("Hit the books")})
		return out
	var hint := TextFormat.line("%d questions, up to +%d grades") \
			% [EXAM_QUESTIONS, _gain(state, EXAM_QUESTIONS * GRADES)]
	if _has_prize(state):
		hint += "\n" + (TextFormat.line("All 3 right: a cash prize") if _is_free(state)
				else TextFormat.line("All 3 right: half off university"))
	out.append({"id": EXAM_OPTION, "label": TextFormat.line("Take the final exam"),
			"hint": hint, "mood": "good"})
	out.append({"id": BOOKS_OPTION, "label": TextFormat.line("Just hit the books"),
			"hint": TextFormat.line("+%d grades, no exam") % _gain(state, GRADES), "mood": "plain"})
	return out


static func final_prompt(state: GameState) -> String:
	return TextFormat.line(String(FINAL_PROMPTS.get(state.education.stage, "")))


## A year of studying. surprises: something else may happen too (never in a final year).
## Returns the text for the life log, "" when I already studied this year.
static func hit_books(state: GameState, careers: Careers, surprises := true) -> String:
	if state.education.studied_this_year:
		return ""
	var stamp := STUDIED
	if surprises and not is_final_year(state, careers):
		stamp = _roll(state)
	_done(state, careers, stamp, CLICKED_GRADES if stamp == CLICKED else GRADES)
	match stamp:
		CLICKED:
			return TextFormat.line("Fractions finally made sense. We're still not friends.")
		BUDDY:
			var buddy: Relationship = state.rng.pick(state.living(["classmate"]))
			buddy.add_closeness(BUDDY_CLOSENESS)
			return TextFormat.line("%s studied with me. We covered two chapters and four pizzas.") \
					% buddy.person.first_name
		ASLEEP:
			return TextFormat.line("I fell asleep on the atlas. I now have Portugal on my cheek.")
	return TextFormat.line("I studied like my future depended on it. Apparently it does.")


## The report card for a number of right answers, changing nothing yet: {"score", "before",
## "after", "gain", "from" (who writes), "comment", "relative" (person id, -1 for none), "says"
## ("Mom says"), "words", "closeness", "scholarship": bool, "grant": cash instead, "prize"}.
static func report(state: GameState, score: int) -> Dictionary:
	var right := clampi(score, 0, EXAM_QUESTIONS)
	var perfect := right == EXAM_QUESTIONS
	var gain := _gain(state, maxi(1, right) * GRADES)
	var out := {
		"score": right,
		"before": state.education.grades,
		"after": state.education.grades + gain,
		"gain": gain,
		"from": TextFormat.line("The school writes"),
		"comment": TextFormat.line(TEACHER_LINES[right]),
		"relative": -1,
		"says": "",
		"words": "",
		"closeness": 0,
		"scholarship": false,
		"grant": 0,
		"prize": "",
	}
	var teacher := School.teacher_of(state)
	if teacher != null:
		out["from"] = TextFormat.line("%s writes") % School.teacher_name(teacher)
	var relative := _proud_relative(state)
	if relative != null:
		out["relative"] = relative.person.id
		out["says"] = TextFormat.line("%s says") % relative.title()
		out["words"] = TextFormat.line(RELATIVE_LINES[right])
		if perfect:
			out["closeness"] = mini(PERFECT_CLOSENESS, 100 - relative.closeness)
	if perfect and _has_prize(state):
		if _is_free(state):
			out["grant"] = Countries.scale_money(state, GRANT)
			out["prize"] = TextFormat.line("University is free here, so I get %s in cash") \
					% TextFormat.money(out["grant"])
		else:
			out["scholarship"] = true
			out["prize"] = TextFormat.line("Half off every year of a bachelor's degree")
	return out


## Applies a report(). Returns the text for the life log, "" when I already studied this year.
static func finish_exam(state: GameState, careers: Careers, card: Dictionary) -> String:
	var e := state.education
	if e.studied_this_year:
		return ""
	var score := int(card["score"])
	_done(state, careers, EXAM + str(score), int(card["gain"]))
	var relative := state.find_relation(int(card["relative"]))
	if relative != null:
		relative.add_closeness(int(card["closeness"]))
	var text := TextFormat.line(EXAM_LOGS[score])
	if bool(card["scholarship"]):
		e.scholarship = true
		e.exam_prize = true
		text += " " + TextFormat.line("I also won a scholarship: university is half price.")
	elif int(card["grant"]) > 0:
		state.player.money += int(card["grant"])
		e.exam_prize = true
		text += " " + TextFormat.line("I also won a %s scholarship.") \
				% TextFormat.money(card["grant"])
	return text


## A year of a bachelor's degree for me: tuition(), halved by a scholarship.
static func bachelor_fee(state: GameState, base: int) -> int:
	var fee := EducationSystem.tuition(state, base)
	return roundi(fee * (1.0 - SCHOLARSHIP_SHARE)) if state.education.scholarship else fee


static func _done(state: GameState, careers: Careers, stamp: String, grades: int) -> void:
	var e := state.education
	e.study_gain = _gain(state, grades)
	e.grades += e.study_gain
	e.study_stamp = stamp
	e.studied_this_year = true
	for attr: String in EducationSystem.study_attrs(careers, e):
		var xp := Work.STUDY_XP * Bonuses.xp_multiplier(state.bonuses, "study")
		Attributes.add_xp(state.player, attr, xp)


# What of a gain still fits under 100.
static func _gain(state: GameState, grades: int) -> int:
	return mini(grades, 100 - state.education.grades)


# Whether a perfect exam wins the scholarship or cash: in secondary school, once.
static func _has_prize(state: GameState) -> bool:
	return state.education.stage == "secondary" and not state.education.exam_prize


static func _is_free(state: GameState) -> bool:
	return EducationSystem.tuition(state, GRANT) == 0


# Which surprise this year brings; without classmates there is no study buddy.
static func _roll(state: GameState) -> String:
	var roll := state.rng.randf()
	for stamp: String in SURPRISES:
		roll -= float(SURPRISES[stamp])
		if roll < 0.0:
			if stamp == BUDDY and state.living(["classmate"]).is_empty():
				return ASLEEP
			return stamp
	return STUDIED


static func _stamp_text(e: Education) -> String:
	if e.study_stamp.begins_with(EXAM):
		return TextFormat.line("Exam %s/%d") % [e.study_stamp.trim_prefix(EXAM), EXAM_QUESTIONS]
	match e.study_stamp:
		CLICKED:
			return TextFormat.line("It clicked!")
		BUDDY:
			return TextFormat.line("Study buddy")
		ASLEEP:
			return TextFormat.line("Fell asleep")
	return TextFormat.line("Studied")


# My closest parent, or else the closest relative old enough to read a report card.
static func _proud_relative(state: GameState) -> Relationship:
	var parents: Array[String] = ["mother", "father"]
	for kinds: Array[String] in [parents, Relationship.FAMILY]:
		var best: Relationship = null
		for r in state.living(kinds):
			if r.person.age >= MIN_COMMENT_AGE and (best == null or r.closeness > best.closeness):
				best = r
		if best != null:
			return best
	return null
