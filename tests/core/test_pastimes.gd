extends GutTest
## Parties, volunteering, odd jobs, quiet time, the time capsule and the fortune teller.

static var pastimes: Pastimes
static var events: EventEngine
static var generator: LifeGenerator
static var careers: Careers
static var assets: Assets
static var pets: Pets
static var headlines: Headlines
var session: LifeSession
var state: GameState


func before_all() -> void:
	pastimes = Pastimes.new()
	pastimes.load_file()
	events = EventEngine.new()
	events.load_dir("res://data/events")
	generator = LifeGenerator.new()
	generator.load_data("res://data/names.json", "res://data/traits.json")
	generator.load_countries("res://data/countries.json")
	careers = Careers.new()
	careers.load_files("res://data/careers.json", "res://data/majors.json")
	assets = Assets.new()
	assets.load_file("res://data/assets.json")
	assets.companies.load_file("res://data/companies.json")
	assets.valuables.load_file()
	pets = Pets.new()
	pets.load_file("res://data/pets.json")
	headlines = Headlines.new()
	headlines.load_file("res://data/headlines.json")


func before_each() -> void:
	_start(generator.create(5, 1990, {"stork_place": ["us", ""]}))
	_age(30)


func after_all() -> void:
	TextFormat.currency_symbol = "$"


# Parties --------------------------------------------------------------------------------------

func test_the_closest_are_invited_and_closeness_decides_who_comes() -> void:
	state.relations.clear()
	for i in 20:
		_person("friend", 100 - i)
	_person("rival", 90)
	_person("friend", 5)
	_person("friend", 99).away = true
	var home := pastimes.find("parties", "home")
	var invited := Party.guests(state, home)
	assert_eq(invited.size(), 12)
	assert_eq(invited[0].closeness, 100)
	assert_true(invited.all(func(r: Relationship) -> bool: return r.kind == "friend" and not r.away))
	assert_almost_eq(Party.coming_chance(invited[11]), 0.89, 0.001)
	var before := invited.map(func(r: Relationship) -> int: return r.closeness)
	var text := session.do_activity("party:home")
	assert_false(text.is_empty())
	var came: Array = state.leisure.extra["came"]
	assert_eq(state.leisure.extra["of"], 12)
	for i in 12:
		var gained := invited[i].closeness - int(before[i])
		assert_eq(gained, mini(5, 100 - int(before[i])) if invited[i].person.id in came else 0)
	assert_eq(session.activity_options("party").size(), 0, "one a year")


func test_my_partner_is_always_invited() -> void:
	state.relations.clear()
	for i in 20:
		_person("friend", 90)
	var home := pastimes.find("parties", "home")
	var wife := _person("spouse", Party.WELCOME)
	assert_eq(Party.guests(state, home)[0], wife)
	wife.ill = true
	assert_does_not_have(Party.guests(state, home), wife)
	wife.ill = false
	wife.closeness = Party.WELCOME - 1
	assert_does_not_have(Party.guests(state, home), wife)


func test_a_party_with_only_small_guests_still_has_its_moment() -> void:
	state.relations.clear()
	state.leisure.extra = {"came": [], "of": 0, "chips": []}
	Party._queue_moment(state, [], "", {"happiness": 0, "money": 0})
	assert_true(Party.is_waiting(state))
	assert_has(Party.MOMENTS, state.leisure.last_moment)


func test_a_party_moment_comes_first_and_survives_a_save() -> void:
	for i in 12:
		_person("friend", 95)
	state.pending_events.append({"id": "volunteer_thanks", "target": 0})
	session.do_activity("party:home")
	assert_true(Party.is_waiting(state))
	assert_eq(state.pending_events.size(), 2)
	var party := state.leisure.party.duplicate(true)
	_reload()
	assert_true(Party.is_waiting(state), "still the party after a restart")
	assert_eq(state.leisure.party["came"], party["came"])
	assert_eq(state.leisure.party["change"], party["change"])
	assert_true(String(session.current_event()["id"]).begins_with("party_"))
	session.choose(0)
	assert_eq(state.pending_events.size(), 1)
	assert_eq(session.current_event()["id"], "volunteer_thanks")


func test_nobody_to_invite_and_nobody_comes() -> void:
	state.relations.clear()
	assert_true(_option("party", "party:dinner")["off"])
	assert_string_contains(session.do_activity("party:home"), "Nobody came.")
	var asleep := _person("friend", 30)
	var empty := 0
	for i in 40:
		state.leisure.used_this_year.clear()
		state.pending_events.clear()
		asleep.closeness = 30
		state.relations.assign([asleep])  # not who I met at the last one
		if session.do_activity("party:dinner").begins_with("Nobody came."):
			empty += 1
			assert_false(state.leisure.extra.has("came"))
	assert_gt(empty, 8)


func test_a_child_asks_and_mom_decides() -> void:
	_age(8)
	var mom := state.living(["mother"] as Array[String])[0]
	assert_eq(Party.host(state), mom)
	var row := session.activities().filter(func(a: Dictionary) -> bool: return a["id"] == "party")
	assert_eq(row[0]["label"], "Birthday party")
	var asked := session.activity_options("party")
	assert_eq(asked.size(), 3)
	assert_gt(int(asked[0]["chance"]), int(asked[2]["chance"]))
	mom.closeness = 100
	var easy := Party.yes_chance(state, pastimes.find("parties", "cake"))
	mom.closeness = 10
	assert_lt(Party.yes_chance(state, pastimes.find("parties", "cake")), easy)
	var answers := {}
	for i in 40:
		state.leisure.used_this_year.clear()
		mom.closeness = 50
		var money := state.player.money
		session.do_activity("party:sleepover")
		assert_eq(state.player.money, money, "it costs me nothing")
		assert_eq(state.pending_events.size(), 0, "no moment for a child")
		answers[mom.closeness] = true
	assert_true(answers.has(52), "a no still brings us closer")
	assert_true(answers.has(50))


func test_teens_pay_and_cannot_rent_a_hall() -> void:
	_age(15)
	var ids := session.activity_options("party").map(func(o: Dictionary) -> String: return o["id"])
	assert_eq(ids, ["party:dinner", "party:home"])


# Volunteering ---------------------------------------------------------------------------------

func test_two_saturdays_a_year_and_a_limit_for_the_name() -> void:
	state.dynasty.reputation = 0
	for year in 20:
		state.leisure.used_this_year.clear()
		for i in 3:
			session.do_activity("help:soup")
		assert_eq(Volunteer.saturdays_left(state), 0)
	assert_eq(state.dynasty.reputation, Volunteer.NAME_SATURDAYS)
	assert_eq(Volunteer.years_at(state, "soup"), 20)
	var thanks := state.pending_events.filter(
			func(p: Dictionary) -> bool: return p["id"] == Volunteer.THANKS)
	assert_eq(thanks.size(), 1, "once a life")
	session.choose(0)
	assert_eq(state.dynasty.reputation, Volunteer.NAME_MOST)
	Volunteer.add_name(state, 50)
	assert_eq(state.dynasty.reputation, Volunteer.NAME_MOST)


func test_the_shelter_dog_needs_room() -> void:
	var asked := 0
	for i in 60:
		state.leisure.used_this_year.clear()
		state.event_last_age.erase(Volunteer.DOG)
		session.do_activity("help:shelter")
		if state.pending_events.any(func(p: Dictionary) -> bool: return p["id"] == Volunteer.DOG):
			asked += 1
			state.pending_events.assign(state.pending_events.filter(
					func(p: Dictionary) -> bool: return p["id"] != Volunteer.DOG))
	assert_between(asked, 5, 30)
	state.pending_events.assign([{"id": Volunteer.DOG, "target": 0}])
	session.choose(0)
	assert_eq(state.leisure.pets.size(), 1)
	assert_eq(state.leisure.pets[0]["kind"], "dog")
	while state.leisure.pets.size() < Pets.MAX_PETS:
		pets.give(state, "cat")
	for i in 30:
		state.leisure.used_this_year.clear()
		state.event_last_age.erase(Volunteer.DOG)
		session.do_activity("help:shelter")
	assert_false(state.pending_events.any(func(p: Dictionary) -> bool: return p["id"] == Volunteer.DOG))


func test_a_gift_from_the_retirement_home_is_on_my_shelf() -> void:
	var c := state.finances.collection
	for i in 200:
		state.leisure.used_this_year.clear()
		session.do_activity("help:home")
	assert_gt(c.pieces.size(), 0)
	for id: String in c.pieces:
		assert_has(pastimes.texts("keepsakes"), id)
		assert_eq(c.stock_index(id), -1, "there is only one of each")


# Odd jobs -------------------------------------------------------------------------------------

func test_the_jobs_stay_for_a_year() -> void:
	state.job = careers.hire(state, careers.get_career("fry_cook"))
	var now := _ids("oddjobs")
	assert_eq(now.size(), 3)
	assert_eq(_ids("oddjobs"), now)
	var seen := {}
	for i in 8:
		state.year += 1
		seen[str(_ids("oddjobs"))] = true
	assert_gt(seen.size(), 3)
	_age(13)
	for i in 30:
		state.year += 1
		for def in OddJobs.this_year(state):
			assert_lte(int(def.get("min_age", 13)), 13)


func test_more_weekends_out_of_work_and_each_job_once() -> void:
	state.job = null
	state.education.stage = ""
	assert_eq(OddJobs.weekends_left(state), 4)
	assert_eq(_ids("oddjobs").size(), 4)
	var first: String = _ids("oddjobs")[0]
	session.do_activity(first)
	assert_eq(OddJobs.weekends_left(state), 3)
	assert_true(_option("oddjobs", first)["off"])
	assert_eq(session.do_activity(first), "")
	state.job = careers.hire(state, careers.get_career("fry_cook"))
	assert_eq(OddJobs.weekends_left(state), 1)


func test_a_real_job_can_be_taken_after_a_restart() -> void:
	state.job = null
	state.education.stage = ""
	Pastimes.queue(state, "job:dog_walker")
	_reload()
	var event := session.current_event()
	assert_eq(event["scene"], "yard")
	assert_true(String(event["choices"][0]["price"]).begins_with("$"))
	var pay := String(event["choices"][0]["price"])
	session.choose(0)
	assert_eq(state.job.career_id, "dog_walker")
	assert_eq(TextFormat.money(state.job.salary), pay, "what it said")
	assert_eq(state.last_career, "dog_walker")
	assert_false(session.has_pending())
	Pastimes.queue(state, "job:fry_cook")
	session.drop_hidden_events()
	assert_false(session.has_pending(), "I have a job now")


func test_no_real_job_while_in_school() -> void:
	_age(16)
	state.education.stage = "secondary"
	assert_false(OddJobs.can_take(state, "fry_cook"))


# Quiet time and the diary ---------------------------------------------------------------------

func test_quiet_things_once_a_year() -> void:
	assert_eq(_ids("quiet"), ["quiet:meditate", "quiet:diary"], "no phone without social media")
	state.fame.platforms.append("glimpse")
	state.fame.followers = 1000
	state.player.stats["happiness"] = 50
	session.do_activity("quiet:phone")
	assert_eq(state.fame.followers, 970)
	assert_eq(state.player.stats["happiness"], 54)
	assert_eq(session.do_activity("quiet:phone"), "")
	state.player.stats["happiness"] = 20
	session.do_activity("quiet:meditate")
	assert_eq(state.player.stats["happiness"], 27, "more when I'm sad")


func test_the_diary_remembers_the_biggest_thing() -> void:
	state.life_log.clear()
	state.past_events.clear()
	state.job = null
	assert_eq(QuietTime.biggest(state), "")
	state.log_entry("A town elects a cat as mayor.", "news")
	assert_eq(QuietTime.biggest(state), "", "the news isn't about me")
	var kid := _person("child", 80)
	kid.met_age = 30
	state.log_entry("My daughter %s was born. She's loud." % kid.person.first_name)
	state.log_entry("I walked around.")
	assert_eq(QuietTime.biggest(state), "My daughter %s was born." % kid.person.first_name)
	assert_eq(session.activity_options("quiet:diary").size(), 4)
	session.do_activity("quiet:diary:best")
	assert_eq(session.activity_options("quiet:diary").size(), 0)
	_reload()
	assert_eq(state.leisure.diary.size(), 1)
	assert_eq(QuietTime.page_text(pastimes, state.leisure.diary[0]),
			"The best one yet. My daughter %s was born." % kid.person.first_name)


func test_my_child_finds_the_diary() -> void:
	state.leisure.diary = [{"age": 27, "mood": "fine", "line": ""},
			{"age": 30, "mood": "best", "line": "I got a chair."}]
	_become_heir()
	assert_eq((state.dynasty.parent_diary["pages"] as Array).size(), 2)
	assert_eq(state.leisure.diary.size(), 0, "mine starts empty")
	Pastimes.queue(state, "diary")
	_reload()
	var event := session.current_event()
	assert_string_contains(event["title"], "diary was in the attic")
	assert_string_contains(event["body"][0]["text"], "I got a chair.")
	assert_eq(session.current_event(), event, "looking changes nothing")
	var other := state.living(["mother", "father"] as Array[String])
	var close := other[0].closeness if not other.is_empty() else 0
	var result := session.choose(0)
	assert_eq((result["body"] as Array).size(), 2)
	if not other.is_empty():
		assert_eq(other[0].closeness, close + QuietTime.READ_CLOSENESS)
	assert_true(state.dynasty.parent_diary.is_empty())


# The capsule ----------------------------------------------------------------------------------

func test_what_goes_in_comes_out() -> void:
	state.relations.clear()
	var friend := _person("friend", 80)
	_own("late_watch")
	var money := state.player.money
	var things := TimeCapsule.things(state).map(func(t: Dictionary) -> String: return t["id"])
	assert_has(things, "shelf")
	assert_eq(session.do_activity("capsule:bury:25:photo+money"), "", "three things")
	assert_eq(session.do_activity("capsule:bury:25:photo+photo+money"), "", "each once")
	assert_eq(session.do_activity("capsule:bury:12:photo+shelf+money"), "")
	assert_ne(session.do_activity("capsule:bury:25:photo+shelf+money"), "")
	assert_eq(state.player.money, money - 50)
	assert_false(state.finances.collection.has("late_watch"))
	assert_true(state.finances.collection.is_taken("late_watch"), "the dealer can't have it")
	_reload()
	friend = state.find_relation(friend.person.id)
	assert_eq(TimeCapsule.years_left(state), 25)
	assert_eq(_ids("capsule"), ["capsule:dig"])
	assert_true(TimeCapsule.due(state).is_empty())
	state.year += 25
	state.player.age += 25
	pastimes.on_year(state, session.people, events)
	pastimes.on_year(state, session.people, events)
	assert_eq(state.pending_events.size(), 1, "asked once")
	_reload()
	friend = state.find_relation(friend.person.id)
	var event := session.current_event()
	assert_eq((event["body"][0]["rows"] as Array).size(), 3)
	assert_eq((event["choices"] as Array).size(), 1, "no paper to sell")
	assert_eq(state.player.money, money - 50, "looking changes nothing")
	var close := friend.closeness
	session.choose(0)
	assert_eq(friend.closeness, close + 6)
	assert_eq(state.player.money, money)
	assert_true(state.finances.collection.has("late_watch"))
	assert_true(state.finances.collection.buried.is_empty())
	assert_true(state.leisure.capsule.is_empty())


func test_the_paper_can_be_sold() -> void:
	state.log_entry("A town elects a cat as mayor. The dogs want a recount.", "news")
	session.do_activity("capsule:bury:10:letter+paper+drawing")
	assert_eq(state.leisure.capsule["things"][1]["text"], "A town elects a cat as mayor.")
	state.year += 10
	Pastimes.queue(state, "capsule")
	var money := state.player.money
	assert_eq((session.current_event()["choices"] as Array).size(), 2)
	session.choose(1)
	assert_eq(state.player.money, money + 120)


func test_the_capsule_waits_while_i_am_in_prison() -> void:
	session.do_activity("capsule:bury:10:letter+photo+drawing")
	state.year += 10
	Pastimes.queue(state, "capsule")
	state.legal.prison_years = 3
	state.legal.sentence = 3
	session.drop_hidden_events()
	assert_false(session.has_pending())
	pastimes.on_year(state, session.people, events)
	assert_false(session.has_pending())
	state.legal.prison_years = 0
	pastimes.on_year(state, session.people, events)
	assert_true(session.has_pending(), "it's still there when I'm out")


func test_my_heir_opens_my_capsule() -> void:
	_own("late_watch")
	session.do_activity("capsule:bury:50:letter+photo+shelf")
	var in_photo := int(state.leisure.capsule["things"][1]["person"])
	_become_heir()
	assert_eq(state.dynasty.capsules.size(), 1)
	assert_true(state.leisure.capsule.is_empty(), "I can bury one of my own")
	assert_true(state.finances.collection.buried.has("late_watch"))
	assert_eq(state.finances.collection.stock_index("late_watch"), -1)
	assert_ne(int(state.dynasty.capsules[0]["things"][1]["person"]), 0)
	assert_gt(in_photo, 0)
	_reload()
	state.year = int(state.dynasty.capsules[0]["open"])
	pastimes.on_year(state, session.people, events)
	var event := session.current_event()
	assert_string_contains(event["title"], "left something under the tree")
	assert_eq((event["choices"] as Array).size(), 1)
	session.choose(0)
	assert_true(state.dynasty.capsules.is_empty())
	var watch: Dictionary = state.finances.collection.pieces["late_watch"]
	assert_eq((watch["owners"] as Array).size(), 1, "it was my parent's")


func test_digging_early_gives_it_all_back() -> void:
	var money := state.player.money
	session.do_activity("capsule:bury:25:letter+money+drawing")
	session.do_activity("capsule:dig")
	assert_eq(state.player.money, money)
	assert_true(state.leisure.capsule.is_empty())
	assert_eq(session.do_activity("capsule:dig"), "")


# The fortune teller ---------------------------------------------------------------------------

func test_she_is_right_one_time_in_three() -> void:
	var right := 0
	for i in 600:
		state.leisure.used_this_year.clear()
		state.leisure.fortunes.clear()
		state.player.money = 1000
		assert_ne(session.do_activity("fortune:money:%d" % (i % 3)), "")
		assert_true(state.leisure.extra.has("card"))
		if i == 0:
			assert_eq(state.player.money, 920)
			assert_eq(session.do_activity("fortune:love:1"), "", "one question a year")
		right += state.leisure.fortunes.size()
	assert_between(right, 150, 250)


func test_every_card_can_come_true() -> void:
	_person("friend", 60).away = true
	var home := _person("sibling", 60)
	home.person.age = 30
	_person("spouse", 70)
	state.job = careers.hire(state, careers.get_career("fry_cook"))
	for def in pastimes.list("fortunes"):
		assert_true(Conditions.evaluate(def.get("when", ""), state), def["id"])
		state.leisure.fortunes = [{"id": def["id"], "due": state.year, "asked": state.year}]
		_reload()
		Fortune.on_year(state, session.people, events)
		assert_eq(state.pending_events.size(), 1, def["id"])
		assert_true(state.leisure.fortunes.is_empty())
		assert_string_contains(String(session.current_event()["title"]), "She was right")
		session.choose(0)
		state.pending_events.clear()


func test_a_fortune_that_cannot_happen_waits_and_then_goes() -> void:
	state.job = null
	state.leisure.fortunes = [{"id": "ladder", "due": state.year, "asked": state.year}]
	Fortune.on_year(state, session.people, events)
	assert_eq(state.leisure.fortunes.size(), 1)
	state.year += Fortune.LATE
	Fortune.on_year(state, session.people, events)
	assert_eq(state.leisure.fortunes.size(), 0)
	assert_eq(state.pending_events.size(), 0)


# All of them ----------------------------------------------------------------------------------

func test_data_is_valid() -> void:
	var data := DataLoader.load_dict(Pastimes.PATH)
	var event_ids := {}
	for ev in events.events:
		event_ids[ev["id"]] = true
	var career_ids := {}
	for id: String in ["dog_walker", "warehouse_worker", "construction_worker", "retail_associate",
			"delivery_driver", "fry_cook"]:
		career_ids[id] = true
	assert_eq(Pastimes.validate(data, event_ids, career_ids), [] as Array[String])
	assert_ne(Pastimes.validate({"parties": [{"id": "x"}]}, {}, {}), [] as Array[String])


func test_what_there_is_at_each_age() -> void:
	var seen := {}
	for age: int in [4, 5, 8, 13, 16]:
		_age(age)
		seen[age] = session.activities().map(func(a: Dictionary) -> String: return a["id"]).filter(
				func(id: String) -> bool: return id in Pastimes.ACTIVITIES)
	assert_eq(seen[4], [])
	assert_eq(seen[5], ["party"])
	assert_eq(seen[8], ["party", "quiet", "capsule"])
	assert_eq(seen[13], ["party", "volunteer", "oddjobs", "quiet", "capsule"])
	assert_eq((seen[16] as Array).size(), 6)
	state.legal.prison_years = 2
	assert_false(session.activities().any(func(a: Dictionary) -> bool:
		return a["id"] in Pastimes.ACTIVITIES))


func test_a_party_takes_one_slot() -> void:
	state.slots.enabled = true
	for i in 12:
		_person("friend", 95)
	while state.slots.left > 1:
		Slots.spend(state)
	assert_gt(session.activity_options("party").size(), 0)
	session.do_activity("party:home")
	assert_eq(state.slots.left, 0)
	assert_eq(session.activity_options("fortune:love").size(), 0)
	assert_true(Party.is_waiting(state))
	session.choose(0)
	assert_false(Party.is_waiting(state), "the moment needs no slot of its own")


func test_an_old_save_knows_nothing_of_it() -> void:
	var saved := state.to_dict()
	for key: String in ["helped", "good_name", "party", "last_moment", "diary", "capsule", "fortunes"]:
		(saved["leisure"] as Dictionary).erase(key)
	for key: String in ["parent_diary", "capsules"]:
		(saved["dynasty"] as Dictionary).erase(key)
	((saved["finances"] as Dictionary)["collection"] as Dictionary).erase("buried")
	_start(GameState.from_dict(JSON.parse_string(JSON.stringify(saved)) as Dictionary))
	assert_true(state.leisure.capsule.is_empty())
	assert_eq(session.activity_options("volunteer").size(), 4)
	session.age_up()
	assert_eq(state.player.age, 31)


# ----------------------------------------------------------------------------------------------

func _start(new_state: GameState) -> void:
	state = new_state
	state.pastime_data = pastimes
	state.headline_data = headlines
	session = LifeSession.new(state, events, generator.people, Interactions.new(), careers, assets,
			generator.countries, null, null, pets)


func _reload() -> void:
	_start(GameState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())) as Dictionary))


func _become_heir() -> void:
	var kid := _person("child", 70)
	kid.person.age = 12
	state.player.alive = false
	_start(generator.create_heir(state, kid.person.id))


func _age(age: int) -> void:
	state.year += age - state.player.age
	state.player.age = age
	state.player.money = 20000
	state.player.stats["happiness"] = 50


func _person(kind: String, closeness: int) -> Relationship:
	var r := state.add_relation(Relationship.create(
			session.people.make(state, "female", maxi(state.player.age, 1)), kind, closeness, 0))
	r.life_seeded = true
	return r


func _own(id: String) -> void:
	var c := state.finances.collection
	for list: Array in [c.stock, c.lots, c.box]:
		for i in range(list.size() - 1, -1, -1):
			if list[i]["id"] == id:
				list.remove_at(i)
	Collecting.take(state, assets, Collecting.find(c, id), 0, "flea")


func _ids(activity: String) -> Array:
	return session.activity_options(activity).map(func(o: Dictionary) -> String: return o["id"])


func _option(activity: String, id: String) -> Dictionary:
	for option in session.activity_options(activity):
		if option["id"] == id:
			return option
	return {}
