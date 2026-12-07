class_name AgingSystem
extends LifeSystem
## Yearly body and mood changes, attribute drift, and natural death.

## Yearly death chance = BASE_MORTALITY * e^(MORTALITY_GROWTH * (age - 30)), before health.
const BASE_MORTALITY := 0.0004
const MORTALITY_GROWTH := 0.09
const MIN_MORTALITY := 0.0005  # accidents happen at any age
const MAX_MORTALITY := 0.95
const FRAIL_HEALTH := 30


func on_year(state: GameState) -> void:
	var p := state.player
	Attributes.yearly_drift(p)
	_drift_health(state)
	_drift_happiness(p)
	_check_death(state)


func death_chance(p: LifeCharacter) -> float:
	var chance := MIN_MORTALITY
	if p.age >= 30:
		chance = maxf(chance, BASE_MORTALITY * exp(MORTALITY_GROWTH * (p.age - 30)))
	var health := p.get_stat("health")
	if health < FRAIL_HEALTH:
		chance *= 1.0 + (FRAIL_HEALTH - health) / 10.0  # up to 4x at 0 health
	return minf(chance, MAX_MORTALITY)


func _drift_health(state: GameState) -> void:
	var p := state.player
	if p.age < 50:
		if p.get_stat("health") < 80 and state.rng.chance(0.5):
			p.add_stat("health", 1)
		return
	# Decline speeds up with age; high Endurance slows it (x0.75 at 100, x1.25 at 0).
	var loss := (0.5 + (p.age - 50) / 15.0) * (1.25 - p.get_attr("endurance") / 200.0)
	var whole := floori(loss)
	if state.rng.chance(loss - whole):
		whole += 1
	p.add_stat("health", -whole)


func _drift_happiness(p: LifeCharacter) -> void:
	var h := p.get_stat("happiness")
	p.add_stat("happiness", roundi((50 - h) * 0.1))


func _check_death(state: GameState) -> void:
	var p := state.player
	if p.get_stat("health") <= 0 or state.rng.chance(death_chance(p)):
		p.alive = false
		p.flags["death_cause"] = _cause(p)


func _cause(p: LifeCharacter) -> String:
	if p.age >= 75:
		return "old age"
	if p.get_stat("health") < FRAIL_HEALTH:
		return "illness"
	if p.age >= 40:
		return "natural causes"
	return "an accident"
