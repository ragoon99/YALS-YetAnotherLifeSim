class_name Court
extends RefCounted
## Resolves the open court case (Legal.case) in one step: plead guilty for a lighter sentence,
## or go to trial with a public defender or a paid lawyer. A conviction goes on the record and
## costs the job, a rented home and any university place; a partner may leave (see go_inside).

const LAWYERS: Array[String] = ["public", "lawyer", "top"]
## Default-economy fees per lawyer tier, before the case's severity and the country.
const LAWYER_FEES: Array[int] = [0, 5000, 40000]
## How much each lawyer tier lowers the chance of a guilty verdict.
const LAWYER_DEFENSE: Array[float] = [0.0, 0.2, 0.4]
## Speaking for myself (see Abilities) is as good as this lawyer.
const MYSELF := "self"
const MYSELF_TIER := 2
const FAMILY := "family"
const BASE_CONVICTION := 0.75
const MURDER_CONVICTION := 0.85
const MIN_CONVICTION := 0.05
const MAX_CONVICTION := 0.95
const HEAT_CONVICTION_DIVISOR := 500.0
const CHARISMA_CONVICTION_DIVISOR := 500.0
const PLEA_SENTENCE := 0.6
const DEATH_PENALTY_SENTENCE := 1.5
const MINOR_SENTENCE := 0.5
const ADULT_AGE := 18
## Extra years per earlier conviction, up to REPEAT_MAX.
const REPEAT_YEARS := 1
const REPEAT_MAX := 5
## A fine instead of prison for a 0-year sentence: FINE_BASE × (max sentence + 1).
const FINE_BASE := 1000
const BREAKUP_CHANCE := 0.3
const STUDIES: Array[String] = ["university", "grad_school"]
## Hiring chance multipliers for people with a record.
const RECORD_HIRE := 0.6
const VIOLENT_HIRE := 0.35


static func has_case(state: GameState) -> bool:
	return not state.legal.case.is_empty()


static func case_crime(state: GameState) -> String:
	return String(state.legal.case.get("crime", ""))


static func prompt(state: GameState) -> String:
	var crimes := state.crimes
	var text := TextFormat.line("I'm in court, charged with %s.") \
			% crimes.charge_of(case_crime(state))
	if _death_possible(state, case_crime(state)):
		text += " " + TextFormat.line("In %s, that can mean the death penalty.") \
				% _country_name(state)
	return text


## [{"id", "label", "hint"?}]: plead guilty, or go to trial with each lawyer the player can afford, or
## speaking for myself, or once in a life have the family lawyer make it go away.
static func options(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = [
		{"id": "court:guilty", "label": TextFormat.line("Plead guilty for a lighter sentence")},
	]
	var labels: Array[String] = [
		TextFormat.line("Plead not guilty with a public defender"),
		TextFormat.line("Hire a lawyer (%s)"),
		TextFormat.line("Hire a top lawyer (%s)"),
	]
	for tier in LAWYERS.size():
		var fee := lawyer_fee(state, tier)
		if fee > 0 and state.player.money < fee:
			continue
		var label := labels[tier] % TextFormat.money(fee) if fee > 0 else labels[tier]
		out.append({"id": "court:" + LAWYERS[tier], "label": label})
	if Abilities.has(state, "logic"):
		out.append({"id": "court:" + MYSELF, "label": TextFormat.line("Speak for myself"), "hint": {
			"text": "%s %d · %s" % [Attributes.display_name("logic"), state.player.get_attr("logic"),
			TextFormat.line("as good as a top lawyer, and free")], "mood": "good"}})
	if Perks.is_ready(state, "family_lawyer"):
		out.append({"id": "court:" + FAMILY, "label": TextFormat.line("Call the family lawyer"),
				"hint": Perks.once_hint("family_lawyer")})
	return out


## Fee for a lawyer tier in the current country, for the open case.
static func lawyer_fee(state: GameState, tier: int) -> int:
	var max_years := state.crimes.sentence_range(case_crime(state))[1]
	var severity := 1.0 + max_years / 5.0
	var discount := 1.0 - Bonuses.number(state.bonuses, "lawyer_discount")
	return roundi(LAWYER_FEES[tier] * severity * Countries.factor(state, "cost") * discount)


static func conviction_chance(state: GameState, tier: int) -> float:
	var base := MURDER_CONVICTION if case_crime(state) == Crimes.MURDER else BASE_CONVICTION
	var chance := base - LAWYER_DEFENSE[tier] + state.legal.heat / HEAT_CONVICTION_DIVISOR \
			- (state.player.get_attr("charisma") - 50) / CHARISMA_CONVICTION_DIVISOR
	return clampf(chance, MIN_CONVICTION, MAX_CONVICTION)


## Option ids: "court:guilty", "court:<lawyer tier>", "court:self" or "court:family". Returns the verdict text.
static func resolve(state: GameState, option_id: String) -> String:
	var choice := option_id.trim_prefix("court:")
	var crime_id := case_crime(state)
	if choice == "guilty":
		state.legal.case = {}
		return _convict(state, crime_id, true)
	if choice == FAMILY:
		Perks.use(state, "family_lawyer")
		state.legal.case = {}
		return TextFormat.line("The family lawyer made one phone call and ate a sandwich. The case was dropped before lunch.")
	var tier := MYSELF_TIER if choice == MYSELF else LAWYERS.find(choice)
	assert(tier >= 0, "Court: unknown option " + option_id)
	# Fee and odds depend on the open case, so read them before closing it.
	var fee := lawyer_fee(state, tier) if choice != MYSELF else 0
	var convicted := state.rng.chance(conviction_chance(state, tier))
	state.legal.case = {}
	state.player.money -= fee
	var text := ""
	if fee > 0:
		text = TextFormat.line("My lawyer billed me %s.") % TextFormat.money(fee) + " "
	if convicted:
		return text + _convict(state, crime_id, false)
	state.legal.add_heat(-20)
	state.player.flags["acquitted"] = true
	state.player.add_stat("happiness", 10)
	return text + TextFormat.line("Not guilty! I walked out of court with my chin up.")


## Prison years for a conviction (0 = a fine instead).
static func sentence_years(state: GameState, crime_id: String, plea: bool) -> int:
	var range_value := state.crimes.sentence_range(crime_id)
	var years := float(state.rng.randi_range(range_value[0], range_value[1]))
	if plea:
		years *= PLEA_SENTENCE
	if Countries.law(state, "death_penalty"):
		years *= DEATH_PENALTY_SENTENCE
	if state.player.age < ADULT_AGE:
		years *= MINOR_SENTENCE
	years *= 1.0 - Bonuses.number(state.bonuses, "sentence_cut")
	var repeat := mini(state.legal.record.size() * REPEAT_YEARS, REPEAT_MAX)
	return roundi(years) + (repeat if years > 0.0 else 0)


## Hiring chance multiplier from the record (see Work).
static func hire_factor(state: GameState) -> float:
	var legal := state.legal
	if not legal.has_record():
		return 1.0
	return VIOLENT_HIRE if legal.violent_record(state.crimes) else RECORD_HIRE


static func _convict(state: GameState, crime_id: String, plea: bool) -> String:
	var legal := state.legal
	var p := state.player
	if not plea and _death_possible(state, crime_id):
		legal.record.append({"crime": crime_id, "age": p.age, "years": 0})
		legal.imprison(0)
		legal.death_row = true
		_end_outside_life(state)
		p.add_stat("happiness", -30)
		return TextFormat.line("Guilty. The judge sentenced me to death. I'm on death row.")
	var years := sentence_years(state, crime_id, plea)
	legal.record.append({"crime": crime_id, "age": p.age, "years": years})
	if years == 0:
		var max_years := state.crimes.sentence_range(crime_id)[1]
		var fine := roundi(FINE_BASE * (max_years + 1) * Countries.factor(state, "cost"))
		p.money -= fine
		p.add_stat("happiness", -5)
		return TextFormat.line("Guilty. I got probation and a %s fine, plus a criminal record.") \
				% TextFormat.money(fine)
	legal.imprison(years)
	_end_outside_life(state)
	p.add_stat("happiness", -20)
	var place := TextFormat.line("juvenile detention") if p.age < ADULT_AGE \
			else TextFormat.line("prison")
	var text := TextFormat.line("Guilty. I was sentenced to %d years in %s.") % [years, place]
	if years == 1:
		text = TextFormat.line("Guilty. I was sentenced to 1 year in %s.") % place
	return text


## What going to prison would end now, as chips for the card (see go_inside).
static func at_stake(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if state.job != null:
		out.append(BigMoments.chip(TextFormat.line("My job is gone"), false))
	if state.home != null and state.home.rented:
		out.append(BigMoments.chip(TextFormat.line("My home is gone"), false))
	if state.education.stage in STUDIES:
		out.append(BigMoments.chip(TextFormat.line("My studies are over"), false))
	return out


## The first day of a sentence, told as big moments after the verdict: the cell, and who doesn't
## wait for me. lost: from at_stake() before the verdict.
static func go_inside(state: GameState, lost: Array[Dictionary]) -> void:
	var legal := state.legal
	var about := {"name": TextFormat.line("Behind bars"), "chips": lost}
	if legal.death_row:
		about["sub"] = legal.status()
		BigMoments.tell(state, "death_row",
				TextFormat.line("My cell has a number, and now so do I."), about)
	else:
		about["sub"] = TextFormat.line("1 year") if legal.prison_years == 1 \
				else TextFormat.line("%d years") % legal.prison_years
		BigMoments.tell(state, "sentenced",
				TextFormat.line("The door closed behind me. It only has a handle on the other side."),
				about)
	for r in state.living(["partner", "spouse", "affair"]):
		if state.rng.chance(BREAKUP_CHANCE) and not Perks.comes_back(state, r):
			_leaves_me(state, r)


static func _leaves_me(state: GameState, r: Relationship) -> void:
	var about := RelationshipSystem.about(state, r)
	if r.kind != "spouse":
		r.kind = "ex"
		BigMoments.tell(state, "gave_up",
				TextFormat.line("%s stopped taking my calls.") % r.person.first_name, about)
		return
	var money := state.player.money
	var happiness := state.player.get_stat("happiness")
	Family.divorce(state, r)
	var chips := BigMoments.happiness_chips(state.player.get_stat("happiness") - happiness)
	if state.player.money < money:
		chips.append(BigMoments.chip(TextFormat.line("Half my money −%s")
				% TextFormat.money(money - state.player.money), false))
	about["chips"] = chips
	BigMoments.tell(state, "divorced",
			TextFormat.line("%s filed for divorce.") % r.person.first_name, about)


# Job, lease and university end.
static func _end_outside_life(state: GameState) -> void:
	state.job = null
	if state.home != null and state.home.rented:
		state.home = null
	var e := state.education
	if e.stage in STUDIES:
		e.stage = ""
		e.major = ""
		e.program = ""
		e.years_in_stage = 0


static func _death_possible(state: GameState, crime_id: String) -> bool:
	return crime_id == Crimes.MURDER and state.player.age >= ADULT_AGE \
			and bool(Countries.law(state, "death_penalty"))


static func _country_name(state: GameState) -> String:
	if state.countries == null or state.country.is_empty():
		return TextFormat.line("this country")
	return state.countries.short_name(state.country)
