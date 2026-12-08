class_name AgingSystem
extends LifeSystem
## Yearly body and mood changes, attribute drift, and natural death.
## The static helpers work for any person; RelationshipSystem uses them for NPCs.

## Yearly death chance = BASE_MORTALITY * e^(MORTALITY_GROWTH * (age - 30)), before health.
const BASE_MORTALITY := 0.0004
const MORTALITY_GROWTH := 0.09
const MIN_MORTALITY := 0.0005  # accidents happen at any age
const MAX_MORTALITY := 0.95
const FRAIL_HEALTH := 30


func on_year(state: GameState) -> void:
	var p := state.player
	var decline := 1.0 - Bonuses.number(state.bonuses, "physical_decline")
	age_body(p, state.rng, decline)
	_drift_happiness(p)
	if rolls_death(p, state.rng, 1.0 - Bonuses.number(state.bonuses, "longevity")):
		p.alive = false
		p.flags["death_cause"] = death_cause(p)


## Attribute drift and health change for one year. Does not change age.
## decline scales age-related physical attribute loss (player bonuses; 1.0 = normal).
static func age_body(c: LifeCharacter, rng: LifeRng, decline: float = 1.0) -> void:
	Attributes.yearly_drift(c, decline)
	if c.age < 50:
		if c.get_stat("health") < 80 and rng.chance(0.5):
			c.add_stat("health", 1)
		return
	# Decline speeds up with age; high Endurance slows it (x0.75 at 100, x1.25 at 0).
	var loss := (0.5 + (c.age - 50) / 15.0) * (1.25 - c.get_attr("endurance") / 200.0)
	var whole := floori(loss)
	if rng.chance(loss - whole):
		whole += 1
	c.add_stat("health", -whole)


## aging scales the age-related part of the chance (player bonuses; 1.0 = normal).
static func death_chance(c: LifeCharacter, aging: float = 1.0) -> float:
	var chance := MIN_MORTALITY
	if c.age >= 30:
		chance = maxf(chance, BASE_MORTALITY * exp(MORTALITY_GROWTH * (c.age - 30)) * aging)
	var health := c.get_stat("health")
	if health < FRAIL_HEALTH:
		chance *= 1.0 + (FRAIL_HEALTH - health) / 10.0  # up to 4x at 0 health
	return minf(chance, MAX_MORTALITY)


static func rolls_death(c: LifeCharacter, rng: LifeRng, aging: float = 1.0) -> bool:
	return c.get_stat("health") <= 0 or rng.chance(death_chance(c, aging))


static func death_cause(c: LifeCharacter) -> String:
	if c.age >= 75:
		return "old age"
	if c.get_stat("health") < FRAIL_HEALTH:
		return "illness"
	if c.age >= 40:
		return "natural causes"
	return "an accident"


func _drift_happiness(p: LifeCharacter) -> void:
	var h := p.get_stat("happiness")
	p.add_stat("happiness", roundi((50 - h) * 0.1))
