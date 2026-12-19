class_name FamilyTree
extends PanelContainer
## The family line, oldest generation first: a card per generation with the life played in
## it (years, career, net worth, how it ended), joined by short lines.

signal back_requested

@onready var _title: Label = %Title
@onready var _subtitle: Label = %Subtitle
@onready var _reputation: Label = %Reputation
@onready var _entries: VBoxContainer = %Entries
@onready var _back: Button = %BackButton


func _ready() -> void:
	_back.pressed.connect(back_requested.emit)


## view: Dynasty.tree_view() (entries oldest first; "died" 0 = still alive).
func show_tree(view: Dictionary) -> void:
	_title.text = TextFormat.line("The %s") % _plural(String(view["family_name"]))
	var generation := int(view["generation"])
	_subtitle.text = (TextFormat.line("%d generation") if generation == 1
			else TextFormat.line("%d generations")) % generation
	_reputation.text = TextFormat.line("Family reputation: %d") % view["reputation"]
	UiKit.clear(_entries)
	var entries: Array = view["entries"]
	for i in entries.size():
		_entries.add_child(_generation(i + 1, entries[i], i == entries.size() - 1))


## The family's photos on the wall.
func show_room(info: Dictionary) -> void:
	(%Room as RoomScene).show_room("people", info)


# A dot on the family line with the life beside it; filled for the life being played.
static func _generation(number: int, e: Dictionary, last: bool) -> HBoxContainer:
	var died := int(e["died"])
	var row := UiKit.hbox(14)
	row.add_child(LineMark.new(died == 0, last))
	var box := UiKit.vbox(4)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(box)
	box.add_child(UiKit.section(TextFormat.line("Generation %d") % number))
	box.add_child(UiKit.label(e["name"], &"Subheading", true))
	box.add_child(UiKit.label("%d – %d" % [e["born"], died] if died > 0
			else "%d –" % int(e["born"]), &"Tiny"))
	var note := PackedStringArray([
			TextFormat.line("Played") if died > 0 else TextFormat.line("You"),
	])
	var career := String(e["career_name"])
	if not career.is_empty():
		note.append(career + (" " + TextFormat.line("(top)") if e["top"] else ""))
	note.append(TextFormat.money(e["net_worth"]))
	if e["record"]:
		note.append(TextFormat.line("Criminal record"))
	box.add_child(UiKit.label(" · ".join(note), &"Body", true))
	var ribbon_names: Array = e.get("ribbon_names", [])
	if not ribbon_names.is_empty():
		box.add_child(UiKit.label(TextFormat.line("Ribbons: %s") % ", ".join(
				PackedStringArray(ribbon_names)), &"Small", true))
	if died > 0:
		box.add_child(UiKit.label(TextFormat.line("Died at %d from %s.") % [e["age"], e["cause"]],
				&"Small", true))
	if not last:
		var gap := Control.new()
		gap.custom_minimum_size.y = Palette.px(16)
		box.add_child(gap)
	return row


# "Okafor" -> "Okafors", "Jones" -> "Joneses".
static func _plural(family_name: String) -> String:
	for ending: String in ["s", "x", "z", "ch", "sh"]:
		if family_name.ends_with(ending):
			return family_name + "es"
	return family_name + "s"


class LineMark:
	extends Control

	var _filled := false
	var _last := false


	func _init(filled: bool, last: bool) -> void:
		_filled = filled
		_last = last
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size.x = Palette.px(14)


	func _draw() -> void:
		var radius := size.x / 2.0
		var at := Vector2(radius, radius + Palette.px(1))
		var width := float(Palette.px(2))
		if not _last:
			draw_line(at + Vector2(0, radius), Vector2(radius, size.y), Palette.border, width)
		if _filled:
			draw_circle(at, radius, Palette.primary, true, -1.0, true)
		else:
			draw_arc(at, radius - width / 2.0, 0.0, TAU, 32, Palette.primary, width, true)
