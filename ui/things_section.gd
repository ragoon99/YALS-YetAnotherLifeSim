class_name ThingsSection
extends VBoxContainer
## "My things" on the Assets tab: what I own, what my pets cost, and the shops and sales. picked uses the
## collection's picks (see CollectionSheets).

signal picked(pick: String)
## The row about my pets.
signal pets_picked

const ICON := 36
const HEIGHT := 60
const PETS := "pets"


## view: from Things.section_view().
func _init(view: Dictionary) -> void:
	name = "Things"
	add_theme_constant_override("separation", 0)
	add_child(UiKit.section(TextFormat.line("My things")))
	var change := int(view["change"])
	var spoken: Array[String] = [TextFormat.line("What I own"), String(view["own"])]
	var figures := UiKit.vbox(0)
	if not String(view["value"]).is_empty():
		figures.add_child(UiKit.label(view["value"], &"Strong"))
		spoken.append(String(view["value"]))
	if change != 0:
		figures.add_child(MarketSheet.delta(change, TextFormat.money(absi(change))))
		spoken.append(MarketSheet.spoken(change, TextFormat.money(absi(change))))
	for label: Label in figures.get_children():
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_row("mine", "own_things", TextFormat.line("What I own"), view["own"], figures, ", ".join(spoken))
	var pets: Array = view["pets"]["pets"]
	if not pets.is_empty():
		_add_pets(view["pets"])
	var shops := _row("shops", "shop", TextFormat.line("Shops and sales"), view["news"], null,
			"%s, %s" % [TextFormat.line("Shops and sales"), view["news"]])
	if not bool(view["can_go"]):
		shops.disabled = true
		(shops.find_child("GoArrow", true, false) as Control).hide()


# "Biscuit and Olive ... $1,500 a year".
func _add_pets(costs: Dictionary) -> void:
	var names: Array = (costs["pets"] as Array).map(func(p: Dictionary) -> String: return p["name"])
	var listed := String(names[0])
	for i in range(1, names.size()):
		listed = (TextFormat.line("%s and %s") if i == names.size() - 1 else "%s, %s") % [listed, names[i]]
	var total := TextFormat.money(costs["total"])
	var figures := UiKit.vbox(0)
	figures.add_child(UiKit.label(total, &"Strong"))
	figures.add_child(UiKit.label(TextFormat.line("a year"), &"Small"))
	for label: Label in figures.get_children():
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_row(PETS, "", TextFormat.line("My pets"), listed, figures, "%s, %s, %s" % [
			TextFormat.line("My pets"), listed, TextFormat.line("%s a year") % total],
			IconSticker.rect(costs["pets"][0]["art"], ICON))


func _row(pick: String, icon: String, title: String, sub: String, figures: Control,
		spoken: String, picture: Control = null) -> Button:
	var end := UiKit.hbox(8)
	if figures != null:
		end.add_child(figures)
	var arrow := Icons.line_rect("chevron", 16, Palette.accent_text)
	arrow.name = "GoArrow"
	end.add_child(arrow)
	var button := Button.new()
	button.name = "Row_" + pick
	button.accessibility_name = spoken
	var parts := UiKit.list_row(button, picture if picture != null else Icons.art_rect(icon, ICON), title, sub, end, HEIGHT)
	var line := parts["sub"] as Label
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	button.pressed.connect(pets_picked.emit if pick == PETS
			else picked.emit.bind(CollectionSheets.PICK + pick))
	add_child(button)
	return button
