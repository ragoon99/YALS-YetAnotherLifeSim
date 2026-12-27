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
signal gambling_toggled(on: bool)
signal drugs_toggled(on: bool)
signal after_dark_toggled(on: bool)
signal text_size_changed(index: int)
## code: a locale from Settings.languages(), or "" to follow the phone.
signal language_changed(code: String)
signal reduce_motion_toggled(on: bool)
## index: one of the Settings.APPEARANCE_* values.
signal appearance_changed(index: int)
signal crash_reports_toggled(on: bool)
signal bug_written(message: String, email: String, kind: String)
## The latest changes were read.
signal news_read
signal delete_requested

## PrestigeScreen.MILESTONES and TREE, without loading that screen for the menu.
const MILESTONES := 0
const TREE := 1
const LEAD_ICON := 22
## Design width of the tagline under the title.
const TAGLINE_WIDTH := 240
const PORTRAIT := 44
## Design px from the top middle of What's new to the dot beside its icon.
const NEWS_DOT := Vector2i(14, 3)
## Who sits in the room while there is no life to continue.
const STRANGER_AGE := 30

var _continue_name := ""
# Which new life the overwrite dialog is asking about.
var _custom := false
# What "yes" does in the open dialog.
var _confirmed: Callable
var _help := HelpPage.new()
# The page that a help page leads back to.
var _came_from: Control
var _news_row: Button
var _news_dot: Panel
var _crash_reports: CheckButton
var _gambling: CheckButton
var _drugs: CheckButton
var _after_dark: CheckButton
var _portrait: Control
# Locale code per item of the language picker ("" = Automatic).
var _language_codes: Array[String] = []

@onready var _new_life: Button = %NewLifeButton
@onready var _continue: Button = %ContinueButton
@onready var _prestige: Button = %PrestigeButton
@onready var _settings_button: Button = %SettingsButton
@onready var _settings: Control = %Settings
@onready var _cover: Control = %Cover
@onready var _hero: Control = %Hero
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
	_dialog.confirmed.connect(func() -> void: _confirmed.call())
	_continue.pressed.connect(continue_requested.emit)
	(%Chevron as CanvasItem).modulate = Palette.on_accent
	_prestige.pressed.connect(prestige_requested.emit.bind(TREE))
	(%SkillTreeButton as Button).pressed.connect(
			prestige_requested.emit.bind(TREE))
	(%MilestonesButton as Button).pressed.connect(
			prestige_requested.emit.bind(MILESTONES))
	(%NewsButton as Button).pressed.connect(_open_help.bind(HelpPage.NEWS))
	(%FeedbackButton as Button).pressed.connect(_open_help.bind(HelpPage.BUG))
	for link: Array in [[%SkillTreeButton, "skill"], [%MilestonesButton, "medal"],
			[%NewsButton, "news"], [%FeedbackButton, "chat"]]:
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
	_add_help()
	get_viewport().size_changed.connect(_fit_widths)
	_fit_widths()


## preview: from SavePreview.read(); {} hides the Continue card.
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


## Shows the settings as saved, and whether there is news.
func show_saved_settings() -> void:
	set_vibration(Settings.vibration)
	set_time_slots(Settings.time_slots)
	_gambling.set_pressed_no_signal(Settings.gambling)
	_drugs.set_pressed_no_signal(Settings.drugs)
	_after_dark.set_pressed_no_signal(Settings.after_dark)
	set_display(Settings.text_size, Settings.reduce_motion)
	set_language(Settings.language)
	set_appearance(Settings.appearance)
	set_crash_reports(Settings.crash_reports)
	set_unread_news(Settings.seen_version != HelpPage.latest())


## Hidden, the title keeps its place: the loading screen shows a bigger one.
func show_title(on: bool) -> void:
	_hero.modulate.a = 1.0 if on else 0.0


## A list is open or something is being typed: not the moment to move the menu.
func is_in_use() -> bool:
	return _language.get_popup().visible or get_viewport().gui_get_focus_owner() is LineEdit \
			or get_viewport().gui_get_focus_owner() is TextEdit


func set_crash_reports(on: bool) -> void:
	_crash_reports.set_pressed_no_signal(on)


## A dot on both What's new until the latest changes are read.
func set_unread_news(unread: bool) -> void:
	_news_dot.visible = unread
	(%NewsButton as Button).accessibility_name = TextFormat.line("What's new, unread") if unread \
			else TextFormat.line("What's new")
	if _news_row != null:
		_news_row.queue_free()
	_news_row = HelpPage.link_row(TextFormat.line("What's new"), "", HelpPage.latest(), unread)
	_news_row.name = &"NewsRow"
	_news_row.pressed.connect(_open_help.bind(HelpPage.NEWS))
	var box := %List.get_node(^"Help") as Control
	box.add_child(_news_row)
	box.move_child(_news_row, 1)


## Whether the bug report could be handed over.
func show_bug_sent(sent: bool) -> void:
	_help.show_sent(sent)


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


## Back inside Settings: closes the open help page first. False when Settings weren't open.
func go_back() -> bool:
	if _help.is_open():
		_help.go_back()
	elif is_settings_open():
		hide_settings()
	else:
		return false
	return true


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
	return _settings.visible or _help.is_open()


# A life in progress would be replaced, so ask first.
func _on_new_life(custom: bool) -> void:
	_custom = custom
	if not _continue.visible:
		new_life_requested.emit(custom)
		return
	_confirmed = func() -> void: new_life_requested.emit(_custom)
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
	_room.show_room("life", RoomScene.cover(person))


# The groups under the settings: Grown-up themes, Help, About and Your data, and the pages they open.
func _add_help() -> void:
	add_child(_help)
	_help.closed.connect(func() -> void: _came_from.show())
	_help.bug_written.connect(bug_written.emit)
	_help.news_read.connect(news_read.emit)
	_news_dot = UiKit.dot(Palette.stamp, 9)
	(%NewsButton as Button).add_child(_news_dot)
	_news_dot.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP,
			Control.PRESET_MODE_MINSIZE)
	_news_dot.position += Vector2(NEWS_DOT) * Palette.SCALE
	_news_dot.hide()
	var themes := _group("Themes", TextFormat.line("Grown-up themes"), [])
	_gambling = _switch(themes, &"GamblingToggle", TextFormat.line("Gambling"),
			TextFormat.line("The casino, lottery tickets and gambling events."), gambling_toggled)
	_drugs = _switch(themes, &"DrugsToggle", TextFormat.line("Drugs"),
			TextFormat.line("Offers, dealing and addiction. Never a reward."), drugs_toggled)
	_after_dark = _switch(themes, &"AfterDarkToggle", TextFormat.line("After dark"),
			TextFormat.line("Nights out, flings and what comes of them. The door always closes."),
			after_dark_toggled)
	_group("Help", TextFormat.line("Help"), [
		[TextFormat.line("Feedback"), HelpPage.BUG],
	])
	_group("About", TextFormat.line("About"), [
		[TextFormat.line("About YALS"), HelpPage.ABOUT],
		[TextFormat.line("Privacy policy"), HelpPage.PRIVACY],
		[TextFormat.line("Licences"), HelpPage.LICENCES],
	])
	var data := _group("YourData", TextFormat.line("Your data"), [])
	_crash_reports = _switch(data, &"CrashReportsToggle", TextFormat.line("Send crash reports"),
			TextFormat.line("When the game breaks, tells us where. Never your name or your lives."),
			crash_reports_toggled)
	var delete := HelpPage.link_row(TextFormat.line("Delete all my data"))
	delete.name = &"DeleteRow"
	(delete.find_child("Title", true, false) as Label).add_theme_color_override("font_color",
			Palette.negative)
	delete.pressed.connect(_ask_delete)
	data.add_child(delete)


# A rule, a switch and a line about what it does.
func _switch(group: VBoxContainer, id: StringName, title: String, why: String,
		changed: Signal) -> CheckButton:
	group.add_child(HSeparator.new())
	var toggle := CheckButton.new()
	toggle.name = id
	toggle.text = title
	toggle.accessibility_description = why
	toggle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toggle.custom_minimum_size.y = Palette.px(52)
	toggle.mouse_filter = Control.MOUSE_FILTER_PASS
	toggle.toggled.connect(changed.emit)
	group.add_child(toggle)
	var note := MarginContainer.new()
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note.add_theme_constant_override("margin_bottom", Palette.px(10))
	note.add_child(UiKit.label(why, &"Small", true))
	group.add_child(note)
	return toggle


# rows: [[title, help page], ...]
func _group(id: String, title: String, rows: Array) -> VBoxContainer:
	var box := UiKit.vbox(0)
	box.name = id
	box.add_child(UiKit.section(title))
	for row: Array in rows:
		var button := HelpPage.link_row(row[0] as String)
		button.name = String(row[1]).capitalize() + "Row"
		button.pressed.connect(_open_help.bind(row[1]))
		box.add_child(button)
	%List.add_child(box)
	return box


func _open_help(page: String) -> void:
	_came_from = _settings if _settings.visible else _cover
	_came_from.hide()
	_help.open(page)


func _ask_delete() -> void:
	_confirmed = delete_requested.emit
	var text := TextFormat.line("The family tree, %s, skills, milestones and ribbons. All gone, "
			+ "and nobody can bring them back.") % _prestige.text
	if _continue.visible:
		text = TextFormat.line("%s's life, the family tree, %s, skills, milestones and ribbons. "
				+ "All gone, and nobody can bring them back.") % [_continue_name, _prestige.text]
	_dialog.ask(TextFormat.line("Delete all my data?"),
			text + "\n\n" + TextFormat.line("Your settings stay."),
			TextFormat.line("Delete everything"), TextFormat.line("Keep everything"), true)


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
