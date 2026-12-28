class_name HobbySheet
extends RefCounted
## The hobbies sheets, for EventModal.show_list: my hobbies, one of them, what to work on, for whom, which
## one takes a break, new ones and what I've made. HobbyDesk runs them: on_pick gets what a row leads to,
## one of the steps below with what it's about, or an option id. And trying out for a hobby's job, for
## show_sheet.

const HOBBY := "hobby_of:"
const WORK := "work"
const WHO := "who:"
const PERSON := "person:"
const SWAP := "swap:"
const NEW := "new"
const MADE := "made"
const THING := "thing:"
const PRO := "pro"
const FACE := 52
const TICK := 24
const BIG_ICON := 58
const FACT_HEIGHT := 41


## told: what just happened, instead of the line under the title. Without hobbies the new ones.
static func mine(state: GameState, told: String, on_pick: Callable) -> Dictionary:
	var body := _body()
	var hobbies := state.hobby_data.sheet(state)
	var going := hobbies.filter(func(h: Dictionary) -> bool: return h["goes_on"])
	var resting := hobbies.filter(func(h: Dictionary) -> bool: return not h["goes_on"])
	for part: Array in [[TextFormat.line("On the go"), going], [TextFormat.line("On a break"), resting]]:
		if not (part[1] as Array).is_empty():
			_head(body, part[0])
		for hobby: Dictionary in part[1]:
			body.add_child(_row("Hobby_" + String(hobby["id"]), _icon(hobby["id"]), hobby["name"],
					hobby["sub"], hobby["level"], on_pick.bind(HOBBY + String(hobby["id"]))))
	var fresh := state.hobby_data.new_ones(state)
	if hobbies.is_empty():
		_add_new(body, fresh, on_pick)
	var made := Projects.shelf_text(state)
	if not made.is_empty() or (not hobbies.is_empty() and not fresh.is_empty()):
		_head(body, TextFormat.line("More"))
	if not made.is_empty():
		body.add_child(_row("Made", "picture", TextFormat.line("What I've made"), made, "",
				on_pick.bind(MADE)))
	if not hobbies.is_empty() and not fresh.is_empty():
		body.add_child(_row("NewHobby", "spark", TextFormat.line("Try something new"),
				TextFormat.line("%d to pick from") % fresh.size(), "", on_pick.bind(NEW)))
	return {"title": TextFormat.line("Hobbies"), "body": body,
			"sub": state.hobby_data.prompt(state) if told.is_empty() else told}


static func one(state: GameState, id: String, told: String, on_pick: Callable) -> Dictionary:
	var body := _body()
	var hobby := state.hobby_data.view(state, id)
	if hobby["goes_on"]:
		_head(body, TextFormat.line("Working on"))
		var work: String = hobby["work"]
		if work.is_empty():
			body.add_child(_row("Work", "spark", TextFormat.line("What should I work on?"), hobby["sub"], "",
					on_pick.bind(WORK)))
		else:
			body.add_child(_row("Work", Projects.icon(state, id), work, Projects.when_done(state, id), "",
					on_pick.bind(WORK)))
	var who := Projects.regular(state, id)
	if not who.is_empty():
		_head(body, TextFormat.line("Who's in it"))
		body.add_child(_row("Who", who["icon"], who["name"], who["sub"], "", Callable(),
				Portrait.rect(who["person"], FACE, false) if String(who["icon"]).is_empty() else null))
	_head(body, TextFormat.line("Firsts"))
	for first in Projects.firsts(state, id):
		body.add_child(_row("First", "flag", first["name"], first["sub"], "", Callable(),
				_tick() if first["done"] else null))
	var pro: Dictionary = hobby["pro"]
	_head(body, TextFormat.line("More"))
	if not pro.is_empty():
		var closed := String(pro["closed"])
		body.add_child(_row("GoPro", Icons.career(pro["career"]), pro["label"],
				TextFormat.line("%d%% to be taken") % int(pro["odds"]) if closed.is_empty() else closed, "",
				on_pick.bind(PRO) if closed.is_empty() else Callable()))
	if id in state.hobby_data.places(state):
		body.add_child(_row("Rest", "moon", TextFormat.line("Take a break from it"),
				TextFormat.line("Makes room for another hobby"), "", on_pick.bind("hobby:rest:" + id)))
	elif not hobby["goes_on"] and not state.legal.in_prison():
		body.add_child(_row("Resume", _icon(id), TextFormat.line("Pick it up again"),
				TextFormat.line("There's room for it") if state.hobby_data.has_room(state)
				else TextFormat.line("Another one takes a break then"), "",
				on_pick.bind("hobby:resume:" + id)))
	var since: String = hobby["since"]
	var sub: String = hobby["level"] if since.is_empty() else "%s · %s" % [hobby["level"], since]
	return {"title": hobby["name"], "sub": sub if told.is_empty() else told, "body": body}


static func work(state: GameState, id: String, on_pick: Callable) -> Dictionary:
	var body := _body()
	for choice in Projects.choices(state, id):
		var pick := String(choice["id"])
		if choice["who"]:
			pick = WHO + pick.get_slice(":", 3)
		body.add_child(_row("Contest" if choice["contest"]
				else "Choice_" + String(choice["id"]).get_slice(":", 3), choice["icon"],
				choice["name"], choice["sub"], choice["note"],
				Callable() if choice["off"] else on_pick.bind(pick)))
	body.add_child(_row("Choice_none", "happy", TextFormat.line("Nothing, just play"),
			TextFormat.line("I get better anyway"), "", on_pick.bind("hobby:stop:" + id)))
	var working := Projects.title(state, id)
	return {"title": TextFormat.line("What should I work on?"), "body": body,
			"sub": state.hobby_data.name_of(id).capitalize() if working.is_empty()
			else TextFormat.line("Something else means giving this up: %s") % working}


## title: "A song for whom?".
static func people(title: String, list: Array[Dictionary], on_pick: Callable) -> Dictionary:
	var body := _body()
	for one_of in list:
		body.add_child(_row("Person_%d" % one_of["id"], "", one_of["name"], one_of["sub"], "",
				on_pick.bind(PERSON + str(one_of["id"])), Portrait.rect(one_of["person"], FACE, false)))
	return {"title": title, "sub": "", "body": body}


static func swap(state: GameState, on_pick: Callable) -> Dictionary:
	var body := _body()
	for id in state.hobby_data.places(state):
		var hobby := state.hobby_data.view(state, id)
		var working := String(hobby["work"])
		body.add_child(_row("Swap_" + id, _icon(id), hobby["name"], TextFormat.line("Nothing planned")
				if working.is_empty() else TextFormat.line("It would wait for me: %s") % working,
				hobby["level"], on_pick.bind(SWAP + id)))
	return {"title": TextFormat.line("Which one takes a break?"), "body": body,
			"sub": TextFormat.line("Two hobbies are all my evenings can hold.")}


static func fresh(state: GameState, told: String, on_pick: Callable) -> Dictionary:
	var body := _body()
	_add_new(body, state.hobby_data.new_ones(state), on_pick)
	return {"title": TextFormat.line("Try something new"), "sub": told, "body": body}


static func made(state: GameState, told: String, on_pick: Callable) -> Dictionary:
	var body := _body()
	for thing in Projects.shelf(state):
		var open := on_pick.bind(THING + str(thing["id"])) if thing["mine"] else Callable()
		body.add_child(_row("Thing_%d" % thing["id"], thing["icon"], thing["name"], thing["sub"], "", open))
	return {"title": TextFormat.line("What I've made"), "sub": told, "body": body}


static func thing(state: GameState, thing_id: int, on_pick: Callable) -> Dictionary:
	var body := _body()
	var shown := {}
	for one_of in Projects.shelf(state):
		if one_of["id"] == thing_id:
			shown = one_of
	for option in Projects.thing_options(state, thing_id):
		body.add_child(_row("Do_" + String(option["way"]), option["icon"], option["name"], option["sub"],
				option["note"], Callable() if option["off"] else on_pick.bind(String(option["id"]))))
	return {"title": shown["name"], "sub": "%s. %s" % [shown["when"], shown["note"]], "body": body}


## Before I give up my job for it.
static func go_pro(state: GameState, hobby: Dictionary, back: Callable) -> Dictionary:
	var pro: Dictionary = hobby["pro"]
	var odds := OptionSheets.odds_hint(int(pro["odds"]))
	var column := UiKit.vbox(8)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(UiKit.back_row(hobby["name"], back, null))
	column.add_child(_title(Icons.career(pro["career"]), pro["label"], [UiKit.label(odds["text"],
			StringName("Hint" + String(odds["mood"]).capitalize()))] as Array[Control]))
	var keeps := TextFormat.line("I can try again next year")
	var facts := UiKit.vbox(0)
	facts.add_child(fact(TextFormat.line("I start as"), pro["title"]))
	facts.add_child(fact(TextFormat.line("Pay"),
			TextFormat.line("%s a year") % TextFormat.money(pro["salary"])))
	if state.job != null:
		keeps = TextFormat.line("I keep my job")
		facts.add_child(fact(TextFormat.line("I give up"), "%s, %s" % [
				state.careers.title(state.job), TextFormat.money(state.job.salary)], true))
	facts.add_child(fact(TextFormat.line("If they say no"), keeps))
	facts.add_child(_line())
	var note := TextFormat.line("If I were a master at it, I'd start one step higher.")
	if int(hobby["skill"]) >= Hobbies.PRO_HEAD_START:
		note = TextFormat.line("I'm good enough to start one step higher.")
	return {"header": column, "body": [facts, UiKit.label(note, &"SheetText", true)],
			"buttons": [], "footer": CourseSheets.button_pair(TextFormat.line("Not yet"),
			TextFormat.line("Try out"))}


## A ruled row: what, and its value on the right.
static func fact(what: String, value: String, loss := false) -> VBoxContainer:
	var text := UiKit.label(value, &"Strong", true)
	if loss:
		text.add_theme_color_override("font_color", Palette.stamp)
	var box := UiKit.vbox(0)
	box.add_child(_line())
	var row := UiKit.hbox(12)
	row.custom_minimum_size.y = Palette.px(FACT_HEIGHT)
	var name := UiKit.label(what, &"Caption")
	name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(name)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(text)
	box.add_child(row)
	return box


static func _title(icon: String, text: String, lines: Array[Control]) -> HBoxContainer:
	var row := UiKit.hbox(14)
	row.add_child(Icons.art_slot(icon, BIG_ICON, BIG_ICON))
	var words := UiKit.vbox(1)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var name := UiKit.label(text, &"CardTitle", true)
	name.name = "SheetTitle"
	words.add_child(name)
	for line in lines:
		words.add_child(line)
	row.add_child(words)
	return row


static func _line() -> ColorRect:
	var line := ColorRect.new()
	line.color = Palette.line
	line.custom_minimum_size.y = 2
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


static func _add_new(body: VBoxContainer, list: Array[Dictionary], on_pick: Callable) -> void:
	for hobby in list:
		body.add_child(_row("New_" + String(hobby["hobby"]), _icon(hobby["hobby"]), hobby["name"],
				hobby["sub"], hobby["note"], on_pick.bind(String(hobby["id"]))))


static func _row(node_name: String, icon: String, title: String, sub: String, note: String,
		on_press: Callable, picture: Control = null) -> Button:
	var view := {"id": "", "icon": icon, "name": title, "sub": sub, "warn": "", "value": "",
			"change": "", "trend": 0}
	if not note.is_empty():
		view["note"] = note
	var row := AssetRows.row(view, on_press, picture)
	row.name = node_name
	return row


static func _head(body: VBoxContainer, text: String) -> void:
	var box := MarginContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("margin_top", Palette.px(12))
	box.add_child(UiKit.section(text))
	body.add_child(box)


static func _body() -> VBoxContainer:
	var body := UiKit.vbox(0)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return body


static func _icon(id: String) -> String:
	return Icons.HOBBIES.get(id, Icons.ART_FALLBACK)


static func _tick() -> Control:
	var slot := CenterContainer.new()
	slot.custom_minimum_size = Vector2.ONE * Palette.px(AssetRows.ICON)
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(Icons.line_rect("check", TICK, Palette.accent_text))
	return slot
