class_name MainMenu
extends MarginContainer
## Title screen.

signal new_life_requested
signal continue_requested
signal prestige_requested
signal pure_life_toggled(on: bool)
signal vibration_toggled(on: bool)
signal time_slots_toggled(on: bool)

@onready var _new_life: Button = %NewLifeButton
@onready var _continue: Button = %ContinueButton
@onready var _prestige: Button = %PrestigeButton
@onready var _pure_life: CheckButton = %PureLifeToggle
@onready var _vibration: CheckButton = %VibrationToggle
@onready var _time_slots: CheckButton = %TimeSlotsToggle


func _ready() -> void:
	_new_life.pressed.connect(new_life_requested.emit)
	_continue.pressed.connect(continue_requested.emit)
	_prestige.pressed.connect(prestige_requested.emit)
	_pure_life.toggled.connect(pure_life_toggled.emit)
	_vibration.toggled.connect(vibration_toggled.emit)
	_time_slots.toggled.connect(time_slots_toggled.emit)


func set_can_continue(can_continue: bool) -> void:
	_continue.disabled = not can_continue


## balance: e.g. "12 PP".
func set_prestige(balance: String, pure_life: bool) -> void:
	_prestige.text = TextFormat.line("Prestige · %s") % balance
	_pure_life.set_pressed_no_signal(pure_life)


func set_time_slots(on: bool) -> void:
	_time_slots.set_pressed_no_signal(on)


func set_vibration(on: bool) -> void:
	_vibration.set_pressed_no_signal(on)
