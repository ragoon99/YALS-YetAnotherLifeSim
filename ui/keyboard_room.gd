class_name KeyboardRoom
extends Node
## Moves the page up while the phone's keyboard is open for a text field, so the field and what
## belongs to it stay in view. Goes under the field as a child.

const SPEED := 14.0

## Design px below the field that must stay above the keyboard too.
var keep_below := 0

var _input_line: LineEdit
var _lift := 0.0


func _init(input_line: LineEdit, below := 0) -> void:
	name = "KeyboardRoom"
	_input_line = input_line
	keep_below = below


func _exit_tree() -> void:
	_set_lift(0.0)


# Not while a finger is down: the button under it would move away.
func _process(delta: float) -> void:
	var goal := 0.0
	if _input_line.has_focus():
		var window := float(DisplayServer.window_get_size().y)
		var screen := _input_line.get_viewport_rect().size.y
		goal = lift_for(_input_line.get_global_rect().end.y + Palette.px(keep_below), screen,
				DisplayServer.virtual_keyboard_get_height() * screen / maxf(window, 1.0))
	elif Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		return
	if not is_equal_approx(goal, _lift):
		_set_lift(goal if Settings.reduce_motion or absf(goal - _lift) < 1.0
				else lerpf(_lift, goal, minf(1.0, delta * SPEED)))


## How far a page must go up to keep everything above bottom clear of the keyboard.
static func lift_for(bottom: float, screen: float, keyboard: float) -> float:
	return clampf(bottom - (screen - keyboard), 0.0, keyboard)


func _set_lift(lift: float) -> void:
	if lift == _lift:
		return
	_lift = lift
	get_viewport().canvas_transform.origin.y = -lift
