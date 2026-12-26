extends GutTest
## Someone's stats beside their name: the numbers and bars, what a screen reader says, and that a
## long name gets smaller instead of breaking.


func after_each() -> void:
	Settings.text_size = 0


func _person() -> LifeCharacter:
	var person := LifeCharacter.new()
	for key: String in LifeScreen.STAT_ICONS:
		person.set_stat(key, 20 * (LifeScreen.STAT_ICONS.keys().find(key) + 1))
	return person


func test_shows_every_stat_as_a_number_and_a_bar() -> void:
	var block: GridContainer = autofree(PersonStats.block(_person()))
	var numbers := block.find_children("*", "Label", true, false).map(
			func(l: Node) -> String: return (l as Label).text)
	assert_eq(numbers, ["20", "40", "60", "80"])
	var bars := block.find_children("*", "ProgressBar", true, false).map(
			func(b: Node) -> float: return (b as ProgressBar).value)
	assert_eq(bars, [20.0, 40.0, 60.0, 80.0])
	assert_eq(block.accessibility_name, "Health 20, Happiness 40, Smarts 60, Looks 80")


func test_is_narrower_with_larger_text() -> void:
	var normal: GridContainer = add_child_autofree(PersonStats.block(_person()))
	Settings.text_size = 2
	var large: GridContainer = add_child_autofree(PersonStats.block(_person()))
	assert_lt(large.get_combined_minimum_size().x, normal.get_combined_minimum_size().x)


func test_a_long_name_shrinks_and_grows_back() -> void:
	var label := UiKit.label("Alessandra Montgomery", &"StatValue", true)
	add_child_autofree(label)
	PersonStats.fit_name(label)
	label.size.x = 1000
	var full := label.get_theme_font_size("font_size")
	var word := label.get_theme_font("font").get_string_size(
			"Montgomery", HORIZONTAL_ALIGNMENT_LEFT, -1, full).x
	label.size.x = word * 0.85
	assert_lt(label.get_theme_font_size("font_size"), full)
	label.size.x = 1000
	assert_eq(label.get_theme_font_size("font_size"), full)
	label.size.x = 1
	assert_gte(label.get_theme_font_size("font_size"), mini(full, Palette.px(PersonStats.MIN_NAME)))
