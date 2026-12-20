class_name JournalTheme
extends RefCounted
## Builds the app's Theme from the current Palette colours and the fonts in assets/fonts, and
## keeps one per paper skin. Sizes are the design's CSS px (390 px wide phone) scaled to the
## 720 px viewport by Palette.px(). ui/theme.tres is the default skin saved to disk
## (tools/build_theme.gd), for the editor and the first frame.

const TITLE_FONT := "res://assets/fonts/Lora.ttf"
const TITLE_ITALIC_FONT := "res://assets/fonts/LoraItalic.ttf"
const BODY_FONT := "res://assets/fonts/Inter.ttf"
const HAND_FONT := "res://assets/fonts/Caveat.ttf"
## OpenType "wght" axis tag as an int.
const WGHT := 0x77676874
const PILL := 999
const STATES: Array[String] = ["normal", "hover", "pressed", "hover_pressed", "disabled"]
const FONT_COLORS: Array[String] = ["font_color", "font_hover_color", "font_pressed_color",
		"font_hover_pressed_color", "font_focus_color"]
const ICON_COLORS: Array[String] = ["icon_normal_color", "icon_hover_color",
		"icon_pressed_color", "icon_hover_pressed_color", "icon_focus_color"]

static var _cache: Dictionary = {}  # "adult_dark" -> Theme


## The theme for the current palette, built once per skin.
static func current() -> Theme:
	var key := Palette.skin + ("_dark" if Palette.dark else "")
	if not _cache.has(key):
		_cache[key] = build()
	return _cache[key]


static func build() -> Theme:
	var t := Theme.new()
	var f := {
		"body": _font(BODY_FONT, 400),
		"medium": _font(BODY_FONT, 500),
		"semi": _font(BODY_FONT, 600),
		"bold": _font(BODY_FONT, 700),
		"over": _font(BODY_FONT, 700, 2),
		"title": _font(TITLE_FONT, 500),
		"story": _font(TITLE_FONT, 400),
		"italic": _font(TITLE_ITALIC_FONT, 400),
		"news": _font(BODY_FONT, 400, 0, true),
		"hand": _font(HAND_FONT, 600),
	}
	t.default_font = f["body"]
	t.default_font_size = Palette.px(14)
	_labels(t, f)
	_lines(t, f)
	_buttons(t, f)
	_choices(t, f)
	_minigames(t, f)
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
		["Display", "title", 56, Palette.accent_text],
		["BirthdayNumber", "title", 88, Palette.on_accent],
		["BigNumber", "title", 32, Palette.ink],
		["StatValue", "title", 22, Palette.ink],
		["Title", "title", 26, Palette.ink],
		["Heading", "title", 24, Palette.accent_text],
		["Subheading", "title", 20, Palette.ink],
		["CardTitle", "title", 19, Palette.ink],
		["SmallHeading", "semi", 15, Palette.ink],
		["Question", "title", 22, Palette.ink],
		["Money", "bold", 15, Palette.positive],
		["Gold", "bold", 15, Palette.gold_text],
		["AvatarLabel", "title", 20, Palette.accent_text],
		["AvatarLabelMale", "title", 20, Palette.tones["male"][1]],
		["AvatarLabelFemale", "title", 20, Palette.tones["female"][1]],
		["TileLabel", "bold", 13, Palette.accent_text],
		["TileLabelMale", "bold", 13, Palette.tones["male"][1]],
		["TileLabelFemale", "bold", 13, Palette.tones["female"][1]],
		["Body", "body", 14, Palette.ink],
		["SheetText", "body", 15, Palette.ink],
		["ConfirmText", "body", 15, Palette.muted],
		["EventText", "story", 18, Palette.ink],
		["EventTag", "bold", 12, Palette.accent_text],
		["Tagline", "italic", 16, Palette.muted],
		["Handwriting", "hand", 19, Palette.ink],
		["RowTitle", "semi", 14, Palette.ink],
		["RowTitleDanger", "semi", 14, Palette.negative],
		["RowTitlePicked", "semi", 14, Palette.accent_text],
		["Strong", "semi", 14, Palette.ink],
		["StatLabel", "semi", 13, Palette.ink],
		["StatLabelMuted", "semi", 12.5, Palette.muted],
		["Caption", "body", 12.5, Palette.muted],
		["Small", "body", 12.5, Palette.muted],
		["Tiny", "body", 11.5, Palette.muted],
		["NewsText", "news", 13, Palette.muted],
		["SectionLabel", "over", 11, Palette.accent_text],
		["CapsMuted", "over", 10.5, Palette.muted],
		["LinkLabel", "semi", 13, Palette.accent_text],
		["FieldLabel", "over", 11, Palette.accent_text],
		["GoldChip", "semi", 12.5, Palette.gold_text],
		["ChipLabel", "semi", 12, Palette.accent_text],
		["NavTab", "medium", 12, Palette.muted],
		["NavTabActive", "semi", 12, Palette.accent_text],
		["ChipPositiveText", "semi", 12.5, Palette.positive],
		["ChipNegativeText", "semi", 12.5, Palette.negative],
		["ChipNeutralText", "semi", 12.5, Palette.neutral_text],
		["ChipRelationText", "semi", 12.5, Palette.relation_text],
		["Warning", "semi", 12.5, Palette.warning],
		["Danger", "semi", 12.5, Palette.negative],
		["HintGood", "semi", 11.5, Palette.positive],
		["HintRisky", "semi", 11.5, Palette.warning],
		["HintBad", "semi", 11.5, Palette.negative],
		["HintPlain", "semi", 11.5, Palette.muted],
		["StampText", "over", 11, Palette.stamp],
		["StampTextGood", "over", 11, Palette.positive],
		["TierLabel", "bold", 10.5, Palette.gold_text],
		["ToastText", "semi", 13.5, Palette.bg],
		["OnAccent", "semi", 12, Palette.on_accent],
		["OnAccentCaps", "over", 11, Color(Palette.on_accent, 0.85)],
		["RecapAge", "title", 100, Palette.on_accent],
		["RecapStage", "bold", 13, Color("#1F2430")],
		["PolaroidText", "hand", 16, Color("#1F2430")],
		["BadgeText", "bold", 11, Color("#2A1E08")],
		["RoomTagText", "semi", 12, Palette.ink],
		["ThoughtText", "italic", 13, Palette.ink],
		["MiniPositiveText", "semi", 11, Palette.positive],
		["MiniNegativeText", "semi", 11, Palette.negative],
		["MiniNeutralText", "semi", 11, Palette.neutral_text],
		["LifeName", "title", 20, Palette.ink],
		["LifeAge", "title", 20, Palette.accent_text],
		["Place", "medium", 12.5, Palette.muted],
		["PlaceLocked", "medium", 12.5, Palette.negative],
		["BankCaps", "over", 9.5, Palette.muted],
		["BankValue", "bold", 16, Palette.positive],
		["LifeStat", "semi", 13.5, Palette.ink],
		["StatDelta", "bold", 11.5, Palette.ink],
		["NeedLabel", "semi", 12, Palette.ink],
		["LogTitle", "semi", 13.5, Palette.ink],
		["LogCount", "medium", 13.5, Palette.muted],
		["LogAge", "semi", 12, Palette.muted],
		["LogAgeNow", "semi", 12, Palette.warning],
		["LogText", "body", 14, Palette.ink],
		["LogTextNow", "semi", 14, Palette.ink],
		["LogYear", "over", 11, Palette.accent_text],
		["LogYearTone", "semi", 11, Palette.muted],
		["CardText", "story", 16.5, Palette.ink],
		["CardPerson", "semi", 13, Palette.ink],
		["CardNote", "body", 12, Palette.muted],
		["CardNoteGood", "semi", 12, Palette.positive],
		["CardNoteBad", "semi", 12, Palette.negative],
		["CardNotePlain", "semi", 12, Palette.muted],
		["ChoiceNumber", "bold", 12.5, Palette.accent_text],
		["ChoiceText", "medium", 14, Palette.ink],
		["ChoiceTextDanger", "medium", 14, Palette.negative],
		["SettingLabel", "semi", 14.5, Palette.ink],
		["NodeCost", "bold", 12, Palette.muted],
		["NodeOwnedText", "bold", 12, Palette.positive],
		["NodeAvailableText", "bold", 12, Palette.accent_text],
		["HeirName", "bold", 15, Palette.on_accent],
		["ChosenTitle", "title", 24, Palette.ink],
		["RecapTitle", "title", 21, Palette.ink],
		["StampSmall", "over", 9.5, Palette.stamp],
		["QuietTitle", "title", 17, Palette.ink],
		["BigStampText", "over", 12, Palette.stamp],
		["BigStampTextGood", "over", 12, Palette.positive],
	]
	for s: Array in specs:
		_label(t, s[0], f[s[1]] as Font, s[2], s[3] as Color)
	for s: Array in [["Body", 2], ["SheetText", 4], ["ConfirmText", 4], ["EventText", 3], ["Tagline", 3],
			["Caption", 1], ["NewsText", 3], ["Question", 3], ["CardText", 3], ["LogText", 2],
			["LogTextNow", 2], ["PolaroidText", -4]]:
		t.set_constant("line_spacing", s[0], Palette.px(s[1]))


# Life log lines, chat bubbles and other labels with their own box.
static func _lines(t: Theme, f: Dictionary) -> void:
	# Year header in the full life log: a rule above it starts the year.
	_label(t, "AgeLabel", f["over"] as Font, 11.5, Palette.accent_text)
	var year := _box(Color.TRANSPARENT, 0, 0, 0)
	year.content_margin_top = Palette.px(12)
	year.content_margin_bottom = Palette.px(3)
	t.set_stylebox("normal", "AgeLabel", year)
	_label(t, "LogLine", f["body"] as Font, 14, Palette.ink)
	t.set_constant("line_spacing", "LogLine", Palette.px(3))
	var line := _box(Color.TRANSPARENT, 0, 0, 0)
	line.content_margin_top = Palette.px(3)
	line.content_margin_bottom = Palette.px(3)
	t.set_stylebox("normal", "LogLine", line)
	# Date chat: their lines on card paper, mine in the accent colour.
	for spec: Array in [["BubbleThem", Palette.surface, Palette.ink, true],
			["BubbleMe", Palette.primary, Palette.on_accent, false]]:
		_label(t, spec[0], f["body"] as Font, 14.5, spec[2] as Color)
		t.set_constant("line_spacing", spec[0], Palette.px(2))
		var box := _box(spec[1] as Color, 16, 13, 9)
		if spec[3]:
			_outline(box, Palette.line)
			box.corner_radius_bottom_left = Palette.px(4)
		else:
			box.corner_radius_bottom_right = Palette.px(4)
		t.set_stylebox("normal", spec[0], box)
	_label(t, "Feedback", f["body"] as Font, 14, Palette.ink)
	t.set_constant("line_spacing", "Feedback", Palette.px(2))
	t.set_stylebox("normal", "Feedback", _outline(_box(Palette.surface, 12, 14, 12), Palette.line))


static func _buttons(t: Theme, f: Dictionary) -> void:
	var semi := f["semi"] as Font
	for type: String in ["Button", "OptionButton", "MenuButton"]:
		_button_styles(t, type, Palette.surface_alt, Palette.button, 9, 12, 10, Palette.border)
		_button_colors(t, type, Palette.accent_text)
		t.set_font("font", type, semi)
		t.set_font_size("font_size", type, Palette.px(14))
	t.set_constant("h_separation", "Button", Palette.px(8))
	# The one main action of a screen: an accent pill.
	_button(t, "PrimaryButton", Palette.primary, Palette.primary_pressed, Palette.on_accent, 26)
	_font_for(t, "PrimaryButton", semi, 15)
	t.set_stylebox("disabled", "PrimaryButton", _box(Palette.line, 26, 14, 10))
	t.set_color("font_disabled_color", "PrimaryButton", Palette.muted)
	_button(t, "DangerButton", Palette.surface_alt, Palette.danger_tint, Palette.negative, 9, 12,
			10, Palette.border)
	# Small outlined actions beside text.
	_button(t, "BalanceButton", Palette.gold_tint, Palette.gold_tint, Palette.gold_text, PILL, 12, 5)
	_font_for(t, "BalanceButton", semi, 13)
	# Drawn slimmer than the 44 px it can be tapped on.
	for state: String in STATES:
		var slim := t.get_stylebox(state, "BalanceButton") as StyleBoxFlat
		slim.expand_margin_top = -Palette.px(8)
		slim.expand_margin_bottom = -Palette.px(8)
	_button(t, "HeirButton", Palette.primary, Palette.primary_pressed, Palette.on_accent, 14, 14, 8)
	_button(t, "SmallButton", Palette.surface_alt, Palette.button, Palette.accent_text, 9, 12, 6,
			Palette.border)
	_font_for(t, "SmallButton", semi, 13)
	_button(t, "CardAction", Palette.primary, Palette.primary_pressed, Palette.on_accent, 22, 12, 8)
	_font_for(t, "CardAction", semi, 14)
	_button(t, "CompeteButton", Palette.surface_alt, Palette.button, Palette.accent_text, 9, 12, 8,
			Palette.border)
	for action: String in ["CardAction", "CompeteButton"]:
		var flat := _outline(_box(Color.TRANSPARENT, 9, 12, 8), Palette.line)
		t.set_stylebox("disabled", action, flat)
		t.set_color("font_disabled_color", action, Palette.muted)
	# Centre of the tab bar: Age Up on Life, "Life" on the other pages.
	_button(t, "AgeUpButton", Palette.primary, Palette.primary_pressed, Palette.on_accent, 26, 8, 0)
	_font_for(t, "AgeUpButton", semi, 16)
	t.set_constant("h_separation", "AgeUpButton", Palette.px(6))
	t.set_constant("icon_max_width", "AgeUpButton", Palette.px(20))
	# "Life" keeps its book's colours.
	_button(t, "LifeButton", Palette.primary, Palette.primary_pressed, Palette.on_accent, 26, 8, 0)
	_font_for(t, "LifeButton", semi, 15)
	t.set_constant("h_separation", "LifeButton", Palette.px(6))
	t.set_constant("icon_max_width", "LifeButton", Palette.px(22))
	for key: String in ICON_COLORS:
		t.set_color(key, "LifeButton", Color.WHITE)
	_flat_button(t, "TextButton", Palette.accent_text)
	_font_for(t, "TextButton", semi, 13)
	_flat_button(t, "TitleButton", Palette.accent_text)
	_font_for(t, "TitleButton", f["title"] as Font, 24)
	t.set_constant("h_separation", "TitleButton", Palette.px(2))
	_flat_button(t, "IconButton", Palette.accent_text)
	_flat_button(t, "NavButton", Palette.muted)
	# Floating "Repeat: …" pill over the Life page.
	_button(t, "RepeatPill", Palette.surface, Palette.button, Palette.accent_text, PILL, 14, 8,
			Palette.border)
	_font_for(t, "RepeatPill", semi, 13)

	var toggle_on := _toggle(Palette.primary, 62)
	var toggle_off := _toggle(Palette.border, 26)
	for type: String in ["CheckBox", "CheckButton"]:
		_button_colors(t, type, Palette.ink)
		t.set_font("font", type, semi)
		t.set_font_size("font_size", type, Palette.px(14))
		for state: String in STATES:
			t.set_stylebox(state, type, StyleBoxEmpty.new())
	for key: String in ["checked", "checked_disabled"]:
		t.set_icon(key, "CheckButton", toggle_on)
	for key: String in ["unchecked", "unchecked_disabled"]:
		t.set_icon(key, "CheckButton", toggle_off)


# Things picked from a list: event choices, rows, segments, chips.
static func _choices(t: Theme, f: Dictionary) -> void:
	var semi := f["semi"] as Font
	var medium := f["medium"] as Font
	_button(t, "ChoiceButton", Palette.surface_alt, Palette.button, Palette.ink, 9, 12, 8,
			Palette.border)
	_font_for(t, "ChoiceButton", medium, 14)
	# The answer already given: tap to read what happened again.
	_button(t, "DoneButton", Color.TRANSPARENT, Palette.button, Palette.ink, 10, 10, 4,
			Palette.border)
	# The last action with a person, pinned under the sheet's actions.
	_button(t, "RecentChoiceButton", Palette.button, Palette.button_hover, Palette.accent_text, 9,
			12, 8, Palette.border)
	_font_for(t, "RecentChoiceButton", medium, 14)
	t.set_constant("icon_max_width", "RecentChoiceButton", Palette.px(16))
	# Open row with a rule above it: lists are not boxed.
	# PickRow stays unfilled when picked: a check mark shows it.
	for spec: Array in [["RowButton", Palette.button], ["CardButton", Palette.button],
			["PickRow", Color.TRANSPARENT]]:
		_button(t, spec[0], Color.TRANSPARENT, spec[1] as Color, Palette.ink, 0, 0, 6)
		_font_for(t, spec[0], semi, 14)
		for state: String in STATES:
			var box := t.get_stylebox(state, spec[0]) as StyleBoxFlat
			box.border_width_top = 2
			box.border_color = Palette.line
		t.set_constant("icon_max_width", spec[0], Palette.px(16))
		t.set_constant("h_separation", spec[0], Palette.px(10))
		for key: String in ICON_COLORS:
			t.set_color(key, spec[0], Palette.accent_text)
	# The menu's Continue card: the one boxed thing there, with a gold top.
	_button(t, "ContinueCard", Palette.surface, Palette.surface_alt, Palette.ink, 12, 14, 12,
			Palette.line)
	for state: String in STATES:
		_gold_top(t.get_stylebox(state, "ContinueCard") as StyleBoxFlat)
	_button(t, "SelectCard", Palette.surface_alt, Palette.button, Palette.ink, 9, 12, 8,
			Palette.border)
	for state: String in ["pressed", "hover_pressed"]:
		_outline(t.get_stylebox(state, "SelectCard") as StyleBoxFlat, Palette.primary, 4)
	for name: String in ["FieldButton", "FieldButtonOnSurface"]:
		_flat_button(t, name, Palette.muted)
		t.set_type_variation(name, "OptionButton")
		_font_for(t, name, medium, 13.5)
		t.set_icon("arrow", name, _chevron())
		t.set_constant("arrow_margin", name, 0)
		t.set_constant("h_separation", name, Palette.px(8))
	# Round − and + beside a number.
	_button(t, "StepButton", Palette.surface, Palette.button, Palette.accent_text, PILL, 0, 0,
			Palette.border)
	# Filter and tab chips: filled when picked.
	_button(t, "Chip", Palette.surface, Palette.primary, Palette.ink, PILL, 13, 0, Palette.border)
	_font_for(t, "Chip", semi, 13)
	# Segmented choices: the picked segment is a raised card on a tinted track.
	for name: String in ["SegmentButton", "FillSegment"]:
		_button(t, name, Color.TRANSPARENT, Palette.surface, Palette.muted, 9, 11, 0)
		_font_for(t, name, semi, 13.5)
		for state: String in ["pressed", "hover_pressed"]:
			var raised := t.get_stylebox(state, name) as StyleBoxFlat
			raised.shadow_color = Color(0, 0, 0, 0.12)
			raised.shadow_size = 2
			raised.shadow_offset = Vector2(0, 2)
		t.set_stylebox("hover", name, t.get_stylebox("normal", name))
	for key: String in ["font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(key, "SegmentButton", Palette.ink)
		t.set_color(key, "FillSegment", Palette.ink)
		t.set_color(key, "Chip", Palette.on_accent)


# Disabled states keep their colour: these lock once a round is decided.
static func _minigames(t: Theme, f: Dictionary) -> void:
	var semi := f["semi"] as Font
	var wall := Palette.muted.lerp(Palette.bg, 0.35)
	var seen := Color("#F2C9C2") if not Palette.dark \
			else Palette.danger.lerp(Palette.surface, 0.72)
	var looks := {
		# name: [background, text, radius, outline]
		"Answer": [Palette.surface, Palette.ink, 9, Palette.border],
		"AnswerRight": [Palette.success_tint, Palette.ink, 9, Palette.positive],
		"AnswerWrong": [Palette.danger_tint, Palette.ink, 9, Palette.negative],
		"ReplyButton": [Palette.surface_alt, Palette.ink, 9, Palette.border],
		"PadButton": [Palette.surface, Palette.accent_text, 12, Palette.border],
		"OptionRow": [Color.TRANSPARENT, Palette.ink, 0, Color.TRANSPARENT],
		"TileFloor": [Palette.surface, Palette.ink, 6, Color.TRANSPARENT],
		"TileWall": [wall, Palette.bg, 6, Color.TRANSPARENT],
		"TileSeen": [seen, Palette.ink, 6, Color.TRANSPARENT],
		"TilePreview": [Palette.gold_tint, Palette.ink, 6, Color.TRANSPARENT],
		"TileExit": [Palette.success_tint, Palette.positive, 6, Color.TRANSPARENT],
		"TileYou": [Palette.primary, Palette.on_accent, 6, Color.TRANSPARENT],
		"TileGuard": [Color("#9A2F2F"), Color.WHITE, 6, Color.TRANSPARENT],
	}
	for name: String in looks:
		var look: Array = looks[name]
		var bg: Color = look[0]
		var fg: Color = look[1]
		var tile := name.begins_with("Tile")
		var pad_x := 0 if tile or name == "OptionRow" else 12
		var pad_y := 0 if tile else 8
		_button(t, name, bg, Palette.button if bg.a == 0.0 else bg.darkened(0.06), fg, look[2],
				pad_x, pad_y, look[3] as Color)
		t.set_stylebox("disabled", name, t.get_stylebox("normal", name))
		t.set_color("font_disabled_color", name, fg)
		_font_for(t, name, f["bold"] as Font if tile else semi, 9.5 if tile else 14.0)
	for state: String in STATES:
		var row := t.get_stylebox(state, "OptionRow") as StyleBoxFlat
		row.border_width_top = 2
		row.border_color = Palette.line
	for name: String in ["Answer", "AnswerRight", "AnswerWrong"]:
		_font_for(t, name, f["medium"] as Font, 15)
		# Room on the left for the letter badge (see quiz_screen.gd).
		for state: String in STATES:
			var box := (t.get_stylebox(state, name) as StyleBoxFlat).duplicate() as StyleBoxFlat
			box.content_margin_left = Palette.px(50)
			t.set_stylebox(state, name, box)


static func _panels(t: Theme) -> void:
	# Screens are see-through: the paper (ui/paper.gd) lies behind all of them.
	t.set_stylebox("panel", "Panel", StyleBoxEmpty.new())
	t.set_stylebox("panel", "PanelContainer", _outline(_box(Palette.surface, 12, 14, 12),
			Palette.line))
	var clear := Color.TRANSPARENT
	var specs := [
		# name, colour, radius, pad x, pad y
		["Screen", clear, 0, 0, 0],
		["PadScreen", clear, 0, 20, 12],
		["ListCard", clear, 0, 0, 0],
		["TintCard", Palette.primary_tint, 12, 14, 12],
		["SoftCard", clear, 0, 0, 6],
		["Pill", Palette.primary_tint, PILL, 10, 4],
		["GoldPill", Palette.gold_tint, PILL, 10, 4],
		["Avatar", Palette.primary_tint, PILL, 0, 0],
		["AvatarMale", Palette.tones["male"][0], PILL, 0, 0],
		["AvatarFemale", Palette.tones["female"][0], PILL, 0, 0],
		["Tile", clear, 0, 0, 0],
		["TileMale", Palette.tones["male"][0], PILL, 0, 0],
		["TileFemale", Palette.tones["female"][0], PILL, 0, 0],
		["TileMuted", Palette.line, PILL, 0, 0],
		["Badge", Palette.primary_tint, PILL, 0, 0],
		["BadgeMuted", Palette.line, PILL, 0, 0],
		["NavBar", Palette.surface, 0, 8, 8],
		["ChipPositive", Palette.success_tint, PILL, 10, 4],
		["ChipNegative", Palette.danger_tint, PILL, 10, 4],
		["ChipNeutral", Palette.neutral_tint, PILL, 10, 4],
		["ChipRelation", Palette.relation_tint, PILL, 10, 4],
		["SegmentBar", Palette.button, 12, 3, 3],
		["GridFrame", Palette.line, 12, 8, 8],
		["HeaderBar", clear, 0, 20, 14],
		["PageHeader", clear, 0, 20, 10],
		["LifeHeader", clear, 0, 20, 2],
		["BottomBar", clear, 0, 20, 12],
		["FlagClip", Color.WHITE, 4, 0, 0],
		["GlobeBadge", Palette.primary, 4, 0, 0],
	]
	for s: Array in specs:
		_panel(t, s[0], _box(s[1] as Color, s[2], s[3], s[4]))
	var card := _outline(_box(Palette.surface, 12, 14, 12), Palette.line)
	_panel(t, "Card", card)
	var confirm := _box(Palette.surface, 18, 20, 20)
	confirm.shadow_color = Color(0, 0, 0, 0.25)
	confirm.shadow_size = Palette.px(16)
	_panel(t, "ConfirmCard", confirm)
	_panel(t, "FieldCard", _outline(_box(Palette.surface, 10, 14, 4), Palette.border))
	_panel(t, "FocalCard", _gold_top(card.duplicate() as StyleBoxFlat))
	_panel(t, "Stamp", _outline(_box(clear, 4, 7, 2), Palette.stamp, 3))
	_panel(t, "StampGood", _outline(_box(clear, 4, 7, 2), Palette.positive, 3))
	_panel(t, "TierTag", _outline(_box(clear, 4, 6, 2), Palette.gold_text))
	_panel(t, "RoomFrame", _outline(_box(clear, 14, 0, 0), Palette.line))
	# Little notes on the room picture: what's waiting (accent) and what happened (card).
	for spec: Array in [["RoomPill", Palette.primary, PILL], ["RoomTag", Palette.surface, PILL],
			["RoomThought", Palette.surface, 12]]:
		var note := _box(spec[1] as Color, spec[2], 10, 4)
		note.shadow_color = Color(0, 0, 0, 0.2)
		note.shadow_size = Palette.px(2)
		_panel(t, spec[0], note)
	# Events left to answer, on the corner of Age Up.
	var badge := _outline(_box(Palette.gold, PILL, 5, 0), Palette.surface, Palette.px(2))
	_panel(t, "AgeUpBadge", badge)
	_panel(t, "MiniPositive", _box(Palette.success_tint, PILL, 6, 1))
	_panel(t, "MiniNegative", _box(Palette.danger_tint, PILL, 6, 1))
	_panel(t, "MiniNeutral", _box(Palette.neutral_tint, PILL, 6, 1))
	_panel(t, "BigStamp", _outline(_box(clear, 6, 9, 4), Palette.stamp, Palette.px(2.5)))
	_panel(t, "BigStampGood", _outline(_box(clear, 6, 9, 4), Palette.positive, Palette.px(2.5)))
	var photo := _box(Color.WHITE, 0, 6, 6)
	photo.shadow_color = Color(0, 0, 0, 0.25)
	photo.shadow_size = Palette.px(2)
	_panel(t, "Polaroid", photo)
	_panel(t, "WhitePill", _box(Color.WHITE, PILL, 12, 5))
	var page := _box(Palette.bg, 0, 18, 18)
	page.corner_radius_top_left = Palette.px(18)
	page.corner_radius_top_right = Palette.px(18)
	_panel(t, "RecapPage", page)
	var nav := t.get_stylebox("panel", "NavBar") as StyleBoxFlat
	nav.border_width_top = 2
	nav.border_color = Palette.line
	(t.get_stylebox("panel", "HeaderBar") as StyleBoxFlat).content_margin_bottom = Palette.px(10)
	# The back arrow sits in a wider button: less padding lines it up with the page below.
	(t.get_stylebox("panel", "PageHeader") as StyleBoxFlat).content_margin_left = Palette.px(9)
	var sheet := _box(Palette.bg, 0, 20, 10)
	sheet.content_margin_bottom = Palette.px(22)
	sheet.corner_radius_top_left = Palette.px(22)
	sheet.corner_radius_top_right = Palette.px(22)
	_panel(t, "Sheet", sheet)
	t.set_type_variation("ChatArea", "ScrollContainer")
	t.set_stylebox("panel", "ChatArea", _box(clear, 0, 20, 12))
	_panel(t, "Toast", _box(Palette.ink, PILL, 16, 9))
	# Flags: rounded clip with a faint outline.
	var outline := _outline(_box(clear, 4, 0, 0), Color(Palette.ink, 0.12))
	outline.draw_center = false
	t.set_type_variation("FlagOutline", "Panel")
	t.set_stylebox("panel", "FlagOutline", outline)


static func _bars(t: Theme) -> void:
	t.set_stylebox("background", "ProgressBar", _box(Palette.track, 3, 0, 0))
	t.set_stylebox("fill", "ProgressBar", _box(Palette.primary, 3, 0, 0))
	t.set_color("font_color", "ProgressBar", Palette.ink)
	var fills := Palette.stat_colors.duplicate()
	var tracks := Palette.stat_tracks.duplicate()
	fills.merge({"high": Palette.health, "mid": Palette.happiness, "low": Palette.danger,
			"interest": Palette.looks, "chance": Palette.happiness})
	tracks.merge({"interest": Palette.looks_track, "chance": Palette.happiness_track})
	for key: String in fills:
		var name := "StatBar_" + key
		t.set_type_variation(name, "ProgressBar")
		t.set_stylebox("fill", name, _box(fills[key] as Color, 3, 0, 0))
		if tracks.has(key):
			t.set_stylebox("background", name, _box(tracks[key] as Color, 3, 0, 0))


static func _inputs(t: Theme) -> void:
	for type: String in ["LineEdit", "TextEdit", "SpinBox"]:
		t.set_stylebox("normal", type, _outline(_box(Palette.surface, 10, 14, 10), Palette.border))
		t.set_stylebox("read_only", type,
				_outline(_box(Palette.surface_alt, 9, 12, 10), Palette.line))
		t.set_stylebox("focus", type, _focus(9))
		t.set_font_size("font_size", type, Palette.px(15))
		t.set_color("font_color", type, Palette.ink)
		t.set_color("font_placeholder_color", type, Palette.muted)
		t.set_color("caret_color", type, Palette.accent_text)
		t.set_color("selection_color", type, Palette.primary_tint)
	# Search: a pill (SearchField panel) holding an icon, a bare input and a clear button.
	var search := _outline(_box(Palette.surface, 22, 14, 0), Palette.border)
	search.content_margin_right = Palette.px(4)
	_panel(t, "SearchField", search)
	t.set_type_variation("SearchInput", "LineEdit")
	for state: String in ["normal", "focus", "read_only"]:
		t.set_stylebox(state, "SearchInput", StyleBoxEmpty.new())
	t.set_font_size("font_size", "SearchInput", Palette.px(15))


static func _misc(t: Theme) -> void:
	var grabber := _box(Color(Palette.muted, 0.35), 3, 0, 0)
	for type: String in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", type, _box(Color.TRANSPARENT, 3, 2, 2))
		for key: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
			t.set_stylebox(key, type, grabber)
	# Sliders (custom life birth year): a thin track filled up to the value, no knob.
	var slider := _box(Palette.button, 3, 0, 0)
	slider.content_margin_top = Palette.px(3)
	slider.content_margin_bottom = Palette.px(3)
	t.set_stylebox("slider", "HSlider", slider)
	var filled := _box(Palette.primary, 3, 0, 0)
	t.set_stylebox("grabber_area", "HSlider", filled)
	t.set_stylebox("grabber_area_highlight", "HSlider", filled)
	var grabber_icon := ImageTexture.create_from_image(
			Image.create_empty(1, 1, false, Image.FORMAT_RGBA8))
	for key: String in ["grabber", "grabber_highlight", "grabber_disabled"]:
		t.set_icon(key, "HSlider", grabber_icon)
	var line := StyleBoxLine.new()
	line.color = Palette.line
	line.thickness = 2
	t.set_stylebox("separator", "HSeparator", line)
	t.set_constant("separation", "HSeparator", 2)
	for type: String in ["PopupMenu", "PopupPanel", "TooltipPanel"]:
		t.set_stylebox("panel", type, _outline(_box(Palette.surface, 12, 14, 12), Palette.line))
	t.set_color("font_color", "PopupMenu", Palette.ink)
	t.set_color("font_hover_color", "PopupMenu", Palette.ink)
	t.set_stylebox("hover", "PopupMenu", _box(Palette.primary_tint, 8, 8, 4))
	t.set_font_size("font_size", "PopupMenu", Palette.px(15))
	t.set_constant("v_separation", "PopupMenu", Palette.px(26))  # 44 px rows, easy to tap
	t.set_color("font_color", "TooltipLabel", Palette.ink)


# slant: a synthetic italic, for Inter (news lines).
static func _font(path: String, weight: int, spacing := 0, slant := false) -> FontVariation:
	var f := FontVariation.new()
	f.base_font = load(path) as FontFile
	f.variation_opentype = {WGHT: weight}
	f.spacing_glyph = spacing
	if slant:
		f.variation_transform = Transform2D(Vector2(1.0, 0.2), Vector2(0.0, 1.0), Vector2.ZERO)
	if path != BODY_FONT:
		# Lora and Caveat lack some currency signs.
		f.fallbacks = [load(BODY_FONT) as FontFile]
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


static func _outline(box: StyleBoxFlat, color: Color, width := 2) -> StyleBoxFlat:
	if color.a > 0.0:
		box.set_border_width_all(width)
		box.border_color = color
	return box


# The focal card of a screen: a 3 px gold top edge.
static func _gold_top(box: StyleBoxFlat) -> StyleBoxFlat:
	box.set_border_width_all(0)
	box.border_width_top = Palette.px(3)
	box.border_color = Palette.gold
	box.shadow_color = Color(Palette.border, 0.9)
	box.shadow_size = 2
	return box


# Keyboard/controller focus ring.
static func _focus(radius: int) -> StyleBoxFlat:
	var b := _outline(_box(Color.TRANSPARENT, radius, 0, 0), Palette.accent_text, 3)
	b.draw_center = false
	b.set_expand_margin_all(3)
	return b


static func _button_styles(t: Theme, type: String, normal: Color, pressed: Color, radius: int,
		pad_x: int, pad_y: int, border: Color) -> void:
	for state: String in STATES:
		var down := state in ["pressed", "hover_pressed"]
		var box := _box(pressed if down else normal, radius, pad_x, pad_y)
		_outline(box, border)
		if state == "disabled":
			box.bg_color.a *= 0.5
		t.set_stylebox(state, type, box)
	t.set_stylebox("focus", type, _focus(radius))


static func _button_colors(t: Theme, type: String, color: Color) -> void:
	for key in FONT_COLORS + ICON_COLORS:
		t.set_color(key, type, color)
	t.set_color("font_disabled_color", type, Color(color, 0.5))
	t.set_color("icon_disabled_color", type, Color(color, 0.5))


# Hover keeps the normal look: touch screens keep hover after a tap.
static func _button(t: Theme, name: String, normal: Color, pressed: Color, text: Color,
		radius: int, pad_x := 14, pad_y := 10, border := Color.TRANSPARENT) -> void:
	t.set_type_variation(name, "Button")
	_button_styles(t, name, normal, pressed, radius, pad_x, pad_y, border)
	_button_colors(t, name, text)


static func _flat_button(t: Theme, name: String, color: Color) -> void:
	t.set_type_variation(name, "Button")
	var bare := _box(Color.TRANSPARENT, 12, 0, 0)
	for state: String in STATES:
		t.set_stylebox(state, name, bare)
	t.set_stylebox("focus", name, _focus(9))
	_button_colors(t, name, color)


# A switch in the stage's accent, its knob at knob_x.
static func _toggle(track: Color, knob_x: int) -> ImageTexture:
	var image := Image.new()
	image.load_svg_from_string(('<svg xmlns="http://www.w3.org/2000/svg" width="88" height="52">'
			+ '<rect x="2" y="1" width="84" height="50" rx="25" fill="#%s"/>'
			+ '<circle cx="%d" cy="26" r="20" fill="#FFFFFF"/></svg>')
			% [track.to_html(false), knob_x])
	return ImageTexture.create_from_image(image)


# Beside a setting that opens a list.
static func _chevron() -> ImageTexture:
	var image := Image.new()
	image.load_svg_from_string(('<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24">'
			+ '<path d="M9 6l6 6-6 6" fill="none" stroke="#%s" stroke-width="2"'
			+ ' stroke-linecap="round" stroke-linejoin="round"/></svg>')
			% Palette.accent_text.to_html(false), Palette.px(18) / 24.0)
	return ImageTexture.create_from_image(image)


static func _font_for(t: Theme, type: String, font: Font, design_px: float) -> void:
	t.set_font("font", type, font)
	t.set_font_size("font_size", type, Palette.px(design_px))


static func _label(t: Theme, name: String, font: Font, design_px: float, color: Color) -> void:
	t.set_type_variation(name, "Label")
	t.set_font("font", name, font)
	t.set_font_size("font_size", name, Palette.px(design_px))
	t.set_color("font_color", name, color)


static func _panel(t: Theme, name: String, box: StyleBoxFlat) -> void:
	t.set_type_variation(name, "PanelContainer")
	t.set_stylebox("panel", name, box)
