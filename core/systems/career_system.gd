class_name CareerSystem
extends LifeSystem
## Yearly job changes: performance, work XP, promotion, firing, boom raises and recession
## layoffs with severance (see World).

const PROMOTION_PERFORMANCE := 80
const PERFORMANCE_AFTER_PROMOTION := 60
const FIRING_PERFORMANCE := 20
const FIRING_CHANCE := 0.5
const HARD_WORK_BONUS := 8
const PERFORMANCE_NOISE := 5
## Performance needed for a boom-year raise.
const RAISE_PERFORMANCE := 50
## Share of a year's salary paid out on a recession layoff.
const SEVERANCE_SHARE := 0.5
const WORK_XP := 1.0
const HARD_WORK_XP := 1.0

var careers: Careers


func _init(career_data: Careers) -> void:
	careers = career_data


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
	var fit := Careers.player_fit(state, career)
	var delta := roundi((fit - 50) / 10.0) \
			+ state.rng.randi_range(-PERFORMANCE_NOISE, PERFORMANCE_NOISE)
	if job.worked_hard_this_year:
		delta += HARD_WORK_BONUS
	job.add_performance(delta)
	job.years_in_level += 1
	var xp := (WORK_XP + (HARD_WORK_XP if job.worked_hard_this_year else 0.0)) \
			* Bonuses.xp_multiplier(state.bonuses, "work")
	for attr in top_attributes(career, 2):
		Attributes.add_xp(state.player, attr, xp)
	job.worked_hard_this_year = false
	if can_promote(job, fit, careers.level_count(job.career_id)):
		_promote(state, career, fit)
	elif job.performance < FIRING_PERFORMANCE and state.rng.chance(FIRING_CHANCE):
		state.job = null
		state.player.add_stat("happiness", -10)
		state.log_entry(TextFormat.line("I got fired. Security walked me out holding my stapler."))
	elif state.rng.chance(World.layoff_chance(state)):
		state.job = null
		state.player.add_stat("happiness", -8)
		state.log_entry(TextFormat.line(
				"The recession hit my company. I was 'restructured'. I was the structure."))
		var severance := roundi(job.salary * SEVERANCE_SHARE)
		state.player.money += severance
		state.log_entry(TextFormat.line(
				"They paid me %s in severance to leave quietly. It's working.") \
				% TextFormat.money(severance))
	else:
		_pay_change(state, job)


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


func _promote(state: GameState, career: Dictionary, fit: int) -> void:
	var job := state.job
	job.level += 1
	job.years_in_level = 0
	job.performance = PERFORMANCE_AFTER_PROMOTION
	# Never a pay cut: boom raises can lift a salary past the next level's base.
	job.salary = maxi(job.salary, Careers.local_salary(state, career, job.level, fit))
	if job.level >= careers.level_count(job.career_id):
		state.player.flags["reached_top"] = true
	state.player.add_stat("happiness", 5)
	state.log_entry(
			TextFormat.line("I was promoted to %s. New title, same chair.") % careers.title(job))
