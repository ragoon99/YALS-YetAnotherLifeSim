class_name PresentSheet
extends RefCounted
## The sheet for a real birthday present (see Presents): who gave it, beside it on a shelf. Built
## like the sheets in CollectionSheets.

const FACE := 74
const PIECE := 108
const SHELF := 270
const PLANK := 5


## view: Presents.view().
static func build(view: Dictionary, on_pick: Callable) -> Dictionary:
	var body := CollectionSheets.sheet_body(10)
	body.add_child(_shelf(view))
	var words := UiKit.vbox(4)
	var title := UiKit.label(TextFormat.line("A real present from %s") % view["name"], &"StatValue", true)
	title.name = "SheetTitle"
	words.add_child(title)
	words.add_child(UiKit.label("%s. “%s”" % [view["piece"], view["says"]], &"DiaryPage", true))
	for label: Label in words.get_children():
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(words)
	var chips := HFlowContainer.new()
	chips.alignment = FlowContainer.ALIGNMENT_CENTER
	chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.chips(chips, [{"text": TextFormat.line("Mine now"), "kind": "positive"}])
	body.add_child(chips)
	return {"body": body, "buttons": [
		CollectionSheets.pick_button(TextFormat.line("Look at it"), "look:" + String(view["id"]),
				on_pick, &"ChoiceButton"),
		CollectionSheets.pick_button(TextFormat.line("Thank %s") % view["name"], "close", on_pick),
	] as Array[Button]}


## The row that says where a piece on my shelf is from. giver: Presents.giver_view().
static func from_row(giver: Dictionary) -> Control:
	var who := UiKit.hbox(12)
	if giver["person"] != null:
		who.add_child(Portrait.cut(giver["person"] as LifeCharacter, 26))
	who.add_child(CollectionSheets.value_label(from_text(giver)))
	return CollectionSheets.fact(TextFormat.line("From"), who)


## "Yonas, when I turned 34".
static func from_text(giver: Dictionary) -> String:
	return TextFormat.line("%s, when I turned %d") % [giver["name"], int(giver["age"])]


static func _shelf(view: Dictionary) -> Control:
	var box := UiKit.vbox(0)
	box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.custom_minimum_size.x = Palette.px(SHELF)
	var things := UiKit.hbox(34)
	things.alignment = BoxContainer.ALIGNMENT_CENTER
	if view["person"] != null:
		var face := Portrait.cut(view["person"] as LifeCharacter, FACE)
		face.size_flags_vertical = Control.SIZE_SHRINK_END
		things.add_child(face)
	things.add_child(IconSticker.rect("valuables/" + String(view["id"]), PIECE))
	box.add_child(things)
	for color: Color in [Shelf.WOOD, Shelf.WOOD_EDGE]:
		var plank := ColorRect.new()
		plank.color = color
		plank.custom_minimum_size.y = Palette.px(PLANK) * (0.6 if color == Shelf.WOOD else 0.4)
		plank.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(plank)
	return box
