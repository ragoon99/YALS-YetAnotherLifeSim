class_name RecapScreen
extends Control
## Full-screen birthday: a new stage of life begins, or several years went by while Age Up was
## held down. Sits over the Life page until its button is pressed.

signal closed

const MAX_MOMENTS := 3
const FADE_SECONDS := 0.3
const GROW_SECONDS := 0.6

var _number: Label
var _button: Button


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	SystemBars.use_dark_icons(false)  # over the accent colour
	if Settings.reduce_motion:
		return
	modulate.a = 0.0
	_number.resized.connect(func() -> void: _number.pivot_offset = _number.size / 2.0)
	var tween := create_tween().set_parallel()
	tween.tween_property(self, "modulate:a", 1.0, FADE_SECONDS)
	tween.tween_property(_number, "scale", Vector2.ONE, GROW_SECONDS).from(Vector2.ONE * 0.6) \
			.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


func _exit_tree() -> void:
	SystemBars.use_dark_icons(not Palette.dark)


## info: {"kicker", "age", "stage": "" when it's the same as before, "title", "chips",
## "moments": photos (see MomentPhoto), "note", "button"}. Drawn in the current skin.
func show_recap(info: Dictionary) -> void:
	var fill := ColorRect.new()
	fill.color = Palette.primary
	fill.set_anchors_preset(Control.PRESET_FULL_RECT)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fill)
	SafeArea.fill(fill)
	var column := UiKit.vbox(18)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(column)
	column.add_child(_head(info))
	var side := MarginContainer.new()
	side.add_theme_constant_override("margin_left", Palette.px(16))
	side.add_theme_constant_override("margin_right", Palette.px(16))
	side.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(_page(info))
	column.add_child(side)


## The button that goes on with life.
func go_button() -> Button:
	return _button


func _head(info: Dictionary) -> MarginContainer:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_top", Palette.px(24))
	margin.add_theme_constant_override("margin_left", Palette.px(24))
	margin.add_theme_constant_override("margin_right", Palette.px(24))
	var head := UiKit.vbox(0)
	var kicker := UiKit.label(info["kicker"], &"OnAccentCaps", true)
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_child(kicker)
	_number = UiKit.label(str(info["age"]), &"RecapAge")
	_number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_child(_number)
	if not String(info["stage"]).is_empty():
		var pill := PanelContainer.new()
		pill.theme_type_variation = &"WhitePill"
		pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		pill.add_child(UiKit.label(TextFormat.line("Now: %s") % info["stage"], &"RecapStage"))
		head.add_child(pill)
	margin.add_child(head)
	return margin


func _page(info: Dictionary) -> PanelContainer:
	var page := PanelContainer.new()
	page.theme_type_variation = &"RecapPage"
	SafeArea.extend_down(page)
	var column := UiKit.vbox(14)
	page.add_child(column)
	column.add_child(UiKit.label(info["title"], &"RecapTitle", true))
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", Palette.px(8))
	flow.add_theme_constant_override("v_separation", Palette.px(8))
	var chips: Array[Dictionary] = info["chips"]
	UiKit.chips(flow, chips)
	column.add_child(flow)
	var section := UiKit.vbox(8)
	section.add_child(UiKit.label(TextFormat.line("From your life log"), &"CapsMuted"))
	var moments: Array[Control] = info["moments"]
	if moments.is_empty():
		section.add_child(UiKit.label(
				TextFormat.line("A quiet stretch. Nothing new in the log."), &"Caption", true))
	else:
		var row := UiKit.hbox(10)
		for photo in moments:
			row.add_child(photo)
		for i in MAX_MOMENTS - moments.size():  # so one photo isn't three times as wide
			var space_beside := Control.new()
			space_beside.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(space_beside)
		section.add_child(row)
	column.add_child(section)
	if not String(info["note"]).is_empty():
		column.add_child(UiKit.label(info["note"], &"Caption", true))
	var space := Control.new()
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(space)
	_button = Button.new()
	_button.theme_type_variation = &"PrimaryButton"
	_button.text = info["button"]
	_button.custom_minimum_size.y = Palette.px(54)
	_button.pressed.connect(closed.emit)
	column.add_child(_button)
	return page
