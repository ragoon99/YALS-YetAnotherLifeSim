class_name Obituary
extends MarginContainer
## End-of-life summary.

signal new_life_requested

@onready var _details: Label = %Details
@onready var _new_life: Button = %NewLifeButton


func _ready() -> void:
	_new_life.pressed.connect(new_life_requested.emit)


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
