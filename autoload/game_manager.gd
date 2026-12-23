extends Node
## Global service: owns the game data and the current life, and saves after every change.
## Screens never call this directly; ui/main.gd does ("call down, signal up").
## Checks milestones (through ProfileManager) after every change to the life.

## Milestones earned by the last change: [{"id", "rank", "name", "reward", "tier"}].
signal milestones_earned(earned: Array[Dictionary])
## The life couldn't be saved (e.g. the device is full). Emitted once per run of failures.
signal save_failed

const DEFAULT_SAVE_PATH := "user://saves/current.json"

var save_path := DEFAULT_SAVE_PATH
var session: LifeSession

var _generator := LifeGenerator.new()
var _events := EventEngine.new()
var _interactions := Interactions.new()
var _careers := Careers.new()
var _assets := Assets.new()
var _crimes := Crimes.new()
var _ailments := Ailments.new()
var _pets := Pets.new()
var _hobbies := Hobbies.new()
var _social := Social.new()
var _quiz := Quiz.new()
var _dating := Dating.new()
var _heist := Heist.new()
var _gifts := Gifts.new()
var _school := School.new()
var _office := Office.new()
var _headlines := Headlines.new()
# The end-of-life milestone check runs once per life.
var _final_check_done := false
var _save_failing := false


func _ready() -> void:
	_generator.load_data("res://data/names.json", "res://data/traits.json")
	_generator.load_countries("res://data/countries.json")
	_events.load_dir("res://data/events")
	_interactions.load_file("res://data/interactions.json")
	_careers.load_files("res://data/careers.json", "res://data/majors.json")
	_assets.load_file("res://data/assets.json")
	_assets.companies.load_file("res://data/companies.json")
	_crimes.load_file("res://data/crimes.json")
	_ailments.load_file("res://data/ailments.json")
	_pets.load_file("res://data/pets.json")
	_hobbies.load_file("res://data/hobbies.json")
	_social.load_file("res://data/platforms.json")
	_quiz.load_file("res://data/quiz.json")
	_dating.load_file("res://data/dating.json")
	_heist.load_file("res://data/heist.json")
	_gifts.load_file("res://data/gifts.json")
	_school.load_file("res://data/school.json")
	_office.load_file("res://data/office.json")
	_headlines.load_file("res://data/headlines.json")


func has_save() -> bool:
	return SaveIO.exists(save_path)


## Forgets the current life for good.
func delete_life() -> void:
	session = null
	SaveIO.delete(save_path)


## For the menu's Continue card: {"name", "gender", "age", "generation", "city"}, or {} without a save.
func save_preview() -> Dictionary:
	if not has_save():
		return {}
	var state := SaveIO.load_state(save_path)
	if state == null:
		return {}
	var city := ""
	if not state.country.is_empty():
		city = countries().city_name(state.country, state.city)
	return {
		"name": state.player.full_name(),
		"person": state.player,
		"age": state.player.age,
		"generation": state.dynasty.generation,
		"city": city,
	}


func countries() -> Countries:
	return _generator.countries


## The phone's calendar year: a random life is born in it, a custom one at the latest.
func current_year() -> int:
	return Time.get_date_dict_from_system()["year"] as int


## The stork's random [country, city] for a custom life, picked before the name is rolled.
func stork_place() -> Array:
	return _generator.pick_birthplace(LifeRng.new(randi()))


## A random {"first", "last"} name for a custom life born in country_id ("" = any).
func random_name(country_id: String, gender: String) -> Dictionary:
	return _generator.random_name(LifeRng.new(randi()), country_id, gender)


## Translated name of what this person likes ("games").
func likes_name(r: Relationship) -> String:
	return _gifts.like_name(r.likes)


## Starts a new life. seed_value < 0 picks a random seed. options may hold "country" and
## "city" (used only with the matching Origins skills) and, for a custom life, "first_name",
## "last_name", "gender" and "birth_year" (kept between LifeGenerator.MIN_BIRTH_YEAR and now).
func new_life(seed_value: int = -1, options: Dictionary = {}) -> void:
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
	session = _make_session(_generator.create(seed_value, birth_year, life_options))
	_final_check_done = false
	_save()


## Continues the finished life as one of its children (see Succession.heirs()).
func continue_as_heir(person_id: int) -> void:
	var options := {
		"bonuses": ProfileManager.bonuses_for_new_life(),
		"pure_life": ProfileManager.profile.pure_life,
		"careers": _careers,
	}
	session = _make_session(_generator.create_heir(session.state, person_id, options))
	_final_check_done = false
	_save()


## Children who can continue the family after this life ends; empty while it goes on.
func successors() -> Array[Dictionary]:
	if session == null or not session.is_over():
		return []
	return Succession.heirs(session.state)


func family_tree() -> Dictionary:
	var view := Dynasty.tree_view(session.state)
	var entries: Array = view["entries"]
	for e: Dictionary in entries:
		e["ribbon_names"] = _ribbon_names(e.get("ribbons", []))
	return view


func continue_life() -> bool:
	var state := SaveIO.load_state(save_path)
	if state == null:
		return false
	session = _make_session(state)
	_final_check_done = false
	return true


func age_up() -> Array[String]:
	var texts := session.age_up()
	_save()
	return texts


func choose(choice_index: int) -> Dictionary:
	var result := session.choose(choice_index)
	_save()
	return result


## This year's headline has been read: no dot until the next one.
func read_news() -> void:
	if session.state.world.news_read_age == session.state.player.age:
		return
	session.state.world.news_read_age = session.state.player.age
	if not session.is_over():
		_save()


## Keeps an event that was dealt with, to look back at (see GameState.past_events).
func remember_event(event: Dictionary) -> void:
	session.state.remember_event(event)
	if not session.is_over():
		_save()


func interact(person_id: int, interaction_id: String) -> Dictionary:
	var result := session.interact(person_id, interaction_id)
	_save()
	return result


func do_activity(option_id: String) -> String:
	var text := session.do_activity(option_id)
	_save()
	return text


## What a minigame screen needs to start (see Minigames.setup).
func minigame_setup(option_id: String) -> Dictionary:
	return session.minigame_setup(option_id)


func finish_minigame(option_id: String, result: Dictionary) -> String:
	var text := session.finish_minigame(option_id, result)
	_save()
	return text


func do_work_option(option_id: String) -> String:
	var text := session.do_work_option(option_id)
	_save()
	return text


func set_work_style(style: String) -> void:
	session.set_work_style(style)
	_save()


func do_money_option(option_id: String) -> String:
	var text := session.do_money_option(option_id)
	_save()
	return text


func trade(side: String, id: String, count: int) -> String:
	var text := session.trade(side, id, count)
	_save()
	return text


## Money for the index fund every year (see Stocks.AUTO_AMOUNTS).
func set_auto_invest(amount: int) -> void:
	Stocks.set_auto(session.state, amount)
	_save()


## The new year's line of my shares has been drawn: from now on it's just there.
func see_shares() -> void:
	var stocks := session.state.finances.stocks
	if stocks.seen_age == session.state.player.age:
		return
	stocks.seen_age = session.state.player.age
	if not session.is_over():
		_save()


func do_court_option(option_id: String) -> String:
	var text := session.do_court_option(option_id)
	_save()
	return text


func summary() -> Dictionary:
	var out := LifeSummary.build(session.state)
	out["currency_short"] = ProfileManager.currency_short()
	out["ribbon_names"] = _ribbon_names(session.state.ribbons)
	return out


func _ribbon_names(ids: Array) -> Array[String]:
	var out: Array[String] = []
	for id: Variant in ids:
		out.append(ProfileManager.ribbons.name_of(String(id)))
	return out


func _make_session(state: GameState) -> LifeSession:
	state.quiz_data = _quiz
	state.dating_data = _dating
	state.heist_data = _heist
	state.gift_data = _gifts
	state.school_data = _school
	state.office_data = _office
	state.headline_data = _headlines
	return LifeSession.new(state, _events, _generator.people, _interactions, _careers, _assets,
			_generator.countries, _crimes, _ailments,
			_pets, _hobbies, _social)


# A finished life has nothing to continue, so its save is removed.
func _save() -> void:
	_check_milestones()
	if session.is_over():
		SaveIO.delete(save_path)
		return
	var err := SaveIO.save(session.state, save_path)
	if err != OK:
		push_error("GameManager: save failed (%s)" % error_string(err))
		if not _save_failing:
			save_failed.emit()
	_save_failing = err != OK


func _check_milestones() -> void:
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
		milestones_earned.emit(earned)
