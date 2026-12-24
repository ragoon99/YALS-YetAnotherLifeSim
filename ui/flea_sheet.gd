class_name FleaSheet
extends VBoxContainer
## Zoya's box at the flea market, for EventModal.show_collection: one thing at a time comes up out
## of it. Putting it back shows the next one in the same places, so nothing moves.

const PICTURE := 140
const SCENE := Vector2(300, 214)
const DOT := 8
const RISE := 60.0
const RISE_SECONDS := 0.4

var _dig: Callable
var _on_pick: Callable
var _prices: Array
var _bank := 0
var _scene: Control
var _thing: TextureRect
var _name: Label
var _sub: Label
var _line: Label
var _count: Label
var _dots: HBoxContainer
var _back: Button
var _take: Button


## view: FleaMarket.view(). dig: puts the thing back and returns the next view ({} = none left).
## Picks: "take" and "home" (nothing taken).
static func build(view: Dictionary, dig: Callable, on_pick: Callable) -> Dictionary:
	var sheet := FleaSheet.new(view, dig, on_pick)
	return {"body": sheet, "share": ThingsSheets.TALL,
			"buttons": [sheet._back, sheet._take] as Array[Button]}


## I put everything back.
static func over(on_pick: Callable) -> Dictionary:
	var body := CollectionSheets.sheet_body()
	var picture := Icons.valuable("table", 120)
	body.add_child(picture)
	var title := UiKit.label(TextFormat.line("I went home with nothing"), &"StatValue", true)
	title.name = "SheetTitle"
	var text := UiKit.label(TextFormat.line(
			"My bag is light. So is the box. I suspect somebody else got the good one."),
			&"StoryText", true)
	for label: Label in [title, text]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body.add_child(label)
	return {"body": body, "buttons": [CollectionSheets.pick_button(TextFormat.line("OK"), "shops",
			on_pick)] as Array[Button]}


func _init(view: Dictionary, dig: Callable, on_pick: Callable) -> void:
	name = "CollectionSheet"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", Palette.px(12))
	_dig = dig
	_on_pick = on_pick
	_prices = view["prices"]
	_bank = view["bank"]
	var top := UiKit.hbox(10)
	var title := CollectionSheets.sheet_title(TextFormat.line("The flea market"),
			TextFormat.line("Once a year"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	top.add_child(ShopSheet.bank_chip(view["bank"]))
	add_child(top)
	add_child(CollectionSheets.speech(view["says"], "valuables/zoya", "Zoya, at the flea market"))
	add_child(_box())
	var row := UiKit.hbox(12)
	var words := UiKit.vbox(0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name = UiKit.label("", &"RowTitle", true)
	_name.name = "ThingName"
	_sub = UiKit.label("", &"Small", true)
	words.add_child(_name)
	words.add_child(_sub)
	row.add_child(words)
	var at := UiKit.vbox(4)
	at.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_dots = UiKit.hbox(4)
	_dots.alignment = BoxContainer.ALIGNMENT_END
	at.add_child(_dots)
	_count = UiKit.label("", &"Small")
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	at.add_child(_count)
	row.add_child(at)
	add_child(row)
	_line = UiKit.label("", &"StoryText", true)
	_line.custom_minimum_size.y = Palette.px(50)  # two lines, so a short one moves nothing
	add_child(_line)
	add_child(UiKit.label(TextFormat.line("About half of the box is copies. What I put back is gone."),
			&"Caption", true))
	_back = CollectionSheets.pick_button("", "", func(_pick: String) -> void: _next(),
			&"ChoiceButton")
	_back.name = "PutBack"
	_take = CollectionSheets.pick_button("", "take", on_pick)
	_show(view)


func _ready() -> void:
	_keep_widths.call_deferred()  # the buttons come in after the sheet


# As wide as their longest words in this box, so they don't move from one thing to the next.
func _keep_widths() -> void:
	UiKit.keep_widest(_back, [TextFormat.line("Leave it all"), TextFormat.line("Put it back")])
	var texts: Array[String] = []
	for price: int in _prices:
		texts.append(_take_text(price))
	UiKit.keep_widest(_take, texts)


func _take_text(price: int) -> String:
	return TextFormat.line("Take it for %s") % TextFormat.money(price) if price <= _bank \
			else TextFormat.line("%s to go") % TextFormat.money(price - _bank)


func _next() -> void:
	var view: Dictionary = _dig.call()
	if view.is_empty():
		_on_pick.call(CollectionSheets.PICK + "home")
		return
	_show(view)
	if Settings.reduce_motion:
		return
	var tween := create_tween().set_parallel()
	_thing.modulate.a = 0.0
	tween.tween_property(_thing, "modulate:a", 1.0, 0.15)
	tween.tween_method(_lift, RISE, 0.0, RISE_SECONDS).set_trans(Tween.TRANS_BACK) \
			.set_ease(Tween.EASE_OUT)


func _show(view: Dictionary) -> void:
	_thing.texture = Icons.art("valuables/" + String(view["id"]))
	_name.text = view["name"]
	_sub.text = view["sub"]
	_line.text = view["line"]
	var at := int(view["at"])
	var of := int(view["of"])
	_count.text = TextFormat.line("%d of %d") % [at + 1, of]
	UiKit.clear(_dots)
	for i in of:
		var dot := UiKit.dot(Palette.accent_text if i == at else Palette.line, DOT)
		if i == at:
			dot.custom_minimum_size.x = Palette.px(22)
		_dots.add_child(dot)
	var last := at == of - 1
	_back.text = TextFormat.line("Leave it all") if last else TextFormat.line("Put it back")
	_take.text = _take_text(view["price"])
	_take.disabled = int(view["short_by"]) > 0


# The back of the box, the thing, and the front of the box over it.
func _box() -> Control:
	var frame := CenterContainer.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scene = Control.new()
	_scene.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scene.custom_minimum_size = SCENE * Palette.SCALE
	frame.add_child(_scene)
	_place("box_back", Rect2(0, SCENE.y - 112, 300, 60))
	_thing = Icons.valuable("glass", PICTURE)
	_scene.add_child(_thing)
	_lift(0.0)
	_place("box_front", Rect2(0, SCENE.y - 72, 300, 72))
	var word := UiKit.label(TextFormat.line("STUFF"), &"Strong")
	word.add_theme_color_override("font_color", Color("#5E3F1E"))
	word.position = Vector2(62, SCENE.y - 40) * Palette.SCALE
	word.rotation_degrees = -3
	_scene.add_child(word)
	return frame


func _place(icon: String, at: Rect2) -> void:
	var picture := Icons.valuable(icon, int(at.size.x))
	picture.custom_minimum_size = Vector2.ZERO
	picture.stretch_mode = TextureRect.STRETCH_SCALE
	picture.position = at.position * Palette.SCALE
	picture.size = at.size * Palette.SCALE
	_scene.add_child(picture)


func _lift(depth: float) -> void:
	_thing.position = Vector2((SCENE.x - PICTURE) / 2.0, 8 + depth) * Palette.SCALE
	_thing.size = Vector2.ONE * PICTURE * Palette.SCALE
