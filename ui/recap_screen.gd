class_name RecapScreen
extends Control
## Full-screen birthday: a new stage of life begins, or several years went by while Age Up was
## held down. Sits over the Life page until its button is pressed.

signal closed

const MOMENT_TINTS: Array[String] = ["#F6E6CC", "#E4EEEA", "#F1E0E3"]
const MOMENT_TILTS: Array[float] = [-2.0, 1.5, -1.0]
const MAX_MOMENTS := 3
const MOMENT_LETTERS := 30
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
## "moments": [String], "note", "button"}. Drawn in the current skin.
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
	kicker.uppercase = true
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
	(section.get_child(0) as Label).uppercase = true
	var moments: Array = info["moments"]
	if moments.is_empty():
		section.add_child(UiKit.label(
				TextFormat.line("A quiet stretch. Nothing new in the log."), &"Caption", true))
	else:
		var row := UiKit.hbox(10)
		for i in mini(moments.size(), MAX_MOMENTS):
			row.add_child(_polaroid(String(moments[i]), i))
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


static func _polaroid(text: String, index: int) -> Control:
	var holder := Control.new()
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var photo := PanelContainer.new()
	photo.theme_type_variation = &"Polaroid"
	var column := UiKit.vbox(6)
	var picture := ColorRect.new()
	picture.color = Color(MOMENT_TINTS[index])
	picture.custom_minimum_size.y = Palette.px(50)
	column.add_child(picture)
	column.add_child(UiKit.label(_short(text), &"PolaroidText", true))
	photo.add_child(column)
	photo.rotation_degrees = MOMENT_TILTS[index]
	holder.add_child(photo)
	holder.resized.connect(func() -> void:
		photo.size = Vector2(holder.size.x, 0)
		holder.custom_minimum_size.y = photo.get_combined_minimum_size().y)
	photo.minimum_size_changed.connect(func() -> void:
		holder.custom_minimum_size.y = photo.get_combined_minimum_size().y)
	return holder


# The first few words: up to the first stop, cut at a space.
static func _short(text: String) -> String:
	var first := text
	for stop: String in [".", ",", "!", "?"]:
		first = first.get_slice(stop, 0)
	if first.length() <= MOMENT_LETTERS:
		return first
	var cut := first.left(MOMENT_LETTERS)
	return cut.left(cut.rfind(" ")) + "…"
