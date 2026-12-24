class_name Obituary
extends PanelContainer
## End-of-life summary: name and dates, a short paragraph, stat tiles, milestones earned,
## ribbons, heirs and who gets my things; then a card to continue as the first heir (a list for the
## others), the family tree or a new life.

signal new_life_requested
signal heir_chosen(person_id: int)
signal heirs_requested
signal family_tree_requested

## Design width of the paragraph under the name.
const DETAILS_WIDTH := 372
const ROW_HEIGHT := 48
const THING_HEIGHT := 40
const SHOWN := 3  # people in a list; the others are counted

@onready var _name: Label = %Name
@onready var _sub: Label = %Sub
@onready var _details: Label = %Details
@onready var _stats: GridContainer = %Stats
@onready var _milestones_card: Control = %MilestonesCard
@onready var _pp_earned: Label = %PpEarned
@onready var _milestone_rows: VBoxContainer = %MilestoneRows
@onready var _ribbons: HFlowContainer = %Ribbons
@onready var _estate_card: Control = %EstateCard
@onready var _estate_rows: VBoxContainer = %EstateRows
@onready var _things_box: VBoxContainer = %ThingsBox
@onready var _continue_row: Control = %ContinueRow
@onready var _more_heirs: Button = %MoreHeirsButton
@onready var _heir_buttons: VBoxContainer = %HeirButtons
@onready var _family_tree: Button = %FamilyTreeButton
@onready var _new_life: Button = %NewLifeButton


func _ready() -> void:
	_new_life.pressed.connect(new_life_requested.emit)
	_family_tree.pressed.connect(family_tree_requested.emit)
	_more_heirs.pressed.connect(heirs_requested.emit)
	get_viewport().size_changed.connect(_fit_widths)
	_fit_widths()


## successors: from Succession.heirs(). The oldest gets the button.
func show_successors(successors: Array[Dictionary]) -> void:
	UiKit.clear(_heir_buttons)
	_continue_row.visible = not successors.is_empty()
	_more_heirs.visible = successors.size() > 1
	var others := successors.size() - 1
	_more_heirs.text = TextFormat.line("1 more child") if others == 1 \
			else TextFormat.line("%d more children") % others
	if not successors.is_empty():
		_heir_buttons.add_child(_heir_card(successors[0]))


func show_summary(summary: Dictionary) -> void:
	_name.text = summary["name"]
	var sub := PackedStringArray([
		"%d – %d" % [summary["born"], summary["died"]],
	])
	if not String(summary.get("city", "")).is_empty():
		sub.append(summary["city"])
	_sub.text = " · ".join(sub)
	_details.text = _paragraph(summary)
	UiKit.clear(_stats)
	_add_stat(str(summary["score"]), TextFormat.line("Life score"))
	_add_stat(TextFormat.money_short(summary["net_worth"]), TextFormat.line("Net worth"))
	_add_stat(str(summary.get("happiness", 0)), TextFormat.line("Happiness"))
	_show_milestones(summary)
	UiKit.clear(_ribbons)
	var ribbon_names: Array = summary.get("ribbon_names", [])
	for ribbon: String in ribbon_names:
		_ribbons.add_child(_chip(TextFormat.line("Ribbon: %s") % ribbon))
	_ribbons.visible = not ribbon_names.is_empty()
	UiKit.clear(_estate_rows)
	var heirs: Array = summary["heirs"]
	var paid := heirs.filter(func(heir: Dictionary) -> bool: return int(heir["amount"]) > 0)
	for heir: Dictionary in paid.slice(0, SHOWN):
		_estate_rows.add_child(HSeparator.new())
		_estate_rows.add_child(_estate_row(heir))
	if paid.size() > SHOWN:
		_estate_rows.add_child(HSeparator.new())
		_estate_rows.add_child(UiKit.label(_others(paid.size() - SHOWN), &"Small"))
	_estate_card.visible = not paid.is_empty()
	_show_things(summary.get("things", []))


# "The five dragons and 6 more ... Misha", one line for each person. list: WillView.left_lines().
func _show_things(list: Array) -> void:
	UiKit.clear(_things_box)
	_things_box.visible = not list.is_empty()
	if list.is_empty():
		return
	_things_box.add_child(CollectionSheets.head(TextFormat.line("My things go to"),
			_others(list.size() - SHOWN) if list.size() > SHOWN else ""))
	for line: Dictionary in list.slice(0, SHOWN):
		_things_box.add_child(HSeparator.new())
		var row := UiKit.hbox(10)
		row.custom_minimum_size.y = Palette.px(THING_HEIGHT)
		row.add_child(Icons.valuable(line["icon"], 32))
		var text := UiKit.label(line["text"], &"RowTitle", true)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(text)
		var who := UiKit.label((line["person"] as LifeCharacter).first_name, &"Small")
		who.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(who)
		_things_box.add_child(row)


static func _others(count: int) -> String:
	return TextFormat.line("and 1 other") if count == 1 else TextFormat.line("and %d others") % count


## "Inherits ₽24,800 and 11 things". heir: from Succession.heirs().
static func inherits_text(heir: Dictionary) -> String:
	var money := int(heir.get("inherits", 0))
	var things := int(heir.get("things", 0))
	if things == 0:
		return TextFormat.line("Inherits %s") % TextFormat.money(money) if money > 0 \
				else TextFormat.line("Inherits nothing but the name")
	var count := TextFormat.line("1 thing") if things == 1 else TextFormat.line("%d things") % things
	return TextFormat.line("Inherits %s and %s") % [TextFormat.money(money), count] if money > 0 \
			else TextFormat.line("Inherits %s") % count


# "Died at 87 from old age. Left $12,000 in the bank (or "$500 of debt"). Best known for Logic."
static func _paragraph(summary: Dictionary) -> String:
	var top_keys: Array[String] = summary["top_attributes"]
	var top := PackedStringArray()
	for key in top_keys:
		top.append(TextFormat.line(key.capitalize()))
	var money := int(summary["money"])
	var parts := PackedStringArray([
		TextFormat.line("Died at %d from %s.") % [summary["age"], summary["cause"]],
		TextFormat.line("Left %s in the bank.") % TextFormat.money(money) if money >= 0
				else TextFormat.line("Left %s of debt.") % TextFormat.money(-money),
		TextFormat.line("Best known for %s.") % ", ".join(top),
	])
	var peak_fame := int(summary.get("fame", 0))
	if peak_fame >= 10:
		parts.append(TextFormat.line("%s at the peak, with %s followers.") % [
			TextFormat.line(Fame.tier_for(peak_fame)),
			TextFormat.count(int(summary.get("followers", 0)))])
	return " ".join(parts)


func _show_milestones(summary: Dictionary) -> void:
	UiKit.clear(_milestone_rows)
	var milestones: Array = summary.get("milestones", [])
	_milestones_card.visible = not milestones.is_empty()
	var short: String = summary.get("currency_short", "PP")
	_pp_earned.text = TextFormat.line("+%d %s") % [summary.get("pp_earned", 0), short]
	for m: Dictionary in milestones:
		var row := HBoxContainer.new()
		row.custom_minimum_size.y = Palette.px(ROW_HEIGHT)
		row.add_theme_constant_override("separation", Palette.px(10))
		var tier := String(m.get("tier", "bronze"))
		row.add_child(PrestigeScreen.tier_badge(TextFormat.line(String(
				PrestigeView.TIER_NAMES.get(tier, tier.capitalize())))))
		var name := UiKit.label(m["name"], &"RowTitle", true)
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name)
		row.add_child(UiKit.label("+%d" % int(m["reward"]), &"GoldChip"))
		_milestone_rows.add_child(HSeparator.new())
		_milestone_rows.add_child(row)


func _add_stat(value: String, caption: String) -> void:
	var tile := PanelContainer.new()
	tile.mouse_filter = Control.MOUSE_FILTER_PASS  # let drags reach the scroll
	tile.theme_type_variation = &"Screen"
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box := UiKit.vbox(0)
	var number := UiKit.label(value, &"StatValue")
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(number)
	var label := UiKit.label(caption, &"Caption")
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(label)
	tile.add_child(box)
	_stats.add_child(tile)


static func _chip(text: String) -> PanelContainer:
	var chip := PanelContainer.new()
	chip.mouse_filter = Control.MOUSE_FILTER_PASS  # let drags reach the scroll
	chip.theme_type_variation = &"Pill"
	chip.add_child(UiKit.label(text, &"ChipLabel"))
	return chip


# "Jane Doe (Child) ......... $50,000"; the state has no relation kind.
static func _estate_row(heir: Dictionary) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = Palette.px(ROW_HEIGHT)
	var kind: String = heir["kind"]
	var who: String = heir["name"] if kind == "state" else TextFormat.line("%s (%s)") % [
		heir["name"], TextFormat.line(kind.capitalize())]
	var name := UiKit.label(who, &"RowTitle", true)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name)
	row.add_child(UiKit.label(TextFormat.money(heir["amount"]), &"Small"))
	return row


# Accent button: portrait, "Play as Robin, 30" and what they inherit, then a chevron.
func _heir_card(heir: Dictionary) -> Button:
	var button := Button.new()
	button.mouse_filter = Control.MOUSE_FILTER_PASS  # drags scroll the list
	var title := TextFormat.line("Play as %s, %d") % [heir["name"], heir["age"]]
	button.accessibility_name = title
	button.pressed.connect(heir_chosen.emit.bind(heir["id"]))
	var content := UiKit.card_button(button, &"HeirButton", 60, 14, 8)
	content.add_child(Portrait.rect(heir["person"] as LifeCharacter, 38))
	var text := UiKit.vbox(2)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.add_child(UiKit.label(title, &"HeirName"))
	text.add_child(UiKit.label(inherits_text(heir), &"OnAccent"))
	content.add_child(text)
	content.add_child(Icons.line_rect("chevron", 18, Palette.on_accent))
	return button


# The paragraph keeps the design's 310 px measure unless the screen is narrower.
func _fit_widths() -> void:
	UiKit.fit_width([_details] as Array[Control], self, DETAILS_WIDTH)
