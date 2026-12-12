extends SceneTree
## Builds ui/theme.tres from ui/palette.gd and the fonts in assets/fonts.
## Run after changing the palette: godot --headless --path . -s tools/build_theme.gd

const OUT_PATH := "res://ui/theme.tres"
const HEADING_FONT := "res://assets/fonts/Nunito.ttf"
const BODY_FONT := "res://assets/fonts/NunitoSans.ttf"
## OpenType "wght" axis tag as an int.
const WGHT := 0x77676874

const FONT_SIZE := 30
const RADIUS := 26
const CARD_RADIUS := 30
const PILL_RADIUS := 999


func _init() -> void:
	var err := ResourceSaver.save(build(), OUT_PATH)
	if err != OK:
		push_error("build_theme: could not save %s (%s)" % [OUT_PATH, error_string(err)])
		quit(1)
		return
	print("build_theme: wrote ", OUT_PATH)
	quit()


static func build() -> Theme:
	var t := Theme.new()
	var body := _font(BODY_FONT, 400)
	var body_bold := _font(BODY_FONT, 700)
	var heading := _font(HEADING_FONT, 700)
	var display := _font(HEADING_FONT, 800)
	t.default_font = body
	t.default_font_size = FONT_SIZE

	_labels(t, body_bold, heading, display)
	_buttons(t, body_bold, heading)
	_panels(t)
	_bars(t)
	_inputs(t)
	_misc(t)
	return t


static func _labels(t: Theme, body_bold: Font, heading: Font, display: Font) -> void:
	t.set_color("font_color", "Label", Palette.INK)
	t.set_color("default_color", "RichTextLabel", Palette.INK)
	_label_variation(t, "Title", display, 56, Palette.INK)
	_label_variation(t, "Heading", heading, 40, Palette.INK)
	_label_variation(t, "Subheading", heading, 32, Palette.INK)
	_label_variation(t, "Caption", null, 24, Palette.MUTED)
	_label_variation(t, "SectionLabel", body_bold, 22, Palette.MUTED)
	_label_variation(t, "AgeLabel", heading, 26, Palette.PRIMARY)
	_label_variation(t, "LabelOnDark", null, FONT_SIZE, Palette.SURFACE)
	_label_variation(t, "HeadingOnDark", heading, 40, Palette.SURFACE)
	_label_variation(t, "CaptionOnDark", null, 24, Palette.DARK_MUTED)
	_label_variation(t, "Gold", heading, 32, Palette.GOLD)
	_label_variation(t, "StatLabel", body_bold, 22, Palette.INK)
	_label_variation(t, "Display", display, 128, Palette.SURFACE)
	_label_variation(t, "Kicker", body_bold, 22, Palette.PRIMARY_TINT)
	_label_variation(t, "TaglineOnSage", null, 30, Palette.PRIMARY_TINT)
	# Milestone / ribbon rows on the dark prestige screen: a label drawn as a card.
	_label_variation(t, "DarkRow", null, 24, Palette.SURFACE)
	t.set_stylebox("normal", "DarkRow", _box(Palette.DARK_SURFACE, 24, 28, 20))
	_label_variation(t, "DetailsOnDark", null, 28, Palette.SURFACE)
	# Date chat bubbles: their lines on white, with a squared corner at the bottom left.
	_label_variation(t, "BubbleThem", null, 30, Palette.INK)
	var them := _box(Palette.SURFACE, 32, 28, 20)
	them.corner_radius_bottom_left = 8
	t.set_stylebox("normal", "BubbleThem", them)
	_label_variation(t, "SummaryOnDark", null, 24, Palette.SURFACE)
	t.set_stylebox("normal", "SummaryOnDark", _box(Palette.DARK_SURFACE, 24, 28, 20))
	t.set_constant("line_spacing", "SummaryOnDark", 6)
	t.set_constant("line_spacing", "DetailsOnDark", 8)
	_label_variation(t, "AvatarLabel", display, 36, Palette.SURFACE)
	var age_gap := StyleBoxEmpty.new()
	age_gap.content_margin_top = 16
	age_gap.content_margin_left = 8
	t.set_stylebox("normal", "AgeLabel", age_gap)
	# Life log line: its own soft card.
	_label_variation(t, "FeedLine", null, 28, Palette.INK)
	t.set_stylebox("normal", "FeedLine", _box(Palette.SURFACE, 24, 28, 20))


static func _buttons(t: Theme, body_bold: Font, heading: Font) -> void:
	for type: String in ["Button", "OptionButton", "MenuButton"]:
		_button_styles(t, type, Palette.BUTTON, Palette.BUTTON_HOVER, Palette.TRACK, RADIUS)
		_button_colors(t, type, Palette.INK)
		t.set_font("font", type, body_bold)
	t.set_constant("h_separation", "Button", 16)

	_button_variation(t, "PrimaryButton", Palette.PRIMARY, Palette.PRIMARY_PRESSED,
			Palette.PRIMARY_PRESSED, Palette.SURFACE, RADIUS)
	t.set_font("font", "PrimaryButton", heading)
	_button_variation(t, "AgeUpButton", Palette.ACCENT, Palette.ACCENT_PRESSED,
			Palette.ACCENT_PRESSED, Palette.SURFACE, PILL_RADIUS)
	t.set_font("font", "AgeUpButton", heading)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var box := t.get_stylebox(state, "AgeUpButton") as StyleBoxFlat
		box.content_margin_left = 8
		box.content_margin_right = 8
		box.content_margin_top = 12
		box.content_margin_bottom = 12
	# Inline text action (e.g. "Attributes"): no fill, sage text.
	t.set_type_variation("TextButton", "Button")
	var bare := _box(Color.TRANSPARENT, 12, 4, 8)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		t.set_stylebox(state, "TextButton", bare)
	_button_colors(t, "TextButton", Palette.PRIMARY)
	_button_variation(t, "ChoiceButton", Palette.SURFACE_ALT, Palette.BUTTON,
			Palette.PRIMARY_TINT, Palette.INK, RADIUS)
	t.set_constant("align_to_largest_stylebox", "ChoiceButton", 1)
	# Hover sticks after a tap on touch screens, so it must stay visibly a card.
	_button_variation(t, "CardButton", Palette.SURFACE, Palette.BUTTON,
			Palette.PRIMARY_TINT, Palette.INK, RADIUS)
	t.set_constant("h_separation", "CardButton", 20)
	t.set_constant("h_separation", "ChoiceButton", 20)
	_button_variation(t, "DarkButton", Palette.DARK_SURFACE_ALT, Palette.DARK_SURFACE,
			Palette.DARK_SURFACE, Palette.SURFACE, RADIUS)
	_button_variation(t, "AccentButton", Palette.ACCENT, Palette.ACCENT_PRESSED,
			Palette.ACCENT_PRESSED, Palette.SURFACE, RADIUS)
	t.set_font("font", "AccentButton", heading)
	# Translucent button on the sage menu.
	var ghost := Color(Palette.SURFACE, 0.18)
	var ghost_hover := Color(Palette.SURFACE, 0.26)
	_button_variation(t, "GhostButton", ghost, ghost_hover, ghost_hover, Palette.SURFACE, RADIUS)
	# Skill tree nodes on the dark screen: available is sage, owned a deep green, locked dim.
	_button_variation(t, "NodeAvailable", Palette.PRIMARY, Palette.PRIMARY_PRESSED,
			Palette.PRIMARY_PRESSED, Palette.SURFACE, RADIUS)
	_button_variation(t, "NodeOwned", Palette.DARK_SURFACE_ALT, Palette.DARK_SURFACE_ALT,
			Palette.DARK_SURFACE_ALT, Palette.SURFACE, RADIUS)
	t.set_stylebox("disabled", "NodeOwned", _box(Color("#4E7A5E"), RADIUS, 28, 18))
	t.set_color("font_disabled_color", "NodeOwned", Palette.SURFACE)
	_button_variation(t, "NodeLocked", Palette.DARK_SURFACE, Palette.DARK_SURFACE,
			Palette.DARK_SURFACE, Palette.DARK_MUTED, RADIUS)
	t.set_stylebox("disabled", "NodeLocked", _box(Palette.DARK_SURFACE, RADIUS, 28, 18))
	t.set_color("font_disabled_color", "NodeLocked", Palette.DARK_MUTED)
	_minigame_buttons(t, heading)
	# Tabs on the dark screen.
	t.set_type_variation("DarkTabButton", "TabButton")
	t.set_stylebox("hover", "DarkTabButton", _box(Palette.DARK_SURFACE, RADIUS, 12, 14))
	t.set_stylebox("pressed", "DarkTabButton", _box(Palette.DARK_SURFACE_ALT, RADIUS, 12, 14))
	t.set_stylebox("hover_pressed", "DarkTabButton", _box(Palette.DARK_SURFACE_ALT, RADIUS, 12, 14))
	for key: String in ["font_color", "font_hover_color", "font_focus_color"]:
		t.set_color(key, "DarkTabButton", Palette.DARK_MUTED)
	t.set_color("font_pressed_color", "DarkTabButton", Palette.GOLD)
	t.set_color("font_hover_pressed_color", "DarkTabButton", Palette.GOLD)

	# Bottom tabs: no fill until selected, then a sage tint.
	t.set_type_variation("TabButton", "Button")
	var clear := _box(Color.TRANSPARENT, RADIUS, 12, 14)
	t.set_stylebox("normal", "TabButton", clear)
	t.set_stylebox("hover", "TabButton", _box(Palette.SURFACE_ALT, RADIUS, 12, 14))
	t.set_stylebox("pressed", "TabButton", _box(Palette.PRIMARY_TINT, RADIUS, 12, 14))
	t.set_stylebox("hover_pressed", "TabButton", _box(Palette.PRIMARY_TINT, RADIUS, 12, 14))
	t.set_stylebox("disabled", "TabButton", clear)
	t.set_color("font_color", "TabButton", Palette.MUTED)
	t.set_color("font_hover_color", "TabButton", Palette.INK)
	t.set_color("font_pressed_color", "TabButton", Palette.PRIMARY_PRESSED)
	t.set_color("font_hover_pressed_color", "TabButton", Palette.PRIMARY_PRESSED)
	t.set_color("font_focus_color", "TabButton", Palette.INK)
	t.set_font_size("font_size", "TabButton", 22)
	t.set_constant("h_separation", "TabButton", 6)
	t.set_color("icon_normal_color", "TabButton", Palette.MUTED)
	t.set_color("icon_hover_color", "TabButton", Palette.INK)
	t.set_color("icon_pressed_color", "TabButton", Palette.PRIMARY_PRESSED)
	t.set_color("icon_hover_pressed_color", "TabButton", Palette.PRIMARY_PRESSED)
	t.set_color("icon_focus_color", "TabButton", Palette.INK)

	t.set_icon("checked", "CheckButton", load("res://assets/icons/toggle_on.svg") as Texture2D)
	t.set_icon("unchecked", "CheckButton", load("res://assets/icons/toggle_off.svg") as Texture2D)
	t.set_icon("checked_disabled", "CheckButton", load("res://assets/icons/toggle_on.svg") as Texture2D)
	t.set_icon("unchecked_disabled", "CheckButton",
			load("res://assets/icons/toggle_off.svg") as Texture2D)
	for type: String in ["CheckBox", "CheckButton"]:
		_button_colors(t, type, Palette.INK)
		var empty := StyleBoxEmpty.new()
		for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			t.set_stylebox(state, type, empty)


static func _panels(t: Theme) -> void:
	t.set_stylebox("panel", "PanelContainer", _box(Palette.SURFACE, CARD_RADIUS, 28, 24))
	t.set_stylebox("panel", "Panel", _box(Palette.BG, 0, 0, 0))
	_panel_variation(t, "Screen", _box(Palette.BG, 0, 0, 0))
	_panel_variation(t, "DarkScreen", _box(Palette.DARK_BG, 0, 40, 40))
	_panel_variation(t, "MenuScreen", _box(Palette.PRIMARY, 0, 48, 48))
	_panel_variation(t, "PageScreen", _box(Palette.BG, 0, 40, 40))
	_panel_variation(t, "DarkFill", _box(Palette.DARK_BG, 0, 0, 0))
	_panel_variation(t, "HeaderBar", _box(Palette.SURFACE, 0, 32, 24))
	_panel_variation(t, "DarkCard", _box(Palette.DARK_SURFACE, CARD_RADIUS, 28, 24))
	_panel_variation(t, "TintCard", _box(Palette.PRIMARY_TINT, CARD_RADIUS, 28, 24))
	_panel_variation(t, "Pill", _box(Palette.PRIMARY_TINT, PILL_RADIUS, 20, 8))
	_panel_variation(t, "NavBar", _box(Palette.SURFACE, 0, 12, 12))
	_panel_variation(t, "Avatar", _box(Palette.PRIMARY, 28, 0, 0))
	_panel_variation(t, "Badge", _box(Palette.PRIMARY_TINT, PILL_RADIUS, 0, 0))
	_panel_variation(t, "BadgeMuted", _box(Palette.TRACK, PILL_RADIUS, 0, 0))
	var sheet := _box(Palette.SURFACE, 0, 40, 32)
	sheet.corner_radius_top_left = 44
	sheet.corner_radius_top_right = 44
	_panel_variation(t, "Sheet", sheet)
	var toast := _box(Palette.DARK_BG, PILL_RADIUS, 32, 18)
	toast.bg_color.a = 0.94
	_panel_variation(t, "Toast", toast)


static func _bars(t: Theme) -> void:
	t.set_stylebox("background", "ProgressBar", _box(Palette.TRACK, 8, 0, 0))
	t.set_stylebox("fill", "ProgressBar", _box(Palette.ATTRIBUTE, 8, 0, 0))
	t.set_color("font_color", "ProgressBar", Palette.INK)
	for key: String in Palette.STAT_COLORS:
		var name := "StatBar_" + key
		t.set_type_variation(name, "ProgressBar")
		t.set_stylebox("fill", name, _box(Palette.STAT_COLORS[key] as Color, 8, 0, 0))
	t.set_type_variation("StatBar_high", "ProgressBar")
	t.set_stylebox("fill", "StatBar_high", _box(Palette.ATTRIBUTE_HIGH, 8, 0, 0))


static func _inputs(t: Theme) -> void:
	for type: String in ["LineEdit", "TextEdit", "SpinBox"]:
		t.set_stylebox("normal", type, _box(Palette.SURFACE, 22, 24, 18))
		t.set_stylebox("read_only", type, _box(Palette.SURFACE_ALT, 22, 24, 18))
		t.set_stylebox("focus", type, _focus(22))
		t.set_color("font_color", type, Palette.INK)
		t.set_color("font_placeholder_color", type, Palette.MUTED)
		t.set_color("caret_color", type, Palette.PRIMARY)
		t.set_color("selection_color", type, Palette.PRIMARY_TINT)


static func _misc(t: Theme) -> void:
	var grabber := _box(Color(Palette.MUTED, 0.35), 6, 0, 0)
	for type: String in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", type, _box(Color.TRANSPARENT, 6, 6, 6))
		t.set_stylebox("grabber", type, grabber)
		t.set_stylebox("grabber_highlight", type, grabber)
		t.set_stylebox("grabber_pressed", type, grabber)
	var line := StyleBoxLine.new()
	line.color = Palette.TRACK
	line.thickness = 2
	t.set_stylebox("separator", "HSeparator", line)
	t.set_constant("separation", "HSeparator", 16)
	for type: String in ["PopupMenu", "PopupPanel", "AcceptDialog", "TooltipPanel"]:
		t.set_stylebox("panel", type, _box(Palette.SURFACE, CARD_RADIUS, 24, 20))
	t.set_color("font_color", "PopupMenu", Palette.INK)
	t.set_color("font_hover_color", "PopupMenu", Palette.INK)
	t.set_stylebox("hover", "PopupMenu", _box(Palette.PRIMARY_TINT, 16, 12, 8))
	t.set_color("font_color", "TooltipLabel", Palette.INK)


# Quiz answers, the date's picked line, escape tiles and heist options. Disabled states keep
# their colour because these buttons lock once the round is decided.
static func _minigame_buttons(t: Theme, heading: Font) -> void:
	var looks := {
		"AnswerRight": [Palette.SUCCESS_TINT, Palette.INK],
		"AnswerWrong": [Palette.DANGER_TINT, Palette.INK],
		"BubbleMe": [Palette.PRIMARY, Palette.SURFACE],
		"TileFloor": [Palette.DARK_SURFACE_ALT, Palette.SURFACE],
		"TileWall": [Color("#2E2925"), Palette.DARK_MUTED],
		"TileSeen": [Color("#7A4A3C"), Palette.SURFACE],
		"TilePreview": [Color("#6E5F43"), Palette.SURFACE],
		"TileExit": [Palette.PRIMARY, Palette.SURFACE],
		"TileYou": [Color("#A9C9B8"), Palette.INK],
		"TileGuard": [Palette.DANGER, Palette.SURFACE],
	}
	for name: String in looks:
		var bg: Color = looks[name][0]
		var fg: Color = looks[name][1]
		var radius := 14 if name.begins_with("Tile") else RADIUS
		_button_variation(t, name, bg, bg.lightened(0.06), bg.darkened(0.06), fg, radius)
		var flat := _box(bg, radius, 28, 18)
		if name.begins_with("Tile"):
			flat = _box(bg, radius, 4, 4)
			for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
				var box := t.get_stylebox(state, name) as StyleBoxFlat
				box.set_content_margin_all(4)
		t.set_stylebox("disabled", name, flat)
		t.set_color("font_disabled_color", name, fg)
		if name.begins_with("Tile"):
			t.set_font("font", name, heading)
	var me := t.get_stylebox("disabled", "BubbleMe") as StyleBoxFlat
	me.corner_radius_bottom_right = 8
	# Heist options: dark until picked, then sage.
	_button_variation(t, "OptionDark", Palette.DARK_SURFACE, Palette.DARK_SURFACE_ALT,
			Palette.PRIMARY, Palette.SURFACE, RADIUS)


static func _font(path: String, weight: int) -> FontVariation:
	var f := FontVariation.new()
	f.base_font = load(path) as FontFile
	f.variation_opentype = {WGHT: weight}
	return f


static func _box(color: Color, radius: int, pad_x: int, pad_y: int) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = color
	b.set_corner_radius_all(radius)
	b.content_margin_left = pad_x
	b.content_margin_right = pad_x
	b.content_margin_top = pad_y
	b.content_margin_bottom = pad_y
	b.anti_aliasing = true
	return b


# Keyboard/controller focus ring: the one place a border is drawn.
static func _focus(radius: int) -> StyleBoxFlat:
	var b := _box(Color.TRANSPARENT, radius, 0, 0)
	b.draw_center = false
	b.set_border_width_all(3)
	b.border_color = Palette.PRIMARY
	b.set_expand_margin_all(3)
	return b


static func _button_styles(
		t: Theme, type: String, normal: Color, hover: Color, pressed: Color, radius: int
) -> void:
	t.set_stylebox("normal", type, _box(normal, radius, 28, 18))
	t.set_stylebox("hover", type, _box(hover, radius, 28, 18))
	t.set_stylebox("pressed", type, _box(pressed, radius, 28, 18))
	t.set_stylebox("hover_pressed", type, _box(pressed, radius, 28, 18))
	var disabled := _box(normal, radius, 28, 18)
	disabled.bg_color.a = 0.5
	t.set_stylebox("disabled", type, disabled)
	t.set_stylebox("focus", type, _focus(radius))


static func _button_colors(t: Theme, type: String, color: Color) -> void:
	for key: String in ["font_color", "font_hover_color", "font_pressed_color",
			"font_hover_pressed_color", "font_focus_color"]:
		t.set_color(key, type, color)
	t.set_color("font_disabled_color", type, Color(color, 0.5))
	t.set_color("icon_normal_color", type, color)
	t.set_color("icon_hover_color", type, color)
	t.set_color("icon_pressed_color", type, color)
	t.set_color("icon_focus_color", type, color)


static func _button_variation(
		t: Theme, name: String, normal: Color, hover: Color, pressed: Color,
		text: Color, radius: int
) -> void:
	t.set_type_variation(name, "Button")
	_button_styles(t, name, normal, hover, pressed, radius)
	_button_colors(t, name, text)


static func _label_variation(
		t: Theme, name: String, font: Font, size: int, color: Color
) -> void:
	t.set_type_variation(name, "Label")
	if font != null:
		t.set_font("font", name, font)
	t.set_font_size("font_size", name, size)
	t.set_color("font_color", name, color)


static func _panel_variation(t: Theme, name: String, box: StyleBoxFlat) -> void:
	t.set_type_variation(name, "PanelContainer")
	t.set_stylebox("panel", name, box)
