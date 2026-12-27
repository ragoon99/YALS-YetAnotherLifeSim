class_name CrimeSystem
extends LifeSystem
## Yearly crime and prison changes: heat fades, unsolved crimes can lead to an arrest,
## fugitives get caught, prison time is served, and death row can end in an execution.

const HEAT_DECAY := 15
const FUGITIVE_HEAT_DECAY := 5
## Yearly arrest chance with unsolved crimes: heat / ARREST_DIVISOR.
const ARREST_DIVISOR := 300.0
const FUGITIVE_MIN_ARREST := 0.25
## Years added to what was left when a fugitive is caught.
const RECAPTURE_YEARS := 2
const RECAPTURE_BEHAVIOR := 20
const PRISON_HAPPINESS := -5
const GANG_BEHAVIOR := -5
const RELEASE_HAPPINESS := 10
const EXECUTION_CHANCE := 0.12

var crimes: Crimes


func _init(crime_data: Crimes) -> void:
	crimes = crime_data


func on_year(state: GameState) -> void:
	var legal := state.legal
	var p := state.player
	legal.used_this_year.clear()
	if legal.death_row:
		if state.rng.chance(EXECUTION_CHANCE):
			p.alive = false
			p.flags["death_cause"] = "execution"
		return
	if legal.prison_years > 0:
		_serve_year(state)
		return
	legal.add_heat(-(FUGITIVE_HEAT_DECAY if legal.fugitive else HEAT_DECAY))
	if legal.fugitive:
		var chance := maxf(legal.heat / ARREST_DIVISOR, FUGITIVE_MIN_ARREST)
		if state.rng.chance(chance):
			_recapture(state)
		return
	if not legal.unsolved.is_empty() and state.rng.chance(legal.heat / ARREST_DIVISOR):
		state.log_entry(crimes.arrest(state, crimes.worst(legal.unsolved)))


func money_part() -> String:
	return "court"


## Yearly arrest chance right now (for the sim and tests).
static func arrest_chance(state: GameState) -> float:
	var legal := state.legal
	if legal.unsolved.is_empty():
		return 0.0
	return legal.heat / ARREST_DIVISOR


func _serve_year(state: GameState) -> void:
	var legal := state.legal
	var p := state.player
	legal.served += 1
	legal.prison_years -= 1
	p.add_stat("happiness", PRISON_HAPPINESS)
	if legal.gang:
		legal.add_behavior(GANG_BEHAVIOR)
	if legal.prison_years > 0:
		return
	var served := legal.served
	legal.release()
	state.count("served")
	legal.heat = 0
	BigMoments.tell(state, "released",
			TextFormat.line("I was released after 1 year. The air smells different.") if served == 1
			else TextFormat.line("I was released after %d years. The air smells different.") % served,
			{"name": TextFormat.line("Free again"), "chips": BigMoments.feel(state, RELEASE_HAPPINESS)})


func _recapture(state: GameState) -> void:
	var legal := state.legal
	var years := maxi(legal.sentence, 1) + RECAPTURE_YEARS
	legal.fugitive = false
	legal.imprison(years)
	legal.behavior = RECAPTURE_BEHAVIOR
	state.job = null
	if state.home != null and state.home.rented:
		state.home = null
	BigMoments.tell(state, "caught",
			TextFormat.line("The police found me. I'm back inside for %d years.") % years,
			{"name": TextFormat.line("Caught"), "chips": BigMoments.feel(state, -20)})
