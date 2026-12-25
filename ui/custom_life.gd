class_name CustomLife
extends PanelContainer
## Custom life form: birth place (chosen before, on the origin picker), first and last name,
## gender, birth year and look. Blank names are picked by the game. Opens with either gender
## picked at random, and a look that fits the birth place.

## options: {"first_name", "last_name", "gender", "birth_year", "look"}; place comes from setup().
signal start_requested(options: Dictionary)
## The parent answers with fill_name().
signal name_roll_requested(gender: String)
## Goes back to the origin picker when origins are unlocked, else to the menu.
signal back_requested
signal change_place_requested

## Gender ids in button order.
const GENDERS: Array[String] = ["female", "male"]

var _place_name := ""
var _gender := ""
var _can_choose := false
var _group := ButtonGroup.new()

@onready var _first: LineEdit = %FirstName
@onready var _last: LineEdit = %LastName
@onready var _year_slider: HSlider = %YearSlider
@onready var _year: Label = %Year
@onready var _where: Label = %Where
@onready var _picker: LookPicker = %LookPicker


func _ready() -> void:
	(%BackButton as Button).pressed.connect(back_requested.emit)
	(%ChangeButton as Button).pressed.connect(_on_change_place)
	(%RollButton as Button).pressed.connect(func() -> void: name_roll_requested.emit(_gender))
	(%StartButton as Button).pressed.connect(_on_start)
	(%MinusButton as Button).pressed.connect(func() -> void: _year_slider.value -= 1)
	(%PlusButton as Button).pressed.connect(func() -> void: _year_slider.value += 1)
	(%ChangeIcon as CanvasItem).modulate = Palette.accent_text
	UiKit.keep_icon_colors(%RollButton as Button)
	UiKit.lead_icon(%StartButton as Button, Icons.art("bottle"), 20, false)
	_first.text_changed.connect(_update_summary.unbind(1))
	_last.text_changed.connect(_update_summary.unbind(1))
	_year_slider.value_changed.connect(_on_year_changed.unbind(1))
	var buttons := (%Genders as Control).get_children()
	for i in buttons.size():
		var button := buttons[i] as Button
		button.button_group = _group
		button.pressed.connect(select_gender.bind(GENDERS[i]))
	select_gender(GENDERS.pick_random() as String)


## place: {"country" ("" = anywhere), "name" (shown, "" = anywhere), "looks": the country
## I will look like}. can_choose: the place can be changed (Origins skill). Years run min_year..max_year, starting
## at max_year.
func setup(place: Dictionary, can_choose: bool, min_year: int, max_year: int) -> void:
	_place_name = String(place.get("name", ""))
	(%BornName as Label).text = _place_name if not _place_name.is_empty() \
			else TextFormat.line("Anywhere at all")
	_can_choose = can_choose
	_picker.show_look(FamilyLooks.suggest(String(place.get("looks", "")), _gender, randi()), _gender)
	_year_slider.min_value = min_year
	_year_slider.max_value = max_year
	_year_slider.set_value_no_signal(max_year)
	(%MinYear as Label).text = str(min_year)
	(%MaxYear as Label).text = str(max_year)
	_on_year_changed()


## Fills both name fields (the answer to name_roll_requested).
func fill_name(first: String, last: String) -> void:
	_first.text = first
	_last.text = last
	_update_summary()


func set_birth_year(year: int) -> void:
	_year_slider.value = year


## gender: "female" or "male".
func select_gender(gender: String) -> void:
	_gender = gender
	var buttons := (%Genders as Control).get_children()
	for i in buttons.size():
		(buttons[i] as Button).set_pressed_no_signal(GENDERS[i] == gender)
	if not _picker.get_look().is_empty():
		_picker.show_look(_picker.get_look(), gender)


# Without the Origins skill a tap says what unlocks choosing.
func _on_change_place() -> void:
	if _can_choose:
		change_place_requested.emit()
	else:
		(%BornHint as Control).show()


func _on_year_changed() -> void:
	_year.text = str(int(_year_slider.value))
	(%MinusButton as Button).disabled = _year_slider.value <= _year_slider.min_value
	(%PlusButton as Button).disabled = _year_slider.value >= _year_slider.max_value
	_update_summary()


func _update_summary() -> void:
	_where.text = TextFormat.line("A random name. My parents will look like me") \
			if LifeGenerator.clean_name(_first.text + _last.text).is_empty() \
			else TextFormat.line("My parents will look like me, but never be a copy")


func _on_start() -> void:
	start_requested.emit({
		"first_name": LifeGenerator.clean_name(_first.text),
		"last_name": LifeGenerator.clean_name(_last.text),
		"gender": _gender,
		"birth_year": int(_year_slider.value),
		"look": _picker.get_look(),
	})
