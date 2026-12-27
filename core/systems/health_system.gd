class_name HealthSystem
extends LifeSystem
## Yearly health changes: ailments do harm, may kill, may pass or be discovered; new ones
## can start; habits fade or become a problem, a problem nobody treats gets out of control, and
## recovering addicts may relapse.

## Yearly chance that symptoms reveal a hidden ailment.
const SYMPTOM_CHANCE := 0.25
## Yearly relapse chance for a recovering addict (scaled by Willpower and mood).
const RELAPSE_CHANCE := 0.1
## Going to the group that year leaves this share of it.
const GROUP_FACTOR := 0.5
## Yearly chance that a habit with "deepen" fades when it doesn't get worse. The others fade after
## a year without.
const FADE_CHANCE := 0.25
## A problem gets out of control after this many years without a try to quit.
const UNTREATED_YEARS := 3
## Yearly performance change at work while an addiction is out of control.
const WORK_SLIP := -8
## Out of control, drugs can put me in a hospital (a yearly chance) if they don't kill me.
const OVERDOSE_CHANCE := 0.3
const OVERDOSE_EVENT := "drugs_hospital"
## A year after I said yes to drugs, that somebody offers them again.
const ASKED_AGAIN_CHANCE := 0.5

var ailments: Ailments


func _init(ailment_data: Ailments) -> void:
	ailments = ailment_data


func on_year(state: GameState) -> void:
	var health := state.health
	var used := health.used_this_year.duplicate()
	health.used_this_year.clear()
	for a: Dictionary in health.ailments.duplicate():
		_progress(state, a)
		if not state.player.alive:
			return
	_habits(state)
	for def in ailments.defs:
		if not health.has(def["id"]) and state.rng.chance(ailments.onset_chance(state, def)):
			ailments.contract(state, def["id"])
	_relapses(state, used)
	if _said_yes_lately(state):
		Addiction.maybe_offer(state, ASKED_AGAIN_CHANCE)


func money_part() -> String:
	return "health"


# Whoever gave me drugs once asks again, until I've said no for a while.
func _said_yes_lately(state: GameState) -> bool:
	var health := state.health
	return health.habits.has(Addiction.DRUGS) or state.player.age \
			- int(health.tried.get(Addiction.DRUGS, Health.NEVER)) <= Ailments.TRY_YEARS


## Yearly risk of a relapse, before the group.
static func relapse_chance(state: GameState) -> float:
	var p := state.player
	return RELAPSE_CHANCE * Ailments.protect_factor(p.get_attr("willpower")) \
			* (1.0 + maxi(0, 50 - p.get_stat("happiness")) / 50.0)


func _progress(state: GameState, a: Dictionary) -> void:
	var def := ailments.get_def(a["id"])
	var p := state.player
	var out_of_control := int(a["stage"]) == Health.OUT_OF_CONTROL
	var scale := Ailments.MANAGED_FACTOR if a["managed"] \
			else Ailments.OUT_OF_CONTROL_FACTOR if out_of_control else 1.0
	p.add_stat("health", roundi(int(def.get("health", 0)) * scale))
	p.add_stat("happiness", roundi(int(def.get("happiness", 0)) * scale))
	p.add_stat("looks", roundi(int(def.get("looks", 0)) * scale))
	p.money += roundi(Countries.scale_money(state, int(def.get("money", 0))) * scale
			* Addiction.money_share(state, a["id"]))
	if state.rng.chance(float(def.get("fatal", 0.0)) * scale):
		p.alive = false
		p.flags["death_cause"] = String(def.get("death", "illness"))
		return
	if ailments.is_addiction(a["id"]) and _addicted(state, a, def, scale):
		return
	if not out_of_control and state.rng.chance(float(def.get("recover", 0.0))):
		state.health.remove(a["id"])
		if a["known"]:
			state.log_entry(TextFormat.line("I got over %s.") % ailments.name_of(a["id"]))
		return
	if not a["known"] and state.rng.chance(SYMPTOM_CHANCE):
		a["known"] = true
		ailments.tell(state, def, TextFormat.line("I felt awful and finally saw a doctor. Diagnosis: %s.")
				% ailments.name_of(a["id"]))


# What an addiction does besides the harm of any ailment. True if it got out of control.
func _addicted(state: GameState, a: Dictionary, def: Dictionary, scale: float) -> bool:
	for r in Addiction.family(state):
		r.add_closeness(roundi(int(def.get("family", 0)) * scale))
	var legal := state.legal
	if not legal.in_prison() and legal.case.is_empty() and state.shows(def) \
			and state.crimes != null and state.rng.chance(float(def.get("police", 0.0)) * scale):
		state.log_entry(state.crimes.arrest(state, Crimes.POSSESSION))
	if int(a["stage"]) == Health.OUT_OF_CONTROL:
		if state.job != null:
			state.job.add_performance(WORK_SLIP)
		if def.has("overdose") and state.shows(def) and not legal.in_prison() \
				and state.rng.chance(OVERDOSE_CHANCE):
			var visitor := Addiction.confidant(state)
			state.pending_events.append({"id": OVERDOSE_EVENT, "target": visitor.person.id}
					if visitor != null else {"id": OVERDOSE_EVENT + "_alone", "target": 0})
		return false
	if state.player.age - int(a["calm"]) < UNTREATED_YEARS:
		return false
	a["stage"] = Health.OUT_OF_CONTROL
	state.log_entry(TextFormat.line(String(def.get("worse", ""))))
	return true


func _habits(state: GameState) -> void:
	var health := state.health
	for id: String in health.habits.keys():
		var def := ailments.get_def(id)
		var faded := state.player.age - int(health.habits[id]["last"]) > 1
		if def.has("deepen"):
			var chance := float(def["deepen"])
			if bool(def.get("mood", false)):
				chance *= 1.0 + maxi(0, 50 - state.player.get_stat("happiness")) / 50.0
			if ailments.contract(state, id, chance):
				continue
			faded = state.rng.chance(FADE_CHANCE)
		if faded:
			health.habits.erase(id)


# used: what I did last year (see Addiction.support).
func _relapses(state: GameState, used: Array[String]) -> void:
	var health := state.health
	var p := state.player
	for id: String in health.sober.keys():
		var years := int(health.sober[id]) + 1
		health.sober[id] = years
		if years > Health.SOBER_SAFE_YEARS or not state.shows(ailments.get_def(id)):
			continue
		var chance := relapse_chance(state)
		if "clean:%s:group" % id in used:
			chance *= GROUP_FACTOR
		if state.rng.chance(chance):
			health.add(id, p.age, true)
			p.add_stat("happiness", -8)
			state.log_entry(TextFormat.line("I relapsed. %s is back, and so is the shame.")
					% TextFormat.upper_first(ailments.name_of(id)))
