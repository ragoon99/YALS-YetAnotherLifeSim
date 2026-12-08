class_name OriginPicker
extends MarginContainer
## Birth country (and city) choice for the Origins skills. "" means random.

signal start_requested(country_id: String, city_id: String)
signal back_requested

var _choices: Array[Dictionary] = []

@onready var _country: OptionButton = %CountryOption
@onready var _blurb: Label = %Blurb
@onready var _city: OptionButton = %CityOption


func _ready() -> void:
	_country.item_selected.connect(_on_country_selected)
	(%StartButton as Button).pressed.connect(_on_start)
	(%BackButton as Button).pressed.connect(back_requested.emit)


## choices: from Countries.choices(). allow_city shows the city list too.
func setup(choices: Array[Dictionary], allow_city: bool) -> void:
	_choices = choices
	_country.clear()
	_country.add_item(TextFormat.line("Surprise me"))
	for c in choices:
		_country.add_item(c["name"])
	_city.visible = allow_city
	_country.select(0)
	_on_country_selected(0)


func select_country(country_id: String) -> void:
	for i in _choices.size():
		if _choices[i]["id"] == country_id:
			_country.select(i + 1)
			_on_country_selected(i + 1)


func select_city(index: int) -> void:
	_city.select(index)


func _on_country_selected(index: int) -> void:
	_city.clear()
	_city.add_item(TextFormat.line("Any city"))
	if index == 0:
		_blurb.text = TextFormat.line("Anywhere at all. The stork decides.")
		_city.disabled = true
		return
	var choice: Dictionary = _choices[index - 1]
	_blurb.text = choice["blurb"]
	var cities: Array[Dictionary] = choice["cities"]
	for c in cities:
		_city.add_item(c["name"])
	_city.disabled = false
	_city.select(0)


func _on_start() -> void:
	var index := _country.selected
	if index <= 0:
		start_requested.emit("", "")
		return
	var choice: Dictionary = _choices[index - 1]
	var city_id := ""
	var cities: Array[Dictionary] = choice["cities"]
	if _city.visible and _city.selected > 0:
		city_id = cities[_city.selected - 1]["id"]
	start_requested.emit(String(choice["id"]), city_id)
