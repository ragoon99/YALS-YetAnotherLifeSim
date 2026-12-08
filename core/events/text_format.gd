class_name TextFormat
extends RefCounted
## Translates source strings and fills placeholders.


## Fills {first_name}, {name}, {age}, {year}, and with a target: {target}, {target_title},
## {target_name}, {target_age}. With career data loaded: {job_title}, {career}, {major}
## ("" when not applicable) and {top_careers} (the 3 best-fit careers).
## With asset data loaded: {home} (home name) and {car} (best car name), "" when none.
## Asset names start lowercase there, since event text uses them mid-sentence ("the {car}").
static func format(state: GameState, text: String, target: Relationship = null) -> String:
	var p := state.player
	var vars := {
		"first_name": p.first_name,
		"last_name": p.last_name,
		"name": p.full_name(),
		"age": p.age,
		"year": state.year,
	}
	if target != null:
		vars["target"] = target.person.first_name
		vars["target_title"] = target.title().to_lower()
		vars["target_name"] = target.person.full_name()
		vars["target_age"] = target.person.age
	var translated := TranslationServer.translate(text)
	if state.careers != null:
		_add_career_vars(state, translated, vars)
	if state.assets != null:
		var car := Money.best_car(state, state.assets)
		vars["home"] = ""
		if state.home != null:
			vars["home"] = _lower_first(state.assets.name_of("homes", state.home.def_id))
		vars["car"] = _lower_first(state.assets.name_of("cars", car.def_id)) if car != null else ""
	return translated.format(vars)


## Translates a code-side string; callers apply % formatting afterwards.
static func line(text: String) -> String:
	return TranslationServer.translate(text)


## 1234567 -> "$1,234,567", -50 -> "-$50".
static func money(amount: int) -> String:
	var digits := str(absi(amount))
	var out := ""
	while digits.length() > 3:
		out = "," + digits.right(3) + out
		digits = digits.left(-3)
	return ("-$" if amount < 0 else "$") + digits + out


static func _add_career_vars(state: GameState, text: String, vars: Dictionary) -> void:
	var careers := state.careers
	var job := state.job
	vars["job_title"] = careers.title(job) if job != null else ""
	vars["career"] = careers.career_name(job.career_id) if job != null else ""
	var major := state.education.major
	vars["major"] = careers.major_name(major) if not major.is_empty() else ""
	# Ranking every career is only worth doing when the text asks for it.
	if "{top_careers}" in text:
		vars["top_careers"] = careers.top_career_names(state.player)


static func _lower_first(text: String) -> String:
	return text.left(1).to_lower() + text.substr(1)
