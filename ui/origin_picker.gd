class_name OriginPicker
extends PanelContainer
## Birth country (and city) choice for the Origins skills. Opens on a random country; city ""
## means any.
## A search field filters the countries by name or city; the bottom bar tells about the pick
## and offers its cities.

signal start_requested(country_id: String, city_id: String)
signal back_requested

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
var _selected := -1  # index into _choices
var _group := ButtonGroup.new()
var _allow_city := false
var _city := 0
var _rows: Array[Dictionary] = []  # {"title": Label, "check": TextureRect} per row
# The custom life form comes next, so the start button says Next.
var _next_step := false

@onready var _countries: VBoxContainer = %Countries
@onready var _search: LineEdit = %Search
@onready var _clear: Button = %ClearButton
@onready var _empty: Label = %EmptyLabel
@onready var _scroll: ScrollContainer = %Scroll
@onready var _blurb: Label = %Blurb
@onready var _city_section: Control = %CitySection
@onready var _cities: HFlowContainer = %Cities
@onready var _start: Button = %StartButton


func _ready() -> void:
	_start.pressed.connect(_on_start)
	(%BackButton as Button).pressed.connect(back_requested.emit)
	(%RandomButton as Button).pressed.connect(_pick_random)
	UiKit.keep_icon_colors(%RandomButton as Button)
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
	_rows.clear()
	for c in choices:
		var cities: Array[Dictionary] = c["cities"]
		_add_row(c["id"], c["short"])
		var words := PackedStringArray([c["name"], c["short"]])
		for city in cities:
			words.append(city["name"])
		_search_text.append(_fold("\n".join(words)))
	_allow_city = allow_city
	_selected = -1
	_filter(_search.text)
	_pick_random()


## on: a custom life form follows the pick; the start button says Next.
func set_next_step(on: bool) -> void:
	_next_step = on
	_update_start()


func select_country(country_id: String) -> void:
	for i in _choices.size():
		if _choices[i]["id"] == country_id:
			_select(i)
			_show_selected.call_deferred()


## index: 0 = any city, then the country's cities in order.
func select_city(index: int) -> void:
	_city = index
	for i in _cities.get_child_count():
		(_cities.get_child(i) as Button).set_pressed_no_signal(i == index)
	_update_start()


## Shows only the rows whose country or city names contain the query.
func search(query: String) -> void:
	_search.text = query
	_filter(query)


func _add_row(country_id: String, title: String) -> void:
	var button := Button.new()
	button.toggle_mode = true
	button.button_group = _group
	button.accessibility_name = title
	var check := TextureRect.new()
	check.texture = Icons.named("check")
	check.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	check.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	check.custom_minimum_size = Vector2.ONE * Palette.px(18)
	check.mouse_filter = Control.MOUSE_FILTER_IGNORE
	check.modulate = Palette.accent_text
	check.hide()
	var labels := UiKit.list_row(button, Flags.icon(country_id, 32, 24), title, "", check, 52)
	button.theme_type_variation = &"PickRow"
	_rows.append({"title": labels["title"], "check": check})
	button.pressed.connect(_select.bind(_countries.get_child_count()))
	_countries.add_child(button)


func _mark(index: int, picked: bool) -> void:
	# set_pressed_no_signal() doesn't release the group's other button, so each is set here.
	(_countries.get_child(index) as Button).set_pressed_no_signal(picked)
	var title := _rows[index]["title"] as Label
	title.theme_type_variation = &"RowTitlePicked" if picked else &"RowTitle"
	(_rows[index]["check"] as Control).visible = picked


func _filter(query: String) -> void:
	var q := _fold(query.strip_edges())
	_clear.visible = not q.is_empty()
	var found := 0
	for i in _choices.size():
		var shown := q.is_empty() or _search_text[i].contains(q)
		(_countries.get_child(i) as Control).visible = shown
		found += int(shown)
	_empty.visible = found == 0
	_empty.text = TextFormat.line("No country or city matches “%s”.") % query.strip_edges()
	_scroll.scroll_vertical = 0


func _pick_random() -> void:
	if not _search.text.is_empty():
		search("")
	_select(randi_range(0, _choices.size() - 1))
	_show_selected.call_deferred()


func _show_selected() -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame  # the new list and bottom bar need a layout first
	_scroll.scroll_vertical = int((_countries.get_child(_selected) as Control).position.y)


func _select(index: int) -> void:
	if _selected >= 0:
		_mark(_selected, false)
	_selected = index
	_mark(index, true)
	_blurb.text = _choices[index]["blurb"]
	_show_cities(_choices[index]["cities"])


# "Be born in Moscow, Russia"
func _update_start() -> void:
	if _next_step:
		_start.text = TextFormat.line("Next")
		return
	var place := String(_choices[_selected]["short"])
	if _allow_city and _city > 0:
		var cities: Array[Dictionary] = _choices[_selected]["cities"]
		place = "%s, %s" % [cities[_city - 1]["name"], place]
	_start.text = TextFormat.line("Be born in %s") % place


func _show_cities(cities: Array[Dictionary]) -> void:
	UiKit.clear(_cities)
	_city_section.visible = _allow_city and not cities.is_empty()
	var names: Array[String] = [TextFormat.line("Any city")]
	for city in cities:
		names.append(city["name"])
	var group := ButtonGroup.new()
	for city_name in names:
		var chip := Button.new()
		chip.theme_type_variation = &"Chip"
		chip.text = city_name
		chip.toggle_mode = true
		chip.button_group = group
		chip.add_theme_font_size_override("font_size", Palette.px(14))
		chip.custom_minimum_size.y = Palette.px(48)
		chip.pressed.connect(select_city.bind(_cities.get_child_count()))
		_cities.add_child(chip)
	select_city(0)


func _on_start() -> void:
	var choice: Dictionary = _choices[_selected]
	var city_id := ""
	var cities: Array[Dictionary] = choice["cities"]
	if _allow_city and _city > 0:
		city_id = cities[_city - 1]["id"]
	start_requested.emit(String(choice["id"]), city_id)


static func _fold(text: String) -> String:
	var lower := text.to_lower()
	var out := ""
	for ch in lower:
		out += String(FOLD.get(ch, ch))
	return out
