class_name Kindness
extends RefCounted
## What I do for somebody changes their own stats (an interaction's "them", see Interactions).
## Good things count once a year each and make them at most MOST_A_YEAR happier; unkind ones always
## count. Every year their happiness moves back towards what's normal for them. Health and looks
## never change, or presents would keep my mom alive forever.

const HAPPINESS := "happiness"
const STATS: Array[String] = [HAPPINESS, "smarts"]
const MOST_A_YEAR := 8
## The three sizes of gift count as one good thing.
const GIFT := "gift"
const GIFT_HAPPINESS := 2
const LOVED_GIFT_HAPPINESS := 5
## Share of the way back to their normal happiness each year.
const DRIFT := 1.0 / 3.0
## Being this happy they forget me more slowly.
const HAPPY := 75
const HAPPY_DECAY := 1
const UNHAPPY := 30


## act: what counts once a year. them: {stat: change}. False when it was something good that
## doesn't count any more this year.
static func apply(r: Relationship, act: String, them: Dictionary) -> bool:
	var good := them.values().any(func(add: Variant) -> bool: return int(add) > 0)
	if good and is_used_up(r, act, them):
		return false
	for stat: String in them:
		var add := int(them[stat])
		if stat == HAPPINESS:
			_change_happiness(r, add)
		else:
			r.person.add_stat(stat, add)
	if good:
		r.kind_acts.append(act)
	return true


static func is_used_up(r: Relationship, act: String, them: Dictionary) -> bool:
	return act in r.kind_acts or (int(them.get(HAPPINESS, 0)) > 0
			and r.happiness_from_me >= MOST_A_YEAR)


static func is_unhappy(r: Relationship) -> bool:
	return r.person.get_stat(HAPPINESS) < UNHAPPY


## A new year: everything counts again, and they get over the last one.
static func on_year(r: Relationship) -> void:
	r.kind_acts.clear()
	r.happiness_from_me = 0
	if r.usual_happiness == Relationship.NOT_CHANGED:
		return
	var gap := r.usual_happiness - r.person.get_stat(HAPPINESS)
	r.person.add_stat(HAPPINESS, signi(gap) * maxi(roundi(absi(gap) * DRIFT), 1))


## Closeness lost this year, of what somebody neither happy nor unhappy would lose.
static func decay(r: Relationship, usual: int) -> int:
	return maxi(usual - HAPPY_DECAY, 0) if r.person.get_stat(HAPPINESS) >= HAPPY else usual


static func _change_happiness(r: Relationship, add: int) -> void:
	var before := r.person.get_stat(HAPPINESS)
	if r.usual_happiness == Relationship.NOT_CHANGED:
		r.usual_happiness = before
	if add <= 0:
		r.person.add_stat(HAPPINESS, add)
		return
	r.person.add_stat(HAPPINESS, mini(add, MOST_A_YEAR - r.happiness_from_me))
	r.happiness_from_me += r.person.get_stat(HAPPINESS) - before
