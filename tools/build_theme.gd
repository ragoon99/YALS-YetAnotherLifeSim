extends SceneTree
## Builds ui/theme.tres (light) and ui/theme_dark.tres from ui/palette.gd and the fonts in
## assets/fonts. Run after changing the palette:
## godot --headless --path . -s tools/build_theme.gd
## Sizes are the design's CSS px (390 px wide phone) scaled to the 720 px viewport by px().

const OUT_PATHS := {false: "res://ui/theme.tres", true: "res://ui/theme_dark.tres"}
const HEADING_FONT := "res://assets/fonts/Nunito.ttf"
const BODY_FONT := "res://assets/fonts/NunitoSans.ttf"
## OpenType "wght" axis tag as an int.
const WGHT := 0x77676874
const PILL := 999
const STATES: Array[String] = ["normal", "hover", "pressed", "hover_pressed", "disabled"]


func _init() -> void:
	for dark: bool in OUT_PATHS:
		Palette.use(dark)
		var path: String = OUT_PATHS[dark]
		var err := ResourceSaver.save(build(), path)
		if err != OK:
			push_error("build_theme: could not save %s (%s)" % [path, error_string(err)])
			quit(1)
			return
		print("build_theme: wrote ", path)
	Palette.use(false)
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
		"italic": _font(BODY_FONT, 400, 0, true),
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
	t.set_color("font_color", "Label", Palette.ink)
	t.set_color("default_color", "RichTextLabel", Palette.ink)
	var specs := [
		# name, font, design px, colour
		["Display", "display", 96, Palette.ON_DARK],
		["BigNumber", "heading", 36, Palette.ink],
		["Title", "heading", 26, Palette.ink],
		["Heading", "heading", 22, Palette.ink],
		["HeadingOnDark", "heading", 22, Palette.ON_DARK],
		["Subheading", "heading", 20, Palette.ink],
		["SubheadingOnDark", "heading", 20, Palette.ON_DARK],
		["Money", "heading", 18, Palette.ink],
		["SmallHeading", "heading", 16, Palette.ink],
		["MoneyOnDark", "heading", 18, Palette.ON_DARK],
		["Gold", "heading", 20, Palette.GOLD],
		["AgeLabel", "heading", 14, Palette.primary],
		["AvatarLabel", "heading", 20, Palette.surface],
		["AvatarLabelMale", "heading", 20, Palette.tones["male"][1]],
		["AvatarLabelFemale", "heading", 20, Palette.tones["female"][1]],
		["TileLabel", "heading", 14, Palette.DARK_SURFACE_ALT],
		["Question", "heading", 24, Palette.ink],
		["Kicker", "kicker", 13, Palette.SAGE_LIGHT],
		["TaglineOnSage", "body", 16, Palette.SAGE_PALE],
		["Body", "body", 14, Palette.ink],
		["BodyOnDark", "body", 15, Palette.track],
		["SheetText", "body", 15, Palette.body],
		["EventText", "semi", 19, Palette.ink],
		["EventTag", "bold", 13, Palette.primary_pressed],
		["RowTitle", "semi", 15, Palette.ink],
		["RowTitleOnDark", "bold", 14, Palette.ON_DARK],
		["Strong", "bold", 14, Palette.ink],
		["StatLabel", "semi", 12, Palette.ink],
		["StatLabelOnDark", "body", 12, Palette.ON_DARK],
		["StatLabelMuted", "semi", 12, Palette.muted],
		["StatLabelLove", "semi", 12, Palette.tones["love"][1]],
		["TileLabelLove", "heading", 14, Palette.tones["love"][1]],
		["TileLabelMale", "heading", 14, Palette.tones["male"][1]],
		["TileLabelFemale", "heading", 14, Palette.tones["female"][1]],
		["ChipLabelBlue", "semi", 12, Palette.tones["fame"][1]],
		["Caption", "body", 13, Palette.muted],
		["CaptionOnDark", "body", 14, Palette.DARK_MUTED],
		["Small", "body", 12, Palette.muted],
		["NewsText", "italic", 13, Palette.muted],
		["LifeChipText", "body", 13, Palette.ink],
		["SmallOnDark", "body", 12, Palette.DARK_MUTED],
		["Tiny", "body", 11, Palette.muted],
		["TinyOnDark", "body", 11, Palette.DARK_MUTED],
		["SectionLabel", "over", 12, Palette.muted],
		["SectionLabelOnDark", "over", 12, Palette.DARK_MUTED],
		["LinkLabel", "semi", 13, Palette.primary],
		["FieldLabel", "semi", 13, Palette.body],
		["GoldChip", "bold", 14, Palette.GOLD],
		["ChipLabel", "semi", 12, Palette.muted],
		["NavTab", "semi", 11, Palette.muted],
		["NavTabActive", "bold", 11, Palette.ink],
		["ChipPositiveText", "bold", 13, Palette.positive],
		["ChipNegativeText", "bold", 13, Palette.negative],
		["ChipNeutralText", "bold", 13, Palette.muted],
		["LevelBeginnerText", "bold", 11, Palette.muted],
		["LevelSkilledText", "bold", 11, Palette.positive],
		["LevelExpertText", "bold", 11, Palette.gold_text],
		["CardTitle", "heading", 17, Palette.ink],
		["Warning", "bold", 12, Palette.negative],
		["BadgeLabel", "bold", 13, Palette.DARK_SURFACE_ALT],
		["NameOnDark", "heading", 34, Palette.ON_DARK],
		["StatValueOnDark", "heading", 24, Palette.ON_DARK],
		["KickerOnDark", "over", 12, Palette.DARK_FAINT],
		["ChipLabelOnDark", "semi", 12, Palette.ON_DARK],
		["TierLabel", "bold", 11, Palette.DARK_BG],
		["NodeName", "bold", 13, Palette.ON_DARK],
		["LabelOnDark", "body", 14, Palette.ON_DARK],
	]
	for s: Array in specs:
		_label_variation(t, s[0], f[s[1]] as Font, Palette.px(s[2]), s[3] as Color)
	t.set_constant("line_spacing", "Body", Palette.px(1))
	t.set_constant("line_spacing", "SheetText", Palette.px(3))
	t.set_constant("line_spacing", "EventText", Palette.px(4))
	t.set_constant("line_spacing", "BodyOnDark", Palette.px(3))
	t.set_constant("line_spacing", "Caption", Palette.px(1))
	t.set_constant("line_spacing", "NewsText", Palette.px(2))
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
	t.set_color("font_color", "DarkRow", Palette.ON_DARK)
	_label_variation(t, "Feedback", null, Palette.px(14), Palette.DARK_SURFACE_ALT)
	t.set_stylebox("normal", "Feedback", _box(Palette.surface, 12, 14, 12))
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
		_label_variation(t, name, null, Palette.px(14), Palette.ink)
		t.set_constant("line_spacing", name, Palette.px(1))
		var box := _box(Palette.surface, 14, pad_x, 0)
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
	for spec: Array in [["BubbleThem", Palette.surface, Palette.ink, true],
			["BubbleMe", Palette.primary, Palette.surface, false]]:
		_label_variation(t, spec[0], null, Palette.px(14), spec[2] as Color)
		t.set_constant("line_spacing", spec[0], Palette.px(1))
		var box := _box(spec[1] as Color, 18, 14, 10)
		if spec[3]:
			box.corner_radius_bottom_left = Palette.px(4)
		else:
			box.corner_radius_bottom_right = Palette.px(4)
		t.set_stylebox("normal", spec[0], box)
	_label_variation(t, "ChatNote", null, Palette.px(11), Palette.muted)


static func _buttons(t: Theme, f: Dictionary) -> void:
	for type: String in ["Button", "OptionButton", "MenuButton"]:
		_button_styles(t, type, Palette.button, Palette.button_hover, Palette.track, 14, 14, 10)
		_button_colors(t, type, Palette.ink)
		t.set_font("font", type, f["semi"] as Font)
		t.set_font_size("font_size", type, Palette.px(15))
	t.set_constant("h_separation", "Button", Palette.px(12))
	var heading := f["heading"] as Font
	var semi := f["semi"] as Font

	_button_variation(t, "PrimaryButton", Palette.primary, Palette.primary_pressed,
			Palette.primary_pressed, Palette.surface, 14)
	_font_for(t, "PrimaryButton", heading, 16)
	t.set_stylebox("disabled", "PrimaryButton", _box(Palette.track, 14, 14, 10))
	t.set_color("font_disabled_color", "PrimaryButton", Palette.muted)
	_button_variation(t, "AccentButton", Palette.accent, Palette.accent_pressed,
			Palette.accent_pressed, Palette.surface, 16)
	_font_for(t, "AccentButton", heading, 17)
	t.set_stylebox("disabled", "AccentButton", _box(Palette.DARK_SURFACE_ALT, 16, 14, 10))
	t.set_color("font_disabled_color", "AccentButton", Palette.DARK_MUTED)
	_age_up(t, heading)
	# Actions on a hobby card: sage Practice, honey Compete; both go flat grey when used up.
	_button_variation(t, "CardAction", Palette.primary, Palette.primary_pressed,
			Palette.primary_pressed, Palette.surface, 12, 10, 8)
	_button_variation(t, "CompeteButton", Palette.honey_tint, Palette.honey_pressed,
			Palette.honey_pressed, Palette.honey_text, 12, 10, 8)
	for action: String in ["CardAction", "CompeteButton"]:
		_font_for(t, action, f["bold"] as Font, 14)
		t.set_stylebox("disabled", action, _box(Palette.bg, 12, 10, 8))
		t.set_color("font_disabled_color", action, Palette.faint)
	# Inline text action: no fill, sage text.
	_flat_button(t, "TextButton", Palette.primary, Palette.primary_pressed)
	_font_for(t, "TextButton", semi, 13)
	# Back chevron in page headers.
	_flat_button(t, "IconButton", Palette.ink, Palette.primary)
	_flat_button(t, "IconButtonOnDark", Palette.ON_DARK, Palette.GOLD)
	# Bottom nav item on the Life screen: icon over a small label.
	_flat_button(t, "NavButton", Palette.muted, Palette.ink)
	_font_for(t, "NavButton", semi, 11)
	t.set_constant("h_separation", "NavButton", Palette.px(4))
	_button_variation(t, "ChoiceButton", Palette.surface_alt, Palette.button,
			Palette.primary_tint, Palette.ink, 14, 14, 14)
	# The last action with a person, pinned under the sheet's actions.
	_button_variation(t, "RecentChoiceButton", Palette.primary_tint, Palette.primary_tint,
			Palette.track if Palette.dark else Palette.SAGE_LIGHT, Palette.ink, 14, 14, 14)
	for key: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color",
			"icon_hover_pressed_color", "icon_focus_color"]:
		t.set_color(key, "RecentChoiceButton", Palette.primary_pressed)
	t.set_constant("icon_max_width", "RecentChoiceButton", Palette.px(16))
	_button_variation(t, "CardButton", Palette.surface, Palette.button,
			Palette.primary_tint, Palette.ink, 14, 14, 12)
	t.set_constant("h_separation", "CardButton", Palette.px(12))
	# Row inside a list card: no fill; the left padding leaves room for the tinted icon square.
	_button_variation(t, "RowButton", Color.TRANSPARENT, Color.TRANSPARENT,
			Palette.primary_tint, Palette.ink, 14, 14, 10)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		(t.get_stylebox(state, "RowButton") as StyleBoxFlat).content_margin_left = Palette.px(62)
	_font_for(t, "RowButton", semi, 15)
	for key: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color",
			"icon_hover_pressed_color", "icon_focus_color"]:
		t.set_color(key, "RowButton", Palette.faint)
	t.set_constant("icon_max_width", "RowButton", Palette.px(16))
	# Small action on a light card (person actions, exam hint).
	_button_variation(t, "SoftButton", Palette.bg, Palette.button, Palette.track, Palette.ink, 12)
	_font_for(t, "SoftButton", semi, 13)
	_button_variation(t, "DarkButton", Palette.DARK_SURFACE, Palette.DARK_SURFACE_ALT,
			Palette.DARK_SURFACE_ALT, Palette.ON_DARK, 16)
	_font_for(t, "DarkButton", semi, 15)
	_button_variation(t, "DarkSmallButton", Palette.DARK_SURFACE_ALT, Palette.DARK_SURFACE,
			Palette.DARK_SURFACE, Palette.ON_DARK, 12)
	_font_for(t, "DarkSmallButton", semi, 13)
	_button_variation(t, "LightSmallButton", Palette.surface, Palette.surface_alt,
			Palette.button, Palette.ink, 12)
	_font_for(t, "LightSmallButton", semi, 13)
	# Selectable tile (birth country): sage tint when picked.
	_button_variation(t, "SelectCard", Palette.surface, Palette.surface, Palette.primary_tint,
			Palette.ink, 12, 12, 8)
	for state: String in ["pressed", "hover_pressed"]:
		var ring := t.get_stylebox(state, "SelectCard") as StyleBoxFlat
		ring.set_border_width_all(Palette.px(2))
		ring.border_color = Palette.primary
	# Small sage-tinted action (Randomize).
	_button_variation(t, "TintSmallButton", Palette.primary_tint, Palette.primary_tint,
			Palette.track if Palette.dark else Palette.SAGE_LIGHT, Palette.primary, 10, 12, 0)
	_font_for(t, "TintSmallButton", semi, 13)
	# Dropdown that looks like a text field.
	_button_variation(t, "FieldButton", Palette.surface, Palette.surface, Palette.surface_alt,
			Palette.ink, 12, 12, 0)
	t.set_type_variation("FieldButton", "OptionButton")
	_font_for(t, "FieldButton", f["body"] as Font, 15)
	# The same field on a white bar (new life city choice): page-coloured.
	_button_variation(t, "FieldButtonOnSurface", Palette.bg, Palette.bg, Palette.surface_alt,
			Palette.ink, 12, 10, 0)
	t.set_type_variation("FieldButtonOnSurface", "OptionButton")
	_font_for(t, "FieldButtonOnSurface", semi, 14)
	_button_variation(t, "PadButton", Palette.DARK_SURFACE_ALT, Palette.DARK_SURFACE_ALT,
			Palette.DARK_SURFACE, Palette.ON_DARK, 14, 14, 0)
	_font_for(t, "PadButton", semi, 14)
	_button_variation(t, "HintButton", Palette.bg, Palette.bg, Palette.button, Palette.ink,
			14, 18, 0)
	_font_for(t, "HintButton", semi, 15)
	# Translucent buttons on the sage menu.
	var ghost := Color(1, 1, 1, 0.24)
	var soft := Color(1, 1, 1, 0.14)
	_button_variation(t, "GhostButton", ghost, Color(1, 1, 1, 0.32), Color(1, 1, 1, 0.32),
			Palette.ON_DARK, 18)
	_font_for(t, "GhostButton", heading, 17)
	_button_variation(t, "ContinueCard", Palette.surface, Palette.surface, Palette.primary_tint,
			Palette.ink, 18, 16, 14)
	_button_variation(t, "GhostSoftButton", soft, ghost, ghost, Palette.ON_DARK, 14)
	_font_for(t, "GhostSoftButton", semi, 14)
	_button_variation(t, "GhostPill", soft, ghost, ghost, Palette.ON_DARK, PILL, 14, 0)
	_font_for(t, "GhostPill", f["bold"] as Font, 14)
	# Floating "Latest" pill: jumps the feed back to the newest year.
	_button_variation(t, "LatestPill", Palette.surface, Palette.surface, Palette.surface_alt,
			Palette.primary, PILL, 14, 7)
	_font_for(t, "LatestPill", f["bold"] as Font, 13)
	for state: String in STATES:
		(t.get_stylebox(state, "LatestPill") as StyleBoxFlat).shadow_color = Color(0, 0, 0, 0.14)
		(t.get_stylebox(state, "LatestPill") as StyleBoxFlat).shadow_size = Palette.px(8)
	# Floating "Repeat: …" pill over the feed.
	_button_variation(t, "RepeatPill", Palette.ink, Palette.ink, Palette.DARK_SURFACE_ALT,
			Palette.surface, PILL, 16, 9)
	_font_for(t, "RepeatPill", f["bold"] as Font, 14)
	for state: String in STATES:
		(t.get_stylebox(state, "RepeatPill") as StyleBoxFlat).shadow_color = Color(0, 0, 0, 0.18)
		(t.get_stylebox(state, "RepeatPill") as StyleBoxFlat).shadow_size = Palette.px(8)
	# Chips (prestige tabs, branch names): sage when selected.
	_button_variation(t, "ChipDark", Palette.DARK_SURFACE, Palette.DARK_SURFACE,
			Palette.SAGE, Palette.ON_DARK, PILL, 14, 0)
	_font_for(t, "ChipDark", semi, 13)
	# Segmented choice (Appearance): the picked segment is a raised card on the track.
	_button_variation(t, "SegmentButton", Color.TRANSPARENT, Color.TRANSPARENT,
			Palette.surface, Palette.muted, 9, 11, 0)
	for state: String in ["pressed", "hover_pressed"]:
		var raised := t.get_stylebox(state, "SegmentButton") as StyleBoxFlat
		raised.shadow_color = Color(0, 0, 0, 0.18)
		raised.shadow_size = Palette.px(2)
	t.set_color("font_pressed_color", "SegmentButton", Palette.ink)
	t.set_color("font_hover_pressed_color", "SegmentButton", Palette.ink)
	_font_for(t, "SegmentButton", f["bold"] as Font, 13)
	# Segmented choice in a form (custom life gender): the picked segment fills sage.
	_button_variation(t, "FillSegment", Color.TRANSPARENT, Palette.surface_alt,
			Palette.primary, Palette.ink, 10, 10, 0)
	for key: String in ["font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(key, "FillSegment", Palette.surface)
	_font_for(t, "FillSegment", semi, 15)
	_minigame_buttons(t, f)

	var suffix := "_dark" if Palette.dark else ""
	var toggle_on := load("res://assets/icons/toggle_on%s.svg" % suffix) as Texture2D
	var toggle_off := load("res://assets/icons/toggle_off%s.svg" % suffix) as Texture2D
	t.set_icon("checked", "CheckButton", toggle_on)
	t.set_icon("unchecked", "CheckButton", toggle_off)
	t.set_icon("checked_disabled", "CheckButton", toggle_on)
	t.set_icon("unchecked_disabled", "CheckButton", toggle_off)
	for type: String in ["CheckBox", "CheckButton"]:
		_button_colors(t, type, Palette.ink)
		t.set_font("font", type, semi)
		t.set_font_size("font_size", type, Palette.px(14))
		var empty := StyleBoxEmpty.new()
		for state: String in STATES:
			t.set_stylebox(state, type, empty)


# 84 px terracotta circle with a 5 px ring in the page colour, raised over the nav bar.
static func _age_up(t: Theme, heading: Font) -> void:
	t.set_type_variation("AgeUpButton", "Button")
	for spec: Array in [["normal", Palette.accent], ["hover", Palette.accent],
			["pressed", Palette.accent_pressed], ["hover_pressed", Palette.accent_pressed],
			["disabled", Palette.track], ["focus", Color.TRANSPARENT]]:
		var box := _box(spec[1] as Color, 40, 0, 0)
		# Room above the label for the arrow (a child of the button, see life_screen.tscn).
		box.content_margin_top = Palette.px(24)
		box.set_border_width_all(Palette.px(5))
		box.border_color = Palette.bg
		# Floats over the feed: a soft shadow below, as in the design.
		box.shadow_color = Color(0, 0, 0, 0.5) if Palette.dark else Color(Palette.ink, 0.22)
		box.shadow_size = Palette.px(10)
		box.shadow_offset = Vector2(0, Palette.px(4))
		if spec[0] == "focus":
			box.draw_center = false
			box.border_color = Palette.primary
			box.shadow_size = 0
		t.set_stylebox(spec[0], "AgeUpButton", box)
	_button_colors(t, "AgeUpButton", Palette.surface)
	_font_for(t, "AgeUpButton", heading, 14)
	t.set_constant("h_separation", "AgeUpButton", Palette.px(2))


static func _panels(t: Theme) -> void:
	t.set_stylebox("panel", "PanelContainer", _box(Palette.surface, 14, 14, 14))
	t.set_stylebox("panel", "Panel", _box(Palette.bg, 0, 0, 0))
	var specs := [
		# name, colour, radius, pad x, pad y
		["Screen", Palette.bg, 0, 0, 0],
		["PageScreen", Palette.bg, 0, 0, 0],
		["DarkFill", Palette.DARK_BG, 0, 0, 0],
		["MenuScreen", Palette.menu_bg, 0, 24, 30],
		["DarkScreen", Palette.DARK_BG, 0, 20, 28],
		["Card", Palette.surface, 18, 18, 18],
		["DarkCard", Palette.DARK_BG, 18, 18, 18],
		["DarkTile", Palette.DARK_SURFACE, 16, 14, 14],
		["TintCard", Palette.primary_tint, 14, 14, 14],
		["SoftCard", Palette.surface_alt, 12, 10, 10],
		["ListCard", Palette.surface, 14, 0, 0],
		["Pill", Palette.primary_tint, PILL, 10, 4],
		["PillMuted", Palette.bg, PILL, 10, 6],
		["LifeChip", Palette.bg, PILL, 10, 0],
		["PillOnDark", Palette.DARK_SURFACE, PILL, 10, 5],
		["PillDark", Palette.DARK_SURFACE_ALT, PILL, 12, 0],
		["StatTile", Palette.DARK_SURFACE, 14, 10, 12],
		["ChipBlue", Palette.tones["fame"][0], PILL, 10, 4],
		["WhiteScreen", Palette.surface, 0, 0, 0],
		["PrisonScreen", Color("#3E3732"), 0, 20, 12],
		["PrisonScreenFlush", Color("#3E3732"), 0, 0, 0],
		["StatTileWide", Palette.DARK_SURFACE, 14, 14, 14],
		["AvatarLove", Palette.tones["love"][0], PILL, 0, 0],
		["ChipLight", Palette.surface, PILL, 10, 4],
		["GenerationCard", Palette.surface, 16, 12, 12],
		["Avatar", Palette.primary, 16, 0, 0],
		["AvatarSmall", Palette.primary, 12, 0, 0],
		["AvatarMenu", Palette.primary, 14, 0, 0],
		["AvatarMale", Palette.tones["male"][0], 16, 0, 0],
		["AvatarFemale", Palette.tones["female"][0], 16, 0, 0],
		["AvatarMenuMale", Palette.tones["male"][0], 14, 0, 0],
		["AvatarMenuFemale", Palette.tones["female"][0], 14, 0, 0],
		["Tile", Palette.bg, 12, 0, 0],
		["TintTile", Palette.primary_tint, 12, 0, 0],
		["TileMale", Palette.tones["male"][0], 12, 0, 0],
		["TileFemale", Palette.tones["female"][0], 12, 0, 0],
		["TileMuted", Palette.button, 12, 0, 0],
		["Badge", Palette.primary_tint, 12, 0, 0],
		["BadgeMuted", Palette.track, 12, 0, 0],
		["NavBar", Palette.surface, 0, 6, 0],
		["NavPill", Palette.primary_tint, PILL, 0, 0],
		["ChipPositive", Palette.success_tint, 8, 10, 4],
		["ChipNegative", Palette.danger_tint, 8, 10, 4],
		["ChipNeutral", Palette.bg, 8, 10, 4],
		["LevelBeginner", Palette.track, 6, 8, 2],
		["LevelSkilled", Palette.success_tint, 6, 8, 2],
		["LevelExpert", Palette.gold_tint, 6, 8, 2],
		["HobbyCard", Palette.surface_alt, 18, 14, 14],
		["SegmentBar", Palette.track, 12, 3, 3],
		["SegmentTrack", Palette.surface, 14, 4, 4],
		["IconTile", Palette.primary_tint, 14, 0, 0],
		["IconTileAccent", Palette.tones["crime"][0], 14, 0, 0],
		["GridFrame", Palette.DARK_SURFACE_ALT, 12, 3, 3],
	]
	for s: Array in specs:
		_panel_variation(t, s[0], _box(s[1] as Color, s[2], s[3], s[4]))
	var nav := t.get_stylebox("panel", "NavBar") as StyleBoxFlat
	nav.content_margin_top = Palette.px(6)
	nav.content_margin_bottom = Palette.px(14)
	nav.border_width_top = 1
	nav.border_color = Palette.track
	# Life header: 20 px sides and top, 14 px below.
	var header := _box(Palette.surface, 0, 20, 20)
	header.content_margin_bottom = Palette.px(14)
	_panel_variation(t, "HeaderBar", header)
	# Page header: back chevron hugs the left edge.
	var page := _box(Palette.surface, 0, 20, 12)
	page.content_margin_left = Palette.px(8)
	_panel_variation(t, "PageHeader", page)
	# Section header in the Life screen (no back chevron: the tab bar and swipes go back).
	var section := _box(Palette.surface, 0, 20, 18)
	section.content_margin_bottom = Palette.px(14)
	_panel_variation(t, "SectionHeader", section)
	var dark_page := page.duplicate() as StyleBoxFlat
	dark_page.bg_color = Palette.DARK_BG
	_panel_variation(t, "PageHeaderOnDark", dark_page)
	# Bottom action bar (exam, new life): white strip.
	var bar := _box(Palette.surface, 0, 20, 12)
	bar.content_margin_bottom = Palette.px(24)
	_panel_variation(t, "BottomBar", bar)
	var quiz := _box(Palette.surface, 0, 20, 12)
	quiz.content_margin_bottom = Palette.px(14)
	_panel_variation(t, "QuizHeader", quiz)
	var sheet := _box(Palette.surface, 0, 20, 12)
	sheet.content_margin_bottom = Palette.px(28)
	sheet.corner_radius_top_left = Palette.px(24)
	sheet.corner_radius_top_right = Palette.px(24)
	_panel_variation(t, "Sheet", sheet)
	t.set_type_variation("ChatArea", "ScrollContainer")
	t.set_stylebox("panel", "ChatArea", _box(Palette.bg, 0, 16, 16))
	var toast := _box(Palette.DARK_BG, PILL, 16, 10)
	toast.bg_color.a = 0.94
	_panel_variation(t, "Toast", toast)


static func _bars(t: Theme) -> void:
	t.set_stylebox("background", "ProgressBar", _box(Palette.track, 4, 0, 0))
	t.set_stylebox("fill", "ProgressBar", _box(Palette.attribute, 4, 0, 0))
	t.set_color("font_color", "ProgressBar", Palette.ink)
	var fills := Palette.stat_colors.duplicate()
	fills["high"] = Palette.primary
	fills["interest"] = Palette.looks
	for key: String in fills:
		var name := "StatBar_" + key
		t.set_type_variation(name, "ProgressBar")
		t.set_stylebox("fill", name, _box(fills[key] as Color, 4, 0, 0))
	t.set_stylebox("background", "StatBar_interest", _box(Palette.interest_track, 4, 0, 0))
	# Bars on dark cards.
	t.set_type_variation("DarkBar", "ProgressBar")
	t.set_stylebox("background", "DarkBar", _box(Color("#57504A"), 4, 0, 0))
	t.set_stylebox("fill", "DarkBar", _box(Palette.SAGE_SOFT, 4, 0, 0))
	t.set_type_variation("GoldBar", "DarkBar")
	t.set_stylebox("fill", "GoldBar", _box(Palette.GOLD, 4, 0, 0))


static func _inputs(t: Theme) -> void:
	for type: String in ["LineEdit", "TextEdit", "SpinBox"]:
		t.set_stylebox("normal", type, _box(Palette.surface, 12, 12, 10))
		t.set_stylebox("read_only", type, _box(Palette.surface_alt, 12, 12, 10))
		t.set_stylebox("focus", type, _focus(12))
		t.set_color("font_color", type, Palette.ink)
		t.set_color("font_placeholder_color", type, Palette.muted)
		t.set_color("caret_color", type, Palette.primary)
		t.set_color("selection_color", type, Palette.primary_tint)
	# Search: a white field (SearchField panel) holding an icon, a bare input and a clear button.
	var search := _box(Palette.surface, 12, 12, 0)
	search.content_margin_right = Palette.px(4)
	_panel_variation(t, "SearchField", search)
	t.set_type_variation("SearchInput", "LineEdit")
	for state: String in ["normal", "focus", "read_only"]:
		t.set_stylebox(state, "SearchInput", StyleBoxEmpty.new())
	t.set_font_size("font_size", "SearchInput", Palette.px(15))
	# Flags: rounded clip with a faint outline; the globe stands in for "anywhere".
	_panel_variation(t, "FlagClip", _box(Color.WHITE, 4, 0, 0))
	var outline := _box(Color.TRANSPARENT, 4, 0, 0)
	outline.draw_center = false
	outline.set_border_width_all(1)
	outline.border_color = Color(Palette.ink, 0.12)
	t.set_type_variation("FlagOutline", "Panel")
	t.set_stylebox("panel", "FlagOutline", outline)
	_panel_variation(t, "GlobeBadge", _box(Palette.primary, 4, 0, 0))


static func _misc(t: Theme) -> void:
	var grabber := _box(Color(Palette.muted, 0.35), 3, 0, 0)
	for type: String in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", type, _box(Color.TRANSPARENT, 3, 2, 2))
		t.set_stylebox("grabber", type, grabber)
		t.set_stylebox("grabber_highlight", type, grabber)
		t.set_stylebox("grabber_pressed", type, grabber)
	# Sliders (custom life birth year): a thin track filled sage up to a ring grabber.
	var suffix := "_dark" if Palette.dark else ""
	var slider := _box(Palette.track, 3, 0, 0)
	slider.content_margin_top = Palette.px(3)
	slider.content_margin_bottom = Palette.px(3)
	t.set_stylebox("slider", "HSlider", slider)
	var filled := _box(Palette.primary, 3, 0, 0)
	t.set_stylebox("grabber_area", "HSlider", filled)
	t.set_stylebox("grabber_area_highlight", "HSlider", filled)
	var grabber_icon := load("res://assets/icons/grabber%s.svg" % suffix) as Texture2D
	for key: String in ["grabber", "grabber_highlight", "grabber_disabled"]:
		t.set_icon(key, "HSlider", grabber_icon)
	var line := StyleBoxLine.new()
	line.color = Palette.track
	line.thickness = 2
	t.set_stylebox("separator", "HSeparator", line)
	t.set_constant("separation", "HSeparator", Palette.px(8))
	for type: String in ["PopupMenu", "PopupPanel", "TooltipPanel"]:
		t.set_stylebox("panel", type, _box(Palette.surface, 18, 14, 12))
	t.set_color("font_color", "PopupMenu", Palette.ink)
	t.set_color("font_hover_color", "PopupMenu", Palette.ink)
	t.set_stylebox("hover", "PopupMenu", _box(Palette.primary_tint, 8, 8, 4))
	t.set_color("font_color", "TooltipLabel", Palette.ink)
	# Dialogs (confirmations): one white card with the title inside it, no grey frame.
	var frame := _box(Palette.surface, 18, 0, 0)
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
	t.set_color("title_color", "Window", Palette.ink)
	t.set_constant("title_height", "Window", Palette.px(40))
	t.set_icon("close", "Window", PlaceholderTexture2D.new())
	t.set_icon("close_pressed", "Window", PlaceholderTexture2D.new())
	# The dialog's own viewport clears to the app background, so the panel must paint the
	# card colour. Square corners stay inside the frame's rounding (6px inset).
	var inside := StyleBoxFlat.new()
	inside.bg_color = Palette.surface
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
		"Answer": [Palette.surface, Palette.ink, 14],
		"AnswerRight": [Palette.success_tint, Palette.ink, 14],
		"AnswerWrong": [Palette.danger_tint, Palette.ink, 14],
		"ReplyButton": [Palette.surface_alt, Palette.ink, 14],
		"TileFloor": [Color("#5E5550"), Palette.ON_DARK, 6],
		"TileWall": [Palette.DARK_BG, Palette.DARK_MUTED, 6],
		"TileSeen": [Color("#5C3A2E"), Palette.ON_DARK, 6],
		"TilePreview": [Color("#6E5F43"), Palette.ON_DARK, 6],
		"TileExit": [Color("#93BBA0"), Palette.LIGHT_INK, 6],
		"TileYou": [Palette.SAGE_SOFT, Palette.LIGHT_INK, 6],
		"TileGuard": [Color("#C98470"), Palette.LIGHT_INK, 6],
		"OptionDark": [Palette.DARK_SURFACE, Palette.ON_DARK, 12],
		"NodeOwned": [Color("#4E7A5E"), Palette.ON_DARK, 16],
		"NodeAvailable": [Color("#355C4E"), Palette.ON_DARK, 16],
		"NodeLocked": [Palette.DARK_SURFACE, Palette.DARK_MUTED, 16],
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
	t.set_stylebox("pressed", "OptionDark", _box(Palette.SAGE, 12, 12, 8))
	t.set_stylebox("hover_pressed", "OptionDark", _box(Palette.SAGE, 12, 12, 8))
	_font_for(t, "OptionDark", f["body"] as Font, 12)
	for name: String in ["NodeOwned", "NodeAvailable", "NodeLocked"]:
		_font_for(t, name, f["body"] as Font, 11)
		# Room on top for the node name, a child label (see prestige_screen.gd).
		for state: String in STATES:
			var box := t.get_stylebox(state, name) as StyleBoxFlat
			box.content_margin_top = Palette.px(30)
			box.content_margin_left = Palette.px(8)
			box.content_margin_right = Palette.px(8)


# italic: a synthetic slant (the fonts have no italic files).
static func _font(path: String, weight: int, spacing := 0, italic := false) -> FontVariation:
	var f := FontVariation.new()
	f.base_font = load(path) as FontFile
	f.variation_opentype = {WGHT: weight}
	f.spacing_glyph = spacing
	if italic:
		f.variation_transform = Transform2D(Vector2(1.0, 0.2), Vector2(0.0, 1.0), Vector2.ZERO)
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
	b.border_color = Palette.primary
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
