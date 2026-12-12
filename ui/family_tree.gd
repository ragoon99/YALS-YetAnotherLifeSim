class_name FamilyTree
extends PanelContainer
## The family line, oldest generation first: one entry per life with years, career, net
## worth and how it ended.

signal back_requested

@onready var _title: Label = %Title
@onready var _subtitle: Label = %Subtitle
@onready var _entries: VBoxContainer = %Entries
@onready var _back: Button = %BackButton


func _ready() -> void:
	_back.pressed.connect(back_requested.emit)


## view: Dynasty.tree_view() (entries oldest first; "died" 0 = still alive).
func show_tree(view: Dictionary) -> void:
	_title.text = TextFormat.line("The %s Family") % view["family_name"]
	_subtitle.text = TextFormat.line("Generation %d  ·  Reputation %d") % [
		view["generation"], view["reputation"]]
	for child in _entries.get_children():
		_entries.remove_child(child)
		child.queue_free()
	var entries: Array = view["entries"]
	# One card per generation, joined by a short line; the newest is highlighted.
	for i in entries.size():
		if i > 0:
			var link := ColorRect.new()
			link.color = Palette.TRACK
			link.custom_minimum_size = Vector2(4, 28)
			link.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			_entries.add_child(link)
		var card := PanelContainer.new()
		if i == entries.size() - 1:
			card.theme_type_variation = &"TintCard"
		var label := Label.new()
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_size_override("font_size", 26)
		label.text = _entry_text(i + 1, entries[i])
		card.add_child(label)
		_entries.add_child(card)


static func _entry_text(generation: int, e: Dictionary) -> String:
	var died := int(e["died"])
	var years := "%d – %d" % [e["born"], died] if died > 0 \
			else TextFormat.line("born %d") % e["born"]
	var lines := PackedStringArray([
		TextFormat.line("%d. %s (%s)") % [generation, e["name"], years],
	])
	var career := String(e["career_name"])
	if not career.is_empty():
		lines.append(TextFormat.line("Career: %s%s") % [
			career, TextFormat.line(", reached the top") if e["top"] else ""])
	lines.append(TextFormat.line("Net worth: %s") % TextFormat.money(e["net_worth"]))
	if e["record"]:
		lines.append(TextFormat.line("Criminal record"))
	var ribbon_names: Array = e.get("ribbon_names", [])
	if not ribbon_names.is_empty():
		lines.append(TextFormat.line("Ribbons: %s") % ", ".join(PackedStringArray(ribbon_names)))
	if died > 0:
		lines.append(TextFormat.line("Died at %d from %s.") % [e["age"], e["cause"]])
	return "\n".join(lines)
