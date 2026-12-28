class_name Prison
extends RefCounted
## What the player can do inside: behave, work out, study, join or leave a gang, ask for
## parole (after half the sentence, or at once with Short Memory) and try to escape. Death row only
## allows appeals.
## Each action can be used once a year (Legal.used_this_year).

const BEHAVE := 15
const GANG_BEHAVIOR := -10
const LEAVE_GANG_HEALTH := -10
const WORKOUT_XP := 2.0
const STUDY_XP := 2.0
const PAROLE_BASE := 0.35
const PAROLE_BEHAVIOR_DIVISOR := 100.0
const PAROLE_GANG := -0.15
const PAROLE_MAX := 0.85
const ESCAPE_DC := 75
const ESCAPE_GANG := 0.05
const ESCAPE_MAX := 0.9
const ESCAPE_FAIL_YEARS := 2
const ESCAPE_FAIL_BEHAVIOR := -30
const ESCAPE_DEATH := 0.05
const APPEAL_CHANCE := 0.15
## Years served after a death sentence is commuted.
const COMMUTED_YEARS := 25


## [{"id", "label"}] prison actions available now (ids "prison:<action>").
static func available(state: GameState) -> Array[Dictionary]:
	var legal := state.legal
	var out: Array[Dictionary] = []
	if legal.death_row:
		_add(out, legal, "appeal", TextFormat.line("File an appeal"))
		return out
	_add(out, legal, "behave", TextFormat.line("Keep my head down"))
	_add(out, legal, "workout", TextFormat.line("Work out in the yard"))
	_add(out, legal, "study", TextFormat.line("Study in the library"))
	if legal.gang:
		_add(out, legal, "leave_gang", TextFormat.line("Leave the gang"))
	else:
		_add(out, legal, "join_gang", TextFormat.line("Join a gang"))
	if can_ask_parole(state):
		_add(out, legal, "parole", TextFormat.line("Ask for parole"))
	_add(out, legal, "escape", TextFormat.line("Try to escape"))
	return out


static func can_ask_parole(state: GameState) -> bool:
	var legal := state.legal
	return legal.prison_years > 0 \
			and (legal.served * 2 >= legal.sentence or Perks.has(state, "short_memory"))


static func parole_chance(state: GameState) -> float:
	var legal := state.legal
	var chance := PAROLE_BASE + (legal.behavior - 50) / PAROLE_BEHAVIOR_DIVISOR
	if legal.gang:
		chance += PAROLE_GANG
	return clampf(chance, 0.0, PAROLE_MAX)


static func escape_chance(state: GameState) -> float:
	var p := state.player
	var value := (p.get_attr("fitness") + p.get_attr("logic")) / 2
	var chance := Attributes.check_chance(value, ESCAPE_DC) \
			+ Bonuses.number(state.bonuses, "escape_bonus")
	if state.legal.gang:
		chance += ESCAPE_GANG
	return minf(chance, ESCAPE_MAX)


## Short description shown above the confirm button.
static func prompt(state: GameState, action: String) -> String:
	match action:
		"parole":
			return TextFormat.line("The parole board will look at my behavior. Mine is %d/100.") \
					% state.legal.behavior
		"escape":
			return TextFormat.line(
					"If they catch me, I get %d more years. If they shoot me, I get none.") \
					% ESCAPE_FAIL_YEARS
		"join_gang":
			return TextFormat.line("Protection, friends and trouble, in one package.")
		"appeal":
			return TextFormat.line("My lawyer says appeals rarely work. My lawyer is also free.")
	return TextFormat.line("Another day inside.")


## Uses a prison action. Returns the result text.
static func act(state: GameState, action: String) -> String:
	var legal := state.legal
	var p := state.player
	legal.used_this_year.append(action)
	match action:
		"behave":
			legal.add_behavior(BEHAVE)
			return TextFormat.line("I kept my head down and my bunk tidy. The guards noticed.")
		"workout":
			Attributes.add_xp(p, "fitness", WORKOUT_XP * Bonuses.xp_multiplier(state.bonuses))
			p.add_stat("health", 2)
			return TextFormat.line("I did push-ups until the yard bell rang.")
		"study":
			Attributes.add_xp(p, "logic", STUDY_XP * Bonuses.xp_multiplier(state.bonuses))
			p.add_stat("smarts", 1)
			return TextFormat.line(
					"I read everything in the prison library, including the law books.")
		"join_gang":
			legal.gang = true
			legal.add_behavior(GANG_BEHAVIOR)
			return TextFormat.line(
					"I joined a gang. I have a nickname now and I'm not allowed to say it.")
		"leave_gang":
			legal.gang = false
			p.add_stat("health", LEAVE_GANG_HEALTH)
			return TextFormat.line("I left the gang. They gave me a going-away beating.")
		"parole":
			return _parole(state)
		"escape":
			return _escape(state)
		"appeal":
			return _appeal(state)
	push_error("Prison: unknown action " + action)
	return ""


## A successful escape: out, wanted, and the rest of the sentence remembered.
static func escaped(state: GameState) -> String:
	var legal := state.legal
	var p := state.player
	var left := legal.prison_years
	legal.release()
	# Remembered for a recapture (see CrimeSystem).
	legal.sentence = left
	legal.fugitive = true
	legal.escapes += 1
	legal.heat = Legal.MAX_HEAT
	p.add_stat("happiness", 15)
	return TextFormat.line("I went over the wall at night. I'm free, and very much wanted.")


## A failed escape: extra years, or rarely death.
static func caught_escaping(state: GameState) -> String:
	var legal := state.legal
	var p := state.player
	if state.rng.chance(ESCAPE_DEATH) and Perks.die(state, "a failed prison escape"):
		return TextFormat.line("The searchlight found me halfway over the wall.")
	legal.prison_years += ESCAPE_FAIL_YEARS
	legal.sentence += ESCAPE_FAIL_YEARS
	legal.add_behavior(ESCAPE_FAIL_BEHAVIOR)
	p.add_stat("health", -10)
	return TextFormat.line("The guards caught me in the laundry truck. %d more years.") \
			% ESCAPE_FAIL_YEARS


static func _add(out: Array[Dictionary], legal: Legal, action: String, label: String) -> void:
	if action not in legal.used_this_year:
		out.append({"id": "prison:" + action, "label": label})


static func _parole(state: GameState) -> String:
	if not state.rng.chance(parole_chance(state)):
		state.player.add_stat("happiness", -5)
		return TextFormat.line(
				"Parole denied. The board said I 'lack remorse'. I lack a lot of things.")
	state.legal.release()
	state.count("served")
	state.player.add_stat("happiness", 15)
	return TextFormat.line("Parole granted! I walked out with a bus ticket and a plastic bag.")


static func _escape(state: GameState) -> String:
	if state.rng.chance(escape_chance(state)):
		return escaped(state)
	return caught_escaping(state)


static func _appeal(state: GameState) -> String:
	if not state.rng.chance(APPEAL_CHANCE):
		return TextFormat.line("Appeal denied. The clock keeps ticking.")
	state.legal.death_row = false
	state.legal.imprison(COMMUTED_YEARS)
	state.player.flags["commuted"] = true
	state.player.add_stat("happiness", 20)
	return TextFormat.line(
			"My death sentence was commuted to %d years. I've never loved a judge more.") \
			% COMMUTED_YEARS
