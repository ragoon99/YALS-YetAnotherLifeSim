class_name StartScreen
extends Control
## The first screen: the menu, shown before the rest of the game has loaded. The game
## (ui/main.tscn) loads in the background, then takes over this page and menu. What was tapped
## until then waits for it.
## Keep this light: everything a script here names has to compile before the menu shows
## (tests/ui/test_start.gd has a limit).

const GAME := "res://ui/main.tscn"
const MENU := preload("res://ui/main_menu.tscn")
const CONFIG := "res://data/config.json"
## How worn the paper is outside a life, like an adult's page.
const MENU_WEAR := 0.32
## These leave the menu, so the loading screen covers it.
const LEAVING: Array[StringName] = [&"continue_requested", &"new_life_requested",
		&"prestige_requested"]

var _paper := Paper.new()
var _motes := Motes.new()
var _menu: MainMenu
var _loading: LoadingLetters  # over everything after a tap that leaves the menu
# A thread of its own, not ResourceLoader.load_threaded_request: that spreads scripts over
# several workers, which sometimes wait for each other forever (Godot 4.8).
var _loader := Thread.new()
# What was tapped before the game had loaded: [[signal name, arguments], ...].
var _asked: Array[Array] = []
var _catchers: Dictionary[StringName, Callable] = {}


func _ready() -> void:
	ScrollReach.watch(get_tree())
	Settings.load_settings()
	Settings.apply_language()
	add_child(_paper, false, Node.INTERNAL_MODE_FRONT)
	SafeArea.fill(_paper)
	_paper.add_child(_motes)
	_paper.wear = MENU_WEAR
	JournalTheme.put_on(get_tree().root, Skins.DEFAULT)
	get_tree().root.content_scale_factor = Settings.text_scale()
	get_viewport().size_changed.connect(_apply_safe_area)
	_apply_safe_area()
	_show_menu()
	set_process(false)
	# The menu first: loading would compete with drawing it. The first frame is drawn between
	# these two.
	await get_tree().process_frame
	await get_tree().process_frame
	if OS.is_debug_build():
		print("startup: first menu frame at %d ms" % Time.get_ticks_msec())
	_loader.start(func() -> Resource: return load(GAME))
	set_process(true)


func _process(_delta: float) -> void:
	if _loader.is_alive():
		return
	# Moving the menu would drop a tap or close the keyboard.
	if _asked.is_empty() and (_menu.is_in_use()
			or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)):
		return
	set_process(false)
	var game := _loader.wait_to_finish() as PackedScene
	if OS.is_debug_build():
		print("startup: game loaded at %d ms" % Time.get_ticks_msec())
	_hand_over(game)


func _exit_tree() -> void:
	if _loader.is_started():
		_loader.wait_to_finish()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and _menu != null \
			and not _menu.close_dialog() and not _menu.go_back():
		SystemBars.leave(get_tree())


func _apply_safe_area() -> void:
	SafeArea.apply(self)


func _show_menu() -> void:
	_menu = MENU.instantiate() as MainMenu
	add_child(_menu)
	var preview := SavePreview.read(SavePreview.DEFAULT_PATH)
	_menu.set_continue(preview)
	var profile := ProfileIO.load_profile(ProfileIO.DEFAULT_PATH)
	if profile == null:
		profile = Profile.new()  # unreadable; ProfileManager won't save over it
	var config := DataLoader.load_dict(CONFIG)
	_menu.set_prestige("%d %s" % [profile.pp,
			TextFormat.line(String(config.get("currency_short", "PP")))], profile.pure_life)
	HelpPage.greet(not preview.is_empty() or JsonFile.exists(ProfileIO.DEFAULT_PATH))
	_menu.show_saved_settings()
	for info in (_menu.get_script() as Script).get_script_signal_list():
		var id := StringName(info["name"] as String)
		_catchers[id] = (func(...args: Array) -> void: _catch(id, args))
		_menu.connect(id, _catchers[id])


func _catch(id: StringName, args: Array) -> void:
	_asked.append([id, args])
	if id in LEAVING and _loading == null:
		_loading = LoadingLetters.new()
		_menu.show_title(false)
		add_child(_loading)


func _hand_over(scene: PackedScene) -> void:
	for id in _catchers:
		_menu.disconnect(id, _catchers[id])
	_menu.show_title(true)
	remove_child(_menu)
	remove_child(_paper)
	var game := scene.instantiate() as Control
	game.call("take_over", _paper, _motes, _menu)
	var tree := get_tree()
	tree.root.add_child(game)
	tree.current_scene = game
	for asked in _asked:
		_menu.callv("emit_signal", [asked[0]] + (asked[1] as Array))
	queue_free()
