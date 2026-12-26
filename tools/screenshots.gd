extends SceneTree
## Renders the store screenshots (store/listing-en.md) by playing a seeded life in the real UI.
## Needs a renderer, so not --headless. Store size: 1080x1920 portrait.
## Run: godot --path . --resolution 1080x1920 -s tools/screenshots.gd -- [--dark] [--out <dir>]
## (on a machine without a display: xvfb-run -a godot --rendering-driver opengl3 ...)
## Uses its own save, profile and settings files, so the player's data is never touched.

# Loaded at run time: main.gd needs the autoloads, which exist only after the first frame.
const MAIN_PATH := "res://ui/main.tscn"
const TMP_DIR := "user://screenshots_tmp"
const DEFAULT_OUT := "res://build/screenshots"
const SEED := 20261213
## Age to show the event card and the Work/People pages at.
const SHOWCASE_AGE := 34
const SETTLE_FRAMES := 12
## Prestige Points on the throwaway profile, so the skill tree screen has choices to show.
const PROFILE_PP := 40
const MAX_STEPS := 4000

var _out := DEFAULT_OUT
var _suffix := ""
var _main: Control
# Picks event choices and routine actions, so the same seed gives the same screenshots.
var _rng := RandomNumberGenerator.new()


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var dark := "--dark" in args
	var out_at := args.find("--out")
	if out_at >= 0 and out_at + 1 < args.size():
		_out = args[out_at + 1]
	_suffix = "_dark" if dark else ""
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	await process_frame
	_use_temp_files(dark)
	seed(SEED)
	_rng.seed = SEED
	_main = (load(MAIN_PATH) as PackedScene).instantiate()
	root.add_child(_main)
	await _settle()
	_press(_screen(), "NewLifeButton")
	await _settle()
	await _play_until(SHOWCASE_AGE)
	await _show_event_card()
	await _shot("01_life_event")
	var life := _screen() as LifeScreen
	life.show_tab(2, false)
	await _shot("02_work")
	life.show_tab(1, false)
	await _shot("03_people")
	life.show_tab(0, false)
	await _shoot_date(life)
	await _play_to_the_end()
	await _shot("06_obituary")
	(_main as Object).call("show_prestige")
	await _shot("05_skill_tree")
	_cleanup()
	print("screenshots: saved to %s" % ProjectSettings.globalize_path(_out))
	quit()


# Throwaway save, profile and settings; reduce motion so no shot catches a half-done slide.
func _use_temp_files(dark: bool) -> void:
	DirAccess.make_dir_recursive_absolute(TMP_DIR)
	GameManager.save_path = TMP_DIR + "/current.json"
	SaveIO.delete(TMP_DIR + "/current.json")
	ProfileManager.profile_path = TMP_DIR + "/profile.json"
	SaveIO.delete(TMP_DIR + "/profile.json")
	ProfileManager.load_profile()
	ProfileManager.profile.pp = PROFILE_PP
	Settings.path = TMP_DIR + "/settings.cfg"
	Settings.load_settings()
	Settings.reduce_motion = true
	Settings.appearance = Settings.APPEARANCE_DARK if dark else Settings.APPEARANCE_LIGHT
	Settings.save_settings()


func _cleanup() -> void:
	for f in DirAccess.get_files_at(TMP_DIR):
		DirAccess.remove_absolute(TMP_DIR.path_join(f))


func _screen() -> Control:
	return _main.get_child(0) as Control


func _press(screen: Node, unique_name: String) -> void:
	(screen.get_node("%" + unique_name) as Button).pressed.emit()


func _modal() -> EventModal:
	return _screen().get_node("%EventModal") as EventModal


func _card() -> EventCard:
	return _screen().get_node("%EventCard") as EventCard


func _settle() -> void:
	for i in SETTLE_FRAMES:
		await process_frame


func _shot(shot_name: String) -> void:
	var toast := _screen().get_node_or_null("%Toast") as Control
	if toast != null:
		toast.hide()  # a milestone toast would cover the page header
	await _settle()
	var path := _out.path_join("%s%s.png" % [shot_name, _suffix])
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(path))


# Ages up (taking the first choice of every event) until the given age.
func _play_until(age: int) -> void:
	var steps := 0
	while _screen() is LifeScreen and GameManager.session.state.player.age < age \
			and steps < MAX_STEPS:
		steps += 1
		_step()
		await process_frame


# Keeps aging until an event with choices is on screen, for the first shot.
func _show_event_card() -> void:
	var steps := 0
	while _screen() is LifeScreen and steps < MAX_STEPS:
		steps += 1
		var open := _modal().visible or (_screen() as LifeScreen).is_recap_open()
		if not open and _card().needs_answer():
			return
		_step()
		await process_frame


# Opens the dating minigame from Activities, shoots its first round, then plays it out.
func _shoot_date(life: LifeScreen) -> void:
	life.activity_selected.emit("date")
	await process_frame
	var play: Button = null
	for child in _modal().get_node("%Choices").get_children():
		if (child as Button).accessibility_name.ends_with("(play)"):
			play = child as Button
	if play == null:
		print("screenshots: no date minigame for this life, skipped 04_minigame")
		await _resolve_modals()
		return
	play.pressed.emit()
	var date := _main.get_child(_main.get_child_count() - 1) as DateScreen
	await _shot("04_minigame")
	while is_instance_valid(date) and date.is_inside_tree():
		(date.get_node("%Lines").get_child(0) as Button).pressed.emit()
		(date.get_node("%NextButton") as Button).pressed.emit()
		await process_frame
	await _resolve_modals()


func _resolve_modals() -> void:
	while _screen() is LifeScreen and _modal().visible:
		if _modal().get_node("%Choices").get_child_count() == 0:
			(_screen() as LifeScreen).modal_outside_pressed.emit()
		else:
			(_modal().get_node("%Choices").get_child(0) as Button).pressed.emit()
		await process_frame


func _play_to_the_end() -> void:
	var steps := 0
	while _screen() is LifeScreen and steps < MAX_STEPS:
		steps += 1
		_step()
		await process_frame


# Answers the year's event with a random choice, else does the year's routine and ages up.
func _step() -> void:
	var life := _screen() as LifeScreen
	var modal := _modal()
	var race := _main.get_child(-1) as RaceScreen
	if race != null:
		race.moves()[_rng.randi() % race.moves().size()].pressed.emit()
	elif life.is_recap_open():
		life.close_recap()
	elif not modal.visible and _card().needs_answer():
		var answers := _card().choices()
		answers[_rng.randi() % answers.size()].pressed.emit()
	elif modal.visible:
		var choices := modal.get_node("%Choices").get_children().filter(
				func(n: Node) -> bool: return n is Button and not (n as Button).disabled)
		if choices.is_empty():
			life.modal_outside_pressed.emit()  # a sheet to look at
		else:
			(choices[_rng.randi() % choices.size()] as Button).pressed.emit()
	else:
		_routine()
		_press(_screen(), "AgeUpButton")


# A diligent life: studies, goes to university, applies for jobs and works hard.
func _routine() -> void:
	var session := GameManager.session
	var state := session.state
	var actions: Array = session.work_actions().map(
			func(a: Dictionary) -> String: return String(a["id"]))
	if "study" in actions:
		GameManager.do_work_option("study")
	if "university" in actions:
		var majors := session.work_options("university")
		if not majors.is_empty():
			GameManager.do_work_option(String(majors[0]["id"]))
	if "find_job" in actions and state.job == null and not state.education.in_school():
		for listing: Dictionary in session.careers.listings(state).slice(0, 3):
			GameManager.do_work_option("job:" + String(listing["career"]["id"]))
			if state.job != null:
				break
	# Starting a degree above can end the job, so check it again.
	if state.job != null and state.rng.chance(0.2):
		GameManager.set_work_style(Job.ALL_IN)
