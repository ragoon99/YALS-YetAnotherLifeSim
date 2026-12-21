class_name EventModal
extends Control
## Bottom sheet over the Life screen: a list of options, the outcome of a choice (with chips for
## what changed), a person's actions, the hobbies sheet, the character sheet or the whole life
## log. All of them can be dragged down, or closed by a tap outside.

signal choice_selected(index: int)
## An action on the hobbies sheet, by option id ("hobby:practice:guitar").
signal option_selected(option_id: String)
signal dismissed
## A tap on the dim area around the sheet, or the sheet dragged down; main.gd closes it.
signal outside_pressed

const SLIDE_SECONDS := 0.3
const BAR_SECONDS := 0.7
## The roll's stamp lands from this size.
const STAMP_FROM := 1.8
const STAMP_SECONDS := 0.45
const HIGH_ATTRIBUTE := 70
## Under this screen width (design px, larger text) a person's actions lose their chevrons, so
## words like "Compliment" still fit half a row.
const CHEVRON_WIDTH := 360
# The character sheet scrolls past this share of the screen height.
const DETAILS_MAX_SHARE := 0.62
const HOBBIES_MAX_SHARE := 0.64
const LOG_SHARE := 0.68
# Scrolled to within this (px) of the end, the life log adds older years.
const LOG_MORE_THRESHOLD := 600
## The whole sheet stays under this share of the screen; its choices scroll past it.
const SHEET_MAX_SHARE := 0.75
## The same for a person's sheet, which has the longest list.
const PERSON_MAX_SHARE := 0.78
## Design px of choices that always show, however tall the rest of the sheet is.
const CHOICES_MIN_HEIGHT := 150
## Design px: a drag this far starts moving the sheet; past CLOSE_DRAG it closes on release.
const DRAG_START := 12
const CLOSE_DRAG := 140
## Design px of drag over which the dim fades out.
const DIM_FADE_DRAG := 400

var _result := false
var _tween: Tween
var _drag_from := Vector2.INF
var _dragging := false
var _log: LifeLog  # the life log being shown, or null
var _max_share := SHEET_MAX_SHARE
var _fit_queued := false

@onready var _chosen: HBoxContainer = %Chosen
@onready var _text: Label = %Text
@onready var _choices: GridContainer = %Choices
@onready var _choices_scroll: ScrollContainer = %ChoicesScroll
@onready var _choices_box: VBoxContainer = %ChoicesBox
@onready var _history: VBoxContainer = %History
@onready var _person: HBoxContainer = %Person
@onready var _chips: HFlowContainer = %Chips
@onready var _note: Label = %Note
@onready var _bond: VBoxContainer = %Bond
@onready var _saved: HBoxContainer = %Saved
@onready var _details_scroll: ScrollContainer = %DetailsScroll
@onready var _details: VBoxContainer = %Details
@onready var _layout: Control = %Layout
@onready var _dim: ColorRect = %Dim
@onready var _handle: ColorRect = %Handle
@onready var _panel: PanelContainer = %Panel



func _ready() -> void:
	_dim.gui_input.connect(_on_dim_input)
	_dim.color = Palette.dim
	SafeArea.fill(_dim)
	SafeArea.extend_down(_panel)
	_details_scroll.get_v_scroll_bar().value_changed.connect(_on_details_scrolled.unbind(1))
	Paper.cover_sheet(_panel)
	get_viewport().size_changed.connect(_queue_fit)
	# Wrapped text only knows its height once laid out, after the first fit.
	for part: Control in [_person, _text, _chips, _note, _bond, _choices_box]:
		part.minimum_size_changed.connect(_queue_fit)


# Drag down to close: follows a vertical drag that starts on the sheet, unless the drag is
# scrolling a list that isn't at its top.
func _input(event: InputEvent) -> void:
	if not visible:
		return
	var press := event as InputEventMouseButton
	if press != null and press.button_index == MOUSE_BUTTON_LEFT:
		if press.pressed:
			_dragging = false
			_drag_from = press.position \
					if _panel.get_global_rect().has_point(press.position) else Vector2.INF
		elif _drag_from != Vector2.INF:
			if _dragging:
				get_viewport().set_input_as_handled()
				_end_drag(press.position.y - _drag_from.y)
			_drag_from = Vector2.INF
		return
	var motion := event as InputEventMouseMotion
	if motion == null or _drag_from == Vector2.INF:
		return
	var moved := motion.position - _drag_from
	if not _dragging:
		var start := float(Palette.px(DRAG_START))
		if moved.y > start and moved.y > absf(moved.x) * 1.5 \
				and not _scrolled_under(_drag_from):
			_begin_drag()
		elif absf(moved.x) > start or moved.y < -start:
			_drag_from = Vector2.INF
			return
	if _dragging:
		get_viewport().set_input_as_handled()
		_drag_to(maxf(moved.y - Palette.px(DRAG_START), 0.0))


## A prompt over a list of options. hints: one EventEngine.choice_hint per label, or [].
func show_event(text: String, labels: Array[String], hints: Array[Dictionary] = []) -> void:
	_text.text = text
	_text.theme_type_variation = &"EventText"
	_text.show()
	_person.hide()
	_hide_extras()
	_result = false
	_max_share = SHEET_MAX_SHARE
	_clear_choices()
	_choices.columns = 1
	for i in labels.size():
		var hint := hints[i] if i < hints.size() else {}
		var button := UiKit.choice(labels[i], hint, null, &"ChoiceButton", 48)
		button.pressed.connect(choice_selected.emit.bind(i))
		_choices.add_child(button)
	_choices.visible = not labels.is_empty()  # the character sheet has no buttons
	_open()
	_queue_fit()


## A person's sheet: portrait, name, "Mom · 56" and closeness over their actions (two to a row),
## then "Recent with <name>" (the history). Closed by a tap outside, a drag down or back.
## info: {"person": LifeCharacter, "role", "closeness", "bar" (closeness bar variation),
## "history": [{"age", "label", "delta"}], "likes": what they like, once a gift revealed it
## ("" until then), "life": [{"icon", "chip"}] from NpcLife.facts, "hints": one per action,
## "icons": one illustrated icon per action, "danger": [indexes of unkind actions, at the end]}.
func show_person(info: Dictionary, labels: Array[String]) -> void:
	show_event("", [])
	_max_share = PERSON_MAX_SHARE
	_text.hide()
	var person := info["person"] as LifeCharacter
	_header(person, info["role"], 56)
	var column := UiKit.vbox(6)
	column.add_child(UiKit.meter(TextFormat.line("Closeness"), int(info["closeness"]),
			info["bar"], 5))
	var likes := String(info.get("likes", ""))
	if not likes.is_empty():
		column.add_child(_likes_row(likes))
	_bond.add_child(column)
	var life: Array = info.get("life", [])
	if not life.is_empty():
		_bond.add_child(_life_chips(life, person.gender))
	_bond.show()
	var hints: Array = info.get("hints", [])
	var icons: Array = info.get("icons", [])
	var danger: Array = info.get("danger", [])
	_choices.columns = 2
	_choices.add_theme_constant_override("v_separation", 0)
	for i in labels.size():
		if i % 2 == 1 and i in danger and not i - 1 in danger:
			# The unkind ones start their own line; only its rule fills the gap.
			var gap := HSeparator.new()
			gap.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			_choices.add_child(gap)
		var lead := Icons.art_slot(String(icons[i]), 24, 28)
		var hint: Dictionary = hints[i] if i < hints.size() else {}
		var button := UiKit.choice(labels[i], hint, lead, &"RowButton", 48, i in danger)
		if get_viewport_rect().size.x < Palette.px(CHEVRON_WIDTH):
			(button.get_node("Margin/Content/Chevron") as Control).hide()
		button.pressed.connect(choice_selected.emit.bind(i))
		_choices.add_child(button)
	_choices.visible = not labels.is_empty()
	var history: Array = info.get("history", [])
	if not history.is_empty():
		_show_history(TextFormat.line("Recent with %s") % person.first_name, history)


## A sheet built elsewhere (see WorkSheets): {"header": Control or null, "body": [Control],
## "buttons": [Button], "history": [see show_person], "history_title", "result": one button that
## dismisses it, as an outcome does}. Other buttons emit choice_selected with their index.
func show_sheet(sheet: Dictionary) -> void:
	show_event("", [])
	_max_share = PERSON_MAX_SHARE
	_text.hide()
	UiKit.clear(_person)
	var header := sheet.get("header") as Control
	if header != null:
		_person.add_child(header)
		_person.show()
	for part: Control in sheet["body"]:
		_bond.add_child(part)
	_bond.show()
	_result = bool(sheet.get("result", false))
	_choices.add_theme_constant_override("v_separation", int(sheet.get("gap", 0)))
	var buttons: Array = sheet.get("buttons", [])
	for i in buttons.size():
		var button := buttons[i] as Button
		button.pressed.connect(dismissed.emit if _result else choice_selected.emit.bind(i))
		_choices.add_child(button)
	_choices.visible = not buttons.is_empty()
	var history: Array = sheet.get("history", [])
	if not history.is_empty():
		_show_history(sheet["history_title"], history)


## The gifts for one person. info: {"title", "bank", "likes" ("" while unknown),
## "gifts": [{"name", "price", "icon"}]}. Emits choice_selected with the gift's index, or with
## the number of gifts for the back arrow.
func show_gifts(info: Dictionary) -> void:
	show_event("", [])
	_text.hide()
	UiKit.clear(_person)
	var gifts: Array = info["gifts"]
	var back := Button.new()
	back.name = "BackButton"
	back.accessibility_name = TextFormat.line("Back")
	back.theme_type_variation = &"IconButton"
	back.icon = Icons.named("back")
	back.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	back.add_theme_constant_override("icon_max_width", Palette.px(22))
	back.custom_minimum_size = Vector2.ONE * Palette.px(48)
	back.pressed.connect(choice_selected.emit.bind(gifts.size()))
	_person.add_child(back)
	var title := UiKit.label(info["title"], &"StatValue", true)
	title.name = "PersonName"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_person.add_child(title)
	var bank := UiKit.label(info["bank"], &"Caption")
	bank.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_person.add_child(bank)
	_person.show()
	var likes := String(info["likes"])
	if not likes.is_empty():
		_bond.add_child(_likes_row(likes))
		_bond.show()
	_choices.add_theme_constant_override("v_separation", 0)
	for i in gifts.size():
		var gift: Dictionary = gifts[i]
		var button := Button.new()
		button.accessibility_name = "%s, %s" % [gift["name"], gift["price"]]
		var end := UiKit.hbox(10)
		end.add_child(UiKit.label(gift["price"], &"Strong"))
		end.add_child(Icons.line_rect("chevron", 16, Palette.accent_text))
		UiKit.list_row(button, Icons.art_slot(String(gift["icon"]), 24, 30), gift["name"], "",
				end, 56)
		button.pressed.connect(choice_selected.emit.bind(i))
		_choices.add_child(button)
	_choices.show()


## The player's sheet from tapping their name: header, then facts, stats and attributes.
## info: {"person": LifeCharacter, "caption", "facts": [[label, value]], "stats": [[label, value, bar variation, icon]],
## "attributes": [[label, value]]}. Closed by a tap outside or back; no buttons.
func show_character(info: Dictionary) -> void:
	show_event("", [])
	_text.hide()
	_header(info["person"] as LifeCharacter, info["caption"], 60, true)
	UiKit.clear(_details)
	var facts := UiKit.vbox(0)
	for fact: Array in info["facts"]:
		var line := ColorRect.new()
		line.color = Palette.line
		line.custom_minimum_size.y = 2
		facts.add_child(line)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", Palette.px(12))
		var key := UiKit.label(String(fact[0]), &"Caption")
		key.custom_minimum_size = Vector2(Palette.px(64), Palette.px(38))
		key.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var value := UiKit.label(String(fact[1]), &"Strong", true)
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(key)
		row.add_child(value)
		facts.add_child(row)
	_details.add_child(facts)
	var stats := _section_grid(TextFormat.line("Stats"))
	for stat: Array in info["stats"]:
		var cell := UiKit.hbox(10)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_child(Icons.art_rect(String(stat[3]), 24))
		cell.add_child(UiKit.stat(String(stat[0]), int(stat[1]), stat[2]))
		stats.add_child(cell)
	var attributes := _section_grid(TextFormat.line("Attributes"))
	for attribute: Array in info["attributes"]:
		var amount := int(attribute[1])
		var look := &"StatBar_high" if amount >= HIGH_ATTRIBUTE else &"ProgressBar"
		attributes.add_child(UiKit.stat(String(attribute[0]), amount, look))
	_details_scroll.show()
	_fit_details.call_deferred(DETAILS_MAX_SHARE)


## The hobbies sheet from Hobbies.sheet(); banner: the last action's outcome ("" for none).
## Its buttons emit option_selected; closed by a tap outside, a drag down or back.
func show_hobbies(info: Dictionary, banner: String) -> void:
	show_event("", [])
	_text.hide()
	UiKit.clear(_person)
	_person.add_child(HobbySheet.header())
	_person.show()
	UiKit.clear(_details)
	_details.add_child(HobbySheet.build(info, banner, option_selected.emit))
	_details_scroll.scroll_vertical = 0
	_details_scroll.show()
	_fit_details.call_deferred(HOBBIES_MAX_SHARE)


## The whole life log, newest year first.
func show_log(state: GameState) -> void:
	show_event("", [])
	_text.hide()
	UiKit.clear(_person)
	var title := UiKit.label(TextFormat.line("Life log"), &"StatValue")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_person.add_child(title)
	var done := Button.new()
	done.theme_type_variation = &"TextButton"
	done.text = TextFormat.line("Done")
	done.custom_minimum_size = Vector2(Palette.px(48), Palette.px(48))
	done.pressed.connect(outside_pressed.emit)
	_person.add_child(done)
	_person.show()
	var shape := UiKit.vbox(8)
	shape.add_child(LifeLog.chart(state))
	shape.add_child(LifeLog.legend())
	_bond.add_child(shape)
	_bond.show()
	UiKit.clear(_details)
	_log = LifeLog.new()
	_details.add_child(_log)
	_log.show_log(state)
	_details_scroll.scroll_vertical = 0
	_details_scroll.show()
	_details_scroll.custom_minimum_size.y = get_viewport_rect().size.y * LOG_SHARE


## An outcome. tag: "" for plain choices, "Success!" or "Failed" for rolls. chips: see
## UiKit.chips; note: a line under them ("" for none). more: {"choice": what I picked ("" hides
## the title), "good": the roll worked, "person": LifeCharacter or null with "before" and
## "after" (closeness), "age"}.
func show_result(text: String, tag: String, chips: Array[Dictionary] = [], note := "",
		more: Dictionary = {}) -> void:
	_text.text = text
	_text.theme_type_variation = &"SheetText"
	_text.visible = not text.is_empty()
	_person.hide()
	_hide_extras()
	_show_chosen(String(more.get("choice", "")), tag, bool(more.get("good", true)))
	UiKit.chips(_chips, chips)
	_note.text = note
	_note.visible = not note.is_empty()
	var person := more.get("person") as LifeCharacter
	if person != null:
		_bond.add_child(_bond_card(person, int(more["before"]), int(more["after"])))
		_bond.show()
	if more.has("age"):
		(_saved.get_node("SavedAge") as Label).text = \
				"· " + TextFormat.line("age %d") % int(more["age"])
		_saved.show()
	_result = true
	_clear_choices()
	_choices.columns = 1
	var button := Button.new()
	button.theme_type_variation = &"PrimaryButton"
	button.text = TextFormat.line("Continue")
	button.custom_minimum_size.y = Palette.px(52)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(dismissed.emit)
	_choices.add_child(button)
	_choices.show()
	_open()
	_queue_fit()


## True while showing an outcome (one Continue button) rather than choices.
func is_result() -> bool:
	return _result


# "YOU CHOSE" over the choice, with the roll's stamp beside it.
func _show_chosen(choice: String, tag: String, good: bool) -> void:
	if choice.is_empty() and tag.is_empty():
		return
	var column := UiKit.vbox(4)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not choice.is_empty():
		column.add_child(UiKit.section(TextFormat.line("You chose")))
		column.add_child(UiKit.label(choice, &"ChosenTitle", true))
	_chosen.add_child(column)
	if not tag.is_empty():
		var look := &"BigStampGood" if good else &"BigStamp"
		var box := PanelContainer.new()
		box.theme_type_variation = look
		var label := UiKit.label(tag, &"BigStampTextGood" if good else &"BigStampText")
		box.add_child(label)
		var stamp := LifeLog.tilted(box, -8.0)
		_chosen.add_child(stamp)
		if not Settings.reduce_motion:
			_stamp_down(box)
	_chosen.show()


func _stamp_down(box: Control) -> void:
	box.modulate.a = 0.0
	box.scale = Vector2.ONE * STAMP_FROM
	var tween := box.create_tween().set_parallel().set_ease(Tween.EASE_OUT) \
			.set_trans(Tween.TRANS_BACK)
	tween.tween_property(box, "scale", Vector2.ONE, STAMP_SECONDS).set_delay(SLIDE_SECONDS)
	tween.tween_property(box, "modulate:a", 1.0, STAMP_SECONDS * 0.4).set_delay(SLIDE_SECONDS)


# "Lena · closeness   72 → 82" over a bar, beside their portrait.
func _bond_card(person: LifeCharacter, before: int, after: int) -> PanelContainer:
	var card := PanelContainer.new()
	card.theme_type_variation = &"Card"
	var row := UiKit.hbox(12)
	row.add_child(Portrait.rect(person, 36))
	var column := UiKit.vbox(5)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var line := UiKit.hbox(8)
	var who := UiKit.label(TextFormat.line("%s · closeness") % person.first_name, &"CardPerson")
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(who)
	line.add_child(UiKit.label("%d → %d" % [before, after],
			&"ChipNegativeText" if after < before else &"ChipPositiveText"))
	column.add_child(line)
	var bar := UiKit.bar(before, PeoplePage.closeness_bar(after), 5)
	column.add_child(bar)
	row.add_child(column)
	card.add_child(row)
	if Settings.reduce_motion:
		bar.value = after
	else:
		bar.ready.connect(func() -> void:
			bar.create_tween().tween_property(bar, "value", float(after), BAR_SECONDS) \
					.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC).set_delay(SLIDE_SECONDS))
	return card


# Slides the sheet up and fades the dim in, unless it is already open (event -> result).
func _open() -> void:
	_handle.color = Palette.line  # the stage may have changed
	if visible:
		return
	show()
	if _tween != null:
		_tween.kill()
	if Settings.reduce_motion:
		_layout.offset_top = 0
		_layout.offset_bottom = 0
		_dim.modulate.a = 1.0
		return
	# Offsets, not position: position would bake in the size of a not-yet-laid-out screen.
	var drop := get_viewport_rect().size.y * 0.5
	_layout.offset_top = drop
	_layout.offset_bottom = drop
	_dim.modulate.a = 0.0
	_tween = create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_tween.tween_property(_layout, "offset_top", 0.0, SLIDE_SECONDS)
	_tween.tween_property(_layout, "offset_bottom", 0.0, SLIDE_SECONDS)
	_tween.tween_property(_dim, "modulate:a", 1.0, SLIDE_SECONDS)


func _on_details_scrolled() -> void:
	if _log == null or not _log.has_more():
		return
	var bar := _details_scroll.get_v_scroll_bar()
	if bar.max_value - bar.page - _details_scroll.scroll_vertical < LOG_MORE_THRESHOLD:
		_log.load_more()


func _scrolled_under(point: Vector2) -> bool:
	for scroll: ScrollContainer in [_details_scroll, _choices_scroll]:
		if scroll.visible and scroll.scroll_vertical > 0 \
				and scroll.get_global_rect().has_point(point):
			return true
	return false


func _begin_drag() -> void:
	_dragging = true
	if _tween != null:
		_tween.kill()
	# Toggling disabled drops the press on the button under the finger, so it won't fire.
	for button in _panel.find_children("*", "BaseButton", true, false):
		var b := button as BaseButton
		if not b.disabled:
			b.disabled = true
			b.disabled = false


func _drag_to(distance: float) -> void:
	_layout.offset_top = distance
	_layout.offset_bottom = distance
	_dim.modulate.a = clampf(1.0 - distance / Palette.px(DIM_FADE_DRAG), 0.0, 1.0)


func _end_drag(distance: float) -> void:
	_dragging = false
	var close := distance >= Palette.px(CLOSE_DRAG)
	var target := get_viewport_rect().size.y if close else 0.0
	var seconds := 0.0 if Settings.reduce_motion else SLIDE_SECONDS
	_tween = create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_tween.tween_property(_layout, "offset_top", target, seconds)
	_tween.tween_property(_layout, "offset_bottom", target, seconds)
	_tween.tween_property(_dim, "modulate:a", 0.0 if close else 1.0, seconds)
	if close:
		_tween.chain().tween_callback(_closed_by_drag)


# Back in place before main.gd decides: it hides the sheet or shows the next one in it.
func _closed_by_drag() -> void:
	_drag_to(0.0)
	outside_pressed.emit()


# Portrait, name and a caption under it. me: the player, dressed as in their room.
func _header(person: LifeCharacter, caption: String, design_size: int, me := false) -> void:
	UiKit.clear(_person)
	_person.add_child(Portrait.rect(person, design_size, me))
	var text := UiKit.vbox(2)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var name_label := UiKit.label(person.full_name(), &"StatValue", true)
	name_label.name = "PersonName"
	text.add_child(name_label)
	text.add_child(UiKit.label(caption, &"Caption"))
	_person.add_child(text)
	_person.show()


func _section_grid(title: String) -> GridContainer:
	var section := UiKit.vbox(15)
	section.add_child(UiKit.section(title))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", Palette.px(16))
	grid.add_theme_constant_override("v_separation", Palette.px(10))
	section.add_child(grid)
	_details.add_child(section)
	return grid


# Tall sheets scroll inside instead of running off the top of the screen.
func _fit_details(share: float) -> void:
	var needed := _details.get_combined_minimum_size().y
	_details_scroll.custom_minimum_size.y = minf(needed, get_viewport_rect().size.y * share)


func _hide_extras() -> void:
	_log = null
	UiKit.clear(_chosen)
	_chosen.hide()
	UiKit.clear(_bond)
	_bond.hide()
	_saved.hide()
	UiKit.clear(_chips)
	_chips.hide()
	_note.hide()
	_details_scroll.hide()
	UiKit.clear(_history)
	_history.hide()
	_choices_scroll.scroll_vertical = 0


# "Recent with Lena" over lines of "Age 34 · Spend time together   +5".
func _show_history(title: String, history: Array) -> void:
	_history.add_child(UiKit.section(title))
	for entry: Dictionary in history:
		var row := UiKit.hbox(4)
		var age := UiKit.label(TextFormat.line("Age %d") % int(entry["age"]) + " ·",
				&"HistoryAge")
		age.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(age)
		var what := UiKit.label(String(entry["label"]), &"SheetText", true)
		what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(what)
		var delta := int(entry["delta"])
		if delta != 0:
			row.add_child(UiKit.label("%+d" % delta,
					&"ChipPositiveText" if delta > 0 else &"ChipNegativeText"))
		_history.add_child(row)
	_history.show()


# "Likes games" under the closeness bar, the like in bold.
func _likes_row(likes: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", Palette.px(6))
	var icon := TextureRect.new()
	icon.texture = Icons.art("gift")
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2.ONE * Palette.px(19)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	row.add_child(UiKit.label(TextFormat.line("Likes"), &"Small"))
	row.add_child(UiKit.label(likes, &"Strong"))
	return row


# "Head Chef", "Married to Tom", "2 kids", "Lives far away" in pills, wrapping onto more rows
# when needed.
func _life_chips(life: Array, gender: String) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flow.add_theme_constant_override("h_separation", Palette.px(8))
	flow.add_theme_constant_override("v_separation", Palette.px(8))
	flow.accessibility_name = TextFormat.line("Her life") if gender == "female" \
			else TextFormat.line("His life") if gender == "male" \
			else TextFormat.line("Their life")
	for fact: Dictionary in life:
		var chip := PanelContainer.new()
		chip.theme_type_variation = &"Pill"
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_child(UiKit.label(String(fact["chip"]), &"ChipLabel"))
		flow.add_child(chip)
	return flow


func _queue_fit() -> void:
	if is_inside_tree() and not _fit_queued:
		_fit_queued = true
		_fit_choices.call_deferred()


# Caps the sheet at _max_share of the screen: the choices (and the history under them)
# scroll inside; the header and text stay put.
func _fit_choices() -> void:
	_fit_queued = false
	if not is_inside_tree():  # freed before the deferred call ran
		return
	var needed := _choices_box.get_combined_minimum_size().y
	var others := _panel.get_combined_minimum_size().y - _choices_scroll.custom_minimum_size.y
	var room := get_viewport_rect().size.y * _max_share - others
	_choices_scroll.custom_minimum_size.y = minf(needed,
			maxf(room, Palette.px(CHOICES_MIN_HEIGHT)))


# On release, so the lifted finger can't land on whatever is under the closed sheet.
func _on_dim_input(event: InputEvent) -> void:
	var tap := event as InputEventMouseButton
	if tap != null and tap.button_index == MOUSE_BUTTON_LEFT and not tap.pressed:
		_dim.accept_event()
		outside_pressed.emit()


func _clear_choices() -> void:
	_choices.remove_theme_constant_override("v_separation")
	for child in _choices.get_children():
		_choices.remove_child(child)
		child.queue_free()
