class_name OddJobs
extends RefCounted
## Small jobs for small money: three a year, others the next, two weekends (four while I'm out of
## work). It never pays like a job, but now and then somebody offers me one. Option ids "odd:<job>".

const ID := "oddjobs"
const MIN_AGE := 13
const ADULT_AGE := 18
const WEEKENDS := 2
const IDLE_WEEKENDS := 4
const JOBS := 3
const XP := 1.5
const HAPPINESS := 1
const OFFER_CHANCE := 0.15
## What the last job paid again, when I say no to a real one.
const THANKS_SHARE := 0.5


static func row(state: GameState) -> Dictionary:
	return {"label": TextFormat.line("Odd jobs")} if state.player.age >= MIN_AGE else {}


static func prompt(state: GameState) -> String:
	if state.player.age >= ADULT_AGE:
		return TextFormat.line("Small jobs, small money, big stories.")
	return TextFormat.line("I need money. Mom says money needs me too.") \
			if not state.living(["mother"] as Array[String]).is_empty() \
			else TextFormat.line("I need money. Money hasn't heard of me yet.")


static func is_idle(state: GameState) -> bool:
	return state.player.age >= ADULT_AGE and state.job == null and not state.retired \
			and not state.education.in_school()


static func weekends(state: GameState) -> int:
	return IDLE_WEEKENDS if is_idle(state) else WEEKENDS


static func weekends_left(state: GameState) -> int:
	return maxi(weekends(state) - state.leisure.used_this_year.filter(
			func(u: String) -> bool: return u.begins_with("odd:")).size(), 0)


## This year's jobs: the same all year, others the next. One more while I'm out of work, so there's
## one for each weekend.
static func this_year(state: GameState) -> Array[Dictionary]:
	var pool := state.pastime_data.list("odd_jobs").filter(func(def: Dictionary) -> bool:
		return state.player.age >= int(def.get("min_age", MIN_AGE)) and state.launched(def))
	var rng := LifeRng.new(hash([state.player.full_name(), state.year, "odd jobs"]))
	var out: Array[Dictionary] = []
	var had_odds := false
	while not pool.is_empty() and out.size() < IDLE_WEEKENDS:
		var def: Dictionary = pool.pop_at(rng.randi_range(0, pool.size() - 1))
		if def.has("attr") and had_odds:
			continue
		had_odds = had_odds or def.has("attr")
		out.append(def)
	return out.slice(0, IDLE_WEEKENDS if is_idle(state) else JOBS)


static func pay(state: GameState, def: Dictionary) -> int:
	return maxi(Countries.scale_money(state, int(def["pay"])), 1)


static func chance(state: GameState, def: Dictionary) -> float:
	return Attributes.check_chance(state.player.get_attr(def["attr"]), int(def["dc"])) \
			if def.has("attr") else 1.0


static func options(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for def in this_year(state):
		var name := TextFormat.line(String(def["name"]))
		var option := {"id": "odd:" + String(def["id"]), "name": name, "label": name,
				"picture": def["icon"], "fact": TextFormat.line(String(def["fact"])),
				"price": TextFormat.money(pay(state, def)), "off": weekends_left(state) == 0}
		if def.has("attr"):
			option["chance"] = roundi(chance(state, def) * 100)
		if option["id"] in state.leisure.used_this_year:
			option.merge({"off": true, "fact": TextFormat.line("Done this year")}, true)
		out.append(option)
	return out


static func do_job(state: GameState, id: String) -> String:
	var def := state.pastime_data.find("odd_jobs", id)
	if def.is_empty() or weekends_left(state) == 0 or "odd:" + id in state.leisure.used_this_year:
		return ""
	state.leisure.used_this_year.append("odd:" + id)
	Pastimes.train(state, String(def["xp"]), XP)
	if not state.rng.chance(chance(state, def)):
		return TextFormat.line(String(state.rng.pick(def["fails"] as Array)))
	state.player.money += pay(state, def)
	state.player.add_stat("happiness", HAPPINESS)
	var career := String(def.get("career", ""))
	if not career.is_empty() and can_take(state, career) and state.rng.chance(OFFER_CHANCE) \
			and not state.pending_events.any(
				func(p: Dictionary) -> bool: return String(p.get("pastime", "")).begins_with("job:")):
		Pastimes.queue(state, "job:" + career)
	return TextFormat.line(String(state.rng.pick(def["texts"] as Array)))


# A real job -----------------------------------------------------------------------------------

## Only for somebody grown up without one, and not while I'm in school.
static func can_take(state: GameState, career_id: String) -> bool:
	if not is_idle(state) or state.careers == null:
		return false
	var career := state.careers.get_career(career_id)
	return not career.is_empty() and state.careers.is_eligible(state, career)


static func view(state: GameState, career_id: String) -> Dictionary:
	var career := state.careers.get_career(career_id)
	var def := _job_for(state, career_id)
	var salary := Careers.local_salary(state, career, state.careers.start_level(state, career),
			Careers.player_fit(state, career))
	return {
		"id": "pastime_job", "scene": "yard", "ready": true, "art": "work",
		"open": TextFormat.line("Hear them out"),
		"title": TextFormat.line("'Do you do this full time?'"),
		"text": TextFormat.line(String(def["offer"])),
		"choices": [
			{"label": TextFormat.line("Take the job"), "icon": "work", "price": TextFormat.money(salary),
				"fact": TextFormat.line("%s · a year's pay") % TextFormat.line(
						state.careers.level_title(career_id, state.careers.start_level(state, career)))},
			{"label": TextFormat.line("Just the weekend, thanks"), "icon": "coin",
				"fact": TextFormat.line("My back sends its regards"),
				"price": "+" + TextFormat.money(_thanks(state, def))},
		],
	}


static func resolve(state: GameState, career_id: String, choice_index: int) -> Dictionary:
	if choice_index == 0:
		return {"text": Work.start_job(state, state.careers, career_id)}
	state.player.money += _thanks(state, _job_for(state, career_id))
	return {"text": TextFormat.line(
			"I said no and got a tip for it. I should say no more often.")}


static func _thanks(state: GameState, def: Dictionary) -> int:
	return maxi(roundi(pay(state, def) * THANKS_SHARE), 1)


static func _job_for(state: GameState, career_id: String) -> Dictionary:
	for def in state.pastime_data.list("odd_jobs"):
		if def.get("career", "") == career_id:
			return def
	return {}
