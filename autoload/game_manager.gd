extends Node
## Global service: owns the game data and the current life, and saves after every change.
## Screens never call this directly; ui/main.gd does ("call down, signal up").

const DEFAULT_SAVE_PATH := "user://saves/current.json"

var save_path := DEFAULT_SAVE_PATH
var session: LifeSession

var _generator := LifeGenerator.new()
var _events := EventEngine.new()


func _ready() -> void:
	_generator.load_data("res://data/names.json", "res://data/traits.json")
	_events.load_dir("res://data/events")


func has_save() -> bool:
	return FileAccess.file_exists(save_path)


## Starts a new life. seed_value < 0 picks a random seed.
func new_life(seed_value: int = -1, options: Dictionary = {}) -> void:
	if seed_value < 0:
		seed_value = randi()
	var birth_year := Time.get_date_dict_from_system()["year"] as int
	session = LifeSession.new(_generator.create(seed_value, birth_year, options), _events)
	_save()


func continue_life() -> bool:
	var state := SaveIO.load_state(save_path)
	if state == null:
		return false
	session = LifeSession.new(state, _events)
	return true


func age_up() -> Array[String]:
	var texts := session.age_up()
	_save()
	return texts


func choose(choice_index: int) -> Dictionary:
	var result := session.choose(choice_index)
	_save()
	return result


func summary() -> Dictionary:
	return LifeSummary.build(session.state)


# A finished life has nothing to continue, so its save is removed.
func _save() -> void:
	if session.is_over():
		DirAccess.remove_absolute(save_path)
		return
	var err := SaveIO.save(session.state, save_path)
	if err != OK:
		push_error("GameManager: save failed (%s)" % error_string(err))
