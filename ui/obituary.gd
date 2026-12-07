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
