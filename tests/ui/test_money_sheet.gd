extends GutTest
## My money: the ways in, its tabs and years, what a piece of the note is made of, and the ways back.

const MAIN := preload("res://ui/main.tscn")
const TEST_SAVE := "user://test_saves/money_sheet.json"
const TEST_PROFILE := "user://test_saves/money_sheet_profile.json"
const TEST_SETTINGS := "user://test_saves/money_sheet_settings.cfg"

var _main: Control
var _life: LifeScreen
var _state: GameState


func before_each() -> void:
	GameManager.save_path = TEST_SAVE
	SaveIO.delete(TEST_SAVE)
	ProfileManager.profile_path = TEST_PROFILE
	SaveIO.delete(TEST_PROFILE)
	ProfileManager.load_profile()
	Settings.path = TEST_SETTINGS
	DirAccess.remove_absolute(TEST_SETTINGS)
	_main = add_child_autofree(MAIN.instantiate())
	(_main.get_child(0).get_node("%NewLifeButton") as Button).pressed.emit()
	_life = _main.get_child(0) as LifeScreen
	Settings.reduce_motion = true
	_state = GameManager.session.state
	_state.pending_events.clear()
	TextFormat.currency_symbol = "$"
	_fill()
	_main.call("_refresh")
	_main.call("_next_step")


func after_each() -> void:
	await wait_process_frames(2)


func after_all() -> void:
	GameManager.save_path = GameManager.DEFAULT_SAVE_PATH
	ProfileManager.profile_path = ProfileManager.DEFAULT_PROFILE_PATH
	ProfileManager.load_profile()
	Settings.path = Settings.DEFAULT_PATH
	Settings.load_settings()
	TextFormat.currency_symbol = "$"


func test_both_ways_in() -> void:
	_life.show_tab(3, false)
	(_life.find_child("Books", true, false) as Button).pressed.emit()
	assert_not_null(_sheet(), "from the net worth card")
	_life.modal_outside_pressed.emit()
	assert_false(_life.is_modal_open())
	_life.show_tab(0, false)
	await wait_process_frames(2)
	var bank := _life.get_node("%Bank") as Control
	assert_gte(minf(bank.size.x, bank.size.y), float(Palette.px(44)), "big enough to tap")
	for pressed: bool in [true, false]:
		var tap := InputEventMouseButton.new()
		tap.button_index = MOUSE_BUTTON_LEFT
		tap.pressed = pressed
		bank.gui_input.emit(tap)
	assert_not_null(_sheet(), "from my money on the Life page")


func test_a_year_and_the_one_before() -> void:
	_life.books_requested.emit()
	assert_string_contains(_texts(), "Of every $100 I made this year, I kept $20.")
	assert_true(_button("Later").disabled)
	_button("Earlier").pressed.emit()
	assert_string_contains(_texts(), "For every $100 I made at 33, I spent $125.")
	assert_string_contains(_texts(), "Too much")
	assert_true(_button("Earlier").disabled, "32 was before the books")


func test_a_piece_of_the_note_leads_back_to_its_year() -> void:
	_life.books_requested.emit()
	_button("Earlier").pressed.emit()
	assert_null(_button("Pick_part_live_33"), "nothing more to tell")
	_button("Pick_part_home_33").pressed.emit()
	assert_null(_sheet())
	assert_string_contains(_texts(), "Mortgage")
	(_modal().find_child("BackButton", true, false) as Button).pressed.emit()
	assert_string_contains(_texts(), "at 33")


func test_something_i_own_leads_back_to_its_tab() -> void:
	_life.books_requested.emit()
	_button("Tab_have").pressed.emit()
	_button("Pick_asset_car_0").pressed.emit()
	assert_null(_sheet())
	assert_true(_main.call("handle_back"))
	assert_string_contains(_texts(), "$6,000 mine · $4,000 the bank's")
	assert_true(_main.call("handle_back"))
	assert_false(_life.is_modal_open())


func test_every_row_of_what_i_have_leads_back() -> void:
	_state.home = Home.new()
	_state.home.def_id = "beige_condo"
	_state.home.value = 90000
	_state.properties.append(Home.new())
	_state.properties[0].def_id = "beige_condo"
	_state.properties[0].value = 80000
	_state.finances.stocks.add_shares("index_fund", 10, 900)
	_state.finances.items.append("yacht")
	_main.call("_refresh")
	_life.books_requested.emit()
	_button("Tab_have").pressed.emit()
	var names: Array[String] = []
	for row in _sheet().find_children("Pick_*", "Button", true, false):
		names.append(String(row.name))
	for named: String in ["Pick_asset_home", "Pick_asset_prop_0", "Pick_asset_car_0", "Pick_market",
			"Pick_mine"]:
		assert_has(names, named)
	for named in names:
		_button(named).pressed.emit()
		assert_null(_sheet(), named)
		assert_true(_main.call("handle_back"))
		assert_not_null(_sheet(), "back from " + named)
		assert_string_contains(_texts(), "is really mine")


func test_the_title_stays_where_it_is() -> void:
	_life.books_requested.emit()
	await wait_process_frames(4)
	var at := (_modal().find_child("SheetTitle", true, false) as Control).global_position
	for press: String in ["Earlier", "Tab_have", "Tab_life", "Tab_year", "Later"]:
		_button(press).pressed.emit()
		await wait_process_frames(4)
		assert_almost_eq((_modal().find_child("SheetTitle", true, false) as Control)
				.global_position, at, Vector2.ONE, press)


func test_a_child_only_sees_its_year() -> void:
	_state.player.age = 9
	_state.finances.ledger = Ledger.new()
	Ledger.open(_state)
	_state.finances.ledger.from_age = 0
	Ledger.note(_state, "cash_gifts", 20)
	_life.books_requested.emit()
	assert_null(_button("Tab_have"))
	assert_string_contains(_texts(), "I kept $100")
	assert_null(_sheet().find_child("Tip", true, false))


func test_an_old_life_is_told_when_the_books_begin() -> void:
	_state.finances.ledger = Ledger.new()
	Ledger.open(_state)
	_life.books_requested.emit()
	assert_string_contains(_texts(), "My books begin on my next birthday.")
	assert_null(_sheet().find_child("Note", true, false))
	_button("Tab_have").pressed.emit()
	assert_string_contains(_texts(), "is really mine")


func test_the_note_is_as_wide_as_what_i_made() -> void:
	var pieces: Array[Dictionary] = [{"of_note": 70, "color": Color.RED},
			{"of_note": 50, "color": Color.BLUE}, {"of_note": 5, "color": Color.GREEN}]
	var note := NoteBar.new(pieces, 25, "")
	add_child_autofree(note)
	note.size = Vector2(600, Palette.px(NoteBar.HEIGHT))
	var layout := note.layout()
	assert_eq(layout.map(func(p: Dictionary) -> int: return p["at"]), [0, 1, -1],
			"the last one was bought with money I didn't have")
	assert_almost_eq(note.note_width(), 480.0, 1.0)
	assert_almost_eq((layout[-1]["rect"] as Rect2).end.x, 600.0, 1.0)
	var kept: Array[Dictionary] = [{"of_note": 99, "color": Color.RED}, {"of_note": 0,
			"color": Color.BLUE}, {"of_note": 1}]
	note = NoteBar.new(kept, 0, "")
	add_child_autofree(note)
	note.size = Vector2(600, Palette.px(NoteBar.HEIGHT))
	for piece in note.layout():
		assert_gte((piece["rect"] as Rect2).size.x, float(Palette.px(NoteBar.LEAST_PIECE)) - 0.1)


# Two years of books: I kept 20 of 100 now, and spent 125 the year before.
func _fill() -> void:
	_state.player.age = 33
	_state.player.money = 20000
	_state.debt = 0
	_state.job = null
	var car := Car.new()
	car.def_id = "family_suv"
	car.value = 10000
	car.loan = 4000
	car.loan_years = 3
	_state.cars.append(car)
	var books := Ledger.new()
	_state.finances.ledger = books
	Ledger.open(_state)
	books.from_age = 33
	books.years.append({"age": 32, "parts": {}, "worth": 1000})
	for entry: Array in [["salary", 40000], ["living", -30000], ["mortgage", -15000],
			["upkeep", -5000]]:
		Ledger.note(_state, entry[0], entry[1])
	Ledger.close_year(_state, 9000)
	_state.player.age = 34
	for entry: Array in [["salary", 50000], ["living", -30000], ["tax", -10000]]:
		Ledger.note(_state, entry[0], entry[1])
	books.balance = _state.player.money


func _modal() -> EventModal:
	return _life.get_node("%EventModal") as EventModal


func _sheet() -> MoneySheet:
	var sheet := _modal().find_child("MoneySheet", true, false) as MoneySheet
	return sheet if sheet != null and sheet.is_visible_in_tree() else null


func _button(named: String) -> Button:
	return _modal().find_child(named, true, false) as Button


func _texts() -> String:
	var out := PackedStringArray()
	for label: Label in _modal().get_node("%Panel").find_children("*", "Label", true, false):
		if label.is_visible_in_tree():
			out.append(label.text)
	return "\n".join(out)
