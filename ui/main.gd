extends Control
## Root scene: swaps screens and connects their signals to GameManager.

const MAIN_MENU := preload("res://ui/main_menu.tscn")
const LIFE_SCREEN := preload("res://ui/life_screen.tscn")
const OBITUARY := preload("res://ui/obituary.tscn")

var _screen: Control
var _life: LifeScreen


func _ready() -> void:
	show_main_menu()


func show_main_menu() -> void:
	var menu := _swap(MAIN_MENU) as MainMenu
	menu.set_can_continue(GameManager.has_save())
	menu.new_life_requested.connect(_on_new_life)
	menu.continue_requested.connect(_on_continue)


func _on_new_life() -> void:
	GameManager.new_life()
	_show_life()


func _on_continue() -> void:
	if GameManager.continue_life():
		_show_life()
	else:
		show_main_menu()


func _show_life() -> void:
	_life = _swap(LIFE_SCREEN) as LifeScreen
	_life.age_up_requested.connect(_on_age_up)
	_life.choice_made.connect(_on_choice)
	_life.result_closed.connect(_next_step)
	_life.show_state(GameManager.session.state)
	_next_step()


func _on_age_up() -> void:
	GameManager.age_up()
	_life.show_state(GameManager.session.state)
	_next_step()


func _on_choice(index: int) -> void:
	var result := GameManager.choose(index)
	_life.show_state(GameManager.session.state)
	var tag := ""
	if result["rolled"]:
		tag = "Success!" if result["success"] else "Failed"
	_life.show_result(result["text"], tag)


## After an action: show the obituary, the next pending event, or return to the feed.
func _next_step() -> void:
	var session: LifeSession = GameManager.session
	if session.is_over():
		var obituary := _swap(OBITUARY) as Obituary
		obituary.show_summary(GameManager.summary())
		obituary.new_life_requested.connect(_on_new_life)
	elif session.has_pending():
		var ev := session.current_event()
		var labels: Array[String] = []
		for choice: Dictionary in ev["choices"]:
			labels.append(TranslationServer.translate(choice["label"]))
		_life.show_event(TextFormat.format(session.state, ev["text"]), labels)
	else:
		_life.hide_modal()


func _swap(scene: PackedScene) -> Control:
	if _screen:
		remove_child(_screen)
		_screen.queue_free()
	_life = null
	_screen = scene.instantiate()
	add_child(_screen)
	return _screen
