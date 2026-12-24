class_name AuctionScreen
extends Control
## Bidding for a lot, or watching a piece of mine go, on a page of its own. The rules are in
## Auction: this plays its steps back, then waits for my next bid or shows how it ended.
## acted: "bid" (with the amount) or "stop"; the answer comes back through play().
## closed: where to go next (see Auction.result_view).

signal acted(verb: String, amount: int)
signal closed(then: String)

const PAD := 20
const FRAME := 150  # the note, the row in the middle and the buttons: always the same height
const NOTE := 20
const MIDDLE := 52
const BUTTONS := 54
const SAID := 44
const RESULT_ICON := 120
const RESULT_SHARE := 0.62
const SLIDE_SECONDS := 0.25
## How long each kind of step stays.
const MINE_SECONDS := 0.8
const JUMP_SECONDS := 2.0
const RIVAL_SECONDS := 0.85
const ALONE_SECONDS := 0.65  # the others among themselves
const CALL_SECONDS := 0.85
const HAMMER_SECONDS := 0.9

var room: Dictionary  # Auction.room_view()

var _bank := 0
var _rivals := {}  # id -> def
var _names := {}  # id -> its state Label
var _steps: Array[Dictionary] = []
var _now: Dictionary = {}  # the step on show
var _result: Dictionary = {}
var _wait := 0.0
var _picking := false
var _scene: AuctionRoom
var _seats: VBoxContainer  # the room and the names under it
var _bar: GuessBar
var _scroll: ScrollContainer
var _page: VBoxContainer
var _leads: Label
var _price: Label
var _place: Label
var _said: Label
var _note: Label
var _other: Button
var _amount: AmountField
var _left: Button
var _right: Button


## room_view: see Auction. rivals: Valuables.rivals.
func _init(room_view: Dictionary, rivals: Array[Dictionary], me: LifeCharacter, bank: int) -> void:
	name = "Auction"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	room = room_view
	_bank = bank
	for rival in rivals:
		_rivals[rival["id"]] = rival
	var column := UiKit.vbox(0)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(column)
	column.add_child(_head())
	column.add_child(HSeparator.new())
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(_scroll)
	_page = UiKit.vbox(8)
	_scroll.add_child(_margin(_page, 12, 0))
	_add_room(me)
	_add_price()
	column.add_child(_margin(_frame(), 8, 26))


func _ready() -> void:
	_scroll.resized.connect(_fit_room)
	_fit_room()


func _process(delta: float) -> void:
	if _steps.is_empty():
		return
	_wait -= delta
	if _wait <= 0.0:
		_next_step(false)


## steps: from Auction. result: how it ended (Auction.result_view), {} while it goes on.
func play(steps: Array[Dictionary], result: Dictionary) -> void:
	_steps = steps.duplicate()
	_result = result
	_pick_amount(false)
	_next_step(false)


## Straight to my next turn or the end.
func skip() -> void:
	while not _steps.is_empty():
		_next_step(true)


func is_my_turn() -> bool:
	return _steps.is_empty() and not _now.is_empty() and int(_now["call"]) == 0 \
			and not room["mine"] and not Auction.ME in _now["out"]


## Android's back and the cross: out of the amount, then out of the lot.
func go_back() -> void:
	if _picking:
		_pick_amount(false)
	elif has_node(^"Result"):
		closed.emit(_result["then"])
	elif not _now.is_empty() and int(_now["call"]) == Auction.HAMMER and _steps.is_empty():
		_show_result()
	elif room["mine"]:
		skip()
	elif is_my_turn():
		acted.emit("stop", 0)


# --- the steps

func _next_step(at_once: bool) -> void:
	if _steps.is_empty():
		return
	_now = _steps.pop_front()
	_show_step(at_once)
	if not _steps.is_empty():
		_wait = _seconds(_now)
	elif int(_now["call"]) == Auction.HAMMER:
		_end(at_once)


func _seconds(step: Dictionary) -> float:
	if step.has("slow"):
		return JUMP_SECONDS
	if int(step["call"]) > 0:
		return CALL_SECONDS
	if step["leader"] == Auction.ME:
		return MINE_SECONDS
	return ALONE_SECONDS if Auction.ME in step["out"] and not room["mine"] else RIVAL_SECONDS


func _end(at_once: bool) -> void:
	if not at_once and is_inside_tree():
		await get_tree().create_timer(HAMMER_SECONDS).timeout
	_show_result()


func _show_step(at_once: bool) -> void:
	var price := int(_now["price"])
	var leader := String(_now["leader"])
	_scene.show_step(_now, at_once)
	_bar.set_price(price if price > 0 else int(room["start"]), at_once)
	_price.text = TextFormat.money(price if price > 0 else int(room["start"]))
	_price.add_theme_color_override("font_color",
			Palette.accent_text if leader == Auction.ME else Palette.ink)
	_leads.text = TextFormat.line("No bids yet") if leader.is_empty() \
			else TextFormat.line("My bid") if leader == Auction.ME \
			else TextFormat.line("%s bids") % TextFormat.line(String(_rivals[leader]["full"]))
	_said.text = _now["said"]
	for id: String in _names:
		_name_state(id, leader, price)
	_update()


func _name_state(id: String, leader: String, price: int) -> void:
	var label: Label = _names[id]
	label.text = _seat_price(label, price) if id == leader \
			else TextFormat.line("Out") if id in _now["out"] \
			else TextFormat.line("Insulted") if id == "otto" and _now["insulted"] \
			else TextFormat.line("Waiting") if id == "plum" else TextFormat.line("In")
	label.theme_type_variation = &"StatLabel" if id == leader else &"Small"
	if id == leader:
		label.add_theme_color_override("font_color", Palette.accent_text)
	else:
		label.remove_theme_color_override("font_color")


# Short when the seat is too narrow for all of it.
func _seat_price(label: Label, price: int) -> String:
	var full := TextFormat.money(price)
	var room_for := (_scene.custom_minimum_size.x if _scene.custom_minimum_size.x > 0.0
			else float(Palette.px(AuctionRoom.WIDTH))) / _names.size()
	var width := get_theme_font("font", &"StatLabel").get_string_size(full,
			HORIZONTAL_ALIGNMENT_LEFT, -1, get_theme_font_size("font_size", &"StatLabel")).x
	return full if width <= room_for else TextFormat.money_short(price)


# --- my turn

func _next_bid() -> int:
	return Auction.next_bid({"price": _now["price"], "start": room["start"]})


func _update() -> void:
	var price := int(_now["price"]) if int(_now["price"]) > 0 else int(room["start"])
	_set_place(_amount.value if _picking and _amount.value > 0 else price)
	_bar.set_trying(_amount.value if _picking else 0)
	if room["mine"]:
		_note.text = TextFormat.line("I can only watch now. My piece, my nerves.")
		_other.hide()
		_left.hide()
		_right.theme_type_variation = &"ChoiceButton"
		_right.text = TextFormat.line("Skip to the hammer")
		_right.disabled = _steps.is_empty()
		return
	_other.visible = not _picking and is_my_turn() and _next_bid() <= _bank
	_amount.visible = _picking
	if _picking:
		_update_picking(price)
		return
	var next := _next_bid()
	var turn := is_my_turn()
	_left.text = TextFormat.line("Let it go")
	_left.disabled = not turn
	_right.disabled = not turn or next > _bank
	if Auction.ME in _now["out"]:
		_note.text = TextFormat.line("The others finish without me.")
		_right.text = TextFormat.line("I'm out")
	elif _now["leader"] == Auction.ME:
		_note.text = TextFormat.line("In the bank after this: %s") % TextFormat.money(_bank - price)
		_right.text = TextFormat.line("It's my bid")
	elif next > _bank:
		_note.text = TextFormat.line("In the bank: %s. The next bid is %s.") % [
				TextFormat.money(_bank), TextFormat.money(next)]
		_right.text = TextFormat.line("%s short") % TextFormat.money(next - _bank)
	else:
		_note.text = _after(next)
		_right.text = TextFormat.line("Bid %s") % TextFormat.money(next)


func _update_picking(price: int) -> void:
	var next := _next_bid()
	var amount := _amount.value
	_left.text = TextFormat.line("Back")
	_left.disabled = false
	_right.disabled = amount < next or amount > _bank
	_right.text = TextFormat.line("Bid %s") % TextFormat.money(amount)
	_note.text = TextFormat.line("It has to be at least %s.") % TextFormat.money(next) \
			if amount < next else TextFormat.line("I only have %s.") % TextFormat.money(_bank) \
			if amount > _bank else TextFormat.line("A big jump. Somebody might flinch.") \
			if Auction.is_jump({"price": _now["price"], "start": room["start"]}, amount) \
			else _after(amount)


func _after(amount: int) -> String:
	return TextFormat.line("In the bank: %s, %s after this bid") % [TextFormat.money(_bank),
			TextFormat.money(_bank - amount)]


func _set_place(price: int) -> void:
	if room["mine"]:
		_place.text = TextFormat.line("Any price will do") if int(room["floor"]) == 0 \
				else TextFormat.line("Not below %s") % TextFormat.money(room["floor"])
		return
	_place.text = TextFormat.line("Still under my guess") if price < int(room["low"]) \
			else TextFormat.line("Inside my guess") if price <= int(room["high"]) \
			else TextFormat.line("More than I think it's worth")


func _pick_amount(on: bool) -> void:
	_picking = on
	if on:
		_amount.least = _next_bid()
		_amount.most = _bank
		_amount.set_value(_next_bid())
	if not _now.is_empty():
		_update()


func _on_left() -> void:
	if _picking:
		_pick_amount(false)
	else:
		acted.emit("stop", 0)


func _on_right() -> void:
	if room["mine"]:
		skip()
	else:
		acted.emit("bid", _amount.value if _picking else _next_bid())


# --- the page

func _head() -> MarginContainer:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", Palette.px(8))
	margin.add_theme_constant_override("margin_right", Palette.px(PAD))
	margin.add_theme_constant_override("margin_top", Palette.px(6))
	margin.add_theme_constant_override("margin_bottom", Palette.px(6))
	var row := UiKit.hbox(10)
	var close := Button.new()
	close.name = "CloseButton"
	close.theme_type_variation = &"IconButton"
	close.accessibility_name = TextFormat.line("Leave this lot")
	close.icon = Icons.named("close")
	close.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	close.add_theme_constant_override("icon_max_width", Palette.px(22))
	close.custom_minimum_size = Vector2.ONE * Palette.px(48)
	close.pressed.connect(go_back)
	row.add_child(close)
	row.add_child(Icons.valuable("gavel", 32))
	var text := UiKit.vbox(0)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.add_child(UiKit.label(room["name"], &"Strong", true))
	var number := TextFormat.line("My lot") if room["mine"] \
			else TextFormat.line("Lot %d of %d") % [int(room["no"]), int(room["of"])]
	text.add_child(UiKit.label("%s · %s" % [number, room["sub"]], &"Caption", true))
	row.add_child(text)
	margin.add_child(row)
	return margin


func _add_room(me: LifeCharacter) -> void:
	var who: Array[String] = []
	who.assign(room["who"])
	if not room["mine"]:
		who.append(Auction.ME)
	_scene = AuctionRoom.new(room["id"], who, me)
	_seats = UiKit.vbox(6)
	_seats.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_seats.add_child(_scene)
	var names := UiKit.hbox(0)
	for id in who:
		var seat := UiKit.vbox(0)
		seat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		seat.size_flags_stretch_ratio = 1.0
		var name_label := UiKit.label(TextFormat.line("Me") if id == Auction.ME
				else TextFormat.line(String(_rivals[id]["name"])), &"StatLabel")
		var state := UiKit.label("", &"Small")
		for label: Label in [name_label, state]:
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.clip_text = true  # so the seats stay equally wide
			seat.add_child(label)
		_names[id] = state
		names.add_child(seat)
	_seats.add_child(names)
	_page.add_child(_seats)


func _add_price() -> void:
	var box := UiKit.vbox(0)
	_leads = UiKit.label("", &"Caption")
	_price = UiKit.label("", &"BigNumber")
	_price.name = "Price"
	_price.add_theme_font_size_override("font_size", Palette.px(36))
	for label: Label in [_leads, _price]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(label)
	_page.add_child(box)
	var line := UiKit.vbox(0)
	_bar = GuessBar.new(room)
	line.add_child(_bar)
	var words := UiKit.hbox(10)
	var guess := UiKit.label(TextFormat.line("My guess %s") % room["guess"], &"Caption")
	guess.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	guess.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	words.add_child(guess)
	_place = UiKit.label("", &"StatLabel")
	_place.name = "Place"
	if room["mine"] and int(room["floor"]) > 0:
		_place.add_theme_color_override("font_color", Palette.negative)
	words.add_child(_place)
	line.add_child(words)
	_page.add_child(line)
	_said = UiKit.label("", &"StoryText", true)
	_said.name = "Said"
	_said.accessibility_live = AccessibilityServer.LIVE_POLITE
	_said.custom_minimum_size.y = Palette.px(SAID)
	_said.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_said.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_page.add_child(_said)


# Both ways to bid share these places: only what's in the middle and on the buttons changes.
func _frame() -> VBoxContainer:
	var frame := UiKit.vbox((FRAME - NOTE - MIDDLE - BUTTONS) / 2.0 as int)
	frame.name = "Bids"
	_note = UiKit.label("", &"Caption")
	_note.name = "Note"
	_note.custom_minimum_size.y = Palette.px(NOTE)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	frame.add_child(_note)
	var middle := Control.new()
	middle.custom_minimum_size.y = Palette.px(MIDDLE)
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_other = Button.new()
	_other.name = "Other"
	_other.theme_type_variation = &"TextButton"
	_other.text = TextFormat.line("Other amount")
	_other.add_theme_font_size_override("font_size", Palette.px(16))
	_other.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_other.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_other.grow_vertical = Control.GROW_DIRECTION_BOTH
	_other.custom_minimum_size.y = Palette.px(48)
	_other.pressed.connect(_pick_amount.bind(true))
	_other.draw.connect(_underline)
	middle.add_child(_other)
	_amount = AmountField.new(TextFormat.line("My bid"))
	_amount.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_amount.keep_below = BUTTONS + 24
	_amount.changed.connect(func(_value: int) -> void: _update())
	_amount.hide()
	middle.add_child(_amount)
	frame.add_child(middle)
	var row := UiKit.hbox(10)
	_left = _button("Left", &"ChoiceButton", 2.0, _on_left)
	_right = _button("Right", &"PrimaryButton", 3.0, _on_right)
	row.add_child(_left)
	row.add_child(_right)
	frame.add_child(row)
	return frame


func _underline() -> void:
	var words := _other.get_theme_font("font").get_string_size(_other.text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, _other.get_theme_font_size("font_size"))
	var y := (_other.size.y + words.y) / 2.0
	_other.draw_line(Vector2((_other.size.x - words.x) / 2.0, y),
			Vector2((_other.size.x + words.x) / 2.0, y), Palette.accent_text, Palette.px(1.5))


func _button(node_name: String, look: StringName, share: float, action: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.theme_type_variation = look
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.size_flags_stretch_ratio = share
	button.custom_minimum_size.y = Palette.px(BUTTONS)
	button.clip_text = true  # so a longer text doesn't make it wider
	button.pressed.connect(action)
	return button


static func _margin(content: Control, top: int, bottom: int) -> MarginContainer:
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.mouse_filter = Control.MOUSE_FILTER_PASS
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, Palette.px(PAD))
	margin.add_theme_constant_override("margin_top", Palette.px(top))
	margin.add_theme_constant_override("margin_bottom", Palette.px(bottom))
	margin.add_child(content)
	return margin


# The room gets what the rest leaves; if that isn't enough, the page scrolls.
func _fit_room() -> void:
	var rest := _page.get_combined_minimum_size().y - _scene.custom_minimum_size.y + Palette.px(12)
	_scene.custom_minimum_size = AuctionRoom.size_for(_scroll.size.y - rest,
			_scroll.size.x - 2 * Palette.px(PAD))


# --- how it ended

func _show_result() -> void:
	if _result.is_empty() or has_node(^"Result"):
		return
	var layer := Control.new()
	layer.name = "Result"
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Palette.dim
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var sheet := PanelContainer.new()
	sheet.theme_type_variation = &"Sheet"
	sheet.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	sheet.grow_vertical = Control.GROW_DIRECTION_BEGIN
	layer.add_child(sheet)
	var box := UiKit.vbox(14)
	sheet.add_child(box)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var body := AuctionSheets.result(_result, RESULT_ICON)
	scroll.add_child(body)
	body.minimum_size_changed.connect(func() -> void:
		scroll.custom_minimum_size.y = minf(body.get_combined_minimum_size().y,
				get_viewport_rect().size.y * RESULT_SHARE))
	box.add_child(scroll)
	var go := Button.new()
	go.name = "Go"
	go.theme_type_variation = &"PrimaryButton"
	go.text = _result["go"]
	go.alignment = HORIZONTAL_ALIGNMENT_CENTER
	go.custom_minimum_size.y = Palette.px(52)
	go.pressed.connect(func() -> void: closed.emit(_result["then"]))
	box.add_child(go)
	add_child(layer)
	SafeArea.fill(dim)
	SafeArea.extend_down(sheet)
	scroll.custom_minimum_size.y = minf(body.get_combined_minimum_size().y,
			get_viewport_rect().size.y * RESULT_SHARE)
	if Settings.reduce_motion:
		return
	layer.modulate.a = 0.0
	create_tween().tween_property(layer, "modulate:a", 1.0, SLIDE_SECONDS)
