extends GutTest
## The Assets page: the figures on top, a row for each kind of thing, and their sheets (see
## AssetKinds, KindSheets).

const MAIN := preload("res://ui/main.tscn")
const TEST_SAVE := "user://test_saves/assets_page.json"
const TEST_PROFILE := "user://test_saves/assets_page_profile.json"
const TEST_SETTINGS := "user://test_saves/assets_page_settings.cfg"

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
	_state.player.age = 30
	_state.player.money = 400000
	_refresh()


func after_each() -> void:
	await wait_process_frames(2)


func after_all() -> void:
	GameManager.save_path = GameManager.DEFAULT_SAVE_PATH
	ProfileManager.profile_path = ProfileManager.DEFAULT_PROFILE_PATH
	ProfileManager.load_profile()
	Settings.path = Settings.DEFAULT_PATH
	Settings.load_settings()
	TextFormat.currency_symbol = "$"


func test_the_balance_comes_first() -> void:
	var figures := _life.get_node("%MoneyPage").get_node("%Figures") as Control
	assert_not_null(figures.get_child(0).find_child("Bank", true, false))
	assert_not_null(figures.get_child(1).find_child("NetWorth", true, false))
	var bank := figures.find_child("Bank", true, false) as Label
	assert_eq(bank.text, TextFormat.money(400000))
	assert_eq(bank.get_theme_color("font_color"), Palette.positive)
	_state.player.money = -20
	_refresh()
	bank = figures.find_child("Bank", true, false) as Label
	assert_eq(bank.get_theme_color("font_color"), Palette.negative, "overdrawn isn't green")


func test_rows_open_with_nothing_in_them() -> void:
	for kind: String in ["homes", "cars", "shares"]:
		_press("Row_" + kind)
		assert_true(_life.is_modal_open(), kind)
		assert_not_null(_one("Nothing"), kind)
		_life.modal_outside_pressed.emit()
	_press("Row_cars")
	_life.shop_picked.emit("open:buy_car")
	assert_not_null(_modal().find_children("Item_*", "Button", true, false)[0])


func test_a_child_and_a_prisoner_read_why() -> void:
	_state.player.age = 12
	_refresh()
	assert_null(_one("Row_cars"))
	assert_string_contains(_texts(_life.get_node("%MoneyPage").get_node("%List")), "starts at 18")
	_state.player.age = 30
	_state.legal.prison_years = 3
	_refresh()
	_press("Row_homes")
	assert_string_contains((_one("Closed") as Label).text, "No banks in here")


func test_a_sold_home_is_gone_from_the_sheet() -> void:
	_add_homes(1)
	_press("Row_homes")
	assert_not_null(_one("Row_prop_0"))
	_life.modal_outside_pressed.emit()
	_state.properties.clear()
	_refresh()
	_press("Row_homes")
	assert_null(_one("Row_prop_0"))


func test_investing_in_a_fund_leads_to_the_fund() -> void:
	_press("Row_shares")
	(_one("FundRow") as Button).pressed.emit()
	assert_eq((_one("SheetTitle") as Label).text, "Index fund")


func test_loans_say_why_there_is_nothing_to_do() -> void:
	_state.finances.credit_score = 300
	_state.player.money = 0
	_state.debt = 0
	_refresh()
	if GameManager.session.money_actions().any(
			func(a: Dictionary) -> bool: return a["id"] in ["borrow", "pay_debt"]):
		fail_test("nothing to borrow with this score")
	_press("Arrange_cash_out")
	assert_string_contains((_one("Nothing") as Label).text, "no bank")


func test_loans_open_their_sheet_with_one_thing_to_do() -> void:
	_state.finances.credit_score = 300
	_state.debt = 5000
	_refresh()
	_press("Arrange_cash_out")
	assert_eq((_one("SheetTitle") as Label).text, "Loans and debt")
	assert_string_contains(_texts(_modal()), "Pay down debt")
	assert_false(_texts(_modal()).contains("Borrow money"), "nobody lends to me")


func test_a_long_sheet_stops_under_the_figures() -> void:
	_add_homes(12)
	_life.show_tab(3, false)
	await wait_process_frames(3)
	var page := _life.get_node("%MoneyPage") as MoneyPage
	page.scroll_vertical = 200
	_press("Row_homes")
	await wait_process_frames(5)
	var panel := _modal().get_node("%Panel") as Control
	var figures := page.get_node("%Figures") as Control
	assert_eq(page.scroll_vertical, 0, "the page goes to its top")
	assert_gte(panel.global_position.y, figures.get_global_rect().end.y, "both can be read")
	assert_lt(panel.global_position.y, figures.get_global_rect().end.y + 40.0, "and no lower")
	assert_almost_eq((_modal().get_node("%Dim") as ColorRect).color.a, EventModal.KIND_DIM, 0.01)
	_life.shop_picked.emit(CollectionSheets.PICK + "asset:prop:0")
	assert_eq((_modal().get_node("%Dim") as ColorRect).color, Palette.dim, "only on these sheets")


func test_it_stops_there_on_a_phone_with_bars_too() -> void:
	SafeArea.preview = {"top": 30, "bottom": 24}
	SafeArea.apply(_main)
	_add_homes(12)
	await wait_process_frames(3)
	_press("Row_homes")
	await wait_process_frames(5)
	var panel := _modal().get_node("%Panel") as Control
	var figures := _life.get_node("%MoneyPage").get_node("%Figures") as Control
	var gap := panel.global_position.y - figures.get_global_rect().end.y
	SafeArea.preview = {}
	SafeArea.current = SafeArea.NONE
	assert_between(gap, 0.0, 40.0)


func test_a_short_sheet_still_takes_part_of_the_screen() -> void:
	_press("Row_cars")
	await wait_process_frames(5)
	var panel := _modal().get_node("%Panel") as Control
	var screen := panel.get_viewport_rect().size.y
	assert_almost_eq(panel.size.y / screen, EventModal.KIND_LEAST_SHARE, 0.02)


func test_values_stand_on_the_side_the_line_leaves_free() -> void:
	var line := PriceLine.chart([300, 262, 304, 356, 262] as Array[int],
			[40, 41, 42, 43, 44] as Array[int], ["a", "b", "c", "d", "e"] as Array[String],
			Palette.ink, Palette.ink, 148)
	line.label_free_sides()
	add_child_autofree(line)
	line.size = Vector2(700, 260)
	var points: PackedVector2Array = line.call("_points")
	var below: Array[bool] = []
	for i in 5:
		below.append((line.call("_free_side", points, i) as Vector2).y > points[i].y)
	assert_eq(below, [false, true, true, false, true] as Array[bool])


func test_every_line_of_the_log_has_a_dot_but_the_news() -> void:
	_state.log_entry("One thing.")
	var log := LifeLog.new()
	add_child_autofree(log)
	log.show_log(_state)
	var lines := log.get_child(0).get_node("Lines")
	assert_gt(lines.get_child_count(), 0)
	for i in lines.get_child_count():
		var is_news := lines.get_child(i).find_children("*", "Label", true, false).any(
				func(l: Label) -> bool: return l.theme_type_variation == &"NewsText")
		assert_eq(lines.get_child(i).has_meta(&"no_dot"), is_news)


func _add_homes(count: int) -> void:
	for i in count:
		var home := Home.new()
		home.def_id = "studio"
		home.value = 90000
		home.last_value = 90000
		home.condition = 80
		_state.properties.append(home)
	_refresh()


func _refresh() -> void:
	_main.call("_refresh")
	_main.call("_next_step")
	_life.show_tab(3, false)


func _modal() -> EventModal:
	return _life.find_children("*", "EventModal", true, false)[0] as EventModal


func _one(node_name: String) -> Node:
	return _life.find_child(node_name, true, false)


func _press(node_name: String) -> void:
	(_one(node_name) as Button).pressed.emit()


func _texts(node: Node) -> String:
	var out := PackedStringArray()
	for label: Label in node.find_children("*", "Label", true, false):
		out.append(label.text)
	return "\n".join(out)
