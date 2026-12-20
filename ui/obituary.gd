class_name Obituary
extends PanelContainer
## End-of-life summary: name and dates, a short paragraph, stat tiles, milestones earned,
## ribbons and heirs; then cards to continue as an heir, the family tree or a new life.

signal new_life_requested
signal heir_chosen(person_id: int)
signal family_tree_requested

## Design width of the paragraph under the name.
const DETAILS_WIDTH := 310
const ROW_HEIGHT := 40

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
@onready var _continue_label: Control = %ContinueLabel
@onready var _heir_buttons: VBoxContainer = %HeirButtons
@onready var _family_tree: Button = %FamilyTreeButton
@onready var _new_life: Button = %NewLifeButton


func _ready() -> void:
	_new_life.pressed.connect(new_life_requested.emit)
	_family_tree.pressed.connect(family_tree_requested.emit)
	get_viewport().size_changed.connect(_fit_widths)
	_fit_widths()


## successors: [{"id", "name", "full_name", "age", "inherits"}] from Succession.heirs().
func show_successors(successors: Array[Dictionary]) -> void:
	UiKit.clear(_heir_buttons)
	_continue_label.visible = not successors.is_empty()
	for heir in successors:
		_heir_buttons.add_child(_heir_card(heir))


func show_summary(summary: Dictionary) -> void:
	_name.text = summary["name"]
	var sub := PackedStringArray([
		"%d – %d" % [summary["born"], summary["died"]],
		TextFormat.line("aged %d") % summary["age"],
	])
	if not String(summary.get("city", "")).is_empty():
		sub.append(summary["city"])
	_sub.text = " · ".join(sub)
	_details.text = _paragraph(summary)
	UiKit.clear(_stats)
	_add_stat(str(summary["score"]), TextFormat.line("Life score"), Palette.gold_text)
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
	for heir: Dictionary in heirs:
		_estate_rows.add_child(HSeparator.new())
		_estate_rows.add_child(_estate_row(heir))
	_estate_card.visible = not heirs.is_empty()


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


func _add_stat(value: String, caption: String, color := Palette.ink) -> void:
	var tile := PanelContainer.new()
	tile.mouse_filter = Control.MOUSE_FILTER_PASS  # let drags reach the scroll
	tile.theme_type_variation = &"Screen"
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box := UiKit.vbox(0)
	var number := UiKit.label(value, &"StatValue")
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.add_theme_color_override("font_color", color)
	box.add_child(number)
	var label := UiKit.label(caption, &"Tiny")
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
	var name := UiKit.label(who, &"Body", true)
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
	var inherits := int(heir.get("inherits", 0))
	text.add_child(UiKit.label(TextFormat.line("Inherits %s") % TextFormat.money(inherits)
			if inherits > 0 else TextFormat.line("Inherits nothing but the name"), &"OnAccent"))
	content.add_child(text)
	content.add_child(Icons.line_rect("chevron", 18, Palette.on_accent))
	return button


# The paragraph keeps the design's 310 px measure unless the screen is narrower.
func _fit_widths() -> void:
	UiKit.fit_width([_details] as Array[Control], self, DETAILS_WIDTH)
