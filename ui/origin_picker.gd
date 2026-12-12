class_name OriginPicker
extends PanelContainer
## Birth country (and city) choice for the Origins skills. "" means random.

signal start_requested(country_id: String, city_id: String)
signal back_requested

const SURPRISE := 0  # first tile; country tiles follow at index + 1

var _choices: Array[Dictionary] = []
var _selected := SURPRISE
var _group := ButtonGroup.new()

@onready var _countries: GridContainer = %Countries
@onready var _blurb: Label = %Blurb
@onready var _city_section: Control = %CitySection
@onready var _city: OptionButton = %CityOption
@onready var _start: Button = %StartButton


func _ready() -> void:
	_start.pressed.connect(_on_start)
	(%BackButton as Button).pressed.connect(back_requested.emit)
	(%RandomButton as Button).pressed.connect(_select.bind(SURPRISE))


## choices: from Countries.choices(). allow_city shows the city list too.
func setup(choices: Array[Dictionary], allow_city: bool) -> void:
	_choices = choices
	UiKit.clear(_countries)
	_add_tile(TextFormat.line("Surprise me"), TextFormat.line("Anywhere at all"))
	for c in choices:
		var cities: Array[Dictionary] = c["cities"]
		var names := PackedStringArray()
		for city: Dictionary in cities.slice(0, 2):
			names.append(city["name"])
		_add_tile(c["name"], " · ".join(names))
	_city_section.visible = allow_city
	_select(SURPRISE)


func select_country(country_id: String) -> void:
	for i in _choices.size():
		if _choices[i]["id"] == country_id:
			_select(i + 1)


func select_city(index: int) -> void:
	_city.select(index)


func _add_tile(title: String, sub: String) -> void:
	var button := Button.new()
	button.mouse_filter = Control.MOUSE_FILTER_PASS  # drags scroll the list
	button.toggle_mode = true
	button.button_group = _group
	button.accessibility_name = title
	var content := UiKit.card_button(button, &"SelectCard", 56, 12, 8)
	var text := UiKit.vbox(2)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.add_child(UiKit.label(title, &"Strong", true))
	var line := UiKit.label(sub, &"Tiny")
	line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	text.add_child(line)
	content.add_child(text)
	UiKit.fit_height(button, content, 56, 8)
	button.size_flags_vertical = Control.SIZE_FILL
	button.pressed.connect(_select.bind(_countries.get_child_count()))
	_countries.add_child(button)


func _select(index: int) -> void:
	_selected = index
	(_countries.get_child(index) as Button).set_pressed_no_signal(true)
	_city.clear()
	_city.add_item(TextFormat.line("Any city"))
	if index == SURPRISE:
		_blurb.text = TextFormat.line("Anywhere at all. The stork decides.")
		_city.disabled = true
		_start.text = TextFormat.line("Be born anywhere")
		return
	var choice: Dictionary = _choices[index - 1]
	_blurb.text = choice["blurb"]
	var cities: Array[Dictionary] = choice["cities"]
	for c in cities:
		_city.add_item(c["name"])
	_city.disabled = false
	_city.select(0)
	_start.text = TextFormat.line("Be born in %s") % choice["name"]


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
