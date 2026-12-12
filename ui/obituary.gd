class_name Obituary
extends PanelContainer
## End-of-life summary, with buttons to continue as an heir, see the family tree or start over.

signal new_life_requested
signal heir_chosen(person_id: int)
signal family_tree_requested

@onready var _details: Label = %Details
@onready var _heir_buttons: VBoxContainer = %HeirButtons
@onready var _family_tree: Button = %FamilyTreeButton
@onready var _new_life: Button = %NewLifeButton


func _ready() -> void:
	_new_life.pressed.connect(new_life_requested.emit)
	_family_tree.pressed.connect(family_tree_requested.emit)


## successors: [{"id", "name", "age"}] from Succession.heirs().
func show_successors(successors: Array[Dictionary]) -> void:
	for child in _heir_buttons.get_children():
		_heir_buttons.remove_child(child)
		child.queue_free()
	for heir in successors:
		var button := Button.new()
		button.theme_type_variation = &"CardButton"
		button.text = TextFormat.line("Continue as %s (%d)") % [heir["name"], heir["age"]]
		button.custom_minimum_size.y = 104
		button.pressed.connect(heir_chosen.emit.bind(heir["id"]))
		_heir_buttons.add_child(button)


func show_summary(summary: Dictionary) -> void:
	var top_keys: Array[String] = summary["top_attributes"]
	var top := PackedStringArray()
	for key in top_keys:
		top.append(key.capitalize())
	var lines := PackedStringArray([
		summary["name"],
		"%d – %d" % [summary["born"], summary["died"]],
		"",
		"Died at %d from %s." % [summary["age"], summary["cause"]],
		"Money left behind: %s" % TextFormat.money(summary["money"]),
		TextFormat.line("Net worth: %s") % TextFormat.money(summary["net_worth"]),
		"Best known for: %s" % ", ".join(top),
		"",
		"Life score: %d" % summary["score"],
	])
	var peak_fame := int(summary.get("fame", 0))
	if peak_fame >= 10:
		lines.insert(lines.size() - 2, TextFormat.line("Fame: %s at the peak, %s followers") % [
			TextFormat.line(Fame.tier_for(peak_fame)),
			TextFormat.count(int(summary.get("followers", 0)))])
	var ribbon_names: Array = summary.get("ribbon_names", [])
	if not ribbon_names.is_empty():
		lines.append(TextFormat.line("Ribbons: %s") % ", ".join(PackedStringArray(ribbon_names)))
	var milestones: Array = summary.get("milestones", [])
	if not milestones.is_empty():
		var short: String = summary.get("currency_short", "PP")
		lines.append("")
		lines.append(TextFormat.line("Milestones: +%d %s") % [summary["pp_earned"], short])
		for m: Dictionary in milestones:
			lines.append(TextFormat.line("%s (+%d)") % [m["name"], m["reward"]])
	var heirs: Array = summary["heirs"]
	if not heirs.is_empty():
		lines.append("")
		lines.append(TextFormat.line("Heirs:"))
		for heir: Dictionary in heirs:
			lines.append(_heir_line(heir))
	_details.text = "\n".join(lines)


# "Jane Doe (Child): $50,000"; the state has no relation kind.
func _heir_line(heir: Dictionary) -> String:
	var amount := TextFormat.money(heir["amount"])
	var kind: String = heir["kind"]
	if kind == "state":
		return TextFormat.line("%s: %s") % [heir["name"], amount]
	return TextFormat.line("%s (%s): %s") % [
		heir["name"],
		TextFormat.line(kind.capitalize()),
		amount,
	]
