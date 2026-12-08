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


func in_school() -> bool:
	return not stage.is_empty()


func has_degree(id: String) -> bool:
	return id == "none" or id in degrees


func add_degree(id: String) -> void:
	if id not in degrees:
		degrees.append(id)


func to_dict() -> Dictionary:
	return {
		"stage": stage,
		"grades": grades,
		"major": major,
		"program": program,
		"years_in_stage": years_in_stage,
		"degrees": degrees.duplicate(),
		"studied_this_year": studied_this_year,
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
	return e
