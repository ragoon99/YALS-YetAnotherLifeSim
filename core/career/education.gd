class_name Education
extends RefCounted
## The player's schooling: current stage, grades and finished degrees.

## Stage order; "" means not in school.
const STAGES: Array[String] = ["", "primary", "secondary", "university", "grad_school"]
## Education requirement levels used by careers.json.
const LEVELS: Array[String] = ["none", "high_school", "bachelor", "law", "medical", "mba"]
const GRAD_DEGREES: Array[String] = ["law", "medical", "mba"]

var stage: String = ""
var grades: int = 50  # 0–100
var major: String = ""  # bachelor major id; kept after graduating
var program: String = ""  # grad program id while in grad school
var years_in_stage: int = 0
var degrees: Array[String] = []
var studied_this_year: bool = false
## What studying brought this year (see Study): the row's stamp and the grades it added.
var study_stamp: String = ""
var study_gain: int = 0
## Won with a perfect final exam: a bachelor's degree is half price.
var scholarship: bool = false
## The prize for that exam (the scholarship or cash) is won once a life, also when I repeat the year.
var exam_prize: bool = false
## School life (see School): club id, school title won ("class_president"), once-a-year
## actions, and the stage the current classmates and teacher belong to.
var club: String = ""
var title: String = ""
var cheated_this_year: bool = false
var ran_this_year: bool = false
var people_stage: String = ""


func in_school() -> bool:
	return not stage.is_empty()


func has_degree(id: String) -> bool:
	return id == "none" or id in degrees


func add_degree(id: String) -> void:
	if id not in degrees:
		degrees.append(id)


## A new school year: I can study again.
func forget_studying() -> void:
	studied_this_year = false
	study_stamp = ""
	study_gain = 0


func to_dict() -> Dictionary:
	return {
		"stage": stage,
		"grades": grades,
		"major": major,
		"program": program,
		"years_in_stage": years_in_stage,
		"degrees": degrees.duplicate(),
		"studied_this_year": studied_this_year,
		"study_stamp": study_stamp,
		"study_gain": study_gain,
		"scholarship": scholarship,
		"exam_prize": exam_prize,
		"club": club,
		"title": title,
		"cheated_this_year": cheated_this_year,
		"ran_this_year": ran_this_year,
		"people_stage": people_stage,
	}


static func from_dict(d: Dictionary) -> Education:
	var e := Education.new()
	e.stage = String(d.get("stage", ""))
	e.grades = int(d.get("grades", 50))
	e.major = String(d.get("major", ""))
	e.program = String(d.get("program", ""))
	e.years_in_stage = int(d.get("years_in_stage", 0))
	var saved_degrees: Array = d.get("degrees", [])
	for id: Variant in saved_degrees:
		e.degrees.append(String(id))
	e.studied_this_year = bool(d.get("studied_this_year", false))
	e.study_stamp = String(d.get("study_stamp", ""))
	e.study_gain = int(d.get("study_gain", 0))
	e.scholarship = bool(d.get("scholarship", false))
	e.exam_prize = bool(d.get("exam_prize", false))
	# School life fields were added without a save version bump.
	e.club = String(d.get("club", ""))
	e.title = String(d.get("title", ""))
	e.cheated_this_year = bool(d.get("cheated_this_year", false))
	e.ran_this_year = bool(d.get("ran_this_year", false))
	e.people_stage = String(d.get("people_stage", ""))
	return e
