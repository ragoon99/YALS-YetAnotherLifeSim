class_name OriginPicker
extends PanelContainer
## Birth country (and city) choice for the Origins skills. "" means random.
## A search field filters the countries by name or city; the bottom bar shows the pick.

signal start_requested(country_id: String, city_id: String)
signal back_requested

const SURPRISE := 0  # first tile; country tiles follow at index + 1
## Accented letters folded to ASCII so "sao paulo" finds São Paulo.
const FOLD := {
	"á": "a", "à": "a", "â": "a", "ä": "a", "ã": "a", "å": "a", "ā": "a", "ą": "a", "æ": "ae",
	"ç": "c", "ć": "c", "č": "c", "ď": "d", "đ": "d", "ð": "d",
	"é": "e", "è": "e", "ê": "e", "ë": "e", "ē": "e", "ė": "e", "ę": "e", "ě": "e",
	"ğ": "g", "í": "i", "ì": "i", "î": "i", "ï": "i", "ī": "i", "ı": "i",
	"ł": "l", "ľ": "l", "ñ": "n", "ń": "n", "ň": "n",
	"ó": "o", "ò": "o", "ô": "o", "ö": "o", "õ": "o", "ø": "o", "ō": "o", "ő": "o", "œ": "oe",
	"ř": "r", "ś": "s", "š": "s", "ş": "s", "ș": "s", "ß": "ss", "ť": "t", "ţ": "t", "ț": "t",
	"ú": "u", "ù": "u", "û": "u", "ü": "u", "ū": "u", "ů": "u", "ű": "u",
	"ý": "y", "ÿ": "y", "ź": "z", "ż": "z", "ž": "z", "þ": "th",
}

var _choices: Array[Dictionary] = []
var _search_text: Array[String] = []  # folded names and cities, one per choice
var _selected := SURPRISE
var _group := ButtonGroup.new()
var _allow_city := false
var _flag: Control
# The custom life form comes next, so the start button says Next.
var _next_step := false

@onready var _countries: GridContainer = %Countries
@onready var _search: LineEdit = %Search
@onready var _clear: Button = %ClearButton
@onready var _count: Label = %CountLabel
@onready var _empty: Label = %EmptyLabel
@onready var _scroll: ScrollContainer = %Scroll
@onready var _name_row: HBoxContainer = %NameRow
@onready var _picked_name: Label = %PickedName
@onready var _blurb: Label = %Blurb
@onready var _city_section: Control = %CitySection
@onready var _city: OptionButton = %CityOption
@onready var _start: Button = %StartButton


func _ready() -> void:
	_start.pressed.connect(_on_start)
	(%BackButton as Button).pressed.connect(back_requested.emit)
	(%RandomButton as Button).pressed.connect(_pick_random)
	(%SearchIcon as CanvasItem).modulate = Palette.muted
	for key: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color",
			"icon_hover_pressed_color", "icon_focus_color"]:
		_clear.add_theme_color_override(key, Palette.muted)
	_search.text_changed.connect(_filter)
	_clear.pressed.connect(func() -> void:
		_search.clear()
		_filter(""))


## choices: from Countries.choices(). allow_city shows the city list too.
func setup(choices: Array[Dictionary], allow_city: bool) -> void:
	_choices = choices
	_search_text.clear()
	UiKit.clear(_countries)
	_add_tile("", TextFormat.line("Surprise me"), TextFormat.line("Anywhere at all"))
	for c in choices:
		var cities: Array[Dictionary] = c["cities"]
		var names := PackedStringArray()
		for city: Dictionary in cities.slice(0, 2):
			names.append(city["name"])
		_add_tile(c["id"], c["short"], " · ".join(names))
		var words := PackedStringArray([c["name"], c["short"]])
		for city in cities:
			words.append(city["name"])
		_search_text.append(_fold("\n".join(words)))
	_allow_city = allow_city
	_filter(_search.text)
	_select(SURPRISE)


## on: a custom life form follows the pick; the start button says Next.
func set_next_step(on: bool) -> void:
	_next_step = on
	_select(_selected)


func select_country(country_id: String) -> void:
	for i in _choices.size():
		if _choices[i]["id"] == country_id:
			_select(i + 1)
			_scroll.ensure_control_visible.call_deferred(_countries.get_child(i + 1) as Control)


func select_city(index: int) -> void:
	_city.select(index)


## Shows only the tiles whose country or city names contain the query.
func search(query: String) -> void:
	_search.text = query
	_filter(query)


func _add_tile(country_id: String, title: String, sub: String) -> void:
	var button := Button.new()
	button.mouse_filter = Control.MOUSE_FILTER_PASS  # drags scroll the list
	button.toggle_mode = true
	button.button_group = _group
	button.accessibility_name = title
	var content := UiKit.card_button(button, &"SelectCard", 56, 12, 8)
	content.add_theme_constant_override("separation", Palette.px(10))
	content.add_child(Flags.icon(country_id, 32, 24))
	var text := UiKit.vbox(2)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var name_label := UiKit.label(title, &"Strong")
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	text.add_child(name_label)
	var line := UiKit.label(sub, &"Tiny")
	line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	text.add_child(line)
	content.add_child(text)
	UiKit.fit_height(button, content, 56, 8)
	button.size_flags_vertical = Control.SIZE_FILL
	button.pressed.connect(_select.bind(_countries.get_child_count()))
	_countries.add_child(button)


func _filter(query: String) -> void:
	var q := _fold(query.strip_edges())
	_clear.visible = not q.is_empty()
	(_countries.get_child(SURPRISE) as Control).visible = q.is_empty()
	var found := 0
	for i in _choices.size():
		var shown := q.is_empty() or _search_text[i].contains(q)
		(_countries.get_child(i + 1) as Control).visible = shown
		found += int(shown)
	if q.is_empty():
		_count.text = TextFormat.line("%d countries") % _choices.size()
	elif found == 1:
		_count.text = TextFormat.line("1 match")
	else:
		_count.text = TextFormat.line("%d matches") % found
	_empty.visible = found == 0
	_empty.text = TextFormat.line("No country or city matches “%s”.") % query.strip_edges()
	_scroll.scroll_vertical = 0


func _pick_random() -> void:
	if not _search.text.is_empty():
		search("")
	_select(randi_range(1, _choices.size()))
	var tile := _countries.get_child(_selected) as Control
	_scroll.ensure_control_visible.call_deferred(tile)


func _select(index: int) -> void:
	# set_pressed_no_signal() doesn't release the group's other button, so do it here.
	(_countries.get_child(_selected) as Button).set_pressed_no_signal(false)
	_selected = index
	(_countries.get_child(index) as Button).set_pressed_no_signal(true)
	if _flag != null:
		_flag.queue_free()
		_flag = null
	_city.clear()
	_city.add_item(TextFormat.line("Any city"))
	if index == SURPRISE:
		_picked_name.text = TextFormat.line("Anywhere at all")
		_blurb.text = TextFormat.line("The stork decides.")
		_city_section.visible = false
		_start.text = TextFormat.line("Next") if _next_step \
				else TextFormat.line("Be born anywhere")
		return
	var choice: Dictionary = _choices[index - 1]
	_flag = Flags.icon(choice["id"], 24, 18)
	_name_row.add_child(_flag)
	_name_row.move_child(_flag, 0)
	_picked_name.text = choice["short"]
	_blurb.text = choice["blurb"]
	var cities: Array[Dictionary] = choice["cities"]
	for c in cities:
		_city.add_item(c["name"])
	_city.select(0)
	_city_section.visible = _allow_city
	_start.text = TextFormat.line("Next") if _next_step \
			else TextFormat.line("Be born in %s") % choice["short"]


func _on_start() -> void:
	if _selected == SURPRISE:
		start_requested.emit("", "")
		return
	var choice: Dictionary = _choices[_selected - 1]
	var city_id := ""
	var cities: Array[Dictionary] = choice["cities"]
	if _city_section.visible and _city.selected > 0:
		city_id = cities[_city.selected - 1]["id"]
	start_requested.emit(String(choice["id"]), city_id)


static func _fold(text: String) -> String:
	var lower := text.to_lower()
	var out := ""
	for ch in lower:
		out += String(FOLD.get(ch, ch))
	return out
