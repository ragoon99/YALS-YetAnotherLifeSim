extends GutTest
## The bosses of companies: a part of their story a year, the owners' vote and the endings.

var assets: Assets
var people: People
var state: GameState
var market: StockMarket


func before_each() -> void:
	assets = Assets.new()
	assets.load_file("res://tests/fixtures/assets.json")
	assets.companies.load_file("res://data/companies.json")
	people = People.new()
	people.load_names("res://data/names.json")
	state = GameState.new()
	state.player.age = 30
	state.player.money = 100000
	state.year = 2020
	LifeSession.new(state, EventEngine.new(), people, Interactions.new(), Careers.new(), assets)
	market = state.finances.stocks


func _own(id: String, count := 12) -> void:
	market._companies[id]["shares"] = count
	market._companies[id]["cost"] = count * 30


# A year of the market that can't end in a bankruptcy.
func _year() -> void:
	state.year += 1
	state.player.age += 1
	for id: String in market._companies:
		market._companies[id]["high"] = 1.0
	Stocks.year(state, assets, people)


func _until_vote(id: String) -> void:
	_own(id)
	for i in StockMarket.PARTS:
		_year()


func _view(id: String) -> Dictionary:
	return CompanyStories.view(state, assets, id)


func test_every_company_has_a_boss_from_the_start() -> void:
	for id: String in market.listed(assets.companies):
		var view := _view(id)
		assert_false(view.is_empty(), id)
		assert_string_starts_with(view["since"], "Ha")
		assert_true(ResourceLoader.exists("res://assets/icons/art/bosses/%s.svg" % id), id)
	assert_eq(_view(Companies.FUND), {})


func test_a_story_waits_until_i_own_shares_then_tells_a_part_a_year() -> void:
	_year()
	assert_eq(_view("blorp")["parts"], [])
	assert_eq(_view("blorp")["next"][0], "The story starts when I own shares")
	_own("blorp")
	_year()
	_year()
	var view := _view("blorp")
	assert_eq(view["story"], "Her story: The Button, part 2")
	assert_eq(view["runs"], "Runs Blorp")
	assert_eq((view["parts"] as Array).size(), 2)
	assert_eq(view["parts"][0]["age"], 33)
	assert_eq(view["parts"][1]["age"], 32)
	assert_eq(view["parts"][0]["percent"], market.percent("blorp"))
	assert_eq(view["next"][0], "Part 3 comes next year")


func test_a_boss_waiting_for_their_story_does_not_grow_ancient() -> void:
	market.boss("blorp")["since"] = state.year - 60
	_year()
	assert_eq(_view("blorp")["since"], "Has run Blorp for 30 years")


func test_the_owners_vote_comes_up_in_the_last_part() -> void:
	_until_vote("blorp")
	market._companies["blorp"]["high"] = 1000.0
	var found := CompanyEvents.pick(state, assets)
	assert_eq(found, {"id": "vote", "target": 0, "company": "blorp"})
	assert_true(CompanyEvents.is_valid(state, assets, found))
	var view := CompanyEvents.view(state, assets, found)
	assert_eq(view["text"], "She wants the red button on every phone. My 12 shares get a vote.")
	assert_eq(view["card"]["relation"], "The Button, part 4")
	assert_eq(view["choices"][0]["hint"]["mood"], "risky")
	CompanyEvents.resolve(state, assets, found, 1)
	assert_eq(market.boss("blorp")["vote"], "against")
	assert_false(CompanyEvents.is_valid(state, assets, found))


func test_votes_come_three_years_apart_and_the_others_decide_between() -> void:
	_until_vote("blorp")
	market._companies["blorp"]["high"] = 1000.0
	assert_eq(CompanyEvents.pick(state, assets)["id"], "vote")
	for years: int in [1, 2]:
		assert_ne(CompanyEvents._vote(market, state.player.age + years).get("id", ""), "vote")
	var copy := StockMarket.from_dict(JSON.parse_string(JSON.stringify(market.to_dict())))
	assert_eq(copy.vote_age, state.player.age)
	assert_eq(CompanyEvents._vote(market, state.player.age + 3)["id"], "vote")
	_year()
	assert_has(["for", "against"], market.boss("blorp")["vote"], "decided without me")


func test_a_vote_for_it_moves_the_price_more_than_one_against() -> void:
	for side: String in ["for", "against"]:
		var limits: Dictionary = StockMarket.ENDINGS[side]
		for i in 12:
			before_each()
			market._tales = LifeRng.new(i)
			_until_vote("blorp")
			market.vote("blorp", side)
			_year()
			if not market.is_trading("blorp"):
				continue
			var range_of: Array = limits[market.boss("blorp")["good"]]
			assert_between(market.percent("blorp"), floori(float(range_of[0]) * 100) - 2,
					ceili(float(range_of[1]) * 100) + 2)


func test_the_ending_is_in_the_log_and_a_new_boss_follows() -> void:
	_until_vote("blorp")
	CompanyStories.vote(state, "blorp", 2)
	assert_has(["for", "against"], market.boss("blorp")["vote"])
	_year()
	var ending := String(_view("blorp")["parts"][0]["text"])
	assert_true(state.life_log.any(func(e: Dictionary) -> bool: return e["text"] == ending))
	assert_eq(_view("blorp")["story"], "Her story: The Button, the end")
	_year()
	var view := _view("blorp")
	assert_ne(view["name"], "Juno Blink")
	assert_not_null(view["person"])
	assert_eq(view["since"], "New at Blorp")
	assert_eq((view["parts"] as Array).size(), 1)
	assert_false(String(view["parts"][0]["text"]).contains("{"))


func test_nobody_runs_a_bankrupt_company_and_somebody_new_does_later() -> void:
	market._companies["blorp"]["back"] = state.year + 2
	market._companies["blorp"]["boss"] = {}
	assert_eq(_view("blorp"), {})
	_year()
	assert_eq(_view("blorp"), {})
	_year()
	_year()
	assert_true(String(_view("blorp")["story"]).contains(" story: "))
	assert_not_null(_view("blorp")["person"])


func test_stories_survive_saving_and_go_on_the_same() -> void:
	_until_vote("blorp")
	CompanyStories.vote(state, "blorp", 0)
	_year()
	_year()
	var copy := GameState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	LifeSession.new(copy, EventEngine.new(), people, Interactions.new(), Careers.new(), assets)
	assert_eq(CompanyStories.view(copy, assets, "blorp")["name"], _view("blorp")["name"])
	for of: GameState in [state, copy]:
		of.year += 1
		Stocks.year(of, assets, people)
	var views: Array[String] = []
	for of: GameState in [state, copy]:
		var view := CompanyStories.view(of, assets, "blorp")
		view.erase("person")
		views.append(str(view))
	assert_eq(views[0], views[1])


func test_later_stories_never_run_twice_at_once() -> void:
	for id: String in market._companies:
		var c: Dictionary = market._companies[id]
		if c.has("boss"):
			c["boss"] = {}
	_year()
	var seen: Array[int] = []
	for id: String in market._companies:
		if not market.boss(id).is_empty():
			var story := int(market.boss(id)["story"])
			assert_does_not_have(seen, story)
			seen.append(story)
	assert_gt(seen.size(), 0)
