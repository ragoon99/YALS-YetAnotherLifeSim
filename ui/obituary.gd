class_name Obituary
extends MarginContainer
## End-of-life summary.

signal new_life_requested

@onready var _details: Label = %Details


func _ready() -> void:
	%NewLifeButton.pressed.connect(new_life_requested.emit)


func show_summary(summary: Dictionary) -> void:
	var top: Array = summary["top_attributes"].map(func(a: String) -> String: return a.capitalize())
	_details.text = "\n".join([
		summary["name"],
		"%d – %d" % [summary["born"], summary["died"]],
		"",
		"Died at %d from %s." % [summary["age"], summary["cause"]],
		"Money left behind: %s" % TextFormat.money(summary["money"]),
		"Best known for: %s" % ", ".join(top),
		"",
		"Life score: %d" % summary["score"],
	])
