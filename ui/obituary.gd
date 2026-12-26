class_name Obituary
extends PanelContainer
## End-of-life summary: name and dates, a farewell picture, a short paragraph, my face at every
## stage, three numbers, milestones earned, ribbons, heirs and who gets my things; then a card to continue as the first heir (a list for the
## others), the family tree or a new life.

signal new_life_requested
signal heir_chosen(person_id: int)
signal heirs_requested
signal family_tree_requested

## Design width of the paragraph under the name.
const DETAILS_WIDTH := 372
const ROW_HEIGHT := 48
const FACE_ROW_HEIGHT := 56
const FACE := 42
## Design px of my faces through the years, at most, and of the space each takes.
const PAST_FACE := 54
const PAST_FACE_ROOM := 62
## [an age in each stage, my mood then].
const AGES := [[2, "happy"], [8, "happy"], [17, "tired"], [34, "happy"], [58, "calm"]]
const SHOWN := 3  # people in a list; the others are counted

@onready var _name: Label = %Name
@onready var _sub: Label = %Sub
@onready var _farewell: FarewellScene = %Farewell
@onready var _faces: HBoxContainer = %Faces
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
	_farewell.show_farewell(summary)
	_show_faces(summary)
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
	_show_things(summary.get("things", []), summary.get("pets", []))


# Me at every stage I reached, the last time as I was at the end.
func _show_faces(summary: Dictionary) -> void:
	UiKit.clear(_faces)
	var me := summary["person"] as LifeCharacter
	var faces: Array = AGES.filter(func(past: Array) -> bool:
		return Skins.for_age(past[0]) != Skins.for_age(me.age) and int(past[0]) < me.age)
	faces.append([me.age, StickerRoom.my_mood({"health": 100, "happiness": summary["happiness"]})])
	_faces.visible = faces.size() > 1  # else it's the picture above again
	var room := minf(Palette.px(PAST_FACE_ROOM), floorf((get_viewport_rect().size.x
			- get_theme_stylebox("panel").get_minimum_size().x) / faces.size()))
	for i in faces.size():
		var past: Array = faces[i]
		var cell := UiKit.vbox(5)
		cell.custom_minimum_size.x = room
		if faces.size() > 3:
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_child(Portrait.rect(at_age(me, past[0]),
				mini(PAST_FACE, int((room / Palette.SCALE) * PAST_FACE / PAST_FACE_ROOM)), true, past[1]))
		var label := UiKit.label((TextFormat.line("At %d") if i == 0 else "%d") % int(past[0]), &"Small")
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(label)
		_faces.add_child(cell)


## Me as I was, alive, in what everybody that old wears; at the end in my own clothes.
static func at_age(me: LifeCharacter, age: int) -> LifeCharacter:
	var past := LifeCharacter.from_dict(me.to_dict())
	past.alive = true
	if age != me.age:
		past.outfit = {}
	past.age = age
	return past


# "The five dragons and 6 more ... Misha", one line for each person, then the pets.
# list: WillView.left_lines(). pets: LifeSummary.pets_left().
func _show_things(list: Array, pets: Array) -> void:
	UiKit.clear(_things_box)
	_things_box.visible = not list.is_empty() or not pets.is_empty()
	if not _things_box.visible:
		return
	_things_box.add_child(CollectionSheets.head(TextFormat.line("My things go to"),
			_others(list.size() - SHOWN) if list.size() > SHOWN else ""))
	for line: Dictionary in list.slice(0, SHOWN):
		_things_box.add_child(HSeparator.new())
		_things_box.add_child(_row(Icons.valuable(line["icon"], 34), line["text"], "",
				(line["person"] as LifeCharacter).first_name))
	for pet: Dictionary in pets:
		_things_box.add_child(HSeparator.new())
		_things_box.add_child(_row(Icons.art_slot(pet["icon"], 34, 34), pet["text"], "",
				TextFormat.line("The family")))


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
		var tier := String(m.get("tier", "bronze"))
		_milestone_rows.add_child(HSeparator.new())
		_milestone_rows.add_child(_row(Icons.art_slot("tier_" + tier, 26, 30), m["name"],
				TextFormat.line(String(PrestigeView.TIER_NAMES.get(tier, tier.capitalize()))),
				"+%d" % int(m["reward"])))


# A picture, a name with something small under it, and a value at the end.
static func _row(picture: Control, title: String, sub: String, value: String) -> HBoxContainer:
	var row := UiKit.hbox(10)
	row.custom_minimum_size.y = Palette.px(ROW_HEIGHT)
	row.add_child(picture)
	var text := UiKit.vbox(0)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.add_child(UiKit.label(title, &"RowTitle", true))
	if not sub.is_empty():
		text.add_child(UiKit.label(sub, &"Caption", true))
	row.add_child(text)
	var end := UiKit.label(value, &"Small")
	end.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(end)
	return row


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


# Whoever gets some of the money; the state has no face and no relation.
static func _estate_row(heir: Dictionary) -> HBoxContainer:
	var person := heir.get("person") as LifeCharacter
	var picture: Control = Icons.art_slot("museum", 34, FACE) if person == null \
			else Portrait.rect(person, FACE, false, "sad")
	var row := _row(picture, heir["name"], heir.get("title", ""), TextFormat.money(heir["amount"]))
	row.custom_minimum_size.y = Palette.px(FACE_ROW_HEIGHT)
	return row


# Accent button: portrait, "Play as Robin, 30" and what they inherit, then a chevron.
func _heir_card(heir: Dictionary) -> Button:
	var button := Button.new()
	button.mouse_filter = Control.MOUSE_FILTER_PASS  # drags scroll the list
	var title := TextFormat.line("Play as %s, %d") % [heir["name"], heir["age"]]
	button.accessibility_name = title
	button.pressed.connect(heir_chosen.emit.bind(heir["id"]))
	var content := UiKit.card_button(button, &"HeirButton", 60, 14, 8)
	content.add_child(Portrait.rect(heir["person"] as LifeCharacter, FACE, false, "sad"))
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
