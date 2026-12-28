class_name Advancement
extends RefCounted
## Getting ahead at work: asking the boss for a raise or a promotion, the race against a
## coworker for a promotion, and job offers from elsewhere. The race and offers are manual
## events ("office": "race" / "offer") whose choices are resolved here.

const RACE_EVENT := "promotion_race"
const OFFER_EVENT := "job_offer"
const MIN_CHANCE := 0.05
const MAX_CHANCE := 0.95
## Raises: odds at performance 50 and closeness 50, how long until the next try.
const RAISE_BASE := 0.5
const RAISE_YEARS := 3
const HIGH_RAISE := 0.12
const HIGH_PENALTY := 0.25
const LEVERAGE := 0.2
const RECESSION_PENALTY := 0.15
const PROMOTION_PERFORMANCE := 60
const IMPROVE_PERFORMANCE := 4
## Race: move bonuses, and how many points ahead make it certain.
const OUTWORK := 10
const OUTWORK_HEALTH := -5
const SABOTAGE := 20
const CAUGHT_CHANCE := 0.3
const OWED_HELP := 8
const RACE_SPREAD := 50.0
const RIVAL_SCORE: Array[int] = [48, 68]
const LOST_PERFORMANCE := 72
## After losing a race the next chance comes a year later, whatever the usual wait.
const RETRY_YEARS := 1
const OFFER_CHANCE := 0.1
const OFFER_PERFORMANCE := 70
const OFFER_YEARS := 5
const OFFER_RAISE: Array[float] = [0.1, 0.2]


static func can_ask_raise(state: GameState) -> bool:
	var job := state.job
	if job == null or not job.crew:
		return false
	return job.leverage or Perks.can_insist(state) or (state.player.age > job.started_age
			and state.player.age - job.asked_age >= RAISE_YEARS)


## share: 0.05 or HIGH_RAISE.
static func raise_chance(state: GameState, share: float) -> float:
	var job := state.job
	var boss := Crew.boss(state)
	var chance := RAISE_BASE + (job.performance - 50) / 125.0
	if boss != null:
		chance += (boss.closeness - 50) / 200.0 + _mood_bonus(state, boss)
	chance += Employer.raise_bonus(state)
	if job.leverage:
		chance += LEVERAGE
	if state.world.economy == World.RECESSION:
		chance -= RECESSION_PENALTY
	if share >= HIGH_RAISE:
		chance -= HIGH_PENALTY
	return clampf(chance, MIN_CHANCE, MAX_CHANCE)


## What moves the odds: [{"text", "good"}], the biggest reasons first.
static func raise_reasons(state: GameState) -> Array[Dictionary]:
	var job := state.job
	var boss := Crew.boss(state)
	var out: Array[Dictionary] = []
	if job.leverage:
		out.append({"text": TextFormat.line("Another company wants me"), "good": true})
	out.append({"text": TextFormat.line("My performance is %d%%") % job.performance,
			"good": job.performance >= 50})
	if boss != null:
		if boss.closeness != 50:
			out.append({"text": (TextFormat.line("%s likes me") if boss.closeness > 50
					else TextFormat.line("%s and I aren't close")) % boss.person.first_name,
					"good": boss.closeness > 50})
		var bonus := _mood_bonus(state, boss)
		if bonus != 0.0:
			out.append({"text": Crew.mood_line(state, boss)["text"], "good": bonus > 0.0})
	var company := Employer.raise_bonus(state)
	if company != 0.0:
		out.append({"text": Employer.raise_reason(state), "good": company > 0.0})
	if state.world.economy == World.RECESSION:
		out.append({"text": TextFormat.line("There's a recession"), "good": false})
	return out


static func ask_raise(state: GameState, boss: Relationship, share: float) -> Dictionary:
	var job := state.job
	var won := state.rng.chance(raise_chance(state, share))
	job.asked_age = state.player.age
	job.leverage = false
	if won:
		state.player.flags.erase("boss_said_no")
		var gained := roundi(job.salary * share)
		job.salary += gained
		state.player.add_stat("happiness", 6)
		return _result(boss, true, TextFormat.line("%s said yes"),
				TextFormat.line("I got a raise. %s sighed, opened a drawer and took out a stamp "
						+ "I didn't know existed.") % boss.person.first_name,
				[{"text": TextFormat.line("Salary +%s") % TextFormat.money(gained),
						"kind": "positive"}], "I asked for a raise and got it.")
	state.player.add_stat("happiness", -4)
	boss.add_closeness(-2)
	return _result(boss, false, TextFormat.line("%s said no"),
			TextFormat.line("I asked for a raise. %s showed me the budget. It was a drawing of a "
					+ "smaller budget.") % boss.person.first_name,
			[_ask_again(state, state.player.age + RAISE_YEARS)], "I asked for a raise and got a no.")


static func can_ask_promotion(state: GameState) -> bool:
	var job := state.job
	return job != null and job.crew and job.race.is_empty() and job.years_in_level >= 1 \
			and job.performance >= PROMOTION_PERFORMANCE \
			and job.level < state.careers.level_count(job.career_id)


static func promotion_chance(state: GameState) -> float:
	var boss := Crew.boss(state)
	var close := boss.closeness - 50 if boss != null else 0
	return clampf((state.job.performance - PROMOTION_PERFORMANCE) / 100.0 + close / 200.0,
			MIN_CHANCE, 0.5)


static func ask_promotion(state: GameState, boss: Relationship) -> Dictionary:
	if state.rng.chance(promotion_chance(state)):
		state.player.flags.erase("boss_said_no")
		var before := state.job.salary
		var rival := Crew.contender(state)
		if rival != null:
			rival.add_closeness(-10)
		_promote(state)
		return _result(boss, true, TextFormat.line("%s said yes"),
				TextFormat.line("I asked for a promotion and %s forgot to say no.")
						% boss.person.first_name,
				_promotion_chips(state, before), "I asked for a promotion and got it.")
	boss.add_closeness(-3)
	state.player.add_stat("happiness", -3)
	return _result(boss, false, TextFormat.line("%s said no"),
			TextFormat.line("I asked for a promotion. %s laughed, then saw my face, then laughed again.")
					% boss.person.first_name, [_ask_again(state, state.player.age + 1)],
			"I asked for a promotion and got a no.")


# When I can ask the boss again after a no.
static func _ask_again(state: GameState, age: int) -> Dictionary:
	if Perks.hear_no(state):
		return {"text": "%s · %s" % [TextFormat.line("Stubborn Streak"),
				TextFormat.line("ask again now")], "kind": "positive"}
	return {"text": TextFormat.line("Ask again at %d") % age, "kind": "neutral"}


## Shows what the boss wants from people (their value), and helps a little.
static func ask_improve(state: GameState, boss: Relationship) -> Dictionary:
	var known := Crew.VALUES_KNOWN in boss.marks
	Crew.mark(boss, Crew.VALUES_KNOWN)
	boss.add_closeness(2)
	state.job.add_performance(IMPROVE_PERFORMANCE)
	var text := TextFormat.line("I asked %s how to do better. I got a list. It had chapters.") \
			% boss.person.first_name
	var value := Crew.value_of(state, boss)
	if not known and not value.is_empty():
		text = StoryText.format(state, value["text"], boss)
	return {"text": text, "success": true, "rolled": false,
			"memory": "I asked what I could do better."}


## The small line under a boss action that has its own odds: {"text", "mood"}.
static func hint(state: GameState, special: String) -> Dictionary:
	match special:
		"raise":
			var out := _odds_hint(raise_chance(state, 0.0))
			if state.job.asked_age > Job.NEVER:
				out["text"] = "%s · %s" % [out["text"],
						TextFormat.line("last asked at %d") % state.job.asked_age]
			return out
		"promotion":
			return _odds_hint(promotion_chance(state))
		"improve":
			return {"text": TextFormat.line("Shows what they want from me"), "mood": "plain"}
	return {}


## Starts the race for a promotion I've earned. False when nobody else wants it.
static func start_race(state: GameState) -> bool:
	var rival := Crew.contender(state)
	if rival == null:
		return false
	state.job.race = {
		"score": state.rng.randi_range(RIVAL_SCORE[0], RIVAL_SCORE[1]),
		"line": String(state.rng.pick(state.office_data.texts("race_lines"))),
	}
	state.pending_events.append({"id": RACE_EVENT, "target": rival.person.id})
	return true


## My score against job.race["score"], both 0-100.
static func race_score(state: GameState) -> int:
	var boss := Crew.boss(state)
	var close := boss.closeness if boss != null else 50
	var score := state.job.performance * 0.45 + close * 0.25 \
			+ state.player.get_attr("charisma") * 0.2
	if _helper(state) != null:
		score += OWED_HELP
	return clampi(roundi(score), 0, 100)


## Why I could win, under my bar.
static func race_note(state: GameState) -> String:
	var helper := _helper(state)
	if helper != null:
		return TextFormat.line("%s puts in a good word for me") % helper.person.first_name
	if state.player.get_attr("charisma") < 50:
		return TextFormat.line("Better work, worse small talk")
	return TextFormat.line("Good work, good small talk")


## The title waiting at the next level.
static func next_title(state: GameState) -> String:
	var next := Job.new()
	next.career_id = state.job.career_id
	next.level = state.job.level + 1
	return state.careers.title(next)


static func resolve_event(state: GameState, people: People, kind: String, choice: int,
		target: Relationship) -> Dictionary:
	var out := _race(state, choice, target) if kind == "race" \
			else _answer_offer(state, people, choice)
	state.log_entry(out["text"])
	return out


## Rarely, after good years, another company writes. Saved on the job until answered.
static func maybe_offer(state: GameState, people: People) -> void:
	var job := state.job
	var age := state.player.age
	if not job.crew or job.performance < OFFER_PERFORMANCE or age - job.offer_age < OFFER_YEARS \
			or age - job.started_age < 2 or state.world.economy == World.RECESSION \
			or not state.office_data.makes_offers(job.career_id) \
			or not state.rng.chance(OFFER_CHANCE):
		return
	var rng := state.rng
	var career := state.careers.get_career(job.career_id)
	var level := mini(job.level + 1, state.careers.level_count(job.career_id))
	var fit := Careers.player_fit(state, career)
	var better := roundi(job.salary * (1.0 + lerpf(OFFER_RAISE[0], OFFER_RAISE[1], rng.randf())))
	var gender := people.random_gender(rng)
	var moods := state.office_data.moods_for(Crew.BOSS, "")
	var mood: Dictionary = rng.pick(moods)
	job.offer_age = age
	job.offer = {
		"company": String(rng.pick(state.office_data.companies(job.career_id))),
		"level": level,
		"salary": maxi(better, Careers.local_salary(state, career, level, fit)),
		"boss": people.random_first_name(rng, gender, Countries.region(state, state.country)),
		"gender": gender,
		"mood": String(mood["id"]),
	}
	var employer := Employer.pick(state, job.career_id, Employer.OFFER_CHANCE, job.employer)
	job.offer["employer"] = employer
	if not employer.is_empty():
		job.offer["company"] = state.assets.companies.name_of(employer)
	state.pending_events.append({"id": OFFER_EVENT, "target": 0})


## Rows comparing my job with the offer: [label, now, then, how "then" compares: 1 better,
## 0 the same, -1 worse].
static func offer_rows(state: GameState) -> Array[Array]:
	var job := state.job
	var offer := job.offer
	var there := Job.new()
	there.career_id = job.career_id
	there.level = offer["level"]
	var boss := Crew.boss(state)
	var here := "–"
	var boss_mood := {}
	if boss != null:
		boss_mood = state.office_data.mood(boss.mood)
		here = boss.person.first_name
		if boss_mood.has("short"):
			here = "%s, %s" % [here, TextFormat.line(boss_mood["short"])]
	var new_mood := state.office_data.mood(offer["mood"])
	var friend: Relationship = null
	for r in Crew.coworkers(state):
		if r.closeness >= 60 and (friend == null or r.closeness > friend.closeness):
			friend = r
	var calmer := signi(roundi(100.0 * (float(new_mood.get("raise", 0.0))
			- float(boss_mood.get("raise", 0.0)))))
	return [
		[TextFormat.line("Salary"), TextFormat.money(job.salary),
				TextFormat.money(offer["salary"]), signi(int(offer["salary"]) - job.salary)],
		[TextFormat.line("Title"), state.careers.title(job), state.careers.title(there),
				signi(there.level - job.level)],
		[TextFormat.line("Boss"), here,
				"%s, %s" % [offer["boss"], TextFormat.line(new_mood["short"])], calmer],
		[TextFormat.line("People"), TextFormat.line("%s, my friend") % friend.person.first_name
				if friend != null else TextFormat.line("Nobody close"),
				TextFormat.line("Nobody yet"), 0 if friend == null else -1],
	]


static func _race(state: GameState, choice: int, rival: Relationship) -> Dictionary:
	var job := state.job
	var theirs := int(job.race["score"])
	var mine := race_score(state)
	var helper := _helper(state)
	var rival_name := rival.person.first_name
	match choice:
		0:
			mine += OUTWORK
			state.player.add_stat("health", OUTWORK_HEALTH)
		1:
			if state.rng.chance(CAUGHT_CHANCE):
				state.job = null
				state.player.add_stat("happiness", -12)
				return _result(rival, false, TextFormat.line("%s saw me"),
						TextFormat.line("I broke %s's demo on camera. I was out of the building "
								+ "before lunch.") % rival_name,
						[{"text": TextFormat.line("Fired"), "kind": "negative"}])
			mine += SABOTAGE
		2:
			_lose(state, rival)
			rival.add_closeness(20)
			Crew.mark(rival, Crew.OWES_ME)
			return _result(rival, true, TextFormat.line("%s got the chair"),
					TextFormat.line("I let %s have the promotion. They're my boss now, and they "
							+ "know who to thank.") % rival_name,
					[{"text": TextFormat.line("Owes me one"), "kind": "positive"}])
	if helper != null:
		helper.marks.erase(Crew.OWES_ME)
	var chance := clampf(0.5 + (mine - theirs) / RACE_SPREAD, MIN_CHANCE, MAX_CHANCE)
	if state.rng.chance(chance):
		var before := job.salary
		rival.add_closeness(-15)
		_promote(state)
		return _result(null, true, TextFormat.line("The chair is mine"),
				TextFormat.line("I won the promotion. The chair squeaks. %s congratulated me with a "
						+ "clenched jaw.") % rival_name, _promotion_chips(state, before))
	_lose(state, rival)
	state.player.add_stat("happiness", -8)
	return _result(rival, false, TextFormat.line("%s got the chair"),
			TextFormat.line("%s got the promotion and is my boss now. They've already adjusted the "
					+ "chair.") % rival_name, [])


static func _lose(state: GameState, rival: Relationship) -> void:
	var job := state.job
	job.race = {}
	job.performance = mini(job.performance, LOST_PERFORMANCE)
	var fit := Careers.player_fit(state, state.careers.get_career(job.career_id))
	job.years_in_level = maxi(job.years_in_level,
			CareerSystem.promotion_years(fit) - RETRY_YEARS)
	Crew.make_boss(state, rival)


static func _answer_offer(state: GameState, people: People, choice: int) -> Dictionary:
	var job := state.job
	var offer := job.offer
	var boss := Crew.boss(state)
	job.offer = {}
	match choice:
		0:
			var gained := int(offer["salary"]) - job.salary
			state.job = _hired_away(state, people, job, offer)
			state.jobs_held += 1
			state.player.add_stat("happiness", 6)
			return _result(Crew.boss(state), true, TextFormat.line("A new start"),
					TextFormat.line("I said yes to %s. New desk, new people, same me.")
							% offer["company"],
					[{"text": state.careers.title(state.job), "kind": "positive"},
					{"text": TextFormat.line("Salary +%s") % TextFormat.money(gained),
							"kind": "positive"}])
		1:
			job.leverage = true
			return _result(boss, true, "",
					TextFormat.line("I let it slip that %s wants me. Loudly. Near my boss's door.")
							% offer["company"], [])
	if boss != null:
		boss.add_closeness(8)
	return _result(boss, true, TextFormat.line("I stayed"),
			TextFormat.line("I turned down %s. Word got around that I'm loyal.") % offer["company"],
			[])


static func _hired_away(state: GameState, people: People, old: Job, offer: Dictionary) -> Job:
	var job := Job.new()
	job.career_id = old.career_id
	job.level = offer["level"]
	job.salary = offer["salary"]
	job.style = old.style
	job.employer = String(offer.get("employer", ""))
	job.started_age = state.player.age
	job.offer_age = state.player.age
	state.job = job
	Crew.sync(state, people)
	var boss := Crew.boss(state)
	if boss != null:
		boss.person.first_name = offer["boss"]
		boss.person.gender = offer["gender"]
		boss.mood = offer["mood"]
	return job


static func _promote(state: GameState) -> void:
	state.job.race = {}
	state.job.contender = 0
	var career := state.careers.get_career(state.job.career_id)
	CareerSystem.promote(state, state.careers, career, Careers.player_fit(state, career), false)


static func _promotion_chips(state: GameState, before: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = [{"text": state.careers.title(state.job), "kind": "positive"}]
	if state.job.salary > before:
		out.append({"text": TextFormat.line("Salary +%s")
				% TextFormat.money(state.job.salary - before), "kind": "positive"})
	return out


static func _helper(state: GameState) -> Relationship:
	for r in Crew.coworkers(state):
		if Crew.OWES_ME in r.marks and r.person.id != state.job.contender:
			return r
	return null


static func _mood_bonus(state: GameState, boss: Relationship) -> float:
	return float(state.office_data.mood(boss.mood).get("raise", 0.0))


static func _odds_hint(chance: float) -> Dictionary:
	if chance >= 0.65:
		return {"text": TextFormat.line("Good odds"), "mood": "good"}
	if chance >= 0.35:
		return {"text": TextFormat.line("A fair chance"), "mood": "risky"}
	return {"text": TextFormat.line("A long shot"), "mood": "bad"}


# What the outcome sheet shows. title may hold a "%s" for the person's name.
static func _result(r: Relationship, good: bool, title: String, text: String,
		chips: Array[Dictionary], memory := "") -> Dictionary:
	if r != null and title.contains("%s"):
		title = title % r.person.first_name
	return {
		"text": text, "success": good, "rolled": false, "title": title,
		"person": r.person if r != null else null, "chips": chips, "memory": memory,
	}
