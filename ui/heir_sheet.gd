class_name HeirSheet
extends Control
## Bottom sheet over the obituary: every child I could play on as. Tapping the dim area closes it.

signal heir_chosen(person_id: int)
signal closed

const LIST_SHARE := 0.6  # of the screen, at most

var _list: VBoxContainer
var _scroll: ScrollContainer


## heirs: from Succession.heirs().
func _init(heirs: Array[Dictionary]) -> void:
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
	sheet.accessibility_name = TextFormat.line("Who do I play on as?")
	sheet.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	sheet.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(sheet)
	var box := UiKit.vbox(12)
	sheet.add_child(box)
	var notch := ColorRect.new()
	notch.color = Palette.line
	notch.custom_minimum_size = Vector2(70, 9)
	notch.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	notch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(notch)
	box.add_child(CollectionSheets.sheet_title(TextFormat.line("Who do I play on as?"),
			TextFormat.line("All %d can take over. I get to be one of them") % heirs.size()))
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(_scroll)
	_list = UiKit.vbox(0)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_list)
	for heir in heirs:
		var button := Button.new()
		button.name = "Heir_%d" % int(heir["id"])
		var title := TextFormat.line("%s, %d") % [heir["name"], heir["age"]]
		var sub := Obituary.inherits_text(heir)
		button.accessibility_name = "%s, %s" % [title, sub]
		UiKit.list_row(button, Portrait.rect(heir["person"] as LifeCharacter, 44), title, sub,
				Icons.line_rect("chevron", 18, Palette.accent_text), 60)
		button.pressed.connect(heir_chosen.emit.bind(int(heir["id"])))
		_list.add_child(button)


func _ready() -> void:
	SafeArea.fill(get_node(^"Dim") as Control)
	SafeArea.extend_down(get_node(^"Sheet") as PanelContainer)
	Paper.cover_sheet(get_node(^"Sheet") as PanelContainer)
	_list.minimum_size_changed.connect(_fit)
	get_viewport().size_changed.connect(_fit)
	_fit()


# As tall as the list, up to a share of the screen.
func _fit() -> void:
	_scroll.custom_minimum_size.y = minf(_list.get_combined_minimum_size().y,
			get_viewport_rect().size.y * LIST_SHARE)


func _on_dim_input(event: InputEvent) -> void:
	var tap := event as InputEventMouseButton
	if tap != null and tap.pressed and tap.button_index == MOUSE_BUTTON_LEFT:
		closed.emit()
