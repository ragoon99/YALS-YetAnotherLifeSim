class_name PersonStats
extends RefCounted
## Someone's health, happiness, smarts and looks beside their name: two by two, each an icon with
## the number over a thin bar.

const ICON := 18
const BAR_WIDTH := 36
## With larger text there is less room beside the name.
const ICON_LARGE_TEXT := 17
const BAR_WIDTH_LARGE_TEXT := 27
const BAR_HEIGHT := 4
## The smallest a name gets (design px) before a long word in it breaks.
const MIN_NAME := 14


## The block for the right end of a header row.
static func block(person: LifeCharacter) -> GridContainer:
	var large := Settings.text_size > 0
	var grid := GridContainer.new()
	grid.name = "PersonStats"
	grid.columns = 2
	grid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.add_theme_constant_override("h_separation", Palette.px(8 if large else 10))
	grid.add_theme_constant_override("v_separation", Palette.px(5))
	var spoken := PackedStringArray()
	for key: String in LifeScreen.STAT_ICONS:
		var value := person.get_stat(key)
		spoken.append("%s %d" % [TextFormat.line(key.capitalize()), value])
		var cell := UiKit.hbox(4)
		cell.add_child(Icons.art_rect(String(LifeScreen.STAT_ICONS[key]),
				ICON_LARGE_TEXT if large else ICON))
		var column := UiKit.vbox(1)
		column.custom_minimum_size.x = Palette.px(BAR_WIDTH_LARGE_TEXT if large else BAR_WIDTH)
		var number := UiKit.label(str(value), &"StatNumber")
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		column.add_child(number)
		column.add_child(UiKit.bar(value, StringName("StatBar_" + key), BAR_HEIGHT))
		cell.add_child(column)
		grid.add_child(cell)
	grid.accessibility_name = ", ".join(spoken)
	return grid


## Keeps the longest word of a wrapped name on one line by making the name smaller when needed.
static func fit_name(label: Label) -> void:
	label.resized.connect(_fit.bind(label))


static func _fit(label: Label) -> void:
	var font := label.get_theme_font("font")
	var before := label.get_theme_font_size("font_size")
	label.remove_theme_font_size_override("font_size")  # the first layout may have been narrower
	var full := label.get_theme_font_size("font_size")
	var size := full
	for word in label.text.split(" "):
		var width := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, full).x
		if width > label.size.x and width > 0.0:
			size = mini(size, floori(full * label.size.x / width))
	size = maxi(size, Palette.px(MIN_NAME))
	if size != full:
		label.add_theme_font_size_override("font_size", size)
	if size != before:
		label.update_minimum_size()
