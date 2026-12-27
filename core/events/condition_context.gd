class_name ConditionContext
extends RefCounted
## Functions callable from condition expressions. Keep names short and readable for writers.
## Unknown stat/attribute keys return 0 instead of crashing (the linter reports them).

const DESK_JOBS: Array[String] = ["software_engineer", "accountant", "graphic_designer",
		"journalist", "lawyer", "management_consultant", "politician"]

## Lives finished on this account; set by Milestones (0 for events).
var lives: int = 0

var _state: GameState


func _init(state: GameState) -> void:
	_state = state


func has_flag(key: String) -> bool:
	return _state.player.has_flag(key)


func has_trait(key: String) -> bool:
	return key in _state.player.traits


func stat(key: String) -> int:
	return _state.player.stats.get(key, 0)


func attr(key: String) -> int:
	return _state.player.attributes.get(key, 0)


func seen(event_id: String) -> bool:
	return _state.seen_events.has(event_id)


## True if the player has a living relation of this kind ("spouse", "friend"…).
func has_relation(kind: String) -> bool:
	return not _state.living([kind]).is_empty()


func relation_count(kind: String) -> int:
	return _state.living([kind]).size()


## My mother or father is alive.
func has_parent() -> bool:
	return not _state.living(["mother", "father"]).is_empty()


func in_school() -> bool:
	return _state.education.in_school()


## "", "primary", "secondary", "university" or "grad_school".
func school_stage() -> String:
	return _state.education.stage


## The school club the player is in ("drama", "sports"...), "" if none.
func club() -> String:
	return _state.education.club


func class_president() -> bool:
	return _state.education.title == "class_president"


func grades() -> int:
	return _state.education.grades


## "high_school", "bachelor", "law", "medical" or "mba".
func has_degree(id: String) -> bool:
	return id in _state.education.degrees


func has_job() -> bool:
	return _state.job != null


## A promotion race or a job offer is waiting for an answer (see Advancement).
func has_race() -> bool:
	return _state.job != null and not _state.job.race.is_empty()


func has_offer() -> bool:
	return _state.job != null and not _state.job.offer.is_empty()


## A job at a desk, with colleagues, meetings and a fridge.
func desk_job() -> bool:
	return career() in DESK_JOBS


## Career id, or "" without a job.
func career() -> String:
	return _state.job.career_id if _state.job != null else ""


## 1 = entry level; 0 without a job.
func job_level() -> int:
	return _state.job.level if _state.job != null else 0


## 0 without a job.
func performance() -> int:
	return _state.job.performance if _state.job != null else 0


func retired() -> bool:
	return _state.retired


## Uses the asset catalog when loaded (items count toward net worth).
func net_worth() -> int:
	return Estate.net_worth(_state, _state.assets)


func owns_home() -> bool:
	return _state.home != null and _state.home.is_owned()


func rents() -> bool:
	return _state.home != null and _state.home.rented


func with_parents() -> bool:
	return FinanceSystem.living_situation(_state) == "parents"


func has_car() -> bool:
	return not _state.cars.is_empty()


## Tier 1–4 of the best car; 0 without a car.
func car_tier() -> int:
	var car := Money.best_car(_state, _state.assets)
	return Money.car_tier(_state.assets, car) if car != null else 0


## Tier 1–4 of the current home, rented or owned; 0 without one.
func home_tier() -> int:
	return Money.home_tier(_state, _state.assets)


func credit_score() -> int:
	return _state.finances.credit_score


func has_investments() -> bool:
	return _state.finances.has_investments()


## Shares lost half, I kept them, and now they're worth more than I paid.
func diamond_hands() -> bool:
	return not CompanyEvents.milestone_company(_state, "diamond_hands").is_empty()


## Shares I bought at the highest price ever have lost half.
func bought_the_top() -> bool:
	return not CompanyEvents.milestone_company(_state, "bought_the_top").is_empty()


func has_mortgage() -> bool:
	return _state.home != null and _state.home.mortgage > 0


## Highest net worth reached in this life (updated each year).
func peak_net_worth() -> int:
	return maxi(_state.peak_net_worth, net_worth())


## The player's highest attribute value.
func max_attr() -> int:
	var best := 0
	for key: String in LifeConst.ATTRIBUTES:
		best = maxi(best, _state.player.get_attr(key))
	return best


## How many attributes are at n or above.
func attrs_at_least(n: int) -> int:
	var count := 0
	for key: String in LifeConst.ATTRIBUTES:
		if _state.player.get_attr(key) >= n:
			count += 1
	return count


## Living children with closeness of at least n.
func kids_close(n: int) -> int:
	var close := _state.living(["child"]).filter(
			func(r: Relationship) -> bool: return r.closeness >= n)
	return close.size()


## True when the player's job is at its career's top level.
func top_of_career() -> bool:
	var job := _state.job
	if job == null or _state.careers == null:
		return false
	return job.level >= _state.careers.level_count(job.career_id)


func lives_played() -> int:
	return lives


## Graduated a university or grad degree with grades of 85+.
func honors() -> bool:
	return has_flag("honors")


## Country the player lives in now ("" without country data).
func country() -> String:
	return _state.country


func city() -> String:
	return _state.city


## True when living outside the country of birth.
func abroad() -> bool:
	return not _state.country.is_empty() and _state.country != _state.player.country


## A law of the current country: "drinking_age" (int), "gambling", "death_penalty" (bool).
func law(key: String) -> Variant:
	return Countries.law(_state, key)


func can_drink() -> bool:
	return _state.player.age >= int(Countries.law(_state, "drinking_age"))


func in_prison() -> bool:
	return _state.legal.in_prison()


func has_record() -> bool:
	return _state.legal.has_record()


func convictions() -> int:
	return _state.legal.record.size()


## Prison years from all sentences in this life (parole and escapes not subtracted).
func years_sentenced() -> int:
	var total := 0
	for r in _state.legal.record:
		total += int(r["years"])
	return total


## Police attention, 0–100.
func heat() -> int:
	return _state.legal.heat


## True when some crimes are still unsolved (an arrest is possible).
func wanted() -> bool:
	return not _state.legal.unsolved.is_empty() or _state.legal.fugitive


func fugitive() -> bool:
	return _state.legal.fugitive


func death_row() -> bool:
	return _state.legal.death_row


func in_gang() -> bool:
	return _state.legal.gang


## Prison behavior, 0–100.
func behavior() -> int:
	return _state.legal.behavior


## Successful prison escapes in this life.
func escapes() -> int:
	return _state.legal.escapes


## Crimes pulled off without getting caught in this life.
func crimes_done() -> int:
	return _state.legal.crimes_done


## True while the player has the ailment (ailments.json id), diagnosed or not.
func has_ailment(id: String) -> bool:
	return _state.health.has(id)


## How far an addiction has come: 0 none, 1 a habit, 2 a problem, 3 out of control.
func addiction_stage(id: String) -> int:
	return _state.health.stage_of(id)


## True if the player has had the ailment at any point in this life.
func had_ailment(id: String) -> bool:
	return id in _state.health.history


## Different ailments had in this life (a second flu doesn't count twice).
func ailments_had() -> int:
	return _state.health.history.size()


## Current ailments, diagnosed or not.
func ailment_count() -> int:
	return _state.health.ailments.size()


## True while the player has any addiction.
func addicted() -> bool:
	if _state.ailments == null:
		return false
	return _state.health.ailments.any(
			func(a: Dictionary) -> bool: return _state.ailments.is_addiction(a["id"]))


## True if a treatment ever cured this ailment in this life.
func cured(id: String) -> bool:
	return id in _state.health.cured


## Longest current sober streak after a cured addiction; 0 without one.
func sober_years() -> int:
	var best := 0
	for id: String in _state.health.sober:
		best = maxi(best, int(_state.health.sober[id]))
	return best


## Years with at least one workout in this life.
func workout_years() -> int:
	return _state.health.workout_years


## Worked out this year or last year.
func fit() -> bool:
	return _state.health.fit(_state.player.age)


func surgeries() -> int:
	return _state.health.surgeries


func has_pet() -> bool:
	return not _state.leisure.mine().is_empty()


func pet_count() -> int:
	return _state.leisure.mine().size()


## True if any current pet is of this kind (pets.json id).
func has_pet_kind(kind: String) -> bool:
	return _state.leisure.mine().any(func(p: Dictionary) -> bool: return p["kind"] == kind)


## Bond with the favorite pet, 0 without pets.
func pet_bond() -> int:
	var pet := _state.leisure.favorite()
	return int(pet["bond"]) if not pet.is_empty() else 0


## Pets that died in this life.
func pets_lost() -> int:
	return _state.leisure.pets_lost


## Oldest age any of this life's pets reached.
func oldest_pet() -> int:
	return _state.leisure.oldest_pet


## Skill 0–100 in a hobby (hobbies.json id); 0 if never taken up.
func hobby_level(id: String) -> int:
	return _state.leisure.skill(id)


func has_hobby(id: String) -> bool:
	return _state.leisure.hobbies.has(id)


## Best skill across hobbies.
func max_hobby() -> int:
	return _state.leisure.max_skill()


## How many hobbies are at skill n or above.
func hobbies_at_least(n: int) -> int:
	var count := 0
	for id: String in _state.leisure.hobbies:
		count += int(_state.leisure.skill(id) >= n)
	return count


## Competitions and performances won in this life.
func hobby_wins() -> int:
	return _state.leisure.wins


## Fame 0–100.
func fame() -> int:
	return _state.fame.level()


func peak_fame() -> int:
	return _state.fame.peak_fame


func followers() -> int:
	return _state.fame.followers


## Fame of at least Fame.FAMOUS (55).
func famous() -> bool:
	return _state.fame.level() >= Fame.FAMOUS


## True if the player has an account on this platform (platforms.json id).
func on_platform(id: String) -> bool:
	return id in _state.fame.platforms


func on_social_media() -> bool:
	return not _state.fame.platforms.is_empty()


## Went through my old posts lately.
func tidied_posts() -> bool:
	return _state.fame.has_tidied(_state.player.age)


func scandals() -> int:
	return _state.fame.scandals


func virals() -> int:
	return _state.fame.virals


## Famous generations in a row, ending with this one (0 if this life isn't famous yet).
func famous_generations() -> int:
	return _state.dynasty.famous_streak(_state.fame.peak_fame)


## Partners ever had: partners, spouses, exes and affairs, living or not.
func partners_had() -> int:
	var kinds := ["partner", "spouse", "ex", "affair"]
	return _state.relations.filter(func(r: Relationship) -> bool: return r.kind in kinds).size()


## Jobs started in this life (part-time included).
func jobs_held() -> int:
	return _state.jobs_held


## Countries lived in, the birth country included.
func countries_lived() -> int:
	var seen := {}
	for c in _state.countries_lived:
		seen[c] = true
	for c: String in [_state.player.country, _state.country]:
		if not c.is_empty():
			seen[c] = true
	return seen.size()


## 1 for a family's first life, 2 for its first heir…
func generation() -> int:
	return _state.dynasty.generation


## Family reputation, -100 to 100.
func reputation() -> int:
	return _state.dynasty.reputation


## Generations in a row (this one included) with the same latest career; 0 without one.
func career_streak() -> int:
	return _state.dynasty.career_streak(_state.last_career)


func student_debt() -> int:
	return _state.debt


## I promised nobody anything (see Love.promised).
func single() -> bool:
	return Love.promised(_state) == null


## Years my partner or spouse and I have been together; 0 without one.
func years_together() -> int:
	for r in _state.living(["spouse", "partner"]):
		var since := r.together_age if r.together_age != Relationship.NEVER else r.met_age
		return _state.player.age - since
	return 0


## See GameState.tally.
func tally(what: String) -> int:
	return int(_state.tally.get(what, 0))


## Years I helped at that place (see Volunteer).
func helped(place: String) -> int:
	return int(_state.leisure.helped.get(place, 0))


## Finished a degree after school, not counting one I had when I took over from a parent.
func degree_earned() -> bool:
	return _state.education.degrees.filter(func(id: String) -> bool:
		return id != "high_school").size() > int(has_flag("came_with_degree"))


## Moved to another country myself, however often.
func moved_abroad() -> bool:
	return not _state.countries_lived.is_empty()
