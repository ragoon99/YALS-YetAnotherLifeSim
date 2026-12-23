class_name World
extends RefCounted
## The wider world: the economic cycle, rare shocks, and which headlines were already shown.
## Saved with the life. The static factors let other systems feel the economy.

const NORMAL := "normal"
const BOOM := "boom"
const RECESSION := "recession"
const PHASES: Array[String] = [NORMAL, BOOM, RECESSION]

## Yearly chance that a normal economy turns.
const BOOM_START_CHANCE := 0.1
const RECESSION_START_CHANCE := 0.08
## A boom lasts at least BOOM_MIN_YEARS, then ends with this chance a year;
## it ends in a recession with BOOM_BUST_CHANCE, otherwise it cools to normal.
const BOOM_MIN_YEARS := 3
const BOOM_END_CHANCE := 0.35
const BOOM_BUST_CHANCE := 0.4
const RECESSION_MIN_YEARS := 1
const RECESSION_END_CHANCE := 0.45
## Years after a shock before another can happen.
const SHOCK_GAP := 12

## Per phase: job offer odds (player and NPCs), NPC firing odds, yearly player layoff chance,
## the player's yearly raise (boom only; a recession freezes pay), investment return and
## housing growth shifts.
const HIRE := {NORMAL: 1.0, BOOM: 1.2, RECESSION: 0.85}
const FIRE := {NORMAL: 1.0, BOOM: 0.6, RECESSION: 2.0}
const LAYOFF := {NORMAL: 0.0, BOOM: 0.0, RECESSION: 0.025}
const RAISE := {NORMAL: 0.0, BOOM: 0.03, RECESSION: 0.0}
const INVESTMENT_SHIFT := {NORMAL: 0.0, BOOM: 0.04, RECESSION: -0.05}
const HOUSING_SHIFT := {NORMAL: 0.0, BOOM: 0.02, RECESSION: -0.04}

var economy: String = NORMAL
## Years the current phase has lasted, counting this one.
var phase_years: int = 0
## Calendar year of the last shock (0 = none yet).
var last_shock_year: int = 0
## Headline ids already shown this life.
var seen: Array[String] = []
## My age when I last opened the news; -1 = never.
var news_read_age: int = -1


## Moves the economic cycle on a year. Returns true if the phase changed.
func advance(rng: LifeRng) -> bool:
	phase_years += 1
	var next := economy
	match economy:
		NORMAL:
			var roll := rng.randf()
			if roll < BOOM_START_CHANCE:
				next = BOOM
			elif roll < BOOM_START_CHANCE + RECESSION_START_CHANCE:
				next = RECESSION
		BOOM:
			if phase_years > BOOM_MIN_YEARS and rng.chance(BOOM_END_CHANCE):
				next = RECESSION if rng.chance(BOOM_BUST_CHANCE) else NORMAL
		RECESSION:
			if phase_years > RECESSION_MIN_YEARS and rng.chance(RECESSION_END_CHANCE):
				next = NORMAL
	return set_phase(next)


## Returns true if the phase changed.
func set_phase(phase: String) -> bool:
	if phase == economy or phase not in PHASES:
		return false
	economy = phase
	phase_years = 1
	return true


func can_shock(year: int) -> bool:
	return last_shock_year == 0 or year - last_shock_year >= SHOCK_GAP


static func hire_factor(state: GameState) -> float:
	return float(HIRE.get(state.world.economy, 1.0))


static func fire_factor(state: GameState) -> float:
	return float(FIRE.get(state.world.economy, 1.0))


static func layoff_chance(state: GameState) -> float:
	return float(LAYOFF.get(state.world.economy, 0.0))


static func raise_share(state: GameState) -> float:
	return float(RAISE.get(state.world.economy, 0.0))


static func investment_shift(state: GameState) -> float:
	return float(INVESTMENT_SHIFT.get(state.world.economy, 0.0))


static func housing_shift(state: GameState) -> float:
	return float(HOUSING_SHIFT.get(state.world.economy, 0.0))


func to_dict() -> Dictionary:
	return {
		"economy": economy,
		"phase_years": phase_years,
		"last_shock_year": last_shock_year,
		"seen": seen.duplicate(),
		"news_read_age": news_read_age,
	}


static func from_dict(d: Dictionary) -> World:
	var w := World.new()
	var phase := String(d.get("economy", NORMAL))
	w.economy = phase if phase in PHASES else NORMAL
	w.phase_years = int(d.get("phase_years", 0))
	w.last_shock_year = int(d.get("last_shock_year", 0))
	w.news_read_age = int(d.get("news_read_age", -1))  # added without a save version bump
	var saved: Array = d.get("seen", [])
	for id: Variant in saved:
		w.seen.append(String(id))
	return w
