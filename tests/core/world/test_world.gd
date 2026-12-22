extends GutTest
## World: the economic cycle, its factors, shocks, headlines and saving.

var headlines: Headlines
var state: GameState


func before_each() -> void:
	headlines = Headlines.new()
	headlines.load_file("res://data/headlines.json")
	state = GameState.new_life(5, 2010)
	state.player.age = 30
	state.country = "us"
	state.headline_data = headlines


func test_catalog_loads() -> void:
	assert_true(headlines.is_ready())
	assert_false(headlines.shocks.is_empty())
	for phase in World.PHASES:
		assert_ne(headlines.phase_line(state.rng, phase), "", phase)


func test_cycle_visits_every_phase_and_recessions_end() -> void:
	var seen := {}
	var longest_recession := 0
	for year in 400:
		state.world.advance(state.rng)
		seen[state.world.economy] = true
		if state.world.economy == World.RECESSION:
			longest_recession = maxi(longest_recession, state.world.phase_years)
	assert_eq(seen.size(), 3)
	assert_lt(longest_recession, 15)


func test_factors_follow_the_economy() -> void:
	assert_eq(World.hire_factor(state), 1.0)
	assert_eq(World.layoff_chance(state), 0.0)
	state.world.set_phase(World.RECESSION)
	assert_lt(World.hire_factor(state), 1.0)
	assert_gt(World.fire_factor(state), 1.0)
	assert_gt(World.layoff_chance(state), 0.0)
	assert_lt(World.investment_shift(state), 0.0)
	state.world.set_phase(World.BOOM)
	assert_gt(World.hire_factor(state), 1.0)
	assert_gt(World.investment_shift(state), 0.0)
	assert_false(state.world.set_phase("party"), "unknown phases are ignored")


func test_headlines_fit_economy_country_and_year() -> void:
	var boom_only := {"id": "a", "text": "x", "economy": ["boom"]}
	assert_false(Headlines.fits(state, boom_only))
	state.world.set_phase(World.BOOM)
	assert_true(Headlines.fits(state, boom_only))
	assert_false(Headlines.fits(state, {"id": "b", "text": "x", "countries": ["se"]}))
	assert_true(Headlines.fits(state, {"id": "c", "text": "x", "countries": ["us"]}))
	assert_false(Headlines.fits(state, {"id": "d", "text": "x", "min_year": 2040}))
	assert_false(Headlines.fits(state, {"id": "e", "text": "x", "max_year": 2001}))


func test_1960_news_has_no_modern_tech() -> void:
	state.year = 1960
	for phase in World.PHASES:
		state.world.set_phase(phase)
		for h in headlines.headlines:
			if Headlines.fits(state, h):
				assert_false(String(h["text"]).to_lower().contains("app "), h["id"])
				assert_false(String(h["text"]).to_lower().contains("influencer"), h["id"])
	var shock_ids := headlines.eligible_shocks(state).map(
			func(s: Dictionary) -> String: return s["id"])
	assert_does_not_have(shock_ids, "shock_gold_rush")


func test_system_logs_one_unseen_headline_a_year() -> void:
	var system := WorldSystem.new()
	for year in 30:
		var before := state.life_log.size()
		system.on_year(state)
		state.year += 1
		var added := state.life_log.size() - before
		assert_lte(added, 1)
		if added == 1:
			assert_eq(state.life_log[-1].get("kind"), "news")
	var unique := {}
	for id in state.world.seen:
		unique[id] = true
	assert_eq(unique.size(), state.world.seen.size(), "no repeats")
	assert_gt(state.world.seen.size(), 15)


func test_economy_runs_without_headline_data() -> void:
	state.headline_data = null
	var system := WorldSystem.new()
	for year in 50:
		system.on_year(state)
	assert_eq(state.life_log.size(), 0)
	assert_gt(state.world.phase_years, 0)


func test_shock_effects() -> void:
	state.finances.investments["stocks"] = 1000
	var index := state.finances.housing_index()
	var health := state.player.get_stat("health")
	WorldSystem.apply_shock(state, {"id": "s", "text": "x", "economy": "recession",
			"investments": -0.3, "housing": -0.2, "stats": {"health": -4}})
	assert_eq(state.world.economy, World.RECESSION)
	assert_eq(int(state.finances.investments["stocks"]), 700)
	assert_eq(state.finances.housing_index(), roundi(index * 0.8))
	assert_eq(state.player.get_stat("health"), health - 4)
	assert_eq(state.world.last_shock_year, 2010)
	assert_false(state.world.can_shock(2015))
	assert_true(state.world.can_shock(2010 + World.SHOCK_GAP))


func test_shock_reports_what_it_did_to_me() -> void:
	state.finances.investments["stocks"] = 1000
	state.player.stats["health"] = 2
	var changes := WorldSystem.apply_shock(state, {"id": "s", "text": "x",
			"investments": -0.3, "housing": -0.2, "stats": {"health": -4}})
	assert_eq(changes, {"investments": -300, "housing": -20, "health": -2})
	state.log_entry("BREAKING: x", "news", changes)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(state.to_dict()))
	assert_eq(GameState.from_dict(saved).life_log[-1]["changes"], changes)


func test_headline_is_unread_until_the_news_is_opened() -> void:
	assert_eq(Headlines.unread(state), "")
	state.log_entry("Old news.", "news")
	state.player.age += 1
	assert_eq(Headlines.unread(state), "", "last year's headline is not new")
	state.log_entry("New news.", "news")
	state.log_entry("Something of mine.")
	assert_eq(Headlines.unread(state), "New news.")
	assert_eq(String(Headlines.told(state)[0]["text"]), "New news.", "newest first")
	state.world.news_read_age = state.player.age
	assert_eq(Headlines.unread(GameState.from_dict(state.to_dict())), "", "saved as read")


func test_headlines_split_after_the_first_sentence() -> void:
	var text := "BREAKING: Stocks fall 4.5% in {city}! People are sad."
	assert_eq(Headlines.first_sentence(text), "Stocks fall 4.5% in {city}!")
	assert_eq(Headlines.after_first(text), "People are sad.")
	assert_eq(Headlines.first_sentence("Only one."), "Only one.")
	assert_eq(Headlines.after_first("Only one."), "")


func test_round_trip_and_news_log_kind() -> void:
	state.world.set_phase(World.BOOM)
	state.world.seen.append("news_cat_mayor")
	state.world.last_shock_year = 2005
	state.log_entry("Headline", "news")
	state.log_entry("My line")
	var back := GameState.from_dict(state.to_dict())
	assert_eq(back.world.to_dict(), state.world.to_dict())
	assert_eq(back.life_log[-2].get("kind"), "news")
	assert_false(back.life_log[-1].has("kind"))
	var old := state.to_dict()
	old.erase("world")
	assert_eq(GameState.from_dict(old).world.economy, World.NORMAL)
