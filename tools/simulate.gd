extends SceneTree
## Plays many lives with random event choices plus simple social and school/work routines
## (see _social_turn, _work_turn), and prints balance statistics.
## Run: godot --headless --path . -s tools/simulate.gd -- --lives 1000 --seed 1

const MAX_AGE := 130


func _init() -> void:
	var args := _parse_args(OS.get_cmdline_user_args())
	var lives := int(args.get("lives", "1000"))
	var base_seed := int(args.get("seed", "1"))

	var generator := LifeGenerator.new()
	generator.load_data("res://data/names.json", "res://data/traits.json")
	var engine := EventEngine.new()
	engine.load_dir("res://data/events")
	var interactions := Interactions.new()
	interactions.load_file("res://data/interactions.json")
	var careers := Careers.new()
	careers.load_files("res://data/careers.json", "res://data/majors.json")

	var ages: Array[int] = []
	var causes := {}
	var fired := {}
	var money: Array[int] = []
	var events_seen := 0
	var married := 0
	var divorced := 0
	var had_affair := 0
	var kids_total := 0
	var relations_total := 0
	var diplomas := 0
	var bachelors := 0
	var grad_degrees := 0
	var career_years := {}  # career id -> lives where it was the main career
	var stint_levels := {}  # fit stars at hire -> [total max level, stints]
	var attr_totals := {}
	for attr: String in LifeConst.ATTRIBUTES:
		attr_totals[attr] = 0

	for i in lives:
		var session := LifeSession.new(generator.create(base_seed + i, 2000), engine, generator.people,
				interactions, careers)
		var years_by_career := {}
		var stints: Array[Dictionary] = []  # {"job": Job, "stars": int, "max_level": int}
		while not session.is_over() and session.state.player.age < MAX_AGE:
			session.age_up()
			_social_turn(session)
			while session.has_pending():
				var choices: Array = session.current_event()["choices"]
				session.choose(session.state.rng.randi_range(0, choices.size() - 1))
			if session.is_over():
				break
			_work_turn(session)
			_track_job(session, years_by_career, stints)
		var p := session.state.player
		ages.append(p.age)
		money.append(p.money)
		var cause: String = p.flags.get("death_cause", "still alive at %d" % MAX_AGE)
		causes[cause] = int(causes.get(cause, 0)) + 1
		for id: String in session.state.seen_events:
			fired[id] = int(fired.get(id, 0)) + 1
			events_seen += int(session.state.seen_events[id])
		for attr: String in LifeConst.ATTRIBUTES:
			attr_totals[attr] += p.get_attr(attr)
		var edu := session.state.education
		diplomas += int(edu.has_degree("high_school"))
		bachelors += int(edu.has_degree("bachelor"))
		grad_degrees += int(Education.GRAD_DEGREES.any(
				func(d: String) -> bool: return edu.has_degree(d)))
		if not years_by_career.is_empty():
			var main: String = years_by_career.keys().reduce(func(a: String, b: String) -> String:
				return a if years_by_career[a] >= years_by_career[b] else b)
			career_years[main] = int(career_years.get(main, 0)) + 1
		for stint in stints:
			var totals: Array = stint_levels.get(stint["stars"], [0, 0])
			stint_levels[stint["stars"]] = [totals[0] + stint["max_level"], totals[1] + 1]
		var log_text := "\n".join(session.state.life_log.map(func(e: Dictionary) -> String: return e["text"]))
		if "they said yes" in log_text:
			married += 1
		if "divorce" in log_text.to_lower():
			divorced += 1
		if "behind my partner's back" in log_text:
			had_affair += 1
		kids_total += session.state.relations.filter(func(r: Relationship) -> bool: return r.kind == "child").size()
		relations_total += session.state.relations.size()

	ages.sort()
	money.sort()
	print("== %d lives (seeds %d..%d)" % [lives, base_seed, base_seed + lives - 1])
	print("Lifespan: mean %.1f, median %d, p10 %d, p90 %d, min %d, max %d" % [
		_mean(ages), _pct(ages, 0.5), _pct(ages, 0.1), _pct(ages, 0.9), ages[0], ages[-1]])
	print("Events per life: %.1f" % (float(events_seen) / lives))
	print("Money at death: median %d, p90 %d, max %d" % [_pct(money, 0.5), _pct(money, 0.9), money[-1]])
	print("Social: married %.1f%%, divorced %.1f%%, affair %.1f%%, kids %.2f, people known %.1f" % [
		100.0 * married / lives, 100.0 * divorced / lives, 100.0 * had_affair / lives,
		float(kids_total) / lives, float(relations_total) / lives])
	print("Education: diploma %.1f%%, bachelor %.1f%%, grad degree %.1f%%" % [
		100.0 * diplomas / lives, 100.0 * bachelors / lives, 100.0 * grad_degrees / lives])
	print("Main career (most years worked), top 10:")
	var ranked := career_years.keys()
	ranked.sort_custom(func(a: String, b: String) -> bool: return career_years[a] > career_years[b])
	for id: String in ranked.slice(0, 10):
		print("  %-22s %5.1f%%" % [id, 100.0 * career_years[id] / lives])
	print("  (no full-time career: %.1f%%)" % (100.0 - 100.0 * _sum(career_years.values()) / lives))
	print("Average highest job level by fit stars at hire (full-time jobs):")
	for stars in range(1, 6):
		var totals: Array = stint_levels.get(stars, [0, 0])
		var avg: float = float(totals[0]) / totals[1] if totals[1] > 0 else 0.0
		print("  %d stars: %.2f  (%d jobs)" % [stars, avg, totals[1]])
	print("Death causes:")
	for cause: String in causes:
		print("  %-28s %5.1f%%" % [cause, 100.0 * causes[cause] / lives])
	print("Average final attributes:")
	for attr: String in LifeConst.ATTRIBUTES:
		print("  %-12s %5.1f" % [attr, float(attr_totals[attr]) / lives])
	print("Events: share of lives where each fired")
	var never: Array[String] = []
	for ev in engine.events:
		var n: int = fired.get(ev["id"], 0)
		if n == 0:
			never.append(ev["id"])
		print("  %-22s %5.1f%%" % [ev["id"], 100.0 * n / lives])
	if not never.is_empty():
		print("NEVER FIRED: " + ", ".join(never))
	quit()


## A rough "typical player": socializes, dates, marries, has kids, keeps family close.
## Uses the session's RNG so runs stay reproducible.
func _social_turn(session: LifeSession) -> void:
	var state := session.state
	var rng := state.rng
	var age := state.player.age
	var single := state.living(["partner", "spouse"]).is_empty()
	if age >= 5 and rng.chance(0.25):
		session.do_activity("meet")
	if age >= 18 and age <= 50 and single and rng.chance(0.35):
		session.do_activity(rng.pick(["date_male", "date_female"]))
	elif age >= 18 and not single and rng.chance(0.005):
		session.do_activity(rng.pick(["date_male", "date_female"]))  # rare cheater
	for r in state.living(["partner", "spouse"]):
		session.interact(r.person.id, "spend_time")
	for r in state.living(["partner"]):
		if age >= 22 and r.closeness >= 60 and rng.chance(0.5):
			session.interact(r.person.id, "propose")
	for r in state.living(["spouse"]):
		var kids := state.living(["child"]).size()
		if age >= 24 and age <= 42 and kids < 3 and rng.chance(0.5):
			session.interact(r.person.id, "try_for_baby")
	# Spend time with a couple of random people.
	var known := state.living()
	for i in mini(2, known.size()):
		var r: Relationship = rng.pick(known)
		if not session.person_actions(r.person.id).filter(
				func(a: Dictionary) -> bool: return a["id"] == "spend_time").is_empty():
			session.interact(r.person.id, "spend_time")


## A rough "typical student/worker": studies sometimes, goes to university when it can,
## takes the best-fit job, works hard sometimes and retires at 65.
func _work_turn(session: LifeSession) -> void:
	var state := session.state
	var rng := state.rng
	var careers := session.careers
	var actions := session.work_actions().map(func(a: Dictionary) -> String: return a["id"])
	if "study" in actions and rng.chance(0.5):
		session.do_work_option("study")
	if "university" in actions and rng.chance(0.7):
		var majors := session.work_options("university")
		if not majors.is_empty():
			session.do_work_option(_best_major(state, careers))
	if "grad_school" in actions and rng.chance(0.2):
		var programs := session.work_options("grad_school")
		if not programs.is_empty():
			session.do_work_option(rng.pick(programs)["id"])
	var job := state.job
	var wants_job: bool = job == null \
			or (careers.get_career(job.career_id).get("part_time", false) \
			and not state.education.in_school())
	if "find_job" in actions and wants_job and (not state.education.in_school() or rng.chance(0.3)):
		_apply_jobs(session, 3)
	if state.job != null:
		if "work_hard" in actions and rng.chance(0.5):
			session.do_work_option("work_hard")
		if "retire" in actions and state.player.age >= 65:
			session.do_work_option("retire")


## Applies to up to `count` openings (full-time only when out of school) until hired:
## usually the best fits, sometimes a random one first so every fit level shows up in the stats.
func _apply_jobs(session: LifeSession, count: int) -> void:
	var state := session.state
	var listings := session.careers.listings(state).filter(func(l: Dictionary) -> bool:
		var career: Dictionary = l["career"]
		return state.education.in_school() or not career.get("part_time", false))
	if not listings.is_empty() and state.rng.chance(0.3):
		listings.push_front(listings.pop_at(state.rng.randi_range(0, listings.size() - 1)))
	for listing: Dictionary in listings.slice(0, count):
		var option_id := "job:" + String(listing["career"]["id"])
		if option_id in state.applications:
			continue
		var held := state.job
		session.do_work_option(option_id)
		if state.job != held:
			return


func _best_major(state: GameState, careers: Careers) -> String:
	var best := ""
	var best_score := -1
	for major in careers.majors:
		var score := 0
		for attr: String in major.get("attrs", []):
			score += state.player.get_attr(attr)
		if score > best_score:
			best = "uni:" + String(major["id"])
			best_score = score
	return best


func _track_job(session: LifeSession, years_by_career: Dictionary,
		stints: Array[Dictionary]) -> void:
	var job := session.state.job
	if job == null or session.careers.get_career(job.career_id).get("part_time", false):
		return
	years_by_career[job.career_id] = int(years_by_career.get(job.career_id, 0)) + 1
	if stints.is_empty() or stints[-1]["job"] != job:
		var fit := Careers.fit(session.state.player, session.careers.get_career(job.career_id))
		stints.append({"job": job, "stars": Attributes.fit_stars(fit), "max_level": job.level})
	stints[-1]["max_level"] = maxi(stints[-1]["max_level"], job.level)


func _sum(values: Array) -> int:
	var total := 0
	for v: int in values:
		total += v
	return total


func _parse_args(raw: PackedStringArray) -> Dictionary:
	var out := {}
	for i in raw.size():
		if raw[i].begins_with("--") and i + 1 < raw.size():
			out[raw[i].substr(2)] = raw[i + 1]
	return out


func _mean(values: Array[int]) -> float:
	var total := 0
	for v in values:
		total += v
	return float(total) / values.size()


func _pct(sorted_values: Array[int], p: float) -> int:
	return sorted_values[clampi(int(p * sorted_values.size()), 0, sorted_values.size() - 1)]
