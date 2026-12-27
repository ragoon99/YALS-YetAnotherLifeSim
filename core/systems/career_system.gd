class_name CareerSystem
extends LifeSystem
## Yearly job changes: performance, work XP, promotion, firing, boom raises and recession
## layoffs with severance (see World).

const KITCHENS: Array[String] = ["fry_cook", "chef"]
const PROMOTION_PERFORMANCE := 80
const PERFORMANCE_AFTER_PROMOTION := 60
const FIRING_PERFORMANCE := 20
const FIRING_CHANCE := 0.5
## What each way to work does in a year. "xp" multiplies the work XP.
const STYLES := {
	Job.COAST: {"performance": -4, "happiness": 2, "health": 1, "xp": 0.5},
	Job.STEADY: {"performance": 3, "happiness": 0, "health": 0, "xp": 1.0},
	Job.ALL_IN: {"performance": 10, "happiness": -3, "health": -1, "xp": 2.0},
	Job.POLITICS: {"performance": 3, "happiness": -1, "health": 0, "xp": 0.5},
}
const POLITICS_BOSS := 6
const POLITICS_COWORKERS := -2
## All in for longer than this risks burning out.
const SAFE_YEARS := 2
const BURNOUT_CHANCE := 0.25
const BURNOUT_PERFORMANCE := -15
const BURNOUT_HAPPINESS := -10
const PERFORMANCE_NOISE := 5
## Performance needed for a boom-year raise.
const RAISE_PERFORMANCE := 50
## Share of a year's salary paid out on a recession layoff.
const SEVERANCE_SHARE := 0.5
const WORK_XP := 1.0

var careers: Careers
## Both needed for coworkers; without them promotions come without a race.
var people: People
var events: EventEngine


func _init(career_data: Careers, people_factory: People = null,
		event_engine: EventEngine = null) -> void:
	careers = career_data
	people = people_factory
	events = event_engine


func on_year(state: GameState) -> void:
	state.applications.clear()
	var job := state.job
	if job == null:
		return
	var career := careers.get_career(job.career_id)
	if career.is_empty():
		# The career was removed from the data since the save.
		state.job = null
		return
	state.last_career = job.career_id
	if job.career_id in KITCHENS:
		state.count("kitchen")
	var fit := Careers.player_fit(state, career)
	var delta := roundi((fit - 50) / 10.0) \
			+ state.rng.randi_range(-PERFORMANCE_NOISE, PERFORMANCE_NOISE)
	var style: Dictionary = STYLES.get(job.style, STYLES[Job.STEADY])
	job.leverage = false
	job.race = {}  # whatever wasn't answered is over
	job.offer = {}
	delta += _live_style(state, job, style) + Crew.year_effect(state)
	job.add_performance(delta)
	job.years_in_level += 1
	var xp := WORK_XP * float(style["xp"]) \
			* Bonuses.xp_multiplier(state.bonuses, "work")
	for attr in top_attributes(career, 2):
		Attributes.add_xp(state.player, attr, xp)
	var racing := false
	if can_promote(job, fit, careers.level_count(job.career_id)):
		racing = _has_event(Advancement.RACE_EVENT) and Advancement.start_race(state)
		if not racing:
			promote(state, careers, career, fit)
	elif job.performance < FIRING_PERFORMANCE and state.rng.chance(FIRING_CHANCE):
		_lose_job(state, "fired", -10,
				TextFormat.line("I got fired. Security walked me out holding my stapler."))
	elif state.rng.chance(World.layoff_chance(state)):
		var severance := roundi(job.salary * SEVERANCE_SHARE)
		state.player.money += severance
		_lose_job(state, "laid_off", -8, TextFormat.line(
				"The recession hit my company. I was 'restructured'. I was the structure."),
				[BigMoments.chip(TextFormat.line("Severance +%s") % TextFormat.money(severance), true)])
		state.log_entry(TextFormat.line(
				"They paid me %s in severance to leave quietly. It's working.") \
				% TextFormat.money(severance))
	else:
		_pay_change(state, job)
	if state.job == null:
		return
	if not racing and _has_event(Advancement.OFFER_EVENT):
		Advancement.maybe_offer(state, people)
	Crew.on_year(state, people, racing or not job.offer.is_empty())


func money_part() -> String:
	return "severance"


func _lose_job(state: GameState, how: String, happiness: int, text: String,
		more: Array[Dictionary] = []) -> void:
	var about := job_about(state, careers)
	state.job = null
	var chips: Array[Dictionary] = [BigMoments.chip(TextFormat.line("Job gone"), false)]
	about["chips"] = chips + BigMoments.feel(state, happiness) + more
	BigMoments.tell(state, how, text, about)


## My job on a card: "My job", and "Senior Associate, 3 years" beside it.
static func job_about(state: GameState, career_data: Careers) -> Dictionary:
	var title := career_data.title(state.job)
	var years := state.player.age - state.job.started_age
	var sub := title if years < 1 or state.job.started_age < 0 \
			else TextFormat.line("%s, 1 year") % title if years == 1 \
			else TextFormat.line("%s, %d years") % [title, years]
	return {"name": TextFormat.line("My job"), "sub": sub}


## Years at a level needed before a promotion; better fit climbs faster.
static func promotion_years(fit: int) -> int:
	if fit >= 70:
		return 2
	if fit >= 40:
		return 3
	return 4


static func can_promote(job: Job, fit: int, level_count: int) -> bool:
	return job.level < level_count and job.performance >= PROMOTION_PERFORMANCE \
			and job.years_in_level >= promotion_years(fit)


## The career's highest-weighted attributes (basic stats like looks are skipped).
static func top_attributes(career: Dictionary, count: int) -> Array[String]:
	var weights: Dictionary = career.get("weights", {})
	var attrs: Array[String] = []
	for key: String in weights:
		if key in LifeConst.ATTRIBUTES:
			attrs.append(key)
	attrs.sort_custom(func(a: String, b: String) -> bool:
		var wa := float(weights[a])
		var wb := float(weights[b])
		return wa > wb or (wa == wb and a < b))
	attrs.resize(mini(count, attrs.size()))
	return attrs


## Moves the job up a level. told: false when the caller tells the story itself.
static func promote(state: GameState, career_data: Careers, career: Dictionary, fit: int,
		told := true) -> void:
	var job := state.job
	job.level += 1
	job.years_in_level = 0
	job.performance = PERFORMANCE_AFTER_PROMOTION
	var salary_before := job.salary
	# Never a pay cut: boom raises can lift a salary past the next level's base.
	job.salary = maxi(job.salary, Careers.local_salary(state, career, job.level, fit))
	if job.level >= career_data.level_count(job.career_id):
		state.player.flags["reached_top"] = true
	var chips := BigMoments.feel(state, 5)
	if told:
		var raise := job.salary - salary_before
		if raise > 0:
			chips.append(BigMoments.chip(TextFormat.line("+%s a year") % TextFormat.money(raise), true))
		BigMoments.tell(state, "promoted", TextFormat.line("I was promoted to %s. New title, same chair.")
				% career_data.title(job), {"name": TextFormat.line("My job"),
				"sub": career_data.title(job), "chips": chips})


# Boom: a raise each year for solid work. Recession: a pay freeze, said once when it starts.
func _pay_change(state: GameState, job: Job) -> void:
	var share := World.raise_share(state)
	if share > 0.0 and job.performance >= RAISE_PERFORMANCE:
		job.salary = roundi(job.salary * (1.0 + share))
		if state.world.phase_years == 1:  # later raises in the same boom go unsaid
			state.log_entry(TextFormat.line(
					"Business is booming, so I got a raise. I'll spend it before it's in my account."))
	elif state.world.economy == World.RECESSION and state.world.phase_years == 1:
		state.log_entry(TextFormat.line(
				"My company froze all raises 'until things improve'. The CEO's yacht did not freeze."))


func _has_event(id: String) -> bool:
	return events != null and not events.get_event(id).is_empty()


# What my way to work did to me this year. Returns its performance change.
func _live_style(state: GameState, job: Job, style: Dictionary) -> int:
	var p := state.player
	var delta := int(style["performance"])
	p.add_stat("happiness", int(style["happiness"]))
	p.add_stat("health", int(style["health"]))
	if job.style == Job.POLITICS:
		for r in state.living(Crew.KINDS):
			r.add_closeness(POLITICS_BOSS if r.kind == Crew.BOSS else POLITICS_COWORKERS)
		Attributes.add_xp(p, "charisma", WORK_XP * Bonuses.xp_multiplier(state.bonuses, "work"))
	job.style_years += 1
	if job.style == Job.ALL_IN and job.style_years > SAFE_YEARS \
			and state.rng.chance(BURNOUT_CHANCE):
		delta += BURNOUT_PERFORMANCE
		var chips := BigMoments.feel(state, BURNOUT_HAPPINESS)
		job.style = Job.STEADY
		job.style_years = 0
		var about := job_about(state, careers)
		about["chips"] = chips
		BigMoments.tell(state, "burned_out", TextFormat.line(
				"I burned out. I cried at a spreadsheet, and it was a happy spreadsheet. Back to steady."),
				about)
		if state.ailments != null:
			state.ailments.contract(state, "burnout")
	return delta
