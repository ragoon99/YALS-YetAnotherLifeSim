class_name Clinic
extends RefCounted
## Health activities: the doctor (checkups and treatments), the gym and diets, and cosmetic
## surgery. Option ids start with "health:". Each action can be used once a year
## (Health.used_this_year); a treatment once a year per ailment.

const CHECKUP_COST := 150
const GYM_COST := 600
const WORKOUT_XP := 3.0
const RUN_XP := 2.0
## Cosmetic surgery: {"cost", "looks": [min, max], "botch" (chance), "botch_looks", "death"}.
const SURGERY := {
	"touch_up": {"cost": 4000, "looks": [4, 8], "botch": 0.08, "botch_looks": -8, "death": 0.0},
	"makeover": {"cost": 20000, "looks": [10, 18], "botch": 0.12, "botch_looks": -12,
			"death": 0.004},
}
## What a year of each does to my stats.
const FITNESS := {
	"gym": {"health": 2, "looks": 1},
	"run": {"health": 1, "happiness": 1},
	"diet": {"health": 2, "looks": 1, "happiness": -2},
}
const STAT_NAMES := {"health": "Health", "looks": "Looks", "happiness": "Happiness"}
const SURGERY_MIN_AGE := 18
const FITNESS_MIN_AGE := 12


## [{"id", "label"}] health activities available now.
static func activities(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if state.ailments == null:
		return out
	var age := state.player.age
	var inside := state.legal.in_prison()
	if inside:
		out.append({"id": "doctor", "label": TextFormat.line("Prison infirmary")})
		return out
	if age >= 5 or not state.health.known().is_empty():
		out.append({"id": "doctor", "label": TextFormat.line("Doctor")})
	if age >= FITNESS_MIN_AGE:
		out.append({"id": "fitness", "label": TextFormat.line("Gym and diet")})
	if age >= SURGERY_MIN_AGE:
		out.append({"id": "surgery", "label": TextFormat.line("Cosmetic surgery")})
	return out


static func is_activity(activity_id: String) -> bool:
	return activity_id in ["doctor", "fitness", "surgery"]


## [{"id", "label"}] options for one health activity.
static func options(state: GameState, activity_id: String) -> Array[Dictionary]:
	var health := state.health
	var out: Array[Dictionary] = []
	match activity_id:
		"doctor":
			if "checkup" not in health.used_this_year:
				out.append({"id": "health:checkup", "label": "%s (%s)" % [
					TextFormat.line("Get a checkup"), _cost_text(state, CHECKUP_COST)],
					"name": TextFormat.line("Get a checkup"), "fact": _checkup_fact(state),
					"cost": Ailments.price(state, CHECKUP_COST)})
			out.append_array(treatment_options(state))
		"fitness":
			if "gym" not in health.used_this_year:
				var gym_cost := GYM_COST if state.player.age >= 18 else 0
				out.append({"id": "health:gym", "label": "%s (%s)" % [
					TextFormat.line("Work out at the gym"), _cost_text(state, gym_cost, false)],
					"name": TextFormat.line("Work out at the gym"), "fact": _fitness_fact("gym"),
					"cost": Countries.scale_money(state, gym_cost)})
			if "run" not in health.used_this_year:
				out.append({"id": "health:run", "label": TextFormat.line("Go running"),
					"fact": _fitness_fact("run"), "cost": 0})
			if "diet" not in health.used_this_year:
				out.append({"id": "health:diet",
						"label": TextFormat.line("Eat healthy for a year"),
						"fact": _fitness_fact("diet"), "cost": 0})
		"surgery":
			if "surgery" not in health.used_this_year:
				for kind: String in SURGERY:
					out.append({"id": "health:surgery:" + kind, "label": "%s (%s)" % [
						_surgery_name(kind), _cost_text(state, int(SURGERY[kind]["cost"]), false)],
						"name": _surgery_name(kind), "fact": _surgery_fact(kind),
						"cost": Countries.scale_money(state, int(SURGERY[kind]["cost"]))})
	return out


## Short description shown above the options; says why when none are left.
static func prompt(state: GameState, activity_id: String) -> String:
	var empty := options(state, activity_id).is_empty()
	match activity_id:
		"doctor":
			var known := state.health.known()
			if known.is_empty():
				if empty:
					return TextFormat.line(
							"I've had my checkup this year. Twice would just be attention seeking.")
				return TextFormat.line(
						"As far as I know, I'm healthy. A checkup would know better.")
			var names := known.map(func(a: Dictionary) -> String:
				var text := state.ailments.name_of(a["id"])
				return text + " " + TextFormat.line("(managed)") if a["managed"] else text)
			var chart := TextFormat.line("My chart says: %s.") % ", ".join(names)
			if empty:
				chart += " " + TextFormat.line("The doctor has done all she can this year.")
			return chart
		"fitness":
			if empty:
				return TextFormat.line(
						"I've done all the healthy things I can this year. The sofa missed me.")
			return TextFormat.line("My body is a temple. A temple with a sofa.")
		"surgery":
			if empty:
				return TextFormat.line(
						"One operation a year is the limit. My face needs time to settle.")
			return TextFormat.line(
					"Looks: %d/100. A surgeon could change that, in either direction.") \
					% state.player.get_stat("looks")
	return ""


static func do_option(state: GameState, option_id: String) -> String:
	var parts := option_id.trim_prefix("health:").split(":")
	match parts[0]:
		"checkup":
			return _checkup(state)
		"treat":
			return _treat(state, parts[1], parts[2])
		"gym", "run", "diet":
			return _fitness(state, parts[0])
		"surgery":
			return _surgery(state, parts[1])
	push_error("Clinic: unknown option " + option_id)
	return ""


## only: just the treatments of this ailment.
static func treatment_options(state: GameState, only := "") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var inside := state.legal.in_prison()
	for a in state.health.known():
		var id := String(a["id"])
		if not only.is_empty() and id != only:
			continue
		if "treat:" + id in state.health.used_this_year:
			continue
		for t in state.ailments.treatments(id):
			if inside and not bool(t.get("basic", false)):
				continue
			if a["managed"] and t.get("result") == "manage":
				continue
			var odds := roundi(Ailments.treatment_chance(state, t, id) * 100)
			out.append({
				"id": "health:treat:%s:%s" % [id, t["id"]],
				"label": "%s: %s (%s, %d%%)" % [TextFormat.upper_first(state.ailments.name_of(id)),
					TextFormat.line(String(t["name"])), _cost_text(state, int(t["cost"])), odds],
				"name": TextFormat.line(String(t["name"])),
				"group": TextFormat.upper_first(state.ailments.name_of(id)),
				"cost": Ailments.price(state, int(t["cost"])),
				"odds": odds,
			})
	return out


## The treatment an event leads to ("drugs:rehab"), this year's try or not.
static func treat_now(state: GameState, treatment: String, bonus: float) -> String:
	return _treat(state, treatment.get_slice(":", 0), treatment.get_slice(":", 1), bonus)


static func _checkup_fact(state: GameState) -> String:
	return TextFormat.line("Finds what I don't know about") if state.health.known().is_empty() \
			else TextFormat.line("Finds anything else that is wrong")


# "Health +2, Looks +1"
static func _fitness_fact(action: String) -> String:
	var parts := PackedStringArray()
	var changes: Dictionary = FITNESS[action]
	for stat: String in changes:
		parts.append(("%s %+d" % [TextFormat.line(String(STAT_NAMES[stat])), changes[stat]])
				.replace("-", "−"))
	return ", ".join(parts)


static func _surgery_fact(kind: String) -> String:
	var def: Dictionary = SURGERY[kind]
	return TextFormat.line("Looks +%d to +%d · %d%% go wrong") % [
			def["looks"][0], def["looks"][1], roundi(float(def["botch"]) * 100)]


static func _cost_text(state: GameState, base: int, medical: bool = true) -> String:
	var amount := Ailments.price(state, base) if medical else Countries.scale_money(state, base)
	return TextFormat.line("free") if amount <= 0 else TextFormat.money(amount)


# Charges the player; false (and nothing paid) when they can't afford it.
static func _pay(state: GameState, amount: int) -> bool:
	if not state.player.can_pay(amount):
		return false
	state.player.money -= amount
	state.health.spent += amount
	return true


static func _checkup(state: GameState) -> String:
	if not _pay(state, Ailments.price(state, CHECKUP_COST)):
		return TextFormat.line("I can't afford a checkup. I'll just assume I'm fine.")
	var health := state.health
	health.used_this_year.append("checkup")
	var found: Array[String] = []
	for a in health.ailments:
		if not a["known"]:
			a["known"] = true
			found.append(state.ailments.name_of(a["id"]))
	if found.is_empty():
		state.player.add_stat("happiness", 2)
		return TextFormat.line("The doctor found nothing wrong. She seemed almost disappointed.")
	state.player.add_stat("happiness", -6)
	return TextFormat.line("The checkup found something: %s. Better now than later.") \
			% ", ".join(found)


## Pays for a treatment and rolls it. bonus: added to the chance. An addiction that's out of
## control gets one step better even when it doesn't work.
static func _treat(state: GameState, id: String, treatment_id: String, bonus := 0.0) -> String:
	var ailments := state.ailments
	var treatment := ailments.get_treatment(id, treatment_id)
	var health := state.health
	if treatment.is_empty() or not health.has(id):
		push_error("Clinic: no treatment %s for %s" % [treatment_id, id])
		return ""
	if not _pay(state, Ailments.price(state, int(treatment.get("cost", 0)))):
		return TextFormat.line("I can't afford that treatment. My wallet is also unwell.")
	health.used_this_year.append("treat:" + id)
	var risk: Dictionary = treatment.get("risk", {})
	var hooked := false
	if not risk.is_empty():
		hooked = ailments.contract(state, String(risk["ailment"]), float(risk.get("chance", 0.0)))
	var text := ""
	var chance := Ailments.treatment_chance(state, treatment, id, bonus)
	health.helpers.erase(id)
	if state.rng.chance(chance):
		if treatment.get("result") == "cure":
			ailments.cure(state, id)
			if id not in health.cured:
				health.cured.append(id)
		else:
			health.get_ailment(id)["managed"] = true
		state.player.add_stat("happiness", 5)
		text = TextFormat.line(String(treatment.get("success_text", "")))
	else:
		state.player.add_stat("happiness", -3)
		text = TextFormat.line(String(treatment.get("fail_text", "")))
		if ailments.is_addiction(id):
			var a := health.get_ailment(id)
			a["calm"] = state.player.age
			if int(a["stage"]) == Health.OUT_OF_CONTROL:
				a["stage"] = Health.PROBLEM
				text += " " + TextFormat.line("Still, I have it a little more under control.")
	if hooked:
		text += "\n" + TextFormat.line("I also like those pills a little too much now.")
	return text


static func _fitness(state: GameState, action: String) -> String:
	var p := state.player
	var health := state.health
	var xp_mult := Bonuses.xp_multiplier(state.bonuses)
	if action == "gym":
		var cost := Countries.scale_money(state, GYM_COST) if p.age >= 18 else 0
		if not p.can_pay(cost):
			return TextFormat.line("I can't afford a gym membership. Push-ups are free, in theory.")
		p.money -= cost
	health.used_this_year.append(action)
	match action:
		"gym":
			Attributes.add_xp(p, "strength", WORKOUT_XP * xp_mult)
			Attributes.add_xp(p, "endurance", WORKOUT_XP * xp_mult)
			_add_fitness(p, action)
			_worked_out(health, p.age)
			return TextFormat.line("I lifted heavy things and put them back down, all year long.")
		"run":
			Attributes.add_xp(p, "endurance", RUN_XP * xp_mult)
			Attributes.add_xp(p, "agility", RUN_XP * xp_mult)
			_add_fitness(p, action)
			_worked_out(health, p.age)
			return TextFormat.line("I ran most mornings. My knees have filed a complaint.")
	health.last_diet = p.age
	_add_fitness(p, action)
	return TextFormat.line(
			"A year of vegetables. I've forgotten what joy tastes like, but I look great.")


static func _add_fitness(p: LifeCharacter, action: String) -> void:
	var changes: Dictionary = FITNESS[action]
	for stat: String in changes:
		p.add_stat(stat, int(changes[stat]))


static func _worked_out(health: Health, age: int) -> void:
	if health.last_workout != age:
		health.workout_years += 1
	health.last_workout = age


static func _surgery(state: GameState, kind: String) -> String:
	var def: Dictionary = SURGERY[kind]
	var p := state.player
	var cost := Countries.scale_money(state, int(def["cost"]))
	if not p.can_pay(cost):
		return TextFormat.line("The surgeon looked at my bank balance and suggested a hat.")
	p.money -= cost
	state.health.spent += cost
	state.health.surgeries += 1
	state.health.used_this_year.append("surgery")
	if state.rng.chance(float(def["death"])):
		p.alive = false
		p.flags["death_cause"] = "a botched makeover"
		return TextFormat.line("I never woke up from the anesthesia. I looked fantastic, though.")
	if state.rng.chance(float(def["botch"])):
		p.add_stat("looks", int(def["botch_looks"]))
		p.add_stat("happiness", -10)
		return TextFormat.line("The surgery went wrong. My face now looks permanently surprised.")
	var range_value: Array = def["looks"]
	p.add_stat("looks", state.rng.randi_range(int(range_value[0]), int(range_value[1])))
	p.add_stat("happiness", 6)
	return TextFormat.line("The swelling went down and a better-looking me came out.")


static func _surgery_name(kind: String) -> String:
	return TextFormat.line("Minor touch-up") if kind == "touch_up" \
			else TextFormat.line("Full makeover")
