class_name Job
extends RefCounted
## The player's current job. Levels are 1-based (1 = entry level).

var career_id: String = ""
var level: int = 1
var performance: int = 50  # 0–100
var years_in_level: int = 0
var salary: int = 0  # gross per year, including the fit bonus
var worked_hard_this_year: bool = false


func add_performance(delta: int) -> void:
	performance = clampi(performance + delta, 0, 100)


func to_dict() -> Dictionary:
	return {
		"career_id": career_id,
		"level": level,
		"performance": performance,
		"years_in_level": years_in_level,
		"salary": salary,
		"worked_hard_this_year": worked_hard_this_year,
	}


static func from_dict(d: Dictionary) -> Job:
	var j := Job.new()
	j.career_id = String(d.get("career_id", ""))
	j.level = int(d.get("level", 1))
	j.performance = int(d.get("performance", 50))
	j.years_in_level = int(d.get("years_in_level", 0))
	j.salary = int(d.get("salary", 0))
	j.worked_hard_this_year = bool(d.get("worked_hard_this_year", false))
	return j
