class_name Courses
extends RefCounted
## The degrees I can apply for, with what they cost, train and lead to. Used by Work.options();
## the course sheets (CourseSheets) show them.

## Major groups (majors.json "group") in the order the list shows them.
const GROUPS := {
	"sciences": "Sciences",
	"people": "People and business",
	"arts": "Arts",
}


## Every bachelor's degree, by group: [{"id": option id, "label", "course": major id, "name",
## "group" (its name), "degree", "years", "trains", "fee", "full_fee" (before a scholarship),
## "jobs": [{"name", "salary"}] best paid first, "leads": jobs only some degrees open}].
static func majors(state: GameState, careers: Careers) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for group: String in GROUPS.keys() + [""]:
		for major in careers.majors:
			var its_group := String(major.get("group", ""))
			if (its_group if GROUPS.has(its_group) else "") != group:
				continue
			var id := String(major["id"])
			var base := int(major.get("tuition", 0))
			var course := _course("uni:" + id, careers.major_name(id),
					Study.bachelor_fee(state, base), major)
			course["group"] = TextFormat.line(String(GROUPS[group])) if GROUPS.has(group) else ""
			course["degree"] = Work.degree_name("bachelor")
			course["years"] = EducationSystem.degree_years(state, EducationSystem.BACHELOR_YEARS)
			course["full_fee"] = EducationSystem.tuition(state, base)
			_add_jobs(course, state, careers, "bachelor", id)
			out.append(course)
	return out


## The same for grad programs (see Work's open programs).
static func programs(state: GameState, careers: Careers,
		open: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for program in open:
		var id := String(program["id"])
		var fee := EducationSystem.tuition(state, int(program.get("tuition", 0)))
		var course := _course("grad:" + id, careers.program_name(id), fee, program)
		course["group"] = ""
		course["degree"] = Work.degree_name(String(program.get("degree", "")))
		course["years"] = EducationSystem.degree_years(state, int(program.get("years", 3)))
		course["full_fee"] = fee
		_add_jobs(course, state, careers, String(program.get("degree", "")), "")
		out.append(course)
	return out


static func fee_text(fee: int) -> String:
	return TextFormat.money(fee) if fee > 0 else TextFormat.line("Free")


static func _course(option_id: String, name: String, fee: int, def: Dictionary) -> Dictionary:
	var trains := PackedStringArray()
	var attrs: Array = def.get("attrs", [])
	for attr: Variant in attrs:
		trains.append(Attributes.display_name(String(attr)))
	var trained := ", ".join(trains)
	if trains.size() == 2:
		trained = TextFormat.line("%s and %s") % [trains[0], trains[1]]
	return {
		"id": option_id,
		"label": TextFormat.line("%s · %s/yr") % [name, TextFormat.money(fee)],
		"course": String(def["id"]),
		"name": name,
		"trains": trained,
		"fee": fee,
	}


static func _add_jobs(course: Dictionary, state: GameState, careers: Careers, degree: String,
		major: String) -> void:
	var jobs: Array[Dictionary] = []
	var leads := 0
	for career in careers.careers:
		var needs: Dictionary = career.get("requires", {})
		var wanted: Array = needs.get("majors", [])
		if String(needs.get("education", "none")) != degree \
				or not (wanted.is_empty() or major in wanted):
			continue
		var own := not wanted.is_empty()
		leads += int(own)
		jobs.append({
			"name": careers.career_name(String(career["id"])),
			"salary": Careers.local_salary(state, career, 1, Careers.player_fit(state, career)),
			"own": own,
		})
	jobs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["salary"] > b["salary"])
	course["jobs"] = jobs
	# "Software Engineer and 1 more"; jobs open to any degree only count when there's nothing else.
	var shown := jobs.filter(func(job: Dictionary) -> bool: return job["own"] or leads == 0)
	course["leads"] = "" if shown.is_empty() else String(shown[0]["name"]) if shown.size() == 1 \
			else TextFormat.line("%s and %d more") % [shown[0]["name"], shown.size() - 1]
