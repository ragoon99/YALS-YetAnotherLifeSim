class_name CollectionSection
extends VBoxContainer
## My collection on the Assets tab: what it's worth, the dearest pieces, my shelves and the
## dealer. picked uses the collection's picks (see CollectionSheets).

signal picked(pick: String)

const ICON := 36
const ACTION_ICON := 30


## view: from Collecting.section_view().
func _init(view: Dictionary) -> void:
	name = "Collection"
	add_theme_constant_override("separation", 0)
	var count := int(view["count"])
	var head := UiKit.hbox(8)
	var title := UiKit.section(TextFormat.line("My collection"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	if count > 0:
		head.add_child(UiKit.label(CollectionSheets.pieces_text(count), &"Small"))
	add_child(head)
	if count > 0:
		var worth := HFlowContainer.new()
		worth.add_theme_constant_override("h_separation", Palette.px(10))
		worth.mouse_filter = Control.MOUSE_FILTER_IGNORE
		worth.add_child(UiKit.label(view["worth"], &"BigNumber"))
		var change := int(view["change"])
		if change != 0:
			var percent := MarketSheet.percent(change)
			percent.theme_type_variation = &"Strong"
			worth.add_child(percent)
			worth.add_child(UiKit.label(TextFormat.line("this year"), &"Caption"))
		for part: Control in worth.get_children():
			part.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		add_child(worth)
	for row: Dictionary in view["rows"]:
		add_child(_piece(row))
	if count > 0:
		var bits: Array[String] = []
		var more := int(view["more"])
		if more > 0:
			bits.append(TextFormat.line("1 more piece") if more == 1
					else TextFormat.line("%d more pieces") % more)
		var near := int(view["near"])
		if near > 0:
			bits.append(TextFormat.line("1 set nearly full") if near == 1
					else TextFormat.line("%d sets nearly full") % near)
		add_child(_action("shelf", TextFormat.line("All my shelves"), " · ".join(bits)
				if not bits.is_empty() else TextFormat.line("There's room for more"), "shelves"))
	if not bool(view["can_deal"]):
		add_child(CollectionSheets.no_dealer())
		return
	var stock := int(view["stock"])
	add_child(_action("dealer", TextFormat.line("The dealer"),
			TextFormat.line("Odile has nothing left this year") if stock == 0
			else TextFormat.line("Odile has 1 new thing this year") if stock == 1
			else TextFormat.line("Odile has %d new things this year") % stock, "dealer"))
	if not String(view["auction"]).is_empty():
		add_child(_action("gavel", TextFormat.line("The auction"), view["auction"], "auction"))


func _piece(row: Dictionary) -> Button:
	var change := int(row["change"])
	var figures := UiKit.vbox(0)
	figures.add_child(UiKit.label(row["value"], &"Strong"))
	if change != 0:
		figures.add_child(MarketSheet.delta(change, TextFormat.money(absi(change))))
	for label: Label in figures.get_children():
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var end := UiKit.hbox(8)
	end.add_child(figures)
	end.add_child(Icons.line_rect("chevron", 16, Palette.accent_text))
	var button := Button.new()
	button.name = "Piece_" + String(row["id"])
	var spoken: Array[String] = [String(row["name"]), String(row["sub"]), String(row["value"])]
	if change != 0:
		spoken.append(MarketSheet.spoken(change, TextFormat.money(absi(change))))
	button.accessibility_name = ", ".join(spoken)
	UiKit.list_row(button, Icons.valuable(row["id"], ICON), row["name"], row["sub"], end, 56)
	button.pressed.connect(picked.emit.bind(CollectionSheets.PICK + "piece:" + String(row["id"])))
	return button


func _action(icon: String, title: String, sub: String, pick: String) -> Button:
	var button := CollectionSheets.action(icon, title, sub, ICON, ACTION_ICON)
	button.name = "Row_" + pick
	button.pressed.connect(picked.emit.bind(CollectionSheets.PICK + pick))
	return button
