class_name BirthSheets
extends RefCounted
## The sheets before a new life, for the Origins skills: what the stork asks (see Origins.questions) and
## the three families.


## on_done gets {"siblings", "trait", "luggage"}, with only what was asked and chosen (picked so far).
## show(sheet, on_closed) opens another sheet in place of this one: a question with a long list has its
## own, and closing that comes back here.
static func questions(asked: Dictionary, traits: Array[Dictionary], show: Callable, on_done: Callable,
		picked := {}) -> BottomSheet:
	var sheet := BottomSheet.new(TextFormat.line("The stork has a few questions"),
			TextFormat.line("Leave out what you'd rather not know."))
	var again := func() -> void:
		show.call(questions(asked, traits, show, on_done, picked))
	if asked["siblings"]:
		sheet.list.add_child(_siblings(picked))
	if asked["trait"]:
		var mine := traits.filter(func(t: Dictionary) -> bool: return t["id"] == picked.get("trait", ""))
		sheet.list.add_child(_question("trait", "star" if mine.is_empty() else String(mine[0]["icon"]),
				TextFormat.line("One more trait"),
				TextFormat.line("Surprise me") if mine.is_empty() else TextFormat.line(String(mine[0]["name"])),
				func() -> void: show.call(trait_list(traits, picked, again), again)))
	var things: Array = asked["things"]
	if not things.is_empty():
		var bag: Dictionary = picked.get("luggage", {})
		sheet.list.add_child(_question("luggage", bag.get("icon", "suitcase"),
				TextFormat.line("From my last life"), bag.get("name", TextFormat.line("Nothing")),
				func() -> void: show.call(thing_list(things, picked, again), again)))
	var go := Button.new()
	go.name = "GoButton"
	go.text = TextFormat.line("That's all")
	go.theme_type_variation = &"PrimaryButton"
	go.custom_minimum_size.y = Palette.px(48)
	go.pressed.connect(func() -> void: on_done.call(picked))
	sheet.foot.add_child(go)
	return sheet


static func trait_list(traits: Array[Dictionary], picked: Dictionary, back: Callable) -> BottomSheet:
	var rows: Array[Dictionary] = [{"id": "any", "icon": "dice", "name": TextFormat.line("Surprise me"),
			"sub": TextFormat.line("The stork picks one")}]
	for t in traits:
		rows.append({"id": t["id"], "icon": t["icon"],
				"name": TextFormat.line(String(t["name"])), "sub": _about(t), "value": t["id"]})
	return _list(TextFormat.line("One more trait"), rows, picked, "trait", back)


static func thing_list(things: Array, picked: Dictionary, back: Callable) -> BottomSheet:
	var rows: Array[Dictionary] = [{"id": "none", "icon": "suitcase", "name": TextFormat.line("Nothing"),
			"sub": TextFormat.line("I travel light")}]
	for i in things.size():
		var thing: Dictionary = things[i]
		rows.append({"id": "thing_%d" % i, "icon": thing["icon"], "name": thing["name"], "sub": "",
				"value": thing})
	return _list(TextFormat.line("From my last life"), rows, picked, "luggage", back)


## families: from GameManager.families().
static func storks(families: Array[Dictionary], on_pick: Callable) -> BottomSheet:
	var sheet := BottomSheet.new(TextFormat.line("Three storks are waiting"),
			TextFormat.line("Choose who opens the door."))
	for i in families.size():
		var family := families[i]
		sheet.list.add_child(AssetRows.row({"id": "family_%d" % i, "icon": "people", "name": family["name"],
				"sub": family["sub"], "warn": "", "value": "", "change": "", "trend": 0,
				"note": family["note"]}, on_pick.bind(family),
				Portrait.rect(family["mother"] as LifeCharacter, 52, false)))
	return sheet


# How many brothers and sisters: one strip, all choices the same size.
static func _siblings(picked: Dictionary) -> VBoxContainer:
	var box := UiKit.vbox(8)
	box.add_child(UiKit.section(TextFormat.line("Brothers and sisters")))
	var bar := PanelContainer.new()
	bar.theme_type_variation = &"SegmentBar"
	box.add_child(bar)
	var row := UiKit.hbox(1)  # six have to fit at the largest text
	bar.add_child(row)
	var group := ButtonGroup.new()
	for i in range(LifeGenerator.ANY, LifeGenerator.MOST_SIBLINGS + 1):
		var button := Button.new()
		button.name = "Siblings%d" % i
		button.theme_type_variation = &"SegmentButton"
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = i == int(picked.get("siblings", LifeGenerator.ANY))
		button.text = TextFormat.line("Any") if i == LifeGenerator.ANY else str(i)
		button.custom_minimum_size.y = Palette.px(48)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(func() -> void:
			if i == LifeGenerator.ANY:
				picked.erase("siblings")
			else:
				picked["siblings"] = i)
		row.add_child(button)
	var gap := Control.new()
	gap.custom_minimum_size.y = Palette.px(8)
	box.add_child(gap)
	return box


static func _question(id: String, icon: String, name: String, answer: String, on_press: Callable) -> Button:
	return AssetRows.row({"id": id, "icon": icon, "name": name, "sub": answer, "warn": "", "value": "",
			"change": "", "trend": 0}, on_press)


# rows: [{"id", "icon", "name", "sub", "value"?: what picking it means}]; a tick marks the picked one.
static func _list(title: String, rows: Array[Dictionary], picked: Dictionary, key: String,
		back: Callable) -> BottomSheet:
	var sheet := BottomSheet.new(title, "", TextFormat.line("Back"))
	for row in rows:
		var button := AssetRows.row(row.merged({"warn": "", "value": "", "change": "", "trend": 0}, true),
				func() -> void:
					if row.has("value"):
						picked[key] = row["value"]
					else:
						picked.erase(key)
					back.call())
		var on: bool = picked.get(key) == row.get("value")
		var mark := button.find_child("GoArrow", true, false) as TextureRect
		mark.texture = Icons.named("check")
		mark.custom_minimum_size = Vector2.ONE * Palette.px(22)
		mark.self_modulate.a = 1.0 if on else 0.0
		if on:
			button.accessibility_name += ", " + TextFormat.line("picked")
		sheet.list.add_child(button)
	return sheet


# "More logic, less fitness"
static func _about(t: Dictionary) -> String:
	var parts := PackedStringArray()
	var bias: Dictionary = t["potential"]
	for attr: String in bias:
		var name := Attributes.display_name(attr).to_lower()
		parts.append((TextFormat.line("more %s") if int(bias[attr]) > 0 else TextFormat.line("less %s")) % name)
	return TextFormat.upper_first(", ".join(parts))
