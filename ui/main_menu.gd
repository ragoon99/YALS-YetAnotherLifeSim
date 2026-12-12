class_name MainMenu
extends PanelContainer
## Title screen: PP balance and settings on top, the logo, then Continue / new life / skill
## tree / milestones. The gear shows the settings card in place of the logo.

signal new_life_requested
signal continue_requested
## tab: PrestigeScreen tab to open (PrestigeScreen.TREE or MILESTONES).
signal prestige_requested(tab: int)
signal pure_life_toggled(on: bool)
signal vibration_toggled(on: bool)
signal time_slots_toggled(on: bool)

@onready var _new_life: Button = %NewLifeButton
@onready var _continue: Button = %ContinueButton
@onready var _prestige: Button = %PrestigeButton
@onready var _settings_button: Button = %SettingsButton
@onready var _settings: Control = %Settings
@onready var _hero: Control = %Hero
@onready var _pure_life: CheckButton = %PureLifeToggle
@onready var _vibration: CheckButton = %VibrationToggle
@onready var _time_slots: CheckButton = %TimeSlotsToggle


func _ready() -> void:
	_new_life.pressed.connect(new_life_requested.emit)
	_continue.pressed.connect(continue_requested.emit)
	_prestige.pressed.connect(prestige_requested.emit.bind(PrestigeScreen.TREE))
	(%SkillTreeButton as Button).pressed.connect(
			prestige_requested.emit.bind(PrestigeScreen.TREE))
	(%MilestonesButton as Button).pressed.connect(
			prestige_requested.emit.bind(PrestigeScreen.MILESTONES))
	_settings_button.toggled.connect(_on_settings_toggled)
	_pure_life.toggled.connect(pure_life_toggled.emit)
	_vibration.toggled.connect(vibration_toggled.emit)
	_time_slots.toggled.connect(time_slots_toggled.emit)


## preview: from GameManager.save_preview(); {} hides the Continue card.
func set_continue(preview: Dictionary) -> void:
	_continue.disabled = preview.is_empty()
	_continue.visible = not preview.is_empty()
	if preview.is_empty():
		return
	var full_name: String = preview["name"]
	(%ContinueInitials as Label).text = UiKit.initials(full_name)
	(%ContinueName as Label).text = TextFormat.line("Continue: %s") % full_name
	var parts := PackedStringArray([
		TextFormat.line("Age %d") % int(preview["age"]),
		TextFormat.line("Generation %d") % int(preview["generation"]),
	])
	if not String(preview["city"]).is_empty():
		parts.append(preview["city"])
	(%ContinueSub as Label).text = " · ".join(parts)


## balance: e.g. "12 PP".
func set_prestige(balance: String, pure_life: bool) -> void:
	_prestige.text = balance
	_pure_life.set_pressed_no_signal(pure_life)


func set_time_slots(on: bool) -> void:
	_time_slots.set_pressed_no_signal(on)


func set_vibration(on: bool) -> void:
	_vibration.set_pressed_no_signal(on)


func _on_settings_toggled(on: bool) -> void:
	_settings.visible = on
	_hero.visible = not on
