class_name StoryCard
extends PanelContainer
## This year's company news, one story at a time. A swipe turns to the next like the event card:
## the card stays and only its words move and fade. A tap opens the company.

signal picked(company_id: String)

const HEIGHT := 102
const ICON := 48
const PICTURE_WIDTH := 52
const DRAG_START := 12
const TURN_DRAG := 48

var _stories: Array[Dictionary] = []
var _pages: Array[Control] = []
var _button: Button
var _at := 0
var _shift := 0.0
var _press := Vector2.INF
var _dragging := false
var _tween: Tween


## stories: from Stocks.news().
func _init(stories: Array[Dictionary]) -> void:
	name = "StoryCard"
	theme_type_variation = &"StoryCard"
	clip_contents = true
	custom_minimum_size.y = Palette.px(HEIGHT)
	_stories = stories
	# All pages lie on top of each other, so the card is as tall as its longest story.
	for i in stories.size():
		var page := _page(stories[i], i, stories.size())
		page.modulate.a = 1.0 if i == 0 else 0.0
		_pages.append(page)
		add_child(page)
	_button = Button.new()
	_button.name = "Open"
	_button.theme_type_variation = &"StoryButton"
	_button.mouse_filter = Control.MOUSE_FILTER_PASS
	_button.pressed.connect(func() -> void: picked.emit(_stories[_at]["id"]))
	_button.gui_input.connect(_on_button_input)
	add_child(_button)
	_describe()


func story_index() -> int:
	return _at


# The movement isn't taken from the sheet: a sideways one makes it stop following by itself.
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var tap := event as InputEventMouseButton
	if tap != null and tap.button_index == MOUSE_BUTTON_LEFT:
		if tap.pressed:
			_press = tap.position if get_global_rect().has_point(tap.position) else Vector2.INF
			_dragging = false
		elif _dragging:
			_dragging = false
			_let_go(tap.position.x - _press.x)
		return
	var motion := event as InputEventMouseMotion
	if motion == null or _press == Vector2.INF:
		return
	var moved := motion.position - _press
	if not _dragging:
		var start := float(Palette.px(DRAG_START))
		if absf(moved.y) > start and absf(moved.y) >= absf(moved.x):
			_press = Vector2.INF  # scrolling
			return
		if absf(moved.x) <= start:
			return
		_dragging = true
		if _tween != null:
			_tween.kill()
		_button.disabled = true  # drops the press, so it isn't a tap
		_button.disabled = false
	# At either end the words barely give.
	var give := 1.0 if _can_turn(-signi(roundi(moved.x))) else 0.15
	_move(clampf(moved.x * give / Palette.px(TURN_DRAG * 2), -1.0, 1.0))


# Left and right arrows turn the page too.
func _on_button_input(event: InputEvent) -> void:
	for turn: Array in [["ui_right", 1], ["ui_left", -1]]:
		if event.is_action_pressed(turn[0]) and _can_turn(turn[1]):
			_button.accept_event()
			_turn(turn[1])


func _can_turn(by: int) -> bool:
	return _at + by >= 0 and _at + by < _stories.size()


func _let_go(distance: float) -> void:
	var by := -1 if distance > 0.0 else 1
	if absf(distance) >= Palette.px(TURN_DRAG) and _can_turn(by):
		_turn(by)
	elif Settings.reduce_motion:
		_move(0.0)
	else:
		_tween = create_tween()
		_tween.tween_method(_move, _shift, 0.0, EventCard.LEAVE_SECONDS)


func _turn(by: int) -> void:
	if _tween != null:
		_tween.kill()
	if Settings.reduce_motion:
		_show(_at + by)
		_move(0.0)
		return
	_tween = create_tween()
	_tween.tween_method(_move, _shift, float(-by), EventCard.LEAVE_SECONDS * (1.0 - absf(_shift)))
	_tween.tween_callback(func() -> void:
		_show(_at + by)
		_move(by))
	_tween.tween_method(_move, float(by), 0.0, EventCard.ENTER_SECONDS) \
			.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)


func _show(index: int) -> void:
	_pages[_at].modulate.a = 0.0
	_at = index
	_describe()


# shift: -1 (gone to the left) to 1 (gone to the right).
func _move(shift: float) -> void:
	_shift = shift
	var page := _pages[_at]
	page.offset_transform_enabled = shift != 0.0
	page.offset_transform_position = Vector2(shift * Palette.px(EventCard.SLIDE), 0)
	page.modulate.a = 1.0 - absf(shift)


func _describe() -> void:
	if _stories.is_empty():
		return
	var story := _stories[_at]
	_button.accessibility_name = "%s. %s" % [story["name"], story["text"]]


static func _page(story: Dictionary, index: int, total: int) -> Control:
	var row := UiKit.hbox(10)
	var picture := UiKit.vbox(2)
	picture.custom_minimum_size.x = Palette.px(PICTURE_WIDTH)
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	picture.add_child(Icons.company(story["id"], story["mood"], ICON))
	var change := MarketSheet.percent(int(story["percent"]))
	change.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	picture.add_child(change)
	row.add_child(picture)
	var words := UiKit.vbox(2)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var top := UiKit.hbox(8)
	var who := HFlowContainer.new()
	who.add_theme_constant_override("h_separation", Palette.px(8))
	who.add_theme_constant_override("v_separation", 0)
	who.mouse_filter = Control.MOUSE_FILTER_IGNORE
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.add_child(UiKit.label(story["name"], &"CardPerson"))
	who.add_child(UiKit.label(MarketSheet.i_own(int(story["shares"])), &"Caption"))
	top.add_child(who)
	if total > 1:
		top.add_child(UiKit.label(TextFormat.line("News %d of %d") % [index + 1, total],
				&"CardCount"))
	words.add_child(top)
	words.add_child(UiKit.label(story["text"], &"StoryText", true))
	row.add_child(words)
	return row
