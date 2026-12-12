extends SceneTree
## Builds ui/theme.tres from ui/palette.gd and the fonts in assets/fonts.
## Run after changing the palette: godot --headless --path . -s tools/build_theme.gd
## Sizes are the design's CSS px (390 px wide phone) scaled to the 720 px viewport by px().

const OUT_PATH := "res://ui/theme.tres"
const HEADING_FONT := "res://assets/fonts/Nunito.ttf"
const BODY_FONT := "res://assets/fonts/NunitoSans.ttf"
## OpenType "wght" axis tag as an int.
const WGHT := 0x77676874
const PILL := 999
const STATES: Array[String] = ["normal", "hover", "pressed", "hover_pressed", "disabled"]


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
	var f := {
		"body": _font(BODY_FONT, 400),
		"semi": _font(BODY_FONT, 600),
		"bold": _font(BODY_FONT, 700),
		"heading": _font(HEADING_FONT, 700),
		"display": _font(HEADING_FONT, 800),
		"over": _font(BODY_FONT, 700, 2),
		"kicker": _font(BODY_FONT, 600, 3),
	}
	t.default_font = f["body"]
	t.default_font_size = Palette.px(14)
	_labels(t, f)
	_buttons(t, f)
	_panels(t)
	_bars(t)
	_inputs(t)
	_misc(t)
	return t


static func _labels(t: Theme, f: Dictionary) -> void:
	t.set_color("font_color", "Label", Palette.INK)
	t.set_color("default_color", "RichTextLabel", Palette.INK)
	var specs := [
		# name, font, design px, colour
		["Display", "display", 96, Palette.SURFACE],
		["BigNumber", "heading", 36, Palette.INK],
		["Title", "heading", 26, Palette.INK],
		["Heading", "heading", 22, Palette.INK],
		["HeadingOnDark", "heading", 22, Palette.SURFACE],
		["Subheading", "heading", 20, Palette.INK],
		["SubheadingOnDark", "heading", 20, Palette.SURFACE],
		["Money", "heading", 18, Palette.INK],
		["MoneyOnDark", "heading", 18, Palette.SURFACE],
		["Gold", "heading", 20, Palette.GOLD],
		["AgeLabel", "heading", 14, Palette.PRIMARY],
		["AvatarLabel", "heading", 20, Palette.SURFACE],
		["TileLabel", "heading", 14, Palette.DARK_SURFACE_ALT],
		["Question", "heading", 24, Palette.INK],
		["Kicker", "kicker", 13, Palette.SAGE_LIGHT],
		["TaglineOnSage", "body", 16, Palette.SAGE_PALE],
		["Body", "body", 14, Palette.INK],
		["BodyOnDark", "body", 15, Palette.TRACK],
		["SheetText", "body", 15, Palette.DARK_SURFACE_ALT],
		["RowTitle", "semi", 15, Palette.INK],
		["RowTitleOnDark", "bold", 14, Palette.SURFACE],
		["Strong", "bold", 14, Palette.INK],
		["StatLabel", "semi", 12, Palette.INK],
		["StatLabelOnDark", "body", 12, Palette.SURFACE],
		["Caption", "body", 13, Palette.MUTED],
		["CaptionOnDark", "body", 14, Palette.DARK_MUTED],
		["Small", "body", 12, Palette.MUTED],
		["SmallOnDark", "body", 12, Palette.DARK_MUTED],
		["Tiny", "body", 11, Palette.MUTED],
		["TinyOnDark", "body", 11, Palette.DARK_MUTED],
		["SectionLabel", "over", 12, Palette.MUTED],
		["SectionLabelOnDark", "over", 12, Palette.DARK_MUTED],
		["LinkLabel", "semi", 13, Palette.PRIMARY],
		["GoldChip", "bold", 14, Palette.GOLD],
		["ChipLabel", "semi", 12, Palette.MUTED],
		["NavTab", "semi", 11, Palette.MUTED],
		["NavTabActive", "bold", 11, Palette.INK],
		["ChipPositiveText", "bold", 13, Palette.POSITIVE],
		["ChipNegativeText", "bold", 13, Palette.NEGATIVE],
		["ChipNeutralText", "bold", 13, Palette.MUTED],
		["LevelBeginnerText", "bold", 11, Palette.MUTED],
		["LevelSkilledText", "bold", 11, Palette.POSITIVE],
		["LevelExpertText", "bold", 11, Palette.GOLD_TEXT],
		["CardTitle", "heading", 17, Palette.INK],
		["Warning", "bold", 12, Palette.NEGATIVE],
		["BadgeLabel", "bold", 13, Palette.DARK_SURFACE_ALT],
		["NameOnDark", "heading", 34, Palette.SURFACE],
		["StatValueOnDark", "heading", 24, Palette.SURFACE],
		["KickerOnDark", "over", 12, Palette.DARK_FAINT],
		["ChipLabelOnDark", "semi", 12, Palette.SURFACE],
		["TierLabel", "bold", 11, Palette.DARK_BG],
		["NodeName", "bold", 13, Palette.SURFACE],
		["LabelOnDark", "body", 14, Palette.SURFACE],
	]
	for s: Array in specs:
		_label_variation(t, s[0], f[s[1]] as Font, Palette.px(s[2]), s[3] as Color)
	t.set_constant("line_spacing", "Body", Palette.px(1))
	t.set_constant("line_spacing", "SheetText", Palette.px(3))
	t.set_constant("line_spacing", "BodyOnDark", Palette.px(3))
	t.set_constant("line_spacing", "Caption", Palette.px(1))
	# Year header above a feed card: the 14 px gap between years sits on top of it.
	var age_gap := StyleBoxEmpty.new()
	age_gap.content_margin_top = Palette.px(14)
	age_gap.content_margin_bottom = Palette.px(8)
	t.set_stylebox("normal", "AgeLabel", age_gap)
	_feed_lines(t)
	_bubbles(t)
	# Rows drawn as cards on dark screens (ribbons, heist summary).
	for name: String in ["DarkRow", "SummaryOnDark"]:
		_label_variation(t, name, null, Palette.px(12), Palette.DARK_MUTED)
		t.set_stylebox("normal", name, _box(Palette.DARK_SURFACE, 14, 14, 12))
		t.set_constant("line_spacing", name, Palette.px(2))
	t.set_color("font_color", "DarkRow", Palette.SURFACE)
	_label_variation(t, "Feedback", null, Palette.px(14), Palette.DARK_SURFACE_ALT)
	t.set_stylebox("normal", "Feedback", _box(Palette.SURFACE, 12, 14, 12))
	t.set_constant("line_spacing", "Feedback", Palette.px(2))


# One card per year: lines of the same year join into one card (top / middle / bottom).
static func _feed_lines(t: Theme) -> void:
	var pad_x := 14
	var outer := 12
	var inner := 4  # half of the 8 px gap between lines
	var looks := {
		"FeedSingle": [outer, outer, true, true],
		"FeedTop": [outer, inner, true, false],
		"FeedMid": [inner, inner, false, false],
		"FeedBottom": [inner, outer, false, true],
	}
	for name: String in looks:
		var l: Array = looks[name]
		_label_variation(t, name, null, Palette.px(14), Palette.INK)
		t.set_constant("line_spacing", name, Palette.px(1))
		var box := _box(Palette.SURFACE, 14, pad_x, 0)
		box.content_margin_top = Palette.px(l[0])
		box.content_margin_bottom = Palette.px(l[1])
		var r := Palette.px(14)
		box.corner_radius_top_left = r if l[2] else 0
		box.corner_radius_top_right = r if l[2] else 0
		box.corner_radius_bottom_left = r if l[3] else 0
		box.corner_radius_bottom_right = r if l[3] else 0
		# Joined pieces overlap by a pixel: scaled UIs (text size) would show a seam.
		if not l[2]:
			box.expand_margin_top = 1
		t.set_stylebox("normal", name, box)


# Date chat: their lines on white (bottom-left corner squared), mine on sage.
static func _bubbles(t: Theme) -> void:
	for spec: Array in [["BubbleThem", Palette.SURFACE, Palette.INK, true],
			["BubbleMe", Palette.PRIMARY, Palette.SURFACE, false]]:
		_label_variation(t, spec[0], null, Palette.px(14), spec[2] as Color)
		t.set_constant("line_spacing", spec[0], Palette.px(1))
		var box := _box(spec[1] as Color, 18, 14, 10)
		if spec[3]:
			box.corner_radius_bottom_left = Palette.px(4)
		else:
			box.corner_radius_bottom_right = Palette.px(4)
		t.set_stylebox("normal", spec[0], box)
	_label_variation(t, "ChatNote", null, Palette.px(11), Palette.MUTED)


static func _buttons(t: Theme, f: Dictionary) -> void:
	for type: String in ["Button", "OptionButton", "MenuButton"]:
		_button_styles(t, type, Palette.BUTTON, Palette.BUTTON_HOVER, Palette.TRACK, 14, 14, 10)
		_button_colors(t, type, Palette.INK)
		t.set_font("font", type, f["semi"] as Font)
		t.set_font_size("font_size", type, Palette.px(15))
	t.set_constant("h_separation", "Button", Palette.px(12))
	var heading := f["heading"] as Font
	var semi := f["semi"] as Font

	_button_variation(t, "PrimaryButton", Palette.PRIMARY, Palette.PRIMARY_PRESSED,
			Palette.PRIMARY_PRESSED, Palette.SURFACE, 14)
	_font_for(t, "PrimaryButton", heading, 16)
	t.set_stylebox("disabled", "PrimaryButton", _box(Palette.TRACK, 14, 14, 10))
	t.set_color("font_disabled_color", "PrimaryButton", Palette.MUTED)
	_button_variation(t, "AccentButton", Palette.ACCENT, Palette.ACCENT_PRESSED,
			Palette.ACCENT_PRESSED, Palette.SURFACE, 16)
	_font_for(t, "AccentButton", heading, 17)
	t.set_stylebox("disabled", "AccentButton", _box(Palette.DARK_SURFACE_ALT, 16, 14, 10))
	t.set_color("font_disabled_color", "AccentButton", Palette.DARK_MUTED)
	_age_up(t, heading)
	# Actions on a hobby card: sage Practice, honey Compete; both go flat grey when used up.
	_button_variation(t, "CardAction", Palette.PRIMARY, Palette.PRIMARY_PRESSED,
			Palette.PRIMARY_PRESSED, Palette.SURFACE, 12, 10, 8)
	_button_variation(t, "CompeteButton", Color("#F6ECD9"), Color("#EDDDBE"),
			Color("#EDDDBE"), Color("#8A6528"), 12, 10, 8)
	for action: String in ["CardAction", "CompeteButton"]:
		_font_for(t, action, f["bold"] as Font, 14)
		t.set_stylebox("disabled", action, _box(Palette.BG, 12, 10, 8))
		t.set_color("font_disabled_color", action, Palette.DARK_FAINT)
	# Inline text action: no fill, sage text.
	_flat_button(t, "TextButton", Palette.PRIMARY, Palette.PRIMARY_PRESSED)
	_font_for(t, "TextButton", semi, 13)
	# Back chevron in page headers.
	_flat_button(t, "IconButton", Palette.INK, Palette.PRIMARY)
	_flat_button(t, "IconButtonOnDark", Palette.SURFACE, Palette.GOLD)
	# Bottom nav item on the Life screen: icon over a small label.
	_flat_button(t, "NavButton", Palette.MUTED, Palette.INK)
	_font_for(t, "NavButton", semi, 11)
	t.set_constant("h_separation", "NavButton", Palette.px(4))
	_button_variation(t, "ChoiceButton", Palette.SURFACE_ALT, Palette.BUTTON,
			Palette.PRIMARY_TINT, Palette.INK, 14, 14, 14)
	_button_variation(t, "CardButton", Palette.SURFACE, Palette.BUTTON,
			Palette.PRIMARY_TINT, Palette.INK, 14, 14, 12)
	t.set_constant("h_separation", "CardButton", Palette.px(12))
	# Row inside a list card: no fill; the left padding leaves room for the tinted icon square.
	_button_variation(t, "RowButton", Color.TRANSPARENT, Color.TRANSPARENT,
			Palette.PRIMARY_TINT, Palette.INK, 14, 14, 10)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		(t.get_stylebox(state, "RowButton") as StyleBoxFlat).content_margin_left = Palette.px(62)
	_font_for(t, "RowButton", semi, 15)
	for key: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color",
			"icon_hover_pressed_color", "icon_focus_color"]:
		t.set_color(key, "RowButton", Palette.CHEVRON)
	t.set_constant("icon_max_width", "RowButton", Palette.px(16))
	# Small action on a light card (person actions, exam hint).
	_button_variation(t, "SoftButton", Palette.BG, Palette.BUTTON, Palette.TRACK, Palette.INK, 12)
	_font_for(t, "SoftButton", semi, 13)
	_button_variation(t, "DarkButton", Palette.DARK_SURFACE, Palette.DARK_SURFACE_ALT,
			Palette.DARK_SURFACE_ALT, Palette.SURFACE, 16)
	_font_for(t, "DarkButton", semi, 15)
	_button_variation(t, "DarkSmallButton", Palette.DARK_SURFACE_ALT, Palette.DARK_SURFACE,
			Palette.DARK_SURFACE, Palette.SURFACE, 12)
	_font_for(t, "DarkSmallButton", semi, 13)
	_button_variation(t, "LightSmallButton", Palette.SURFACE, Palette.SURFACE_ALT,
			Palette.BUTTON, Palette.INK, 12)
	_font_for(t, "LightSmallButton", semi, 13)
	# Selectable tile (birth country): sage tint when picked.
	_button_variation(t, "SelectCard", Palette.SURFACE, Palette.SURFACE, Palette.PRIMARY_TINT,
			Palette.INK, 12, 12, 8)
	# Small sage-tinted action (Randomize).
	_button_variation(t, "TintSmallButton", Palette.PRIMARY_TINT, Palette.PRIMARY_TINT,
			Palette.SAGE_LIGHT, Palette.PRIMARY, 10, 12, 0)
	_font_for(t, "TintSmallButton", semi, 13)
	# Dropdown that looks like a text field.
	_button_variation(t, "FieldButton", Palette.SURFACE, Palette.SURFACE, Palette.SURFACE_ALT,
			Palette.INK, 12, 12, 0)
	t.set_type_variation("FieldButton", "OptionButton")
	_font_for(t, "FieldButton", f["body"] as Font, 15)
	_button_variation(t, "PadButton", Palette.DARK_SURFACE_ALT, Palette.DARK_SURFACE_ALT,
			Palette.DARK_SURFACE, Palette.SURFACE, 14, 14, 0)
	_font_for(t, "PadButton", semi, 14)
	_button_variation(t, "HintButton", Palette.BG, Palette.BG, Palette.BUTTON, Palette.INK,
			14, 18, 0)
	_font_for(t, "HintButton", semi, 15)
	# Translucent buttons on the sage menu.
	var ghost := Color(1, 1, 1, 0.24)
	var soft := Color(1, 1, 1, 0.14)
	_button_variation(t, "GhostButton", ghost, Color(1, 1, 1, 0.32), Color(1, 1, 1, 0.32),
			Palette.SURFACE, 18)
	_font_for(t, "GhostButton", heading, 17)
	_button_variation(t, "ContinueCard", Palette.SURFACE, Palette.SURFACE, Palette.PRIMARY_TINT,
			Palette.INK, 18, 16, 14)
	_button_variation(t, "GhostSoftButton", soft, ghost, ghost, Palette.SURFACE, 14)
	_font_for(t, "GhostSoftButton", semi, 14)
	_button_variation(t, "GhostPill", soft, ghost, ghost, Palette.SURFACE, PILL, 14, 0)
	_font_for(t, "GhostPill", f["bold"] as Font, 14)
	# Floating "Latest" pill: jumps the feed back to the newest year.
	_button_variation(t, "LatestPill", Palette.SURFACE, Palette.SURFACE, Palette.SURFACE_ALT,
			Palette.PRIMARY, PILL, 14, 7)
	_font_for(t, "LatestPill", f["bold"] as Font, 13)
	for state: String in STATES:
		(t.get_stylebox(state, "LatestPill") as StyleBoxFlat).shadow_color = Color(0, 0, 0, 0.14)
		(t.get_stylebox(state, "LatestPill") as StyleBoxFlat).shadow_size = Palette.px(8)
	# Floating "Repeat: …" pill over the feed.
	_button_variation(t, "RepeatPill", Palette.INK, Palette.INK, Palette.DARK_SURFACE_ALT,
			Palette.SURFACE, PILL, 16, 9)
	_font_for(t, "RepeatPill", f["bold"] as Font, 14)
	for state: String in STATES:
		(t.get_stylebox(state, "RepeatPill") as StyleBoxFlat).shadow_color = Color(0, 0, 0, 0.18)
		(t.get_stylebox(state, "RepeatPill") as StyleBoxFlat).shadow_size = Palette.px(8)
	# Chips (prestige tabs, branch names): sage when selected.
	_button_variation(t, "ChipDark", Palette.DARK_SURFACE, Palette.DARK_SURFACE,
			Palette.PRIMARY, Palette.SURFACE, PILL, 14, 0)
	_font_for(t, "ChipDark", semi, 13)
	_minigame_buttons(t, f)

	t.set_icon("checked", "CheckButton", load("res://assets/icons/toggle_on.svg") as Texture2D)
	t.set_icon("unchecked", "CheckButton", load("res://assets/icons/toggle_off.svg") as Texture2D)
	t.set_icon("checked_disabled", "CheckButton",
			load("res://assets/icons/toggle_on.svg") as Texture2D)
	t.set_icon("unchecked_disabled", "CheckButton",
			load("res://assets/icons/toggle_off.svg") as Texture2D)
	for type: String in ["CheckBox", "CheckButton"]:
		_button_colors(t, type, Palette.INK)
		t.set_font("font", type, semi)
		t.set_font_size("font_size", type, Palette.px(14))
		var empty := StyleBoxEmpty.new()
		for state: String in STATES:
			t.set_stylebox(state, type, empty)


# 84 px terracotta circle with a 5 px ring in the page colour, raised over the nav bar.
static func _age_up(t: Theme, heading: Font) -> void:
	t.set_type_variation("AgeUpButton", "Button")
	for spec: Array in [["normal", Palette.ACCENT], ["hover", Palette.ACCENT],
			["pressed", Palette.ACCENT_PRESSED], ["hover_pressed", Palette.ACCENT_PRESSED],
			["disabled", Palette.TRACK], ["focus", Color.TRANSPARENT]]:
		var box := _box(spec[1] as Color, 40, 0, 0)
		# Room above the label for the arrow (a child of the button, see life_screen.tscn).
		box.content_margin_top = Palette.px(24)
		box.set_border_width_all(Palette.px(5))
		box.border_color = Palette.BG
		# Floats over the feed: a soft shadow below, as in the design.
		box.shadow_color = Color(Palette.INK, 0.22)
		box.shadow_size = Palette.px(10)
		box.shadow_offset = Vector2(0, Palette.px(4))
		if spec[0] == "focus":
			box.draw_center = false
			box.border_color = Palette.PRIMARY
			box.shadow_size = 0
		t.set_stylebox(spec[0], "AgeUpButton", box)
	_button_colors(t, "AgeUpButton", Palette.SURFACE)
	_font_for(t, "AgeUpButton", heading, 14)
	t.set_constant("h_separation", "AgeUpButton", Palette.px(2))


static func _panels(t: Theme) -> void:
	t.set_stylebox("panel", "PanelContainer", _box(Palette.SURFACE, 14, 14, 14))
	t.set_stylebox("panel", "Panel", _box(Palette.BG, 0, 0, 0))
	var specs := [
		# name, colour, radius, pad x, pad y
		["Screen", Palette.BG, 0, 0, 0],
		["PageScreen", Palette.BG, 0, 0, 0],
		["DarkFill", Palette.DARK_BG, 0, 0, 0],
		["MenuScreen", Palette.PRIMARY, 0, 24, 30],
		["DarkScreen", Palette.DARK_BG, 0, 20, 28],
		["Card", Palette.SURFACE, 18, 18, 18],
		["DarkCard", Palette.DARK_BG, 18, 18, 18],
		["DarkTile", Palette.DARK_SURFACE, 16, 14, 14],
		["TintCard", Palette.PRIMARY_TINT, 14, 14, 14],
		["SoftCard", Palette.SURFACE_ALT, 12, 10, 10],
		["ListCard", Palette.SURFACE, 14, 0, 0],
		["Pill", Palette.PRIMARY_TINT, PILL, 10, 4],
		["PillMuted", Palette.BG, PILL, 10, 6],
		["PillOnDark", Palette.DARK_SURFACE, PILL, 10, 5],
		["PillDark", Palette.DARK_SURFACE_ALT, PILL, 12, 0],
		["StatTile", Palette.DARK_SURFACE, 14, 10, 12],
		["ChipBlue", Color("#E3EAF2"), PILL, 10, 4],
		["WhiteScreen", Palette.SURFACE, 0, 0, 0],
		["PrisonScreen", Color("#3E3732"), 0, 20, 12],
		["PrisonScreenFlush", Color("#3E3732"), 0, 0, 0],
		["StatTileWide", Palette.DARK_SURFACE, 14, 14, 14],
		["AvatarLove", Color("#F6E3E6"), PILL, 0, 0],
		["ChipLight", Palette.SURFACE, PILL, 10, 4],
		["GenerationCard", Palette.SURFACE, 16, 12, 12],
		["Avatar", Palette.PRIMARY, 16, 0, 0],
		["AvatarSmall", Palette.PRIMARY, 12, 0, 0],
		["AvatarMenu", Palette.PRIMARY, 14, 0, 0],
		["Tile", Palette.BG, 12, 0, 0],
		["TintTile", Palette.PRIMARY_TINT, 12, 0, 0],
		["Badge", Palette.PRIMARY_TINT, 12, 0, 0],
		["BadgeMuted", Palette.TRACK, 12, 0, 0],
		["NavBar", Palette.SURFACE, 0, 6, 0],
		["NavPill", Palette.PRIMARY_TINT, PILL, 0, 0],
		["ChipPositive", Palette.SUCCESS_TINT, 8, 10, 4],
		["ChipNegative", Palette.DANGER_TINT, 8, 10, 4],
		["ChipNeutral", Palette.BG, 8, 10, 4],
		["LevelBeginner", Palette.TRACK, 6, 8, 2],
		["LevelSkilled", Palette.SUCCESS_TINT, 6, 8, 2],
		["LevelExpert", Palette.GOLD, 6, 8, 2],
		["HobbyCard", Palette.SURFACE_ALT, 18, 14, 14],
		["GridFrame", Palette.DARK_SURFACE_ALT, 12, 3, 3],
	]
	for s: Array in specs:
		_panel_variation(t, s[0], _box(s[1] as Color, s[2], s[3], s[4]))
	var nav := t.get_stylebox("panel", "NavBar") as StyleBoxFlat
	nav.content_margin_top = Palette.px(6)
	nav.content_margin_bottom = Palette.px(14)
	nav.border_width_top = 1
	nav.border_color = Palette.TRACK
	# Life header: 20 px sides and top, 14 px below.
	var header := _box(Palette.SURFACE, 0, 20, 20)
	header.content_margin_bottom = Palette.px(14)
	_panel_variation(t, "HeaderBar", header)
	# Page header: back chevron hugs the left edge.
	var page := _box(Palette.SURFACE, 0, 20, 12)
	page.content_margin_left = Palette.px(8)
	_panel_variation(t, "PageHeader", page)
	# Section header in the Life screen (no back chevron: the tab bar and swipes go back).
	var section := _box(Palette.SURFACE, 0, 20, 18)
	section.content_margin_bottom = Palette.px(14)
	_panel_variation(t, "SectionHeader", section)
	var dark_page := page.duplicate() as StyleBoxFlat
	dark_page.bg_color = Palette.DARK_BG
	_panel_variation(t, "PageHeaderOnDark", dark_page)
	# Bottom action bar (exam, new life): white strip.
	var bar := _box(Palette.SURFACE, 0, 20, 12)
	bar.content_margin_bottom = Palette.px(24)
	_panel_variation(t, "BottomBar", bar)
	var quiz := _box(Palette.SURFACE, 0, 20, 12)
	quiz.content_margin_bottom = Palette.px(14)
	_panel_variation(t, "QuizHeader", quiz)
	var sheet := _box(Palette.SURFACE, 0, 20, 12)
	sheet.content_margin_bottom = Palette.px(28)
	sheet.corner_radius_top_left = Palette.px(24)
	sheet.corner_radius_top_right = Palette.px(24)
	_panel_variation(t, "Sheet", sheet)
	t.set_type_variation("ChatArea", "ScrollContainer")
	t.set_stylebox("panel", "ChatArea", _box(Palette.BG, 0, 16, 16))
	var toast := _box(Palette.DARK_BG, PILL, 16, 10)
	toast.bg_color.a = 0.94
	_panel_variation(t, "Toast", toast)


static func _bars(t: Theme) -> void:
	t.set_stylebox("background", "ProgressBar", _box(Palette.TRACK, 4, 0, 0))
	t.set_stylebox("fill", "ProgressBar", _box(Palette.ATTRIBUTE, 4, 0, 0))
	t.set_color("font_color", "ProgressBar", Palette.INK)
	var fills := Palette.STAT_COLORS.duplicate()
	fills["high"] = Palette.PRIMARY
	fills["interest"] = Palette.LOOKS
	for key: String in fills:
		var name := "StatBar_" + key
		t.set_type_variation(name, "ProgressBar")
		t.set_stylebox("fill", name, _box(fills[key] as Color, 4, 0, 0))
	t.set_stylebox("background", "StatBar_interest", _box(Color("#F1E1E4"), 4, 0, 0))
	# Bars on dark cards.
	t.set_type_variation("DarkBar", "ProgressBar")
	t.set_stylebox("background", "DarkBar", _box(Color("#57504A"), 4, 0, 0))
	t.set_stylebox("fill", "DarkBar", _box(Palette.SAGE_SOFT, 4, 0, 0))
	t.set_type_variation("GoldBar", "DarkBar")
	t.set_stylebox("fill", "GoldBar", _box(Palette.GOLD, 4, 0, 0))


static func _inputs(t: Theme) -> void:
	for type: String in ["LineEdit", "TextEdit", "SpinBox"]:
		t.set_stylebox("normal", type, _box(Palette.SURFACE, 12, 12, 10))
		t.set_stylebox("read_only", type, _box(Palette.SURFACE_ALT, 12, 12, 10))
		t.set_stylebox("focus", type, _focus(12))
		t.set_color("font_color", type, Palette.INK)
		t.set_color("font_placeholder_color", type, Palette.MUTED)
		t.set_color("caret_color", type, Palette.PRIMARY)
		t.set_color("selection_color", type, Palette.PRIMARY_TINT)


static func _misc(t: Theme) -> void:
	var grabber := _box(Color(Palette.MUTED, 0.35), 3, 0, 0)
	for type: String in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", type, _box(Color.TRANSPARENT, 3, 2, 2))
		t.set_stylebox("grabber", type, grabber)
		t.set_stylebox("grabber_highlight", type, grabber)
		t.set_stylebox("grabber_pressed", type, grabber)
	var line := StyleBoxLine.new()
	line.color = Palette.TRACK
	line.thickness = 2
	t.set_stylebox("separator", "HSeparator", line)
	t.set_constant("separation", "HSeparator", Palette.px(8))
	for type: String in ["PopupMenu", "PopupPanel", "TooltipPanel"]:
		t.set_stylebox("panel", type, _box(Palette.SURFACE, 18, 14, 12))
	t.set_color("font_color", "PopupMenu", Palette.INK)
	t.set_color("font_hover_color", "PopupMenu", Palette.INK)
	t.set_stylebox("hover", "PopupMenu", _box(Palette.PRIMARY_TINT, 8, 8, 4))
	t.set_color("font_color", "TooltipLabel", Palette.INK)
	# Dialogs (confirmations): one white card with the title inside it, no grey frame.
	var frame := _box(Palette.SURFACE, 18, 0, 0)
	frame.expand_margin_top = Palette.px(44)
	frame.expand_margin_left = Palette.px(6)
	frame.expand_margin_right = Palette.px(6)
	frame.expand_margin_bottom = Palette.px(6)
	frame.shadow_color = Color(0, 0, 0, 0.25)
	frame.shadow_size = Palette.px(12)
	t.set_stylebox("embedded_border", "Window", frame)
	t.set_stylebox("embedded_unfocused_border", "Window", frame)
	t.set_font("title_font", "Window", _font(HEADING_FONT, 700))
	t.set_font_size("title_font_size", "Window", Palette.px(18))
	t.set_color("title_color", "Window", Palette.INK)
	t.set_constant("title_height", "Window", Palette.px(40))
	t.set_icon("close", "Window", PlaceholderTexture2D.new())
	t.set_icon("close_pressed", "Window", PlaceholderTexture2D.new())
	# The dialog's own viewport clears to the app background, so the panel must paint the
	# card colour. Square corners stay inside the frame's rounding (6px inset).
	var inside := StyleBoxFlat.new()
	inside.bg_color = Palette.SURFACE
	inside.content_margin_left = Palette.px(20)
	inside.content_margin_right = Palette.px(20)
	inside.content_margin_top = Palette.px(8)
	inside.content_margin_bottom = Palette.px(16)
	t.set_stylebox("panel", "AcceptDialog", inside)
	t.set_constant("buttons_separation", "AcceptDialog", Palette.px(10))


# Minigame buttons. Disabled states keep their colour: these lock once a round is decided.
static func _minigame_buttons(t: Theme, f: Dictionary) -> void:
	var semi := f["semi"] as Font
	var looks := {
		# name: [background, text, radius]
		"Answer": [Palette.SURFACE, Palette.INK, 14],
		"AnswerRight": [Color("#DCEBDD"), Palette.INK, 14],
		"AnswerWrong": [Color("#F6D9CF"), Palette.INK, 14],
		"ReplyButton": [Palette.SURFACE_ALT, Palette.INK, 14],
		"TileFloor": [Color("#5E5550"), Palette.SURFACE, 6],
		"TileWall": [Palette.DARK_BG, Palette.DARK_MUTED, 6],
		"TileSeen": [Color("#5C3A2E"), Palette.SURFACE, 6],
		"TilePreview": [Color("#6E5F43"), Palette.SURFACE, 6],
		"TileExit": [Color("#93BBA0"), Palette.INK, 6],
		"TileYou": [Palette.SAGE_SOFT, Palette.INK, 6],
		"TileGuard": [Color("#C98470"), Palette.INK, 6],
		"OptionDark": [Palette.DARK_SURFACE, Palette.SURFACE, 12],
		"NodeOwned": [Color("#4E7A5E"), Palette.SURFACE, 16],
		"NodeAvailable": [Color("#355C4E"), Palette.SURFACE, 16],
		"NodeLocked": [Palette.DARK_SURFACE, Color("#A8998C"), 16],
	}
	for name: String in looks:
		var bg: Color = looks[name][0]
		var fg: Color = looks[name][1]
		var radius: int = looks[name][2]
		var tile := name.begins_with("Tile")
		var pad_x := 0 if tile else 14
		var pad_y := 0 if tile else 10
		_button_variation(t, name, bg, bg.lightened(0.05), bg.darkened(0.06), fg, radius,
				pad_x, pad_y)
		t.set_stylebox("disabled", name, _box(bg, radius, pad_x, pad_y))
		t.set_color("font_disabled_color", name, fg)
	for name: String in ["Answer", "AnswerRight", "AnswerWrong"]:
		_font_for(t, name, semi, 16)
		# Room on the left for the letter badge (see quiz_screen.gd).
		for state: String in STATES:
			(t.get_stylebox(state, name) as StyleBoxFlat).content_margin_left = Palette.px(56)
	_font_for(t, "ReplyButton", f["body"] as Font, 14)
	for name: String in ["TileFloor", "TileWall", "TileSeen", "TilePreview", "TileExit",
			"TileYou", "TileGuard"]:
		_font_for(t, name, f["bold"] as Font, 9)
	# A picked heist option turns sage.
	t.set_stylebox("pressed", "OptionDark", _box(Palette.PRIMARY, 12, 12, 8))
	t.set_stylebox("hover_pressed", "OptionDark", _box(Palette.PRIMARY, 12, 12, 8))
	_font_for(t, "OptionDark", f["body"] as Font, 12)
	for name: String in ["NodeOwned", "NodeAvailable", "NodeLocked"]:
		_font_for(t, name, f["body"] as Font, 11)
		# Room on top for the node name, a child label (see prestige_screen.gd).
		for state: String in STATES:
			var box := t.get_stylebox(state, name) as StyleBoxFlat
			box.content_margin_top = Palette.px(30)
			box.content_margin_left = Palette.px(8)
			box.content_margin_right = Palette.px(8)


static func _font(path: String, weight: int, spacing := 0) -> FontVariation:
	var f := FontVariation.new()
	f.base_font = load(path) as FontFile
	f.variation_opentype = {WGHT: weight}
	f.spacing_glyph = spacing
	return f


# radius and paddings are design px.
static func _box(color: Color, radius: int, pad_x: int, pad_y: int) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = color
	b.set_corner_radius_all(Palette.px(radius) if radius < PILL else PILL)
	b.content_margin_left = Palette.px(pad_x)
	b.content_margin_right = Palette.px(pad_x)
	b.content_margin_top = Palette.px(pad_y)
	b.content_margin_bottom = Palette.px(pad_y)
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
		t: Theme, type: String, normal: Color, hover: Color, pressed: Color, radius: int,
		pad_x := 14, pad_y := 10
) -> void:
	t.set_stylebox("normal", type, _box(normal, radius, pad_x, pad_y))
	t.set_stylebox("hover", type, _box(hover, radius, pad_x, pad_y))
	t.set_stylebox("pressed", type, _box(pressed, radius, pad_x, pad_y))
	t.set_stylebox("hover_pressed", type, _box(pressed, radius, pad_x, pad_y))
	var disabled := _box(normal, radius, pad_x, pad_y)
	disabled.bg_color.a *= 0.5
	t.set_stylebox("disabled", type, disabled)
	t.set_stylebox("focus", type, _focus(radius))


static func _button_colors(t: Theme, type: String, color: Color) -> void:
	for key: String in ["font_color", "font_hover_color", "font_pressed_color",
			"font_hover_pressed_color", "font_focus_color"]:
		t.set_color(key, type, color)
	t.set_color("font_disabled_color", type, Color(color, 0.5))
	for key: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color",
			"icon_hover_pressed_color", "icon_focus_color"]:
		t.set_color(key, type, color)


static func _button_variation(
		t: Theme, name: String, normal: Color, hover: Color, pressed: Color,
		text: Color, radius: int, pad_x := 14, pad_y := 10
) -> void:
	t.set_type_variation(name, "Button")
	_button_styles(t, name, normal, hover, pressed, radius, pad_x, pad_y)
	_button_colors(t, name, text)


# No fill in any state; hover keeps the normal colour (touch screens keep hover after a tap).
static func _flat_button(t: Theme, name: String, color: Color, pressed: Color) -> void:
	t.set_type_variation(name, "Button")
	var bare := _box(Color.TRANSPARENT, 12, 0, 0)
	for state: String in STATES:
		t.set_stylebox(state, name, bare)
	_button_colors(t, name, color)
	t.set_color("font_pressed_color", name, pressed)
	t.set_color("icon_pressed_color", name, pressed)


static func _font_for(t: Theme, type: String, font: Font, design_px: int) -> void:
	t.set_font("font", type, font)
	t.set_font_size("font_size", type, Palette.px(design_px))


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
