extends GutTest
## Fame and social media: data, posting, scandals, the yearly FameSystem, brand deals, effects,
## conditions, hiring/dating help, the family's famous streak and saving.

var social: Social
var state: GameState


func before_all() -> void:
	social = Social.new()
	social.load_file("res://data/platforms.json")


func before_each() -> void:
	state = GameState.new_life(1, 2020)  # every platform has launched
	state.social_data = social
	state.player.age = 25
	state.player.money = 10000


func test_data_is_valid() -> void:
	assert_eq(Social.validate(DataLoader.load_dict("res://data/platforms.json")),
			[] as Array[String])


func test_validate_reports_bad_data() -> void:
	var problems := " ".join(Social.validate({
		"platforms": [{"id": "p", "name": "P", "growth": -1}],
		"styles": [{"id": "s", "attr": "luck", "stat": "looks", "viral": 2}],
		"trends": [{"id": "soup"}],
		"ideas": [{"id": "i", "on": "p", "year": "pet", "style": "x", "trend": "tea"}],
	}))
	for needle: String in ["blurb", "growth", "tagline", "exactly one of attr", "viral", "scandal_text",
			"are for adults", "exactly one of on", "unknown style", "unknown topic", "too few ideas",
			"no idea about 'soup'", "extras must be", "too few 'good'"]:
		assert_string_contains(problems, needle)


func test_tiers() -> void:
	assert_eq(Fame.tier_for(0), "Nobody")
	assert_eq(Fame.tier_for(30), "Known")
	assert_eq(Fame.tier_for(Fame.FAMOUS), "Famous")
	assert_eq(Fame.tier_for(100), "Superstar")


func test_photos_to_look_good_in_are_for_adults() -> void:
	state.fame.platforms.append("glimpse")
	var seen := {13: false, 17: false, 18: false}
	for age: int in seen:
		state.player.age = age
		for year in range(2020, 2050):  # the ideas change every year
			state.year = year
			seen[age] = seen[age] or "social:post:glimpse:g_light" in _option_ids()
	assert_eq(seen, {13: false, 17: false, 18: true})


func test_join_then_post_once_a_year_per_platform() -> void:
	assert_has(_activity_ids(), "social")
	assert_does_not_have(_option_ids(), "social:delete", "nothing to delete yet")
	Activities.do_option(state, People.new(), "social:join:glimpse")
	assert_eq(state.fame.platforms, ["glimpse"] as Array[String])
	var ids := _option_ids()
	assert_has(ids, "social:post:glimpse:any")
	assert_does_not_have(ids, "social:join:glimpse")
	Activities.do_option(state, People.new(), "social:post:glimpse:any")
	assert_false(_option_ids().any(func(id: String) -> bool:
		return id.begins_with("social:post:glimpse")), "once a year")
	assert_has(state.fame.used_this_year, "post:glimpse")


func test_platforms_open_in_their_launch_year() -> void:
	state.year = 1990
	assert_does_not_have(_activity_ids(), "social", "no social media before any platform")
	state.year = 2006
	assert_has(_activity_ids(), "social")
	var joins := _option_ids().filter(func(id: String) -> bool: return id.begins_with("social:join:"))
	assert_eq(joins, ["social:join:yapper", "social:join:linkedout"])
	Activities.do_option(state, People.new(), "social:join:yapper")
	state.year = 1990  # an account keeps the activity open (only reachable through old saves)
	assert_has(_activity_ids(), "social")


func test_good_posts_grow_followers_and_big_accounts_saturate() -> void:
	for attr in LifeConst.ATTRIBUTES:
		state.player.attributes[attr] = 100
	state.fame.platforms.append("glimpse")
	var gains: Array[int] = []
	for start: int in [0, 1000000]:
		state.fame.followers = start
		state.fame.used_this_year.clear()
		social.do_option(state, "social:post:glimpse:any")
		gains.append(state.fame.followers - start)
	assert_gt(gains[0], 0)
	assert_lt(gains[1], 1000000 / 10, "a million followers don't grow by 20% a post")


func test_scandal_costs_followers_job_and_sponsors() -> void:
	var careers := Careers.new()
	careers.load_files("res://data/careers.json", "res://data/majors.json")
	state.job = careers.hire(state, careers.get_career("actor"))
	var performance := state.job.performance
	state.fame.followers = 100000
	Effects.apply(state, {"scandal": true})
	assert_eq(state.fame.followers, 75000)
	assert_eq(state.fame.scandals, 1)
	assert_eq(state.job.performance, maxi(0, performance + Social.SCANDAL_PERFORMANCE))
	assert_eq(FameSystem.sponsor_income(state), 0, "sponsors stay away for a while")
	state.player.age += Social.SCANDAL_SPONSOR_YEARS
	assert_gt(FameSystem.sponsor_income(state), 0)


func test_yearly_decay_churn_and_brand_deals() -> void:
	var system := FameSystem.new()
	state.fame.fame = 50.0
	state.fame.followers = 200000
	system.on_year(state)
	assert_almost_eq(state.fame.fame, 50.0 * (1.0 - FameSystem.FAME_DECAY), 0.01)
	var expected := 200000 - roundi(200000 * (FameSystem.CHURN + FameSystem.IDLE_FOLLOWER_LOSS))
	assert_eq(state.fame.followers, expected)
	assert_eq(state.player.money, 10000 + roundi(expected * Social.SPONSOR_RATE))
	assert_eq(state.fame.sponsor_total, roundi(expected * Social.SPONSOR_RATE))
	social.do_option(state, "social:sponsors")
	assert_false(state.fame.sponsored)
	assert_eq(FameSystem.sponsor_income(state), 0)


func test_followers_keep_a_name_known() -> void:
	assert_eq(FameSystem.follower_fame(500), 0.0)
	assert_almost_eq(FameSystem.follower_fame(1000000), 40.0, 0.01)
	state.fame.followers = 1000000
	FameSystem.new().on_year(state)
	assert_gte(state.fame.fame, FameSystem.follower_fame(state.fame.followers))


func test_fame_careers_and_prison() -> void:
	var system := FameSystem.new()
	var job := Job.new()
	job.career_id = "musician"
	job.level = 3
	state.job = job
	system.on_year(state)
	assert_eq(state.fame.followers, 9 * FameSystem.CAREER_FOLLOWERS)
	var expected := maxf(3 * FameSystem.CAREER_FAME, FameSystem.follower_fame(2700))
	assert_almost_eq(state.fame.fame, expected, 0.01)
	state.job = null
	state.fame.followers = 1000
	state.legal.imprison(2)
	system.on_year(state)
	assert_eq(state.fame.followers, 800)
	assert_does_not_have(_activity_ids(), "social")


func test_fame_helps_hiring_only_in_fame_careers() -> void:
	state.fame.fame = 100.0
	assert_almost_eq(Social.hire_factor(state, "actor"), 1.5, 0.001)
	assert_eq(Social.hire_factor(state, "accountant"), 1.0)


func test_effects_conditions_and_text() -> void:
	assert_eq(Effects.validate({"followers": 0.5}), "")
	assert_ne(Effects.validate({"fame": "lots"}), "")
	assert_ne(Effects.validate({"scandal": false}), "")
	Effects.apply(state, {"followers": 2000})
	Effects.apply(state, {"followers": 0.5})
	Effects.apply(state, {"fame": 60})
	state.fame.platforms.append("yapper")
	assert_eq(state.fame.followers, 3000)
	assert_true(Conditions.evaluate(
			"followers() == 3000 and fame() == 60 and famous() and peak_fame() == 60", state))
	assert_true(Conditions.evaluate("on_platform('yapper') and on_social_media()", state))
	assert_true(Conditions.evaluate("scandals() == 0 and virals() == 0", state))
	assert_eq(StoryText.format(state, "{followers} fans"), "3,000 fans")


func test_famous_streak_and_reputation() -> void:
	state.fame.add_fame(60.0)
	assert_eq(state.dynasty.famous_streak(state.fame.peak_fame), 1)
	state.dynasty.record_death(state)
	assert_eq(state.dynasty.ancestors[-1]["fame"], 60)
	assert_eq(state.dynasty.reputation, Dynasty.FAMOUS_REP)
	assert_eq(state.dynasty.famous_streak(70), 2)
	assert_eq(state.dynasty.famous_streak(10), 0)
	var copy := Dynasty.from_dict(state.dynasty.to_dict())
	assert_eq(copy.ancestors[-1]["fame"], 60)


func test_round_trip_and_migration() -> void:
	state.fame.add_fame(33.5)
	state.fame.add_followers(4321)
	state.fame.platforms.append("clipclop")
	state.fame.sponsored = false
	state.fame.scandals = 1
	state.fame.last_scandal = 24
	state.fame.used_this_year.append("post:clipclop")
	state.fame.tidied_at = 24
	state.fame.happened = {"left": 7}
	var json := JSON.stringify(state.to_dict(), "", true, true)
	var copy := GameState.from_dict(JSON.parse_string(json))
	assert_eq(copy.fame.to_dict(), state.fame.to_dict())
	var old := state.to_dict()
	old["version"] = 10
	old.erase("fame")
	var migrated: Dictionary = SaveIO.migrate(old)
	assert_eq(migrated["version"], GameState.SAVE_VERSION)
	assert_eq(GameState.from_dict(migrated).fame.followers, 0)


func test_session_and_summaries() -> void:
	var session := LifeSession.new(state, EventEngine.new(), People.new(), Interactions.new(),
			Careers.new(), Assets.new(), null, null, null, null, null, social)
	assert_eq(state.social_data, social)
	state.fame.used_this_year.append("post:glimpse")
	state.fame.followers = 50000
	session.age_up()
	assert_eq(state.fame.used_this_year, [] as Array[String])
	assert_false(session.activity_prompt("social").is_empty())
	var lines: Array = session.money_summary()["lines"]
	assert_true(lines.any(func(l: String) -> bool: return "Brand deals" in l))
	assert_eq(LifeSummary.build(state)["followers"], state.fame.peak_followers)


func _activity_ids() -> Array:
	return Activities.available(state).map(func(a: Dictionary) -> String: return a["id"])


func _option_ids() -> Array:
	return Activities.options(state, "social").map(
			func(o: Dictionary) -> String: return o["id"])
