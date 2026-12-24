class_name CopySheets
extends RefCounted
## Sheets about things that may not be real, for EventModal.show_collection: an odd lot, what the
## expert says about it, and a copy of my own. Picks: "check:<id>" is "do:check:<id>", "risk:<id>"
## sits down for the lot, the others are in CollectionSheets.

const PICTURE := 100
const LOOK := 130


## view: Copies.odd_view().
static func odd(view: Dictionary, on_pick: Callable) -> Dictionary:
	var body := CollectionSheets.sheet_body()
	var id := String(view["id"])
	var top := UiKit.hbox(16)
	top.add_child(Icons.valuable(id, PICTURE))
	var words := UiKit.vbox(2)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var title := UiKit.label(view["name"], &"StatValue", true)
	title.name = "SheetTitle"
	words.add_child(title)
	words.add_child(UiKit.label(view["sub"], &"Caption", true))
	if view["fills"]:
		words.add_child(UiKit.label(TextFormat.line("★ Fills my set"), &"HintGood"))
	top.add_child(words)
	body.add_child(top)
	body.add_child(UiKit.label(view["doubt"], &"StoryText", true))
	var facts := UiKit.vbox(0)
	facts.add_child(CollectionSheets.fact(TextFormat.line("If it's real"),
			CollectionSheets.value_label(view["real"])))
	facts.add_child(CollectionSheets.fact(TextFormat.line("If it's a copy"),
			CollectionSheets.value_label(view["copy"])))
	facts.add_child(_ask(view, on_pick))
	body.add_child(facts)
	return {"body": body, "buttons": [
		CollectionSheets.pick_button(TextFormat.line("Leave it"), "auction", on_pick, &"ChoiceButton"),
		_sit(TextFormat.line("Risk it, from %s"), view, on_pick),
	] as Array[Button]}


## view: Copies.checked_view().
static func checked(view: Dictionary, on_pick: Callable) -> Dictionary:
	var body := verdict(view, TextFormat.line("The expert says"), LOOK)
	if view["copy"]:
		return {"body": body, "buttons": [CollectionSheets.pick_button(
				TextFormat.line("Back to the lots"), "auction", on_pick)] as Array[Button]}
	return {"body": body, "buttons": [
		CollectionSheets.pick_button(TextFormat.line("Leave it"), "auction", on_pick, &"ChoiceButton"),
		_sit(TextFormat.line("Sit down, from %s"), view, on_pick),
	] as Array[Button]}


## A piece of mine turned out to be a copy. view: Collecting.piece_view(), look:
## Collecting.expert_view(), who says so.
static func mine(view: Dictionary, look: Dictionary, who: String, on_pick: Callable) -> Dictionary:
	var body := verdict(look, who, 140)
	var facts := UiKit.vbox(0)
	facts.add_child(CollectionSheets.fact(TextFormat.line("I paid"),
			CollectionSheets.value_label(CollectionSheets.paid_text(view))))
	facts.add_child(CollectionSheets.fact(TextFormat.line("As a real one"),
			CollectionSheets.value_label(TextFormat.money(view["as_real"]))))
	facts.add_child(CollectionSheets.fact(TextFormat.line("In the set"),
			CollectionSheets.value_label(TextFormat.line("Doesn't count"))))
	body.add_child(facts)
	return {"body": body, "buttons": [CollectionSheets.pick_button(
			TextFormat.line("Back to the shelf"), "shelves", on_pick)] as Array[Button]}


## The glass goes over the piece, then the answer. view: {"id", "worth", "copy", "says"}.
static func verdict(view: Dictionary, who: String, size: int) -> VBoxContainer:
	var body := CollectionSheets.sheet_body(10)
	var worth := UiKit.label(TextFormat.money(view["worth"]), &"BigNumber")
	worth.name = "ExpertWorth"
	var answer: Array[Control] = [worth,
			UiKit.label(TextFormat.line("✕ It's a copy"), &"HintBad") if view["copy"]
			else UiKit.label(TextFormat.line("✓ It's real"), &"HintGood"),
			UiKit.label("“%s”" % view["says"], &"StoryText", true)]
	body.add_child(ExpertLook.new(view["id"], ExpertLook.NO_BAR, answer, size))
	for label: Label in [UiKit.label(who, &"Caption")] + answer:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body.add_child(label)
	return body


# A fact that is a button: the expert, and what one costs.
static func _ask(view: Dictionary, on_pick: Callable) -> Button:
	var fee := int(view["fee"])
	var short := fee - int(view["bank"])
	var button := Button.new()
	button.name = "Ask"
	var title := TextFormat.line("Ask an expert first")
	var sub := TextFormat.line("%s to go") % TextFormat.money(short) if short > 0 \
			else TextFormat.line("About half of the odd ones are copies")
	button.accessibility_name = ", ".join([title, sub, TextFormat.money(fee)])
	var end := UiKit.hbox(8)
	end.add_child(UiKit.label(TextFormat.money(fee), &"Strong"))
	end.add_child(Icons.line_rect("chevron", 16, Palette.accent_text))
	var parts := UiKit.list_row(button, Icons.art_slot("valuables/glass", 30, 36), title, sub, end, 56)
	var line := parts["sub"] as Label
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	button.disabled = short > 0
	button.pressed.connect(on_pick.bind(CollectionSheets.PICK + "do:check:" + String(view["id"])))
	return button


static func _sit(text: String, view: Dictionary, on_pick: Callable) -> Button:
	var button := CollectionSheets.pick_button(text % TextFormat.money(view["start"]),
			"risk:" + String(view["id"]), on_pick)
	button.disabled = int(view["start"]) > int(view["bank"])
	return button
