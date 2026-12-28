@abstract
class_name Desk
extends RefCounted
## Runs sheets that lead to each other: keeps the way back, passes what I do to GameManager and
## tells what came of it on the sheet itself. main.gd gives it the life screen, and choose() the
## index of the button that was tapped. GiftDesk, HobbyDesk and LoveDesk are ones.

## The life changed: the pages need a refresh.
signal changed
## An option was picked, for the repeat pill.
@warning_ignore("unused_signal")
signal picked(activity_id: String, option_id: String)
## The sheet is done with.
signal closed

## [title, callable] of the sheet all this was opened from, [] for a page.
var from: Array = []

var _life: LifeScreen
# Gives chips for what changed since a LifeSession.snapshot().
var _changes: Callable
var _steps: Array[Array] = []  # [step, id], the open one last
# {"text", "chips"} of what just happened, {} for none.
var _banner: Dictionary = {}


func _init(life: LifeScreen, changes: Callable) -> void:
	_life = life
	_changes = changes


func open(step: String, id := 0) -> void:
	_steps = [[step, id]]
	_banner = {}
	_show()


## The button at index was tapped.
@abstract func choose(index: int) -> void


## Back or a tap outside: false when that closes the sheet, true when it went back a step.
func go_back() -> bool:
	if _steps.size() < 2:
		if from.is_empty():
			_close()
			return false
		(from[1] as Callable).call()
		return true
	_steps.pop_back()
	_banner = {}
	_show()
	return true


@abstract func _show() -> void


# What a step is called on the way back to it.
@abstract func _title_of(step: String, id: int) -> String


func _step() -> String:
	return _steps[-1][0]


func _id() -> int:
	return _steps[-1][1]


func _go_to(step: String, id := 0) -> void:
	_steps.append([step, id])
	_banner = {}
	_show()


func _state() -> GameState:
	return GameManager.session.state


func _close() -> void:
	_life.hide_modal()
	closed.emit()


# [title, callable] for UiKit.back_row, or [].
func _back() -> Array:
	if _steps.size() < 2:
		return [from[0], go_back] if not from.is_empty() else []
	return [_title_of(_steps[-2][0], _steps[-2][1]), go_back]


# Does something and keeps what it changed for the banner. what: returns the text. r: whose
# closeness may change. False when the life went on somewhere else, so there's nothing to show.
func _do(what: Callable, r: Relationship = null) -> bool:
	var before := GameManager.session.snapshot(r)
	var text := String(what.call())
	var chips: Array[Dictionary] = []
	chips.append_array(_changes.call(before) as Array)
	if r != null and r.closeness != int(before["closeness"]):
		var change := r.closeness - int(before["closeness"])
		chips.append({"text": "%s %s%d" % [r.person.first_name, "+" if change > 0 else "−",
				absi(change)], "kind": "relation"})
	_banner = {"text": text, "chips": chips} if not text.is_empty() else {}
	changed.emit()
	if GameManager.session.is_over() or GameManager.session.in_court():
		_close()
		return false
	return true
