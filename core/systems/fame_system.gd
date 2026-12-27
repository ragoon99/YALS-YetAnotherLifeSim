class_name FameSystem
extends LifeSystem
## Yearly fame changes: fame fades, fame careers add to it, followers drift away without posts
## (faster in prison), and brand deals pay when popular enough.

const FAME_DECAY := 0.12
## Followers lost every year anyway, and extra without a post.
const CHURN := 0.05
const IDLE_FOLLOWER_LOSS := 0.08
const PRISON_FOLLOWER_LOSS := 0.2
## Fame per job level per year in a fame career, and followers per level squared.
const CAREER_FAME := 1.5
const CAREER_FOLLOWERS := 300


func on_year(state: GameState) -> void:
	var fame := state.fame
	var p := state.player
	var posted := fame.used_this_year.any(func(u: String) -> bool: return u.begins_with("post:"))
	fame.used_this_year.clear()
	fame.add_fame(-fame.fame * FAME_DECAY)
	if state.legal.in_prison():
		fame.add_followers(-roundi(fame.followers * PRISON_FOLLOWER_LOSS))
	else:
		var loss := CHURN + (0.0 if posted else IDLE_FOLLOWER_LOSS)
		fame.add_followers(-roundi(fame.followers * loss))
	var job := state.job
	if job != null and job.career_id in Social.FAME_CAREERS:
		fame.add_fame(job.level * CAREER_FAME)
		fame.add_followers(job.level * job.level * CAREER_FOLLOWERS)
	# A big following keeps a name known even without anything new.
	fame.fame = maxf(fame.fame, follower_fame(fame.followers))
	fame.peak_fame = maxi(fame.peak_fame, fame.level())
	var income := sponsor_income(state)
	if income > 0:
		p.money += income
		fame.sponsor_total += income


func money_part() -> String:
	return "fame"


## Fame that a following alone keeps up: 0 below 1,000, 20 at 10k, 40 at 1M, 60 at 100M.
static func follower_fame(followers: int) -> float:
	if followers < 1000:
		return 0.0
	return clampf(10.0 * log(float(followers)) / log(10.0) - 20.0, 0.0, Fame.MAX_FAME)


## Yearly brand deal money right now (0 when not sponsored, in prison or after a scandal).
static func sponsor_income(state: GameState) -> int:
	var fame := state.fame
	if not fame.sponsored or fame.followers < Social.SPONSOR_MIN or state.legal.in_prison():
		return 0
	if fame.last_scandal >= 0 \
			and state.player.age - fame.last_scandal < Social.SCANDAL_SPONSOR_YEARS:
		return 0
	return roundi(fame.followers * Social.SPONSOR_RATE * Countries.factor(state, "salary"))
