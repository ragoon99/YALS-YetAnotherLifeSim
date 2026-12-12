class_name FamilyTree
extends PanelContainer
## The family line, oldest generation first: a card per generation with the life played in
## it (years, career, net worth, how it ended), joined by short lines.

signal back_requested

const PLAYED := Color("#FBEBCB")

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
		if i > 0:
			var line := ColorRect.new()
			line.color = Palette.DARK_MUTED
			line.custom_minimum_size = Vector2(Palette.px(2), Palette.px(24))
			line.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			_entries.add_child(line)
		_entries.add_child(_generation_card(i + 1, entries[i]))


func _generation_card(generation: int, e: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_PASS  # let drags reach the scroll
	card.theme_type_variation = &"GenerationCard"
	var box := UiKit.vbox(8)
	card.add_child(box)
	box.add_child(UiKit.section(TextFormat.line("Generation %d") % generation))
	box.add_child(_person_tile(e))
	return card


# Tile tinted sage for the life being played now, honey for earlier ones.
static func _person_tile(e: Dictionary) -> PanelContainer:
	var died := int(e["died"])
	var tile := PanelContainer.new()
	tile.mouse_filter = Control.MOUSE_FILTER_PASS  # let drags reach the scroll
	var style := StyleBoxFlat.new()
	style.bg_color = Palette.PRIMARY_TINT if died == 0 else PLAYED
	style.set_corner_radius_all(Palette.px(12))
	style.set_content_margin_all(Palette.px(10))
	tile.add_theme_stylebox_override("panel", style)
	var box := UiKit.vbox(2)
	tile.add_child(box)
	box.add_child(UiKit.label(e["name"], &"Strong"))
	var years := "%d – %d" % [e["born"], died] if died > 0 \
			else TextFormat.line("%d – · you") % e["born"]
	box.add_child(UiKit.label(years, &"Tiny"))
	var note := PackedStringArray([
			TextFormat.line("Played") if died > 0 else TextFormat.line("You"),
	])
	var career := String(e["career_name"])
	if not career.is_empty():
		note.append(career + (TextFormat.line(" (top)") if e["top"] else ""))
	note.append(TextFormat.money(e["net_worth"]))
	if e["record"]:
		note.append(TextFormat.line("Criminal record"))
	box.add_child(_note(" · ".join(note)))
	var ribbon_names: Array = e.get("ribbon_names", [])
	if not ribbon_names.is_empty():
		box.add_child(_note(TextFormat.line("Ribbons: %s") % ", ".join(
				PackedStringArray(ribbon_names))))
	if died > 0:
		box.add_child(_note(TextFormat.line("Died at %d from %s.") % [e["age"], e["cause"]]))
	return tile


static func _note(text: String) -> Label:
	var label := UiKit.label(text, &"Tiny", true)
	label.add_theme_color_override("font_color", Palette.DARK_SURFACE_ALT)
	return label


# "Okafor" -> "Okafors", "Jones" -> "Joneses".
static func _plural(family_name: String) -> String:
	for ending: String in ["s", "x", "z", "ch", "sh"]:
		if family_name.ends_with(ending):
			return family_name + "es"
	return family_name + "s"
