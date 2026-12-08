extends Node
## Global service: owns the game data and the current life, and saves after every change.
## Screens never call this directly; ui/main.gd does ("call down, signal up").

const DEFAULT_SAVE_PATH := "user://saves/current.json"

var save_path := DEFAULT_SAVE_PATH
var session: LifeSession

var _generator := LifeGenerator.new()
var _events := EventEngine.new()
var _interactions := Interactions.new()
var _careers := Careers.new()
var _assets := Assets.new()


func _ready() -> void:
	_generator.load_data("res://data/names.json", "res://data/traits.json")
	_events.load_dir("res://data/events")
	_interactions.load_file("res://data/interactions.json")
	_careers.load_files("res://data/careers.json", "res://data/majors.json")
	_assets.load_file("res://data/assets.json")


func has_save() -> bool:
	return FileAccess.file_exists(save_path)


## Starts a new life. seed_value < 0 picks a random seed.
func new_life(seed_value: int = -1, options: Dictionary = {}) -> void:
	if seed_value < 0:
		seed_value = randi()
	var birth_year := Time.get_date_dict_from_system()["year"] as int
	session = _make_session(_generator.create(seed_value, birth_year, options))
	_save()


func continue_life() -> bool:
	var state := SaveIO.load_state(save_path)
	if state == null:
		return false
	session = _make_session(state)
	return true


func age_up() -> Array[String]:
	var texts := session.age_up()
	_save()
	return texts


func choose(choice_index: int) -> Dictionary:
	var result := session.choose(choice_index)
	_save()
	return result


func interact(person_id: int, interaction_id: String) -> Dictionary:
	var result := session.interact(person_id, interaction_id)
	_save()
	return result


func do_activity(option_id: String) -> String:
	var text := session.do_activity(option_id)
	_save()
	return text


func do_work_option(option_id: String) -> String:
	var text := session.do_work_option(option_id)
	_save()
	return text


func do_money_option(option_id: String) -> String:
	var text := session.do_money_option(option_id)
	_save()
	return text


func summary() -> Dictionary:
	return LifeSummary.build(session.state)


func _make_session(state: GameState) -> LifeSession:
	return LifeSession.new(state, _events, _generator.people, _interactions, _careers, _assets)


# A finished life has nothing to continue, so its save is removed.
func _save() -> void:
	if session.is_over():
		DirAccess.remove_absolute(save_path)
		return
	var err := SaveIO.save(session.state, save_path)
	if err != OK:
		push_error("GameManager: save failed (%s)" % error_string(err))
