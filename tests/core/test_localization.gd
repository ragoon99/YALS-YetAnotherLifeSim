extends GutTest
## Plays lives through GameManager and checks that every string shown has a row in
## localization/strings.csv (run tools/extract_strings.gd after adding text).

const TEST_SAVE := "user://test_saves/localization.json"
const LIVES := 6


func before_all() -> void:
	GameManager.save_path = TEST_SAVE
	TextFormat.missing.clear()
	TextFormat.track_missing = true


func after_all() -> void:
	TextFormat.track_missing = false
	SaveIO.delete(TEST_SAVE)
	GameManager.save_path = GameManager.DEFAULT_SAVE_PATH


func test_english_translation_is_loaded() -> void:
	assert_not_null(TranslationServer.get_translation_object("en"))
	assert_eq(TextFormat.line("Life score"), "Life score")


func test_shown_text_has_translation_rows() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for life in LIVES:
		GameManager.new_life(1000 + life)
		_play(rng)
	# Pure format strings ("%s · %s") have no words to translate.
	var words := RegEx.create_from_string("[A-Za-z]{2,}")
	var placeholders := RegEx.create_from_string("%[-+0-9.]*[sdfxX%]|\\{[a-z_]+\\}")
	var keys: Array = TextFormat.missing.keys().filter(func(k: String) -> bool:
		return words.search(placeholders.sub(k, "", true)) != null)
	keys.sort()
	for key: String in keys:
		gut.p("missing: " + key.c_escape())
	assert_eq(keys.size(), 0, "strings shown without a row in strings.csv")


func _play(rng: RandomNumberGenerator) -> void:
	var session := GameManager.session
	var guard := 0
	while not session.is_over() and guard < 400:
		guard += 1
		if session.in_court():
			var court := session.court_options()
			GameManager.do_court_option(String(court[rng.randi() % court.size()]["id"]))
		elif session.has_pending():
			GameManager.choose(rng.randi() % _show_event(session))
		else:
			_browse(rng)
			# An activity can start an event or a trial, which must be resolved first.
			if not session.has_pending() and not session.in_court():
				GameManager.age_up()
	GameManager.summary()
	GameManager.successors()


## Formats the current event like the UI does; returns its number of choices.
func _show_event(session: LifeSession) -> int:
	var ev := session.current_event()
	var choices: Array = ev.get("choices", [])
	# About a company or a pastime: ready to show.
	if ev.has("card") or session.state.pending_events[0].has("pastime"):
		return choices.size()
	for choice: Dictionary in choices:
		StoryText.format(session.state, choice["label"], session.current_target())
	StoryText.format(session.state, ev["text"], session.current_target())
	return maxi(choices.size(), 1)


## Opens every menu the UI would show this year and does one random activity.
func _browse(rng: RandomNumberGenerator) -> void:
	var session := GameManager.session
	session.work_summary()
	var picks: Array[String] = []
	for a: Dictionary in session.activities():
		var id := String(a["id"])
		session.activity_prompt(id)
		for o: Dictionary in session.activity_options(id):
			picks.append(String(o["id"]))
	for o: Dictionary in session.activity_options("pets"):
		picks.append(String(o["id"]))
	for pet in session.state.leisure.pets:
		session.state.pet_data.view(session.state, pet["id"])
	for a: Dictionary in session.work_actions():
		session.work_options(String(a["id"]))
	for a: Dictionary in session.money_actions():
		session.money_prompt(String(a["id"]))
		session.money_options(String(a["id"]))
	picks = picks.filter(func(id: String) -> bool: return not id.begins_with("minigame:"))
	if not picks.is_empty() and rng.randf() < 0.5:
		GameManager.do_activity(picks[rng.randi() % picks.size()])
