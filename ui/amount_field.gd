class_name AmountField
extends HBoxContainer
## An amount of money between − and +, which can also be typed. The buttons go to the next round
## price and repeat while held; typing may leave it too low or too high for a moment, so the owner
## checks value. While the phone's keyboard is up, the page moves so this stays in view.

signal changed(amount: int)

const HEIGHT := 52
const TEXT_SIZE := 28
const RULE := 2
const HOLD_SECONDS := 0.4
const REPEAT_SECONDS := 0.12
const MAX_DIGITS := 12
const LIFT_SPEED := 14.0  # how quickly the page gets out of the keyboard's way

var value := 0
var least := 0  # − stops here
var most := 0  # + stops here
## Design px below the field that must stay above the keyboard too: the buttons.
var keep_below := 0

var _input_line := LineEdit.new()
var _held: Button
var _held_up := false
var _wait := 0.0
var _lift := 0.0


## spoken: what the amount is, for a screen reader.
func _init(spoken: String) -> void:
	name = "Amount"
	add_theme_constant_override("separation", Palette.px(10))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_key("Less", "−", TextFormat.line("Less"), false))
	_input_line.name = "Number"
	_input_line.accessibility_name = spoken
	_input_line.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	_input_line.select_all_on_focus = true
	_input_line.context_menu_enabled = false
	_input_line.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_input_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_input_line.custom_minimum_size = Vector2(0, Palette.px(HEIGHT))
	_input_line.add_theme_constant_override("minimum_character_width", 0)
	_input_line.add_theme_font_size_override("font_size", Palette.px(TEXT_SIZE))
	_input_line.add_theme_color_override("font_selected_color", Palette.ink)
	var rule := StyleBoxFlat.new()
	rule.draw_center = false
	rule.border_width_bottom = Palette.px(RULE)
	rule.border_color = Palette.accent_text
	for state: String in ["normal", "focus"]:
		_input_line.add_theme_stylebox_override(state, rule)
	_input_line.text_changed.connect(_on_typed)
	_input_line.text_submitted.connect(func(_text: String) -> void: _input_line.release_focus())
	_input_line.focus_entered.connect(_show_value)
	_input_line.focus_exited.connect(_show_value)
	add_child(_input_line)
	add_child(_key("More", "+", TextFormat.line("More"), true))


func _enter_tree() -> void:
	_input_line.add_theme_font_override("font", get_theme_font("font", &"StatValue"))


func _exit_tree() -> void:
	_set_lift(0.0)


# On a phone a held button can miss the finger lifting, so any lifted finger ends the hold.
func _input(event: InputEvent) -> void:
	var tap := event as InputEventMouseButton
	var touch := event as InputEventScreenTouch
	if (tap != null and not tap.pressed) or (touch != null and not touch.pressed):
		_held = null


func _process(delta: float) -> void:
	_make_room(delta)
	if _held == null:
		return
	if not _held.is_pressed():
		_held = null
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = REPEAT_SECONDS
		_go(_held_up)


func set_value(amount: int) -> void:
	value = amount
	_show_value()


## muted: it's there, but not what is picked.
func set_muted(muted: bool) -> void:
	_input_line.add_theme_color_override("font_color", Palette.muted if muted else Palette.ink)


func _go(up: bool) -> void:
	set_value(clampi(Auction.above(value) if up else Auction.below(value), least, most))
	changed.emit(value)


# Only digits while typing, so the caret stays where it is.
func _show_value() -> void:
	_input_line.text = ("" if value == 0 else str(value)) if _input_line.has_focus() \
			else TextFormat.money(value)


func _on_typed(text: String) -> void:
	var digits := ""
	for letter in text:
		if letter >= "0" and letter <= "9" and digits.length() < MAX_DIGITS:
			digits += letter
	if digits != text:
		var caret := _input_line.caret_column - (text.length() - digits.length())
		_input_line.text = digits
		_input_line.caret_column = maxi(0, caret)
	value = digits.to_int()
	changed.emit(value)


# Not while a finger is down: the button under it would move away.
func _make_room(delta: float) -> void:
	var goal := 0.0
	if _input_line.has_focus():
		var window := float(DisplayServer.window_get_size().y)
		var screen := get_viewport_rect().size.y
		var keyboard := DisplayServer.virtual_keyboard_get_height() * screen / maxf(window, 1.0)
		var bottom := get_global_rect().end.y + Palette.px(keep_below)
		goal = clampf(bottom - (screen - keyboard), 0.0, keyboard)
	elif Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		return
	if not is_equal_approx(goal, _lift):
		_set_lift(goal if Settings.reduce_motion or absf(goal - _lift) < 1.0
				else lerpf(_lift, goal, minf(1.0, delta * LIFT_SPEED)))


func _set_lift(lift: float) -> void:
	if lift == _lift:
		return
	_lift = lift
	get_viewport().canvas_transform.origin.y = -lift


func _key(node_name: String, sign: String, spoken: String, up: bool) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = sign
	button.accessibility_name = spoken
	button.add_theme_font_size_override("font_size", Palette.px(24))
	button.custom_minimum_size = Vector2.ONE * Palette.px(HEIGHT)
	button.button_down.connect(func() -> void:
		_go(up)
		_held = button
		_held_up = up
		_wait = HOLD_SECONDS)
	return button
