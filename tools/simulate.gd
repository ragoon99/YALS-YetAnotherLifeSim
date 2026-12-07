extends SceneTree
## Plays many lives with random event choices plus a simple social routine
## (see _social_turn), and prints balance statistics.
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
	var attr_totals := {}
	for attr: String in LifeConst.ATTRIBUTES:
		attr_totals[attr] = 0

	for i in lives:
		var session := LifeSession.new(generator.create(base_seed + i, 2000), engine, generator.people, interactions)
		while not session.is_over() and session.state.player.age < MAX_AGE:
			session.age_up()
			_social_turn(session)
			while session.has_pending():
				var choices: Array = session.current_event()["choices"]
				session.choose(session.state.rng.randi_range(0, choices.size() - 1))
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
