class_name GameManager
extends RefCounted
## Global service: owns the game data and the current life, and saves after every change.
## Screens never call this directly; ui/main.gd does ("call down, signal up").
## Checks milestones (through ProfileManager) after every change to the life.
## Static instead of an autoload, so the menu can show before all of this has loaded (see
## ui/start.gd).

const DEFAULT_SAVE_PATH := SavePreview.DEFAULT_PATH
const STORKS := 3  # families to choose from

static var signals := Signals.new()

static var save_path := DEFAULT_SAVE_PATH
static var session: LifeSession
## Clothes earned and not shown yet (see ProfileManager.earn_clothes).
static var new_clothes: Array[String] = []

static var _generator := LifeGenerator.new()
static var _events := EventEngine.new()
static var _interactions := Interactions.new()
static var _careers := Careers.new()
static var _assets := Assets.new()
static var _crimes := Crimes.new()
static var _ailments := Ailments.new()
static var _pets := Pets.new()
static var _hobbies := Hobbies.new()
static var _social := Social.new()
static var _outings := Outings.new()
static var _pastimes := Pastimes.new()
static var _big := BigMoments.new()
static var _quiz := Quiz.new()
static var _dating := Dating.new()
static var _love := Love.new()
static var _heist := Heist.new()
static var _gifts := Gifts.new()
static var _school := School.new()
static var _office := Office.new()
static var _headlines := Headlines.new()
# The end-of-life milestone check runs once per life.
static var _final_check_done := false
static var _save_failing := false


static func _static_init() -> void:
	_generator.load_data("res://data/names.json", "res://data/traits.json")
	_generator.load_countries("res://data/countries.json")
	_events.load_dir("res://data/events")
	_interactions.load_file("res://data/interactions.json")
	_careers.load_files("res://data/careers.json", "res://data/majors.json")
	_assets.load_file("res://data/assets.json")
	_assets.companies.load_file("res://data/companies.json")
	_assets.valuables.load_file()
	_crimes.load_file("res://data/crimes.json")
	_ailments.load_file("res://data/ailments.json")
	_pets.load_file("res://data/pets.json")
	_hobbies.load_file("res://data/hobbies.json")
	_social.load_file("res://data/platforms.json")
	_outings.load_file("res://data/outings.json")
	_pastimes.load_file()
	_big.load_file()
	_quiz.load_file("res://data/quiz.json")
	_dating.load_file("res://data/dating.json")
	for path: String in ["res://data/love.json", "res://data/after_dark.json"]:
		_love.load_file(path)
	_heist.load_file("res://data/heist.json")
	_gifts.load_file("res://data/gifts.json")
	_school.load_file("res://data/school.json")
	_office.load_file("res://data/office.json")
	_headlines.load_file("res://data/headlines.json")


static func has_save() -> bool:
	return SaveIO.exists(save_path)


## Forgets the current life for good.
static func delete_life() -> void:
	session = null
	SaveIO.delete(save_path)


## For the menu's Continue card: see SavePreview.read.
static func save_preview() -> Dictionary:
	return SavePreview.read(save_path)


static func countries() -> Countries:
	return _generator.countries


## The phone's calendar year: a random life is born in it, a custom one at the latest.
static func current_year() -> int:
	return Time.get_date_dict_from_system()["year"] as int


## The stork's random [country, city] for a custom life, picked before the name is rolled.
static func stork_place() -> Array:
	return _generator.pick_birthplace(LifeRng.new(randi()))


## A random {"first", "last"} name for a custom life born in country_id ("" = any).
static func random_name(country_id: String, gender: String) -> Dictionary:
	return _generator.random_name(LifeRng.new(randi()), country_id, gender)


## What somebody likes, "" while I don't know.
static func known_like(r: Relationship) -> String:
	if Perks.has(session.state, "good_listener"):
		_gifts.ensure_like(session.state, r)
	return _gifts.like_name(r.likes) if Gifts.knows_like(session.state, r) else ""


## Starts a new life. seed_value < 0 picks a random seed. options may hold "country" and
## "city" (used only with the matching Origins skills) and, for a custom life, "first_name",
## "last_name", "gender", "look" and "birth_year" (kept between LifeGenerator.MIN_BIRTH_YEAR and now).
static func new_life(seed_value: int = -1, options: Dictionary = {}) -> void:
	if seed_value < 0:
		seed_value = randi()
	var birth_year := current_year()
	if options.has("birth_year"):
		birth_year = LifeGenerator.clamp_birth_year(int(options["birth_year"]), birth_year)
	var life_options := options.duplicate()
	life_options["bonuses"] = ProfileManager.bonuses_for_new_life()
	life_options["pure_life"] = ProfileManager.profile.pure_life
	if not life_options.has("slots"):
		life_options["slots"] = Settings.time_slots
	life_options["last_hobby"] = ProfileManager.profile.last_life
	session = _make_session(_generator.create(seed_value, birth_year, life_options))
	if options.has("luggage") and Perks.has(session.state, "lost_luggage"):
		LastLife.bring(session.state, _assets, options["luggage"])
	_final_check_done = false
	_save()


## The families the three storks offer: a new life for each, not begun. [{"seed", "options": for
## new_life, "name", "sub", "note", "mother"}].
static func families(options: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var birth_year := current_year()
	if options.has("birth_year"):
		birth_year = LifeGenerator.clamp_birth_year(int(options["birth_year"]), birth_year)
	var life_options := options.duplicate()
	life_options["bonuses"] = ProfileManager.bonuses_for_new_life()
	life_options["last_hobby"] = ProfileManager.profile.last_life
	var symbol := TextFormat.currency_symbol
	for i in STORKS:
		var seed_value := randi()
		var one := _make_session(_generator.create(seed_value, birth_year, life_options)).state
		out.append(Origins.family(one).merged({"seed": seed_value, "options": options}))
	TextFormat.currency_symbol = symbol
	return out


## Continues the finished life as one of its children (see Succession.heirs()).
static func continue_as_heir(person_id: int) -> void:
	var options := {
		"bonuses": ProfileManager.bonuses_for_new_life(),
		"pure_life": ProfileManager.profile.pure_life,
		"careers": _careers,
	}
	session = _make_session(_generator.create_heir(session.state, person_id, options))
	_final_check_done = false
	_save()


## Children who can continue the family after this life ends; empty while it goes on.
static func successors() -> Array[Dictionary]:
	if session == null or not session.is_over():
		return []
	return Succession.heirs(session.state)


static func family_tree() -> Dictionary:
	var view := Dynasty.tree_view(session.state)
	var entries: Array = view["entries"]
	for e: Dictionary in entries:
		e["ribbon_names"] = _ribbon_names(e.get("ribbons", []))
	return view


static func continue_life() -> bool:
	var state := SaveIO.load_state(save_path)
	if state == null:
		return false
	session = _make_session(state)
	_final_check_done = false
	ProfileManager.earn_clothes(state)  # by a life from before there were any: no fuss
	return true


static func age_up() -> Array[String]:
	var texts := session.age_up()
	_save()
	return texts


static func choose(choice_index: int) -> Dictionary:
	var result := session.choose(choice_index)
	_save()
	return result


static func daydream() -> String:
	var text := session.daydream()
	_save()
	return text


## [{"id", "name"}] everybody can be born with.
static func traits() -> Array[Dictionary]:
	return _generator.traits


## This year's headline has been read: no dot until the next one.
static func read_news() -> void:
	if session.state.world.news_read_age == session.state.player.age:
		return
	session.state.world.news_read_age = session.state.player.age
	if not session.is_over():
		_save()


## Keeps an event that was dealt with, to look back at (see GameState.past_events).
static func remember_event(event: Dictionary) -> void:
	session.state.remember_event(event)
	if not session.is_over():
		_save()


static func interact(person_id: int, interaction_id: String) -> Dictionary:
	var result := session.interact(person_id, interaction_id)
	_save()
	return result


## See LifeSession.do_gift.
static func do_gift(gift_id: int, option: String) -> String:
	var text := session.do_gift(gift_id, option)
	_save()
	return text


## See LifeSession.love.
static func love(verb: String, option := "", person_id := 0) -> Dictionary:
	var result := session.love(verb, option, person_id)
	_save()
	return result


## Whom I meet when I go out: "female", "male" or "both".
static func set_meets(who: String) -> void:
	session.state.love.meets = who
	_save()


## Thanks everybody for my birthday gifts. Returns how many people that were.
static func thank_for_gifts() -> int:
	var count := GiftBox.thank(session.state)
	_save()
	return count


static func do_activity(option_id: String) -> String:
	var text := session.do_activity(option_id)
	_save()
	return text


## name: "" keeps the one it came with (see Pets.name_pet).
static func name_pet(pet_id: int, name: String) -> void:
	session.state.pet_data.name_pet(session.state, pet_id, name)
	_save()


## See LifeSession.casino. Saved at once: a bet can't be taken back.
static func casino(verb: String, size := 0) -> Dictionary:
	var result := session.casino(verb, size)
	_save()
	return result


## Who comes along to an activity (see Outings.pick_company).
static func pick_company(activity_id: String, person_id: int) -> void:
	Outings.pick_company(session.state, activity_id, person_id)
	_save()


## The themes switched off in the settings, also for the life being played.
static func update_topics() -> void:
	if session != null:
		session.state.hidden_topics = Settings.hidden_topics()
		session.drop_hidden_events()


## What a minigame screen needs to start (see Minigames.setup).
static func minigame_setup(option_id: String) -> Dictionary:
	return session.minigame_setup(option_id)


static func finish_minigame(option_id: String, result: Dictionary) -> String:
	var text := session.finish_minigame(option_id, result)
	_save()
	return text


static func do_work_option(option_id: String) -> String:
	var text := session.do_work_option(option_id)
	_save()
	return text


static func set_work_style(style: String) -> void:
	session.set_work_style(style)
	_save()


static func do_money_option(option_id: String) -> String:
	var text := session.do_money_option(option_id)
	_save()
	return text


static func trade(side: String, id: String, count: int) -> String:
	var text := session.trade(side, id, count)
	_save()
	return text


static func collect(verb: String, id: String) -> String:
	var text := session.collect(verb, id)
	_save()
	return text


## A tap at the mirror (see Wardrobe.wear); part "" = surprise me.
static func wear(part: String, id := "") -> String:
	var text := Wardrobe.surprise(session.state) if part.is_empty() \
			else Wardrobe.wear(session.state, part, id)
	_save()
	return text


## See LifeSession.auction. Saved at once: a bid can't be taken back.
static func auction(verb: String, id := "", amount := 0) -> Array[Dictionary]:
	var steps := session.auction(verb, id, amount)
	_save()
	return steps


## See LifeSession.flea. Saved at once: what's put back is gone.
static func flea(verb: String) -> String:
	var text := session.flea(verb)
	_save()
	return text


## Writes a part of my will. what: "money", "share", "things" or a piece. value: a person's id, 0 for
## nobody; for my things also "" (sell them) or Will.FAIR.
static func write_will(what: String, value: String) -> void:
	var state := session.state
	match what:
		"money":
			Will.give_money(state, value.to_int())
		"share":
			Will.set_share(state, value.to_int(), mini(Will.STEP, 100 - Will.total(state)))
		"things":
			Will.give_things(state, value)
		_:
			Will.give_piece(state, state.assets, what, value.to_int())
	_save()


## Sets somebody's share of my money. False if there isn't that much left.
static func set_share(person_id: int, percent: int) -> bool:
	var done := Will.set_share(session.state, person_id, percent)
	_save()
	return done


## I've seen what was left to me.
static func see_left() -> void:
	session.state.finances.collection.left["seen"] = true
	_save()


## I've been told about the burglar.
static func see_theft() -> void:
	session.state.finances.collection.stolen["seen"] = true
	_save()


## I've unwrapped my birthday present.
static func see_present() -> void:
	session.state.finances.collection.present["seen"] = true
	_save()


## Money for the index fund every year (see Stocks.AUTO_AMOUNTS).
static func set_auto_invest(amount: int) -> void:
	Stocks.set_auto(session.state, amount)
	_save()


## The new year's line of my shares has been drawn: from now on it's just there.
static func see_shares() -> void:
	var stocks := session.state.finances.stocks
	if stocks.seen_age == session.state.player.age:
		return
	stocks.seen_age = session.state.player.age
	if not session.is_over():
		_save()


static func do_court_option(option_id: String) -> String:
	var text := session.do_court_option(option_id)
	_save()
	return text


static func summary() -> Dictionary:
	var out := LifeSummary.build(session.state)
	out["currency_short"] = ProfileManager.currency_short()
	out["ribbon_names"] = _ribbon_names(session.state.ribbons)
	return out


static func _ribbon_names(ids: Array) -> Array[String]:
	var out: Array[String] = []
	for id: Variant in ids:
		out.append(ProfileManager.ribbons.name_of(String(id)))
	return out


static func _make_session(state: GameState) -> LifeSession:
	state.quiz_data = _quiz
	state.dating_data = _dating
	state.love_data = _love
	state.outing_data = _outings
	state.pastime_data = _pastimes
	state.moment_data = _big
	state.hidden_topics = Settings.hidden_topics()
	state.heist_data = _heist
	state.gift_data = _gifts
	state.school_data = _school
	state.office_data = _office
	state.headline_data = _headlines
	var made := LifeSession.new(state, _events, _generator.people, _interactions, _careers, _assets,
			_generator.countries, _crimes, _ailments,
			_pets, _hobbies, _social)
	new_clothes.clear()
	made.drop_hidden_events()  # a theme may have been switched off since
	return made


# A finished life has nothing to continue, so its save is removed.
static func _save() -> void:
	_check_milestones()
	new_clothes.append_array(ProfileManager.earn_clothes(session.state))
	if session.is_over():
		SaveIO.delete(save_path)
		return
	var err := SaveIO.save(session.state, save_path)
	if err != OK:
		push_error("GameManager: save failed (%s)" % error_string(err))
		if not _save_failing:
			signals.save_failed.emit()
	_save_failing = err != OK


static func _check_milestones() -> void:
	if _final_check_done:
		return
	var moment := "year"
	if session.is_over():
		moment = "death"
		_final_check_done = true
	var earned := ProfileManager.check_milestones(session.state, moment)
	for m in earned:
		session.tell_milestone(m, ProfileManager.prize_text(int(m["reward"])))
	if not earned.is_empty():
		signals.milestones_earned.emit(earned)


## Static classes can't have signals of their own.
class Signals extends RefCounted:
	## Milestones earned by the last change: [{"id", "rank", "name", "reward", "tier"}].
	signal milestones_earned(earned: Array[Dictionary])
	## The life couldn't be saved (e.g. the device is full). Emitted once per run of failures.
	signal save_failed
