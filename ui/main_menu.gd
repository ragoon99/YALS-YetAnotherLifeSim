class_name MainMenu
extends PanelContainer
## Title screen: PP balance and settings on top, the logo, then Continue, Random life and
## Custom life, skill tree and milestones. The gear shows the settings card in place of the logo.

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

const DICE_ICON := preload("res://assets/icons/dice.svg")
const PENCIL_ICON := preload("res://assets/icons/pencil.svg")
## Design width of the tagline under the title.
const TAGLINE_WIDTH := 280

var _continue_name := ""
# Which new life the overwrite dialog is asking about.
var _custom := false
var _continue_icon: TextureRect
# Locale code per item of the language picker ("" = Automatic).
var _language_codes: Array[String] = []

@onready var _new_life: Button = %NewLifeButton
@onready var _continue: Button = %ContinueButton
@onready var _prestige: Button = %PrestigeButton
@onready var _settings_button: Button = %SettingsButton
@onready var _settings: Control = %Settings
@onready var _hero: Control = %Hero
@onready var _pure_life: CheckButton = %PureLifeToggle
@onready var _vibration: CheckButton = %VibrationToggle
@onready var _time_slots: CheckButton = %TimeSlotsToggle
@onready var _text_size: OptionButton = %TextSizeOption
@onready var _language: OptionButton = %LanguageOption
@onready var _appearance: HBoxContainer = %AppearanceSegments
@onready var _reduce_motion: CheckButton = %ReduceMotionToggle


func _ready() -> void:
	_new_life.pressed.connect(_on_new_life.bind(false))
	get_viewport().size_changed.connect(_fit_new_life_row)
	_fit_new_life_row.call_deferred()
	(%CustomLifeButton as Button).pressed.connect(_on_new_life.bind(true))
	var dialog := %OverwriteDialog as ConfirmationDialog
	dialog.confirmed.connect(func() -> void: new_life_requested.emit(_custom))
	UiKit.style_dialog(dialog)
	_continue.pressed.connect(continue_requested.emit)
	(_continue.get_node("Margin/Row/Chevron") as CanvasItem).modulate = Palette.primary
	_prestige.pressed.connect(prestige_requested.emit.bind(PrestigeScreen.TREE))
	(%SkillTreeButton as Button).pressed.connect(
			prestige_requested.emit.bind(PrestigeScreen.TREE))
	(%MilestonesButton as Button).pressed.connect(
			prestige_requested.emit.bind(PrestigeScreen.MILESTONES))
	_settings_button.toggled.connect(_on_settings_toggled)
	_pure_life.toggled.connect(pure_life_toggled.emit)
	_vibration.toggled.connect(vibration_toggled.emit)
	_time_slots.toggled.connect(time_slots_toggled.emit)
	for size_name in Settings.TEXT_SIZE_NAMES:
		_text_size.add_item(TextFormat.line(size_name))
	_text_size.item_selected.connect(text_size_changed.emit)
	_language_codes.append("")
	_language.add_item(TextFormat.line("Automatic"))
	for code in Settings.languages():
		_language_codes.append(code)
		_language.add_item(TranslationServer.get_locale_name(code))
	_language.item_selected.connect(
			func(index: int) -> void: language_changed.emit(_language_codes[index]))
	# The row labels read like the toggles above them.
	for row_label: Label in [%TextSizeLabel as Label, %LanguageLabel as Label]:
		row_label.add_theme_font_override("font", _vibration.get_theme_font("font"))
		row_label.add_theme_font_size_override("font_size",
				_vibration.get_theme_font_size("font_size"))
		row_label.add_theme_color_override("font_color", Palette.ink)
	_reduce_motion.toggled.connect(reduce_motion_toggled.emit)
	var look_label := %AppearanceLabel as Label
	look_label.add_theme_font_override("font", _vibration.get_theme_font("font"))
	look_label.add_theme_font_size_override("font_size",
			_vibration.get_theme_font_size("font_size"))
	look_label.add_theme_color_override("font_color", Palette.ink)
	var group := ButtonGroup.new()
	for i in Settings.APPEARANCE_NAMES.size():
		var segment := Button.new()
		segment.theme_type_variation = &"SegmentButton"
		segment.text = TextFormat.line(Settings.APPEARANCE_NAMES[i])
		segment.toggle_mode = true
		segment.button_group = group
		segment.custom_minimum_size.y = Palette.px(44)
		segment.toggled.connect(_on_appearance_toggled.bind(i))
		_appearance.add_child(segment)
	get_viewport().size_changed.connect(_fit_widths)
	(%NameRow as Control).resized.connect(_fit_continue_name)
	_fit_widths()


## preview: from GameManager.save_preview(); {} hides the Continue card.
func set_continue(preview: Dictionary) -> void:
	_continue.disabled = preview.is_empty()
	_continue.visible = not preview.is_empty()
	if preview.is_empty():
		return
	var full_name: String = preview["name"]
	_continue_name = full_name
	(%ContinueInitials as Label).text = UiKit.initials(full_name)
	(%ContinueName as Label).text = TextFormat.line("Continue: %s") % full_name
	_show_continue_gender(String(preview.get("gender", "")))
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


func set_display(text_size: int, reduce_motion: bool) -> void:
	_text_size.select(text_size)
	_reduce_motion.set_pressed_no_signal(reduce_motion)


func set_language(code: String) -> void:
	_language.select(maxi(_language_codes.find(code), 0))


## index: one of the Settings.APPEARANCE_* values.
func set_appearance(index: int) -> void:
	(_appearance.get_child(index) as Button).set_pressed_no_signal(true)


## Opens the settings card in place of the logo (after the menu is rebuilt in a new look).
func show_settings() -> void:
	_settings_button.button_pressed = true


# A life in progress would be replaced, so ask first.
func _on_new_life(custom: bool) -> void:
	_custom = custom
	if not _continue.visible:
		new_life_requested.emit(custom)
		return
	var dialog := %OverwriteDialog as ConfirmationDialog
	dialog.dialog_text = TextFormat.line("Start over? %s's life will be gone for good.") \
			% _continue_name
	dialog.popup_centered(Vector2i(Palette.px(330), 0))


# Larger text can make Random life and Custom life too wide to share a row: drop their icons.
func _fit_new_life_row() -> void:
	if not is_inside_tree():
		return  # replaced before the deferred call ran
	var buttons: Array[Button] = [_new_life, %CustomLifeButton as Button]
	var icons: Array[Texture2D] = [DICE_ICON, PENCIL_ICON]
	for i in buttons.size():
		buttons[i].icon = icons[i]
	if get_combined_minimum_size().x > get_viewport_rect().size.x:
		for button in buttons:
			button.icon = null


func _on_appearance_toggled(on: bool, index: int) -> void:
	if on:
		appearance_changed.emit(index)


func _on_settings_toggled(on: bool) -> void:
	_settings.visible = on
	_hero.visible = not on


# The tagline keeps the design's measure unless the screen is narrower.
# Gender-tinted initials tile, and the ♂/♀ icon right after "Continue: name".
func _show_continue_gender(gender: String) -> void:
	var look := PeoplePage.avatar_look(gender, &"AvatarMenu")
	(%Avatar as Control).theme_type_variation = look[0]
	(%ContinueInitials as Control).theme_type_variation = look[1]
	if _continue_icon != null:
		_continue_icon.queue_free()
	_continue_icon = PeoplePage.gender_icon(gender)
	if _continue_icon != null:
		(%NameRow as Control).add_child(_continue_icon)
	_fit_continue_name()


# The name keeps its natural width so the icon sits right after it, and gives way (with an
# ellipsis) only when the row is too narrow.
func _fit_continue_name() -> void:
	var row := %NameRow as HBoxContainer
	var name_label := %ContinueName as Label
	var font := name_label.get_theme_font("font")
	var natural := font.get_string_size(name_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			name_label.get_theme_font_size("font_size")).x
	var room := row.size.x
	if is_instance_valid(_continue_icon) and not _continue_icon.is_queued_for_deletion():
		room -= _continue_icon.custom_minimum_size.x \
				+ float(row.get_theme_constant("separation"))
	name_label.custom_minimum_size.x = clampf(room, 0.0, ceilf(natural))


func _fit_widths() -> void:
	UiKit.fit_width([%Tagline as Control] as Array[Control], self, TAGLINE_WIDTH)
