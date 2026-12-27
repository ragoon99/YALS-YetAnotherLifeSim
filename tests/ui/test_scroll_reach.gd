extends GutTest
## A list scrolls from the empty edge of its page and from the buttons in it (see ScrollReach).

var _page: PanelContainer
var _scroll: ScrollContainer
var _button: Button


func before_each() -> void:
	Input.emulate_touch_from_mouse = true  # tells the lists that there is a touchscreen
	ScrollReach.watch(get_tree())
	_page = PanelContainer.new()
	var padding := StyleBoxEmpty.new()
	padding.set_content_margin_all(20)
	_page.add_theme_stylebox_override("panel", padding)
	_page.size = Vector2(400, 300)
	var box := VBoxContainer.new()
	_page.add_child(box)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(list)
	_button = Button.new()
	_button.custom_minimum_size.y = 900
	list.add_child(_button)
	list.add_child(LineEdit.new())
	add_child_autofree(_page)
	await wait_process_frames(2)


func after_each() -> void:
	Input.emulate_touch_from_mouse = false


func test_the_list_covers_the_edges_and_its_content_stays() -> void:
	assert_eq(_scroll.get_global_rect().position.x, _page.global_position.x)
	assert_eq(_scroll.size.x, _page.size.x)
	assert_eq(_button.global_position.x, _page.global_position.x + 20.0)
	assert_eq(_button.size.x, _page.size.x - 40.0)


func test_a_button_passes_the_drag_on_and_a_text_field_keeps_it() -> void:
	assert_eq(_button.mouse_filter, Control.MOUSE_FILTER_PASS)
	assert_eq((_scroll.get_child(0).get_child(1) as Control).mouse_filter, Control.MOUSE_FILTER_STOP)


func test_leaving_and_coming_back_stretches_it_once() -> void:
	remove_child(_page)
	add_child(_page)
	await wait_process_frames(2)
	assert_eq(_scroll.size.x, _page.size.x)
	assert_eq(_button.size.x, _page.size.x - 40.0)


func test_two_lists_in_a_box_both_reach_the_edge() -> void:
	var second := ScrollContainer.new()
	second.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	second.add_child(Label.new())
	_scroll.get_parent().add_child(second)
	await wait_process_frames(2)
	assert_eq(_scroll.size.x, _page.size.x)
	assert_eq(second.size.x, _page.size.x)


func test_content_that_just_fits_doesnt_widen_the_page() -> void:
	_button.custom_minimum_size.x = 350
	await wait_process_frames(3)
	assert_eq(_page.get_combined_minimum_size().x, 390.0, "the padding counts once")
	assert_eq(_button.global_position.x, _page.global_position.x + 20.0)
	assert_eq(_scroll.size.x, 400.0)


func test_content_that_is_too_wide_still_widens_the_page() -> void:
	_button.custom_minimum_size.x = 420
	await wait_process_frames(3)
	assert_eq(_page.get_combined_minimum_size().x, 460.0)
	assert_eq(_scroll.get_h_scroll_bar().max_value, _scroll.get_h_scroll_bar().page, "never sideways")


func test_a_width_that_is_fitted_to_the_page_doesnt_get_stuck() -> void:
	await wait_process_frames(3)
	var room := _page.get_viewport_rect().size.x
	UiKit.fit_width([_button] as Array[Control], _page, ceili(room / Palette.SCALE) + 50)
	assert_almost_eq(_page.get_combined_minimum_size().x, room, 1.0)
	await wait_process_frames(3)
	assert_almost_eq(_page.get_combined_minimum_size().x, room, 1.0)


func test_a_finger_on_the_edge_scrolls() -> void:
	await _drag(Vector2(4, 200), Vector2(0, -12), 8)
	assert_gt(_scroll.scroll_vertical, 40)


func test_a_finger_on_a_button_scrolls_without_pressing_it() -> void:
	watch_signals(_button)
	await _drag(Vector2(200, 200), Vector2(0, -12), 8)
	assert_gt(_scroll.scroll_vertical, 40)
	assert_signal_not_emitted(_button, "pressed")


func test_a_shaky_tap_still_presses(shake: Vector2 = use_parameters(
		[Vector2.ZERO, Vector2(0, -4), Vector2(4, 0), Vector2(-2, 3)])) -> void:
	watch_signals(_button)
	await _drag(Vector2(200, 200), shake, 3)
	assert_signal_emit_count(_button, "pressed", 1)
	assert_eq(_scroll.scroll_vertical, 0)


# A finger goes down, moves a few steps and lets go.
func _drag(from: Vector2, step: Vector2, steps: int) -> void:
	var at := from
	_touch(at, true)
	await wait_process_frames(1)
	for i in steps:
		if step == Vector2.ZERO:
			break
		at += step
		var motion := InputEventScreenDrag.new()
		motion.position = get_viewport().get_screen_transform() * at
		motion.relative = get_viewport().get_screen_transform().basis_xform(step)
		Input.parse_input_event(motion)
		Input.flush_buffered_events()
		await wait_process_frames(1)
	_touch(at, false)
	await wait_process_frames(1)


func _touch(at: Vector2, down: bool) -> void:
	var touch := InputEventScreenTouch.new()
	touch.position = get_viewport().get_screen_transform() * at
	touch.pressed = down
	Input.parse_input_event(touch)
	Input.flush_buffered_events()
