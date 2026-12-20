class_name MainMenu
extends PanelContainer
## The journal's cover: balance and settings on top, the title over a room, then Continue,
## Random life and Custom life, skill tree and milestones. Settings are a page of their own.

## custom: true for Custom life (the form), false for Random life.
signal new_life_requested(custom: bool)
signal continue_requested
## tab: PrestigeScreen tab to open (PrestigeScreen.TREE or MILESTONES).
signal prestige_requested(tab: int)
signal pure_life_toggled(on: bool)
signal vibration_toggled(on: bool)
signal time_slots_toggled(on: bool)
signal text_size_changed(index: int)
## code: a locale from Settings.languages(), or "" to follow the phone.
signal language_changed(code: String)
signal reduce_motion_toggled(on: bool)
## index: one of the Settings.APPEARANCE_* values.
signal appearance_changed(index: int)

const LEAD_ICON := 22
## Design width of the tagline under the title.
const TAGLINE_WIDTH := 240
const PORTRAIT := 44
## Who sits in the room while there is no life to continue.
const STRANGER_AGE := 30

var _continue_name := ""
# Which new life the overwrite dialog is asking about.
var _custom := false
var _portrait: Control
# Locale code per item of the language picker ("" = Automatic).
var _language_codes: Array[String] = []

@onready var _new_life: Button = %NewLifeButton
@onready var _continue: Button = %ContinueButton
@onready var _prestige: Button = %PrestigeButton
@onready var _settings_button: Button = %SettingsButton
@onready var _settings: Control = %Settings
@onready var _cover: Control = %Cover
@onready var _room: RoomScene = %Room
@onready var _pure_life: CheckButton = %PureLifeToggle
@onready var _vibration: CheckButton = %VibrationToggle
@onready var _time_slots: CheckButton = %TimeSlotsToggle
@onready var _text_size: HBoxContainer = %TextSizeSegments
@onready var _language: OptionButton = %LanguageOption
@onready var _appearance: HBoxContainer = %AppearanceSegments
@onready var _reduce_motion: CheckButton = %ReduceMotionToggle
@onready var _dialog: ConfirmPanel = %OverwriteDialog


func _ready() -> void:
	_new_life.pressed.connect(_on_new_life.bind(false))
	get_viewport().size_changed.connect(_fit_new_life_row)
	_fit_new_life_row.call_deferred()
	(%CustomLifeButton as Button).pressed.connect(_on_new_life.bind(true))
	_dialog.confirmed.connect(func() -> void: new_life_requested.emit(_custom))
	_continue.pressed.connect(continue_requested.emit)
	(%Chevron as CanvasItem).modulate = Palette.on_accent
	_prestige.pressed.connect(prestige_requested.emit.bind(PrestigeScreen.TREE))
	(%SkillTreeButton as Button).pressed.connect(
			prestige_requested.emit.bind(PrestigeScreen.TREE))
	(%MilestonesButton as Button).pressed.connect(
			prestige_requested.emit.bind(PrestigeScreen.MILESTONES))
	for link: Array in [[%SkillTreeButton, "skill"], [%MilestonesButton, "medal"]]:
		(link[0] as Button).icon = Icons.art(link[1])
		UiKit.keep_icon_colors(link[0] as Button)
	UiKit.keep_icon_colors(_settings_button)
	_settings_button.pressed.connect(show_settings)
	(%SettingsBack as Button).pressed.connect(hide_settings)
	_pure_life.toggled.connect(pure_life_toggled.emit)
	_vibration.toggled.connect(vibration_toggled.emit)
	_time_slots.toggled.connect(time_slots_toggled.emit)
	_add_segments(_text_size, Settings.TEXT_SIZE_NAMES, text_size_changed)
	_language_codes.append("")
	_language.add_item(TextFormat.line("Automatic"))
	for code in Settings.languages():
		_language_codes.append(code)
		_language.add_item(TranslationServer.get_locale_name(code))
	_language.item_selected.connect(
			func(index: int) -> void: language_changed.emit(_language_codes[index]))
	_reduce_motion.toggled.connect(reduce_motion_toggled.emit)
	_add_segments(_appearance, Settings.APPEARANCE_NAMES, appearance_changed)
	get_viewport().size_changed.connect(_fit_widths)
	_fit_widths()


## preview: from GameManager.save_preview(); {} hides the Continue card.
func set_continue(preview: Dictionary) -> void:
	_continue.disabled = preview.is_empty()
	_continue.visible = not preview.is_empty()
	# One filled button: Continue when there is a life, Random life otherwise.
	_new_life.theme_type_variation = &"PrimaryButton" if preview.is_empty() else &""
	_fit_new_life_row.call_deferred()
	_show_room(preview)
	if preview.is_empty():
		return
	var full_name: String = preview["name"]
	_continue_name = full_name
	(%ContinueName as Label).text = full_name
	_continue.accessibility_name = TextFormat.line("Continue: %s") % full_name
	if _portrait != null:
		_portrait.queue_free()
	_portrait = Portrait.rect(preview["person"] as LifeCharacter, PORTRAIT, true)
	(%Row as Control).add_child(_portrait)
	(%Row as Control).move_child(_portrait, 0)
	var parts := PackedStringArray([
		TextFormat.line("Age %d") % int(preview["age"]),
		TextFormat.line("Generation %d") % int(preview["generation"]),
	])
	(%ContinueSub as Label).text = " · ".join(parts)


## balance: e.g. "12 PP".
func set_prestige(balance: String, pure_life: bool) -> void:
	_prestige.text = balance
	_pure_life.set_pressed_no_signal(pure_life)


func set_time_slots(on: bool) -> void:
	_time_slots.set_pressed_no_signal(on)


func set_vibration(on: bool) -> void:
	_vibration.set_pressed_no_signal(on)


func set_display(text_size: int, reduce_motion: bool) -> void:
	(_text_size.get_child(text_size) as Button).set_pressed_no_signal(true)
	_reduce_motion.set_pressed_no_signal(reduce_motion)


func set_language(code: String) -> void:
	_language.select(maxi(_language_codes.find(code), 0))


## index: one of the Settings.APPEARANCE_* values.
func set_appearance(index: int) -> void:
	(_appearance.get_child(index) as Button).set_pressed_no_signal(true)


func show_settings() -> void:
	_settings.show()
	_cover.hide()


func hide_settings() -> void:
	_settings.hide()
	_cover.show()
	_fit_new_life_row.call_deferred()


## Closes the open language list or the question on screen; false when there is none.
func close_dialog() -> bool:
	var list := _language.get_popup()
	if list.visible:
		list.hide()
		return true
	var open := _dialog.visible
	_dialog.hide()
	return open


func is_settings_open() -> bool:
	return _settings.visible


# A life in progress would be replaced, so ask first.
func _on_new_life(custom: bool) -> void:
	_custom = custom
	if not _continue.visible:
		new_life_requested.emit(custom)
		return
	_dialog.ask(TextFormat.line("New life"),
			TextFormat.line("Start over? %s's life will be gone for good.") % _continue_name,
			TextFormat.line("Start over"), TextFormat.line("Keep playing"), true)


# Larger text can make Random life and Custom life too wide to share a row: drop their icons.
func _fit_new_life_row() -> void:
	if not is_inside_tree() or not _cover.visible:
		return  # replaced before the deferred call ran, or no width behind Settings
	var buttons: Array[Button] = [_new_life, %CustomLifeButton as Button]
	var icons: Array[Texture2D] = [Icons.art("dice"), Icons.art("pen")]
	for i in buttons.size():
		UiKit.lead_icon(buttons[i], icons[i], LEAD_ICON, false)
	if (_new_life.get_parent() as Control).get_combined_minimum_size().x > _cover.size.x:
		for button in buttons:
			UiKit.lead_icon(button, null, LEAD_ICON)


# The person whose life is saved sits in the room, or a stranger with a cat.
func _show_room(preview: Dictionary) -> void:
	var person := preview.get("person") as LifeCharacter
	if person == null:
		person = LifeCharacter.new()
		person.gender = "female"
		person.age = STRANGER_AGE
	var nobody: Array[LifeCharacter] = []
	_room.show_room("life", {"player": person, "skin": Palette.skin, "happiness": 80,
			"health": 80, "season": 0, "cat": true, "car": false, "degree": false,
			"wedding": false, "people": nobody})


func _add_segments(bar: HBoxContainer, names: Array[String], changed: Signal) -> void:
	var group := ButtonGroup.new()
	for i in names.size():
		var segment := Button.new()
		segment.theme_type_variation = &"SegmentButton"
		segment.text = TextFormat.line(names[i])
		segment.toggle_mode = true
		segment.button_group = group
		segment.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		segment.custom_minimum_size.y = Palette.px(48)
		segment.toggled.connect(func(on: bool) -> void:
			if on:
				changed.emit(i))
		bar.add_child(segment)


# The tagline keeps the design's measure unless the screen is narrower.
func _fit_widths() -> void:
	UiKit.fit_width([%Tagline as Control] as Array[Control], self, TAGLINE_WIDTH)
