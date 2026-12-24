class_name LeastSheet
extends VBoxContainer
## The least I'd take for a piece at the auction: three suggestions, or a price of my own. Its
## amount is always on the page, so nothing moves when it's picked.

const ROW := 72
const OWN := 3  # after the suggestions

var _id := ""
var _chance: Callable
var _prices: Array[int] = []
var _picked := 1
var _cards: Array[Button] = []
var _rings: Array[Panel] = []
var _own_box: PanelContainer
var _own_sub: Label
var _own_get: Label
var _amount: AmountField
var _go: Button


## view: Auction.least_view(). chance: how likely it sells at an amount (see Auction.sale_chance).
static func build(view: Dictionary, chance: Callable, on_pick: Callable) -> Dictionary:
	var sheet := LeastSheet.new(view, chance)
	var id := String(view["id"])
	var go := CollectionSheets.pick_button(TextFormat.line("Put it in the sale"), "", func(
			_pick: String) -> void:
		on_pick.call("%sput:%s:%d" % [CollectionSheets.PICK, id, sheet.amount()]))
	go.name = "PutIn"
	sheet._go = go
	return {"body": sheet, "share": AuctionSheets.TALL, "buttons": [
		CollectionSheets.pick_button(TextFormat.line("Not now"), "piece:" + id, on_pick,
				&"ChoiceButton"), go] as Array[Button]}


func _init(view: Dictionary, chance: Callable) -> void:
	name = "CollectionSheet"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", Palette.px(12))
	_id = view["id"]
	_chance = chance
	_prices = [0, view["fair"], view["proud"]]
	add_child(CollectionSheets.sheet_title(TextFormat.line("What's the least I'd take?"),
			TextFormat.line("If nobody bids that much, it comes home")))
	add_child(AuctionSheets.piece(view))
	var list := UiKit.vbox(8)
	list.add_child(_card(0, TextFormat.line("Whatever they give"),
			TextFormat.line("Always sells, maybe for little")))
	list.add_child(_card(1, TextFormat.line("A fair price"), _hope(_prices[1])))
	list.add_child(_card(2, TextFormat.line("A proud price"), _hope(_prices[2])))
	list.add_child(_own(view["mine"]))
	add_child(list)
	add_child(UiKit.label(TextFormat.line(
			"The house keeps 10% if it sells. Nothing if it doesn't. One piece of mine a year."),
			&"Caption", true))
	_pick(1)


func amount() -> int:
	return _amount.value if _picked == OWN else _prices[_picked]


func _hope(price: int) -> String:
	var chance: float = _chance.call(price)
	return TextFormat.line("Should sell") if chance >= Auction.SURE_CHANCE \
			else TextFormat.line("Might come home with me") if chance >= Auction.UNSURE_CHANCE \
			else TextFormat.line("Will probably come home with me")


func _card(index: int, title: String, sub: String) -> Button:
	var button := Button.new()
	button.name = "Least_%d" % index
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.toggle_mode = true
	var content := UiKit.card_button(button, &"ChoiceButton", ROW, 10, 8)
	UiKit.fit_height(button, content, ROW, 8)
	content.add_child(_ring())
	var words := _words(title)
	words.add_child(UiKit.label(sub, &"Small", true))
	content.add_child(words)
	var price := _prices[index]
	var value := TextFormat.money(price) if price > 0 else TextFormat.line("Any price")
	var figures := UiKit.vbox(0)
	figures.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	figures.add_child(UiKit.label(value, &"Strong"))
	if price > 0:
		figures.add_child(UiKit.label(_gets(price), &"Small"))
	for label: Label in figures.get_children():
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	content.add_child(figures)
	button.accessibility_name = ", ".join([title, sub, value])
	button.pressed.connect(_pick.bind(index))
	_cards.append(button)
	return button


func _own(start: int) -> PanelContainer:
	_own_box = PanelContainer.new()
	_own_box.name = "Own"
	_own_box.mouse_filter = Control.MOUSE_FILTER_PASS
	var column := UiKit.vbox(0)
	_own_box.add_child(column)
	var button := Button.new()
	button.name = "Least_%d" % OWN
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.toggle_mode = true
	button.accessibility_name = TextFormat.line("My own price")
	var content := UiKit.card_button(button, &"RowButton", 60, 0, 6)
	for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	content.add_child(_ring())
	var words := _words(TextFormat.line("My own price"))
	_own_sub = UiKit.label("", &"Small")
	_own_sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	words.add_child(_own_sub)
	content.add_child(words)
	_own_get = UiKit.label("", &"Small")
	_own_get.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	content.add_child(_own_get)
	button.pressed.connect(_pick.bind(OWN))
	_cards.append(button)
	column.add_child(button)
	_amount = AmountField.new(TextFormat.line("The least I'd take"))
	_amount.least = 1
	_amount.most = 999999999
	_amount.keep_below = 24
	_amount.set_value(start)
	_amount.changed.connect(func(_value: int) -> void: _pick(OWN))
	column.add_child(_amount)
	return _own_box


func _pick(index: int) -> void:
	_picked = index
	for i in _cards.size():
		_cards[i].set_pressed_no_signal(i == index)
		_rings[i].add_theme_stylebox_override("panel", _ring_look(i == index))
		(_rings[i].get_child(0) as Control).visible = i == index
	for i in OWN:
		for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
			_cards[i].add_theme_stylebox_override(state, _box(i == index, 0))
	var own := index == OWN
	_own_box.add_theme_stylebox_override("panel", _box(own, 10))
	_amount.set_muted(not own)
	_own_sub.text = _hope(_amount.value) if own and _amount.value > 0 \
			else TextFormat.line("I choose the amount")
	_own_get.text = _gets(_amount.value) if own and _amount.value > 0 else ""
	if _go != null:
		_go.disabled = own and _amount.value == 0


static func _gets(price: int) -> String:
	return TextFormat.line("I'd get %s") % TextFormat.money(Auction.my_share(price))


static func _words(title: String) -> VBoxContainer:
	var words := UiKit.vbox(0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_child(UiKit.label(title, &"RowTitle"))
	return words


# A ring, filled and ticked when picked.
func _ring() -> Panel:
	var ring := Panel.new()
	ring.custom_minimum_size = Vector2.ONE * Palette.px(26)
	ring.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tick := Icons.line_rect("check", 18, Palette.on_accent)
	tick.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	ring.add_child(tick)
	_rings.append(ring)
	return ring


static func _ring_look(on: bool) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.set_corner_radius_all(Palette.px(13))
	box.bg_color = Palette.primary if on else Color.TRANSPARENT
	box.border_color = Palette.primary if on else Palette.control
	box.set_border_width_all(Palette.px(2))
	return box


static func _box(on: bool, pad: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.set_corner_radius_all(Palette.px(12))
	box.bg_color = Palette.primary_tint if on else Palette.surface_alt
	box.border_color = Palette.accent_text if on else Palette.border
	box.set_border_width_all(Palette.px(2))
	box.set_content_margin_all(Palette.px(pad))
	box.content_margin_top = 0
	return box
