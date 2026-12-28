class_name BottomSheet
extends Control
## A sheet over the lower part of a screen: a title, a list that scrolls when it's long, and room for a
## button below it. Tapping the dim area or Done closes it. For what LifeScreen's own popup can't be
## used for, before or outside a life.

signal closed

const LIST_SHARE := 0.68  # of the screen, at most

var list: VBoxContainer
## Below the list, always in sight.
var foot: VBoxContainer
var _scroll: ScrollContainer


## done: the text button beside the title, "" for none.
func _init(title: String, sub := "", done := "") -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Palette.dim
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(_on_dim_input)
	add_child(dim)
	var sheet := PanelContainer.new()
	sheet.name = "Sheet"
	sheet.theme_type_variation = &"Sheet"
	sheet.accessibility_name = title
	sheet.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	sheet.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(sheet)
	var box := UiKit.vbox(10)
	sheet.add_child(box)
	var notch := ColorRect.new()
	notch.color = Palette.line
	notch.custom_minimum_size = Vector2(70, 9)
	notch.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	notch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(notch)
	var top := UiKit.hbox(8)
	box.add_child(top)
	var words := CollectionSheets.sheet_title(title, sub)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(words)
	if not done.is_empty():
		var button := Button.new()
		button.name = "DoneButton"
		button.text = done
		button.theme_type_variation = &"TextButton"
		button.custom_minimum_size = Vector2.ONE * Palette.px(48)
		button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		button.pressed.connect(closed.emit)
		top.add_child(button)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER  # it would cover the prices
	box.add_child(_scroll)
	list = UiKit.vbox(0)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(list)
	foot = UiKit.vbox(8)
	box.add_child(foot)


func _ready() -> void:
	SafeArea.fill(get_node(^"Dim") as Control)
	SafeArea.extend_down(get_node(^"Sheet") as PanelContainer)
	Paper.cover_sheet(get_node(^"Sheet") as PanelContainer)
	list.minimum_size_changed.connect(_fit)
	get_viewport().size_changed.connect(_fit)
	_fit()


# As tall as the list, up to a share of the screen.
func _fit() -> void:
	foot.visible = foot.get_child_count() > 0
	_scroll.custom_minimum_size.y = minf(list.get_combined_minimum_size().y,
			get_viewport_rect().size.y * LIST_SHARE - foot.get_combined_minimum_size().y)


func _on_dim_input(event: InputEvent) -> void:
	var tap := event as InputEventMouseButton
	if tap != null and tap.pressed and tap.button_index == MOUSE_BUTTON_LEFT:
		closed.emit()
