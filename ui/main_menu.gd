class_name MainMenu
extends MarginContainer
## Title screen.

signal new_life_requested
signal continue_requested

@onready var _new_life: Button = %NewLifeButton
@onready var _continue: Button = %ContinueButton


func _ready() -> void:
	_new_life.pressed.connect(new_life_requested.emit)
	_continue.pressed.connect(continue_requested.emit)


func set_can_continue(can_continue: bool) -> void:
	_continue.disabled = not can_continue
