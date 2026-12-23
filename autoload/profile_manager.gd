extends Node
## Global service: the account profile (Prestige Points, milestones, skill tree) and the
## data it uses. Saves the profile after every change.

const DEFAULT_PROFILE_PATH := "user://profile.json"
const DEFAULT_CURRENCY := {
	"currency_name": "Prestige Points", "currency_one": "Prestige Point", "currency_short": "PP",
}

var profile_path := DEFAULT_PROFILE_PATH
var profile := Profile.new()
var milestones := Milestones.new()
var tree := SkillTree.new()
var ribbons := Ribbons.new()
var config: Dictionary = DEFAULT_CURRENCY.duplicate()

# False when the saved profile is corrupt or newer than the game: it is never overwritten.
var _can_save := true


func _ready() -> void:
	var loaded_config := DataLoader.load_dict("res://data/config.json")
	config.merge(loaded_config, true)
	milestones.load_file("res://data/milestones.json")
	milestones.currency_short = currency_short()
	tree.load_file("res://data/skill_tree.json")
	ribbons.load_file("res://data/ribbons.json")
	load_profile()


## (Re)loads the profile from profile_path.
func load_profile() -> void:
	var loaded := ProfileIO.load_profile(profile_path)
	_can_save = loaded != null
	profile = loaded if loaded != null else Profile.new()


func has_profile() -> bool:
	return SaveIO.exists(profile_path)


## Starts over with an empty profile. Pure Life is a setting, so it stays.
func delete_profile() -> void:
	var pure_life := profile.pure_life
	SaveIO.delete(profile_path)
	_can_save = true
	profile = Profile.new()
	if pure_life:
		set_pure_life(true)


func currency_name() -> String:
	return TextFormat.line(String(config["currency_name"]))


## "+2 Prestige Points"
func prize_text(points: int) -> String:
	return "+%d %s" % [points, TextFormat.line(String(config["currency_one"])) if points == 1
			else currency_name()]


func currency_short() -> String:
	return TextFormat.line(String(config["currency_short"]))


## Skill tree bonuses for a life starting now (none in Pure Life).
func bonuses_for_new_life() -> Dictionary:
	return {} if profile.pure_life else tree.bonuses(profile.unlocked)


## Awards milestones for the life's current state. "death" also counts the finished life.
func check_milestones(state: GameState, moment: String) -> Array[Dictionary]:
	var earned := milestones.check(state, profile, moment)
	if moment == "death":
		ribbons.award(state, profile)
		profile.lives_played += 1
		profile.best_score = maxi(profile.best_score, LifeSummary.score(state.player))
	if not earned.is_empty() or moment == "death":
		_save()
	return earned


## "" on success, otherwise why the node can't be bought.
func unlock(node_id: String) -> String:
	var reason := tree.can_unlock(profile, node_id)
	if reason.is_empty():
		tree.unlock(profile, node_id)
		_save()
	return reason


## Refunds every node. Returns the points refunded.
func respec() -> int:
	var refund := tree.respec(profile)
	_save()
	return refund


func set_pure_life(on: bool) -> void:
	profile.pure_life = on
	_save()


func _save() -> void:
	if not _can_save:
		push_error("ProfileManager: not saving over an unreadable profile at %s" % profile_path)
		return
	var err := ProfileIO.save(profile, profile_path)
	if err != OK:
		push_error("ProfileManager: save failed (%s)" % error_string(err))
