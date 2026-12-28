class_name EventModal
extends Control
## Bottom sheet over the Life screen: a list of options, the outcome of a choice (with chips for
## what changed), a person's actions, the character sheet or the whole life log. All of them can be
## dragged down, or closed by a tap outside.

signal choice_selected(index: int)
## A pick on a buying screen: an option id, or "open:<action>".
signal shop_picked(pick: String)
signal dismissed
## A tap on the dim area around the sheet, or the sheet dragged down; main.gd closes it.
signal outside_pressed
## See LifeLog.gifts_requested.
signal gifts_requested

const SLIDE_SECONDS := 0.3
## How many cards of a long list are made in one frame.
const LATER_PER_FRAME := 4
const BAR_SECONDS := 0.7
## The roll's stamp lands from this size.
const STAMP_FROM := 1.8
const STAMP_SECONDS := 0.45
## Where an attribute opens something: marks on its bar.
const MARKS: Array[int] = [Abilities.ANSWERS_FROM, Abilities.GAINED]
## Meta on a button in a sheet's footer that does something of its own instead of answering.
const OWN_ACTION := &"own_action"
## Design px of a person's actions: how tall and how far apart.
const ACTION_HEIGHT := 52
const ACTION_GAP := 8
# The character sheet scrolls past this share of the screen height.
const DETAILS_MAX_SHARE := 0.62
const SHOP_MAX_SHARE := 0.72
const LOG_SHARE := 0.68
## A sheet of the Assets page takes at least this share of the screen. It stops under the figures
## of the page behind it, which is dimmed less; at the largest text it may take KIND_BIG_SHARE.
const KIND_LEAST_SHARE := 0.4
const KIND_BIG_SHARE := 0.6
const KIND_DIM := 0.35
const NEWS_MAX_SHARE := 0.68
const MARKET_MAX_SHARE := 0.75
const COMPANY_MAX_SHARE := 0.88
const COLLECTION_MAX_SHARE := 0.72
const LIST_MAX_SHARE := 0.68
# Scrolled to within this (px) of the end, the life log adds older years.
const LOG_MORE_THRESHOLD := 600
## The whole sheet stays under this share of the screen; its choices scroll past it.
const SHEET_MAX_SHARE := 0.75
## The same for a person's sheet, which has the longest list.
const PERSON_MAX_SHARE := 0.78
## The same for a sheet with a scene on top; the scene goes when it leaves its options less than
## SCENE_CHOICES_HEIGHT (design px).
const SCENE_MAX_SHARE := 0.86
const SCENE_CHOICES_HEIGHT := 190
## Design px of choices that always show, however tall the rest of the sheet is.
const CHOICES_MIN_HEIGHT := 150
## The same when more would push the sheet off a short screen.
const CHOICES_LEAST_HEIGHT := 72
const NO_HISTORY_HEIGHT := 64
## Design px that the row with the way back moves into the space around it.
const BACK_TIGHT := 10
## Design px: a drag this far starts moving the sheet; past CLOSE_DRAG it closes on release.
const DRAG_START := 12
const CLOSE_DRAG := 140
## Design px of drag over which the dim fades out.
const DIM_FADE_DRAG := 400

var _result := false
var _sheet := 0  # counts the sheets shown, so a long list knows when to stop growing
var _tween: Tween
var _drag_from := Vector2.INF
var _dragging := false
var _log: LifeLog  # the life log being shown, or null
var _fade_details := false
var _fade_choices := false
var _max_share := SHEET_MAX_SHARE
var _details_share := 0.0  # of a body that scrolls (see _show_body)
var _highest := Callable()  # see show_kind()
# The sheet always opens at its full height (a person's sheet), not just as tall as needed.
var _full_height := false
var _fit_queued := false
var _scene: OptionScene  # on top of an option sheet, or null
var _card: EventCard  # the event that fills the sheet, or null
var _back: Control  # the way back at the top, or null

@onready var _chosen: HBoxContainer = %Chosen
@onready var _text: Label = %Text
@onready var _choices: ChoiceGrid = %Choices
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
@onready var _fade: TextureRect = %Fade
@onready var _fade_box: MarginContainer = %FadeBox
@onready var _again: Button = %Again
@onready var _footer: VBoxContainer = %Footer


func _ready() -> void:
	_dim.gui_input.connect(_on_dim_input)
	_dim.color = Palette.dim
	SafeArea.fill(_dim)
	SafeArea.extend_down(_panel)
	_details_scroll.get_v_scroll_bar().value_changed.connect(_on_details_scrolled.unbind(1))
	Paper.cover_sheet(_panel)
	get_viewport().size_changed.connect(_queue_fit)
	var bar := _choices_scroll.get_v_scroll_bar()
	bar.value_changed.connect(_update_fade.unbind(1))
	bar.changed.connect(_update_fade)
	_details_scroll.get_v_scroll_bar().value_changed.connect(_update_fade.unbind(1))
	_details_scroll.get_v_scroll_bar().changed.connect(_update_fade)
	# Wrapped text only knows its height once laid out, after the first fit.
	for part: Control in [_person, _text, _chips, _note, _bond, _choices_box,
			_again, _footer, _details]:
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
	_sheet += 1
	_text.text = text
	_text.theme_type_variation = &"EventText"
	_text.show()
	_person.hide()
	_hide_extras()
	_result = false
	_max_share = SHEET_MAX_SHARE
	_clear_choices()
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
## "history": [see HistoryRow.create], "likes": what they like, once a gift revealed it
## ("" until then), "life": [{"icon", "chip", "look"?: a chip variation}] (see NpcLife.facts),
## "hints": one per action, "icons": one illustrated icon per action, "danger": [indexes of unkind
## actions, at the end], "opens": [indexes of actions that lead to another list], "used": [indexes
## of actions that can't be done again this year], "wide": [indexes of actions on a row of their
## own; with any, all stay in order], "again": the last thing done, for the bar at the bottom
## ({"index", "icon", "label", "note"}, {} for none)}.
func show_person(info: Dictionary, labels: Array[String]) -> void:
	show_event("", [])
	_max_share = PERSON_MAX_SHARE
	_text.hide()
	var person := info["person"] as LifeCharacter
	_header(person, info["role"], 56)
	_person.add_child(PersonStats.block(person))
	PersonStats.fit_name(_person.find_child("PersonName", true, false) as Label)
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
	var opens: Array = info.get("opens", [])
	var used: Array = info.get("used", [])
	var wide: Array = info.get("wide", [])
	_choices.paired = true
	_choices.in_order = not wide.is_empty()
	_choices.split = danger.min() if not danger.is_empty() else -1
	_choices.add_theme_constant_override("h_separation", Palette.px(ACTION_GAP))
	_choices.add_theme_constant_override("v_separation", Palette.px(ACTION_GAP))
	for i in labels.size():
		var lead := Icons.art_slot(String(icons[i]), 24, 28)
		var hint: Dictionary = hints[i] if i < hints.size() else {}
		var button := UiKit.choice(labels[i], hint, lead, &"ChoiceButton", ACTION_HEIGHT,
				i in danger, true)
		(button.get_node("Margin/Content/Chevron") as Control).visible = i in opens
		button.pressed.connect(choice_selected.emit.bind(i))
		button.set_meta(ChoiceGrid.ROOM_FOR, hint.get("room_for", []))
		button.set_meta(ChoiceGrid.WHOLE_ROW, i in wide)
		if i in used:
			button.disabled = true
			button.focus_mode = Control.FOCUS_NONE
			button.accessibility_name += ", " + String(hint["text"])
			lead.modulate.a = ShopSheet.FADE
			(button.get_node("Margin/Content/Words").get_child(0) as Label) \
					.add_theme_color_override("font_color", Palette.muted)
		_choices.add_child(button)
	_choices.visible = not labels.is_empty()
	_show_journal(info.get("history", []), person.first_name)
	_show_again(info.get("again", {}))
	_fade.texture = UiKit.fade()
	_full_height = true
	_choices_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_history.size_flags_vertical = Control.SIZE_EXPAND_FILL


## A sheet built elsewhere (see WorkSheets): {"header": Control or null, "body": [Control],
## "buttons": [Button], "history": [{"age", "label"}], "history_title", "result": one button that
## dismisses it, as an outcome does}, "footer": a control with buttons that stays below the
## scrolling ones, "tall": always as tall as the sheet may get, "grid": the buttons stand two to a
## row, "scene" and "info": see OptionScene, "back": [name, callable] for show_back, "more":
## [Control] under the buttons, scrolling with them}. Other
## buttons emit choice_selected with their index, the footer's last.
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
	_bond.visible = _bond.get_child_count() > 0
	_result = bool(sheet.get("result", false))
	_choices.add_theme_constant_override("v_separation", int(sheet.get("gap", 0)))
	if sheet.get("grid", false):
		_choices.paired = true
		_choices.in_order = true
		for gap: String in ["h_separation", "v_separation"]:
			_choices.add_theme_constant_override(gap, Palette.px(OptionSheets.GAP))
	if sheet.has("scene"):
		_max_share = SCENE_MAX_SHARE
		_show_scene(sheet["scene"], sheet["info"])
	_fade_choices = bool(sheet.get("fade", false))
	if _fade_choices:
		_fade.texture = UiKit.fade()
	var buttons: Array = sheet.get("buttons", [])
	var index := 0
	for row: Control in buttons:
		var button := row as Button  # or a heading between buttons
		if button != null:
			button.pressed.connect(dismissed.emit if _result
					else choice_selected.emit.bind(index))
			index += 1
		_choices.add_child(row)
	var later: Array[Callable] = []
	later.assign(sheet.get("later", []) as Array)
	if not later.is_empty():
		_add_later(later, index)
		index += later.size()
	_choices.visible = not buttons.is_empty()
	_full_height = bool(sheet.get("tall", false))
	var footer := sheet.get("footer") as Control
	if footer != null:
		var footer_buttons := footer.find_children("*", "Button", true, false)
		if footer is Button:
			footer_buttons.append(footer)
		for button: Button in footer_buttons:
			if button.has_meta(OWN_ACTION):
				continue
			button.pressed.connect(dismissed.emit if _result
					else choice_selected.emit.bind(index))
			index += 1
		_footer.add_child(footer)
		_footer.show()
	if sheet.has("back"):
		show_back(sheet["back"][0], sheet["back"][1])
	var history: Array = sheet.get("history", [])
	if not history.is_empty():
		_show_history(sheet["history_title"], history)
	for part: Control in sheet.get("more", []):
		_history.add_child(part)
		_history.show()


# The rest of a long list, some cards a frame, until another sheet takes its place.
func _add_later(later: Array[Callable], index: int) -> void:
	var sheet := _sheet
	for i in later.size():
		if i % LATER_PER_FRAME == 0:
			await get_tree().process_frame
			if not is_inside_tree() or sheet != _sheet or not visible:
				return
		var button := later[i].call() as Button
		button.pressed.connect(choice_selected.emit.bind(index + i))
		_choices.add_child(button)


func _show_scene(scene: String, info: Dictionary) -> void:
	var box := _panel.get_theme_stylebox("panel")
	_scene = OptionScene.new(scene, info,
			Vector2(box.get_margin(SIDE_LEFT), box.get_margin(SIDE_TOP)))
	var column := _handle.get_parent()
	column.add_child(_scene)
	column.move_child(_scene, 0)
	_scene.minimum_size_changed.connect(_queue_fit)
	_handle.hide()


## The way back to the sheet that this one was opened from, over what it shows now. end: at the
## right of its row, or null.
func show_back(to: String, on_back: Callable, end: Control = null) -> void:
	_clear_back()
	# As tall as a finger needs, but close to the notch and the title.
	var edges := MarginContainer.new()
	edges.mouse_filter = Control.MOUSE_FILTER_IGNORE
	edges.add_theme_constant_override("margin_top", -Palette.px(BACK_TIGHT))
	edges.add_theme_constant_override("margin_bottom", -Palette.px(BACK_TIGHT))
	edges.add_child(UiKit.back_row(to, on_back, end))
	_back = edges
	var column := _handle.get_parent()
	column.add_child(_back)
	column.move_child(_back, _chosen.get_index())
	_queue_fit()


## Whether it has a way back (some sheets come with their own).
func has_back() -> bool:
	var link := _panel.find_child("BackButton", true, false) as Button
	return link != null and link.is_visible_in_tree()


func _clear_back() -> void:
	if _back != null:
		_back.get_parent().remove_child(_back)
		_back.queue_free()
		_back = null


## An event over the page I'm on, or what my answer led to (see EventCard.show_event and show_done).
## The answers emit choice_selected, its last button dismissed.
func show_card(event: Dictionary, answered := false) -> void:
	if _card == null or not visible:
		show_event("", [])
		_text.hide()
		var box := _panel.get_theme_stylebox("panel") as StyleBoxFlat
		_card = EventCard.new()
		_card.name = "EventHere"
		_card.choice_pressed.connect(choice_selected.emit)
		_card.next_pressed.connect(dismissed.emit)
		var edges := MarginContainer.new()  # up to the edges of the sheet
		edges.mouse_filter = Control.MOUSE_FILTER_IGNORE
		edges.add_theme_constant_override("margin_left", -int(box.content_margin_left))
		edges.add_theme_constant_override("margin_right", -int(box.content_margin_right))
		edges.add_theme_constant_override("margin_top", -int(box.content_margin_top))
		edges.add_child(_card)
		var column := _handle.get_parent()
		column.add_child(edges)
		column.move_child(edges, 0)
		_card.fill_sheet(box, _handle.custom_minimum_size)  # it needs the theme
		_handle.hide()
	_result = answered
	if answered:
		_card.show_done(event)
	else:
		_card.show_event(event)


func _clear_scene() -> void:
	if _card != null:
		var edges := _card.get_parent()
		edges.get_parent().remove_child(edges)
		edges.queue_free()
		_card = null
	if _scene != null:
		_scene.get_parent().remove_child(_scene)
		_scene.queue_free()
		_scene = null
	_handle.show()


## The gifts for one person. info: {"title", "bank", "likes" ("" while unknown),
## "gifts": [{"name", "price", "icon"}]}. Emits choice_selected with the gift's index, or with
## the number of gifts for the back arrow.
func show_gifts(info: Dictionary) -> void:
	show_event("", [])
	_text.hide()
	UiKit.clear(_person)
	var gifts: Array = info["gifts"]
	var title := UiKit.label(info["title"], &"StatValue", true)
	title.name = "PersonName"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_person.add_child(title)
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


## A buying screen from Shop.view(), opened on the given mode (Cash or Loan). Picks emit
## shop_picked; closed by a tap outside, a drag down or back.
func show_shop(shop: Dictionary, mode: int) -> void:
	show_event("", [])
	_text.hide()
	UiKit.clear(_person)
	_person.add_child(ShopSheet.header(shop))
	_person.show()
	UiKit.clear(_details)
	_details.add_child(ShopSheet.build(shop, mode, shop_picked.emit))
	_details_scroll.scroll_vertical = 0
	_details_scroll.show()
	_details_share = SHOP_MAX_SHARE
	_fit_details.call_deferred(SHOP_MAX_SHARE)


## The stock market (see MarketSheet). Picks emit shop_picked.
func show_market(state: GameState) -> void:
	show_event("", [])
	var view := Stocks.market_view(state, state.assets)
	_text.hide()
	UiKit.clear(_person)
	_person.add_child(MarketSheet.header(view))
	_person.show()
	_show_body(MarketSheet.build(view, shop_picked.emit), MARKET_MAX_SHARE)


## One company on it, with buying and selling (see CompanySheet).
func show_company(state: GameState, id: String, side: String, done: String) -> void:
	show_event("", [])
	_text.hide()
	UiKit.clear(_person)
	var sheet := CompanySheet.new(state, id, side, done)
	sheet.picked.connect(shop_picked.emit)
	_show_body(sheet, COMPANY_MAX_SHARE)


## A sheet about the collection (see CollectionSheets): its body scrolls, its buttons stay below.
## "share": how much of the screen the body may take, if it needs more than usual.
func show_collection(sheet: Dictionary) -> void:
	show_event("", [])
	_text.hide()
	UiKit.clear(_person)
	_show_body(sheet["body"] as Control, float(sheet.get("share", COLLECTION_MAX_SHARE)))
	var buttons: Array[Button] = sheet["buttons"]
	_choices.visible = not buttons.is_empty()
	if buttons.is_empty():
		return
	_fade_details = false  # it would cover the buttons
	var row := HFlowContainer.new()  # side by side while they fit
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for gap: String in ["h_separation", "v_separation"]:
		row.add_theme_constant_override(gap, Palette.px(10))
	for button in buttons:
		row.add_child(button)
	_choices.add_child(row)


## Rows that scroll under a title. sheet: {"title", "sub", "body", "goes_back": it says Back, not Done,
## "on_end": what that does, "favorite"?: [activity id, called when it changes], for the star below}.
func show_list(sheet: Dictionary) -> void:
	show_event("", [])
	_text.hide()
	_title_row(sheet["title"], false, sheet["sub"])
	var end := _person.find_child("Done", true, false) as Button
	end.pressed.disconnect(outside_pressed.emit)
	end.pressed.connect(sheet["on_end"] as Callable)
	if sheet["goes_back"]:
		end.name = "BackButton"
		end.text = TextFormat.line("Back")
	_show_body(sheet["body"] as Control, LIST_MAX_SHARE)
	if sheet.has("favorite"):
		_fade_details = false  # it would cover the button
		var line := _person.find_child("SheetPrompt", true, false) as Label
		_choices.add_child(FunSheets.favorite(sheet["favorite"][0], sheet["favorite"][1],
				func(on: bool) -> void: line.text = FunSheets.now_on_top() if on else sheet["sub"]))
		_choices.show()


## A sheet of the Assets page (see KindSheets). highest: gives the y it may reach up to.
func show_kind(sheet: Dictionary, highest: Callable) -> void:
	show_event("", [])
	_text.hide()
	_title_row(sheet["title"], true)
	_highest = highest
	_dim.color = Color(Palette.dim, KIND_DIM)
	_show_body(sheet["body"] as Control, 1.0)


## The player's sheet from tapping their name: header, then facts, stats and attributes.
## info: {"person": LifeCharacter, "caption", "facts": [[label, value]], "stats": [[label, value, bar variation, icon]],
## "attributes": [[label, value]], "can": see Abilities.rows}. Closed by a tap outside or back; no buttons.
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
		var look := &"StatBar_high" if amount >= Abilities.ANSWERS_FROM else &"ProgressBar"
		var cell := UiKit.stat(String(attribute[0]), amount, look)
		_mark(cell.get_child(0) as Control)
		attributes.add_child(cell)
	if not (info["can"] as Array).is_empty():
		var can := UiKit.vbox(6)
		can.name = "Can"
		can.add_child(UiKit.section(TextFormat.line("What I can do")))
		var list := UiKit.vbox(0)
		can.add_child(list)
		for view: Dictionary in info["can"]:
			list.add_child(AssetRows.row(view, Callable()))
		_details.add_child(can)
	_details_scroll.show()
	_details_share = DETAILS_MAX_SHARE  # measured again once the text has wrapped
	_fit_details.call_deferred(DETAILS_MAX_SHARE)


# Two small gaps in an attribute's bar, at MARKS.
static func _mark(bar: Control) -> void:
	for at in MARKS:
		var gap := ColorRect.new()
		gap.color = Palette.surface
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gap.anchor_left = at / 100.0
		gap.anchor_right = at / 100.0
		gap.anchor_bottom = 1.0
		gap.offset_right = Palette.px(2)
		bar.add_child(gap)


## The whole life log, newest year first.
func show_log(state: GameState) -> void:
	show_event("", [])
	_text.hide()
	_title_row(TextFormat.line("Life log"))
	UiKit.clear(_details)
	_log = LifeLog.new()
	_log.gifts_requested.connect(gifts_requested.emit)
	_details.add_child(_log)
	_log.show_log(state)
	_details_scroll.scroll_vertical = 0
	_details_scroll.show()
	_details_scroll.custom_minimum_size.y = get_viewport_rect().size.y * LOG_SHARE


## The world's headlines (see NewsSheet). Closed by a tap outside, a drag down or back.
func show_news(state: GameState) -> void:
	show_event("", [])
	_text.hide()
	UiKit.clear(_person)
	_person.add_child(NewsSheet.header(state))
	_person.show()
	_show_body(NewsSheet.build(state, shop_picked.emit), NEWS_MAX_SHARE)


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
	var celebrate: Dictionary = more.get("celebrate", {})
	if not celebrate.is_empty():
		_show_celebration(celebrate)
	UiKit.chips(_chips, chips)
	_note.text = note
	_note.theme_type_variation = &"Tagline" if more.get("quiet_note", false) else &"Caption"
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


# A purchase: the thing pops in with confetti, then "New wheels!" over the centred text.
func _show_celebration(celebrate: Dictionary) -> void:
	var column := UiKit.vbox(4)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(Celebration.new(String(celebrate["icon"])))
	var title := UiKit.label(String(celebrate["title"]), &"Heading", true)
	title.name = "CelebrationTitle"
	title.add_theme_color_override("font_color", Palette.ink)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	_chosen.add_child(column)
	_chosen.show()
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chips.alignment = FlowContainer.ALIGNMENT_CENTER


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
	text.add_child(UiKit.label(caption, &"Caption", true))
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


# The sheet's name with Done beside it. is_tight: close to the handle and to what's below.
func _title_row(text: String, is_tight := false, sub := "") -> void:
	UiKit.clear(_person)
	var edges := MarginContainer.new()
	edges.mouse_filter = Control.MOUSE_FILTER_IGNORE
	edges.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if is_tight:
		edges.add_theme_constant_override("margin_top", -Palette.px(BACK_TIGHT))
		edges.add_theme_constant_override("margin_bottom", -Palette.px(BACK_TIGHT))
	var row := UiKit.hbox(12)
	var words := CollectionSheets.sheet_title(text, sub)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(words)
	var done := Button.new()
	done.name = "Done"
	done.theme_type_variation = &"TextButton"
	done.text = TextFormat.line("Done")
	done.custom_minimum_size = Vector2(Palette.px(48), Palette.px(48))
	done.size_flags_vertical = Control.SIZE_SHRINK_CENTER if sub.is_empty() else Control.SIZE_SHRINK_BEGIN
	done.pressed.connect(outside_pressed.emit)
	row.add_child(done)
	edges.add_child(row)
	_person.add_child(edges)
	_person.show()


# A body that scrolls past max_share of the screen, fading at the bottom.
func _show_body(body: Control, max_share: float) -> void:
	UiKit.clear(_details)
	_details.add_child(body)
	_details_share = max_share
	# Wrapped text only knows its height once laid out.
	body.minimum_size_changed.connect(_fit_details.bind(max_share))
	_details_scroll.scroll_vertical = 0
	_details_scroll.show()
	_fit_details.call_deferred(max_share)
	_fade.texture = UiKit.fade()
	_fade_details = true


# Tall sheets scroll inside instead of running off the top of the screen.
func _fit_details(share: float) -> void:
	var needed := _details.get_combined_minimum_size().y
	var screen := get_viewport_rect().size.y
	var most := screen * share
	var least := 0.0
	if _highest.is_valid():
		# The sheet reaches down behind the phone's own bar.
		var others := screen - _room_beside(_details_scroll) + float(SafeArea.current["bottom"])
		most = screen - float(_highest.call()) - others
		if AssetRows.is_stacked():
			most = maxf(most, screen * KIND_BIG_SHARE - others)
		least = screen * KIND_LEAST_SHARE - others
	elif _back != null:
		most -= _back.get_combined_minimum_size().y
	# On a short screen the buttons around it may leave less.
	most = minf(most, _room_beside(_details_scroll))
	# Never below 0: _room_beside() counts on it.
	_details_scroll.custom_minimum_size.y = maxf(minf(maxf(needed, least), most), 0.0)
	_update_fade.call_deferred()  # the scroll bar says nothing when its range stays the same


# The height left for a scrolling part when the whole sheet just fits the screen.
func _room_beside(scroll: ScrollContainer) -> float:
	return get_viewport_rect().size.y - _panel.get_combined_minimum_size().y \
			+ scroll.custom_minimum_size.y


func _hide_extras() -> void:
	_log = null
	_clear_back()
	_clear_scene()
	_details_share = 0.0
	_highest = Callable()
	_dim.color = Palette.dim
	_fade_details = false
	_fade_choices = false
	_fade.hide()
	UiKit.clear(_chosen)
	_chosen.hide()
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_chips.alignment = FlowContainer.ALIGNMENT_BEGIN
	UiKit.clear(_bond)
	_bond.hide()
	_saved.hide()
	UiKit.clear(_chips)
	_chips.hide()
	_note.hide()
	UiKit.clear(_footer)
	_footer.hide()
	_details_scroll.hide()
	UiKit.clear(_history)
	_history.hide()
	_choices_scroll.scroll_vertical = 0


# "Recent with Lena" over what we did; a centred line in the space left before we did anything.
func _show_journal(history: Array, first_name: String) -> void:
	_history.add_child(UiKit.section(TextFormat.line("Recent with %s") % first_name))
	if history.is_empty():
		var none := UiKit.label(TextFormat.line(
				"Nothing with %s yet. Pick something to do together.") % first_name,
				&"Caption", true)
		none.name = "NoHistory"
		none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		none.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		none.size_flags_vertical = Control.SIZE_EXPAND_FILL
		none.custom_minimum_size.y = Palette.px(NO_HISTORY_HEIGHT)
		_history.add_child(none)
	var list := UiKit.vbox(0)
	for i in history.size():
		list.add_child(HistoryRow.create(history[i], i == history.size() - 1))
	_history.add_child(list)
	_history.show()


# The last thing done with them, one tap away under the thumb: "Chat again   Last time: this year".
func _show_again(again: Dictionary) -> void:
	_again.visible = not again.is_empty()
	if again.is_empty():
		return
	UiKit.clear(_again)
	_again.accessibility_name = "%s, %s" % [again["label"], again["note"]]
	var content := UiKit.card_button(_again, &"AgainButton", ACTION_HEIGHT, 12, 4)
	content.add_child(Icons.art_slot(String(again["icon"]), 28, 28))
	var title := UiKit.label(again["label"], &"AgainText", true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	content.add_child(title)
	var note := UiKit.label(again["note"], &"Caption")
	note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	content.add_child(note)
	content.minimum_size_changed.connect(func() -> void:
		_again.custom_minimum_size.y = maxf(Palette.px(ACTION_HEIGHT),
				content.get_combined_minimum_size().y + Palette.px(8)))
	for old: Dictionary in _again.pressed.get_connections():
		_again.pressed.disconnect(old["callable"] as Callable)
	_again.pressed.connect(choice_selected.emit.bind(int(again["index"])))


# "Max remembers" over lines of "Age 34 · We had lunch together."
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
		_history.add_child(row)
	_history.show()


# On a person's sheet, the news and the job list, a cut-off list fades out to say there is more.
func _update_fade() -> void:
	var bar := (_details_scroll if _fade_details else _choices_scroll).get_v_scroll_bar()
	var under := 0
	if _again.visible:
		under = roundi(_again.get_combined_minimum_size().y) \
				+ (_again.get_parent() as VBoxContainer).get_theme_constant("separation")
	if _footer.visible:
		under = roundi(_footer.get_combined_minimum_size().y) \
				+ (_footer.get_parent() as VBoxContainer).get_theme_constant("separation")
	_fade_box.add_theme_constant_override("margin_bottom", under)
	_fade.visible = (_full_height or _fade_details or _fade_choices) \
			and bar.value + bar.page < bar.max_value - 1.0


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
		var look := String(fact.get("look", ""))
		chip.theme_type_variation = StringName(look) if not look.is_empty() else &"Pill"
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_child(UiKit.label(String(fact["chip"]),
				StringName(look + "Text") if not look.is_empty() else &"ChipLabel"))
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
	if _scene != null:
		room = _fit_scene(room, needed)
	var least := clampf(_room_beside(_choices_scroll), Palette.px(CHOICES_LEAST_HEIGHT),
			Palette.px(CHOICES_MIN_HEIGHT))
	var most := maxf(room, least)
	_choices_scroll.custom_minimum_size.y = most if _full_height else minf(needed, most)
	if _details_share > 0.0:  # the buttons under it may take more now
		_fit_details(_details_share)
	_update_fade()


# Shows the scene only while it leaves the choices enough room. room: what they have now; returns
# what they have then.
func _fit_scene(room: float, needed: float) -> float:
	var gap := (_scene.get_parent() as VBoxContainer).get_theme_constant("separation")
	var scene_height := _scene.get_combined_minimum_size().y + gap
	var handle_height := _handle.get_combined_minimum_size().y + gap
	var without := room + (scene_height if _scene.visible else handle_height)
	var fits := without - scene_height >= minf(needed, Palette.px(SCENE_CHOICES_HEIGHT))
	_scene.visible = fits
	_handle.visible = not fits
	return without - (scene_height if fits else handle_height)


# On release, so the lifted finger can't land on whatever is under the closed sheet.
func _on_dim_input(event: InputEvent) -> void:
	var tap := event as InputEventMouseButton
	if tap != null and tap.button_index == MOUSE_BUTTON_LEFT and not tap.pressed:
		_dim.accept_event()
		outside_pressed.emit()


# Also back to a sheet that is only as tall as its content.
func _clear_choices() -> void:
	_full_height = false
	_again.hide()
	_choices_box.size_flags_vertical = Control.SIZE_FILL
	_history.size_flags_vertical = Control.SIZE_FILL
	_choices.paired = false
	_choices.in_order = false
	_choices.split = -1
	_choices.remove_theme_constant_override("h_separation")
	_choices.remove_theme_constant_override("v_separation")
	for child in _choices.get_children():
		_choices.remove_child(child)
		child.queue_free()
