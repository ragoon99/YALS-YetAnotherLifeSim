class_name HealthSystem
extends LifeSystem
## Yearly health changes: ailments do harm, may kill, may pass or be discovered; new ones
## can start; recovering addicts may relapse.

## Yearly chance that symptoms reveal a hidden ailment.
const SYMPTOM_CHANCE := 0.25
## Yearly relapse chance for a recovering addict (scaled by Willpower and mood).
const RELAPSE_CHANCE := 0.1

var ailments: Ailments


func _init(ailment_data: Ailments) -> void:
	ailments = ailment_data


func on_year(state: GameState) -> void:
	var health := state.health
	health.used_this_year.clear()
	for a: Dictionary in health.ailments.duplicate():
		_progress(state, a)
		if not state.player.alive:
			return
	for def in ailments.defs:
		if not health.has(def["id"]) and state.rng.chance(ailments.onset_chance(state, def)):
			ailments.contract(state, def["id"])
	_relapses(state)


func _progress(state: GameState, a: Dictionary) -> void:
	var def := ailments.get_def(a["id"])
	var p := state.player
	var scale := Ailments.MANAGED_FACTOR if a["managed"] else 1.0
	p.add_stat("health", roundi(int(def.get("health", 0)) * scale))
	p.add_stat("happiness", roundi(int(def.get("happiness", 0)) * scale))
	p.add_stat("looks", roundi(int(def.get("looks", 0)) * scale))
	p.money += roundi(Countries.scale_money(state, int(def.get("money", 0))) * scale)
	if state.rng.chance(float(def.get("fatal", 0.0)) * scale):
		p.alive = false
		p.flags["death_cause"] = String(def.get("death", "illness"))
		return
	if state.rng.chance(float(def.get("recover", 0.0))):
		state.health.remove(a["id"])
		if a["known"]:
			state.log_entry(TextFormat.line("I got over %s.") % ailments.name_of(a["id"]))
		return
	if not a["known"] and state.rng.chance(SYMPTOM_CHANCE):
		a["known"] = true
		state.log_entry(TextFormat.line("I felt awful and finally saw a doctor. Diagnosis: %s.")
				% ailments.name_of(a["id"]))


func _relapses(state: GameState) -> void:
	var health := state.health
	var p := state.player
	for id: String in health.sober.keys():
		var years := int(health.sober[id]) + 1
		health.sober[id] = years
		if years > Health.SOBER_SAFE_YEARS:
			continue
		var chance := RELAPSE_CHANCE * Ailments.protect_factor(p.get_attr("willpower"))
		chance *= 1.0 + maxi(0, 50 - p.get_stat("happiness")) / 50.0
		if state.rng.chance(chance):
			health.add(id, p.age, true)
			p.add_stat("happiness", -8)
			state.log_entry(TextFormat.line("I relapsed. %s is back, and so is the shame.")
					% TextFormat.upper_first(ailments.name_of(id)))
