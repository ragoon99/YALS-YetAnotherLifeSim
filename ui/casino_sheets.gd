class_name CasinoSheets
extends RefCounted
## The casino for EventModal.show_sheet: pick a stake and a game, or play a hand of blackjack.
## The buttons are the options from games(), hand() or after(), then the close button.

const CARD := Vector2(44, 62)
const TABLE := Color("#356A4C")
const TABLE_INK := Color("#FFFFFF")
const RED := Color("#B5344A")
const BLACK := Color("#1A2230")
const CARD_BACK := Color("#B8455C")
const RANK_NAMES: Array[String] = ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]
const SUIT_ICONS: Array[String] = ["suit_spade", "suit_heart", "suit_club", "suit_diamond"]
const CARD_GAP := 6


## The games as options, for the stake I picked.
static func games(state: GameState, size: int) -> Array[Dictionary]:
	var can := Casino.can_bet(state, size)
	var name := TextFormat.line("Blackjack")
	var red := TextFormat.line("%d%% · pays %dx") % [roundi(Casino.RED_CHANCE * 100),
			Casino.PAYS["red"]]
	var slots := TextFormat.line("%d%% · pays %dx") % [roundi(Casino.SLOT_CHANCE * 100),
			Casino.PAYS["slots"]]
	return [
		{"id": "casino:blackjack", "name": name, "label": name, "play": true, "off": not can},
		{"id": "casino:red", "name": TextFormat.line("Roulette, red"),
			"label": TextFormat.line("Roulette, red"), "hint": red, "tone": "risky",
			"off": not can},
		{"id": "casino:slots", "name": TextFormat.line("Slot machine"),
			"label": TextFormat.line("Slot machine"), "hint": slots, "tone": "bad",
			"off": not can},
	]


## on_stake: called with the index of the stake I tapped.
static func floor_sheet(state: GameState, size: int, banner: Dictionary, on_stake: Callable,
		prompt: String, info: Dictionary) -> Dictionary:
	var parts: Array[Control] = []
	if banner.has("warning"):
		parts.append(UiKit.label(TextFormat.line(
				"A year without the casino makes the habit fade. More bets make it a problem."),
				&"Small", true))
	var problem := Casino.has_problem(state)
	if not problem:
		parts.append(_stakes(state, size, on_stake))
	elif Casino.can_bet(state, size):
		parts.append(UiKit.label(TextFormat.line("%s a bet, never less")
				% TextFormat.money(Casino.stake(state, size)), &"Small", true))
	var sheet := FunSheets.build(state, Casino.ID, TextFormat.line("Casino"), prompt,
			games(state, size), banner, parts, _chip(state), info)
	(sheet["buttons"] as Array[Control]).append(_house_note())
	if not banner.is_empty() or problem:
		(sheet["footer"] as Button).text = TextFormat.line("Walk away")
	return sheet


## With a problem, after a bet: once more, or try to leave.
static func tempted_sheet(state: GameState, banner: Dictionary, tries: int, prompt: String,
		info: Dictionary) -> Dictionary:
	var sheet := FunSheets.build(state, Casino.ID, TextFormat.line("Casino"), prompt,
			[] as Array[Dictionary], banner, [] as Array[Control], _chip(state), info)
	(sheet["footer"] as Button).free()  # leaving is one of the two answers here
	sheet.erase("footer")
	sheet["buttons"] = [
		two_lines(TextFormat.line("One more bet"), TextFormat.line("%s, never less")
				% TextFormat.money(Casino.stake(state, Casino.HIGHEST))),
		two_lines(TextFormat.line("Walk away"), TextFormat.line("Willpower · %d%%")
				% Casino.walk_away_chance(state, tries)),
	] as Array[Control]
	return sheet


## The hand being played: Hit and Stand.
static func hand_sheet(state: GameState, info: Dictionary) -> Dictionary:
	var hand := state.leisure.hand
	var me: Array = hand["me"]
	var dealer: Array = hand["dealer"]
	var chip := OptionSheets.pill("coin", TextFormat.line("Bet %s")
			% TextFormat.money(int(hand["bet"])), &"ChipGold", &"ChipGoldText")
	return _blackjack([_table(me, dealer.slice(0, 1), true)], chip, info, [
		two_lines(TextFormat.line("Hit"), TextFormat.line("%d%% goes over 21")
				% Casino.bust_chance(me)),
		two_lines(TextFormat.line("Stand"), TextFormat.line("Dealer plays next")),
	])


## The hand is over. result: see Casino.play; banner: what changed.
static func after_sheet(state: GameState, result: Dictionary, banner: Dictionary, size: int,
		info: Dictionary) -> Dictionary:
	var parts: Array[Control] = [_table(result["me"], result["dealer"], false),
			FunSheets.told(banner)]
	var buttons: Array[Control] = []
	if Casino.can_bet(state, size):
		var left := Casino.bets_left(state)
		var note := TextFormat.line("%s, never less") % TextFormat.money(Casino.stake(state, size)) \
				if left < 0 else TextFormat.line("1 bet left") if left == 1 \
				else TextFormat.line("%d bets left") % left
		var again := two_lines(TextFormat.line("Deal again"), note, &"PrimaryButton")
		again.set_meta(ChoiceGrid.WHOLE_ROW, true)
		buttons.append(again)
	var sheet := _blackjack(parts, _chip(state), info, buttons)
	var leave := OptionSheets.not_now()
	leave.text = TextFormat.line("Walk away")
	sheet["footer"] = leave
	return sheet


static func _blackjack(parts: Array[Control], chip: Control, info: Dictionary,
		buttons: Array[Control]) -> Dictionary:
	return {"scene": "casino", "info": info, "body": parts, "buttons": buttons, "grid": true,
			"fade": true, "header": OptionSheets.header(TextFormat.line("Blackjack"),
				TextFormat.line("Closest to 21 wins. Over 21 loses."), "casino", "", chip)}


static func _chip(state: GameState) -> Control:
	var left := Casino.bets_left(state)
	if left < 0:
		return OptionSheets.pill("flame", TextFormat.line("No bet limit"), &"ChipNegative",
				&"ChipNegativeText")
	return FunSheets.left_chip(left, TextFormat.line("%d of %d bets left") % [left, Casino.BETS],
			TextFormat.line("No bets left"))


static func _house_note() -> Label:
	return UiKit.label(TextFormat.line("On average the house keeps a bit of every bet. "
			+ "Playing often can turn into a gambling problem."), &"Small", true)


static func _stakes(state: GameState, size: int, on_stake: Callable) -> HBoxContainer:
	var row := UiKit.hbox(10)
	row.name = "Stakes"
	var title := UiKit.section(TextFormat.line("My bet"))
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(title)
	var track := PanelContainer.new()
	track.theme_type_variation = &"SegmentBar"
	track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(track)
	var segments := UiKit.hbox(4)
	track.add_child(segments)
	var group := ButtonGroup.new()
	for i in Casino.STAKES.size():
		var segment := Button.new()
		segment.name = "Stake%d" % i
		segment.theme_type_variation = &"SegmentButton"
		segment.toggle_mode = true
		segment.button_group = group
		segment.button_pressed = i == size
		segment.text = TextFormat.money(Casino.stake(state, i))
		segment.custom_minimum_size.y = Palette.px(48)
		segment.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		segment.pressed.connect(on_stake.bind(i))
		segments.add_child(segment)
	return row


## A button with its two lines in the middle.
static func two_lines(title: String, note: String, look := &"ChoiceButton") -> Button:
	var button := UiKit.choice(title, {"text": note, "mood": "plain"}, null, look, 52)
	button.accessibility_name = "%s, %s" % [title, note]
	var content := button.get_node("Margin/Content")
	(content.get_node("Chevron") as Control).visible = false
	for label: Label in content.get_node("Words").get_children():
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if look == &"PrimaryButton":
			label.add_theme_color_override("font_color", Palette.on_accent)
	return button


# The table ------------------------------------------------------------------------------------

# hidden: the dealer's second card is face down.
static func _table(me: Array, dealer: Array, hidden: bool) -> PanelContainer:
	var table := PanelContainer.new()
	table.name = "Table"
	table.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = TABLE
	box.set_corner_radius_all(Palette.px(12))
	box.set_content_margin_all(Palette.px(12))
	table.add_theme_stylebox_override("panel", box)
	var column := UiKit.vbox(10)
	table.add_child(column)
	column.add_child(_hand(TextFormat.line("Dealer"), dealer, hidden))
	var line := ColorRect.new()
	line.color = Color(TABLE_INK, 0.25)
	line.custom_minimum_size.y = Palette.px(1)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(line)
	column.add_child(_hand(TextFormat.line("Me"), me, false))
	return table


static func _hand(who: String, cards: Array, hidden: bool) -> HBoxContainer:
	var row := UiKit.hbox(12)
	var words := UiKit.vbox(0)
	words.custom_minimum_size.x = Palette.px(64)
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for part: Array in [[who, &"Small"], [str(Casino.total(cards)), &"StatValue"]]:
		var label := UiKit.label(part[0], part[1])
		label.add_theme_color_override("font_color", TABLE_INK)
		words.add_child(label)
	row.add_child(words)
	var fan := Fan.new()
	for card: Variant in cards:
		fan.add_child(_card(int(card)))
	if hidden:
		fan.add_child(_card_back())
	row.add_child(fan)
	return row


static func _card(card: int) -> PanelContainer:
	var suit := card / Casino.RANKS
	var face := _card_box(Color.WHITE)
	var column := UiKit.vbox(0)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	var rank := UiKit.label(RANK_NAMES[card % Casino.RANKS], &"CardTitle")
	rank.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rank.add_theme_color_override("font_color", RED if suit % 2 == 1 else BLACK)
	column.add_child(rank)
	column.add_child(Icons.art_slot(SUIT_ICONS[suit], 15, 16))
	face.add_child(column)
	return face


static func _card_back() -> PanelContainer:
	var back := _card_box(CARD_BACK)
	var box := back.get_theme_stylebox("panel") as StyleBoxFlat
	box.border_color = Color.WHITE
	box.set_border_width_all(Palette.px(3))
	return back


static func _card_box(color: Color) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(Palette.px(CARD.x), Palette.px(CARD.y))
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(Palette.px(6))
	box.border_color = Color(BLACK, 0.18)
	box.set_border_width_all(1)
	card.add_theme_stylebox_override("panel", box)
	return card


## Cards side by side, which overlap when there isn't room for all of them.
class Fan:
	extends Container

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_horizontal = Control.SIZE_EXPAND_FILL

	func _get_minimum_size() -> Vector2:
		var tallest := 0.0
		for card: Control in get_children():
			tallest = maxf(tallest, card.get_combined_minimum_size().y)
		return Vector2(Palette.px(CARD.x * 2.0), tallest)

	func _notification(what: int) -> void:
		if what != NOTIFICATION_SORT_CHILDREN:
			return
		var step := float(Palette.px(CARD.x + CARD_GAP))
		if get_child_count() > 1:
			step = minf(step, (size.x - Palette.px(CARD.x)) / (get_child_count() - 1))
		for card: Control in get_children():
			fit_child_in_rect(card, Rect2(Vector2(step * card.get_index(), 0),
					card.get_combined_minimum_size()))
