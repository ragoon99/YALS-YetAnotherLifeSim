class_name HelpPage
extends VBoxContainer
## The pages behind Settings and the menu: What's new, Feedback, About, Privacy policy and Licences.
## Their words are in data/about.json. A page can lead to another; Back returns the same way.

## The first page was left.
signal closed
## The latest changes were opened.
signal news_read
## kind: one of KINDS.
signal bug_written(message: String, email: String, kind: String)

const NEWS := "news"
const BUG := "bug"
## What feedback can be about: [id, icon].
const KINDS: Array[Array] = [["bug", "spider"], ["idea", "spark"], ["nice", "heart"]]
const KIND_HEIGHT := 72
const SENT := "sent"
const ABOUT := "about"
const PRIVACY := "privacy"
const LICENCES := "licences"
const LICENCE := "licence"
const DATA_PATH := "res://data/about.json"
const MESSAGE_LINES := 148
const MESSAGE_MAX := 4000
## A line at least this long in a licence was cut to fit, not ended.
const LICENCE_LINE := 55
## Letters of a licence laid out at a time, and how many screens of them wait below what I read.
const LICENCE_PIECE := 2000
const LICENCE_AHEAD := 1.5
const ROOM_AGE := 30

# Pages on the way here: [[page, argument], ...]; the last one is open.
var _trail: Array[Array] = []
var _data: Dictionary = {}
var _back: Button
var _scroll: ScrollContainer
var _list: VBoxContainer
# The open licence: where its text goes, and the paragraphs that aren't laid out yet.
var _licence: VBoxContainer
var _paragraphs: PackedStringArray = []
var _next_paragraph := 0
var _message: TextEdit
var _email: LineEdit
var _send: Button
var _problem: Label
var _question: Label
# A report being written survives a look at another page.
var _draft := ""
var _draft_email := ""
var _kind := "bug"


func _init() -> void:
	hide()
	add_theme_constant_override("separation", Palette.px(10))
	_back = Button.new()
	_back.name = &"HelpBack"
	_back.theme_type_variation = &"TitleButton"
	_back.icon = Icons.named("back")
	_back.add_theme_constant_override("icon_max_width", Palette.px(22))
	_back.add_theme_constant_override("h_separation", Palette.px(12))
	_back.custom_minimum_size = Vector2.ONE * Palette.px(48)
	_back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_back.accessibility_name = TextFormat.line("Back")
	_back.pressed.connect(go_back)
	add_child(_back)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	add_child(_scroll)
	_list = UiKit.vbox(18)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_list)
	var bar := _scroll.get_v_scroll_bar()
	bar.value_changed.connect(_read_on.unbind(1))
	bar.changed.connect(_read_on, CONNECT_DEFERRED)  # the last piece has its height now


## The newest version in the changelog.
static func latest() -> String:
	var log: Array = DataLoader.load_dict(DATA_PATH)["changelog"]
	return String((log[0] as Dictionary)["id"])


## Nothing is new to someone who has never played.
static func greet(has_played: bool) -> void:
	if Settings.seen_version.is_empty() and not has_played:
		Settings.set_seen_version(latest())


## The address players can write to.
static func contact() -> String:
	return String(DataLoader.load_dict(DATA_PATH)["contact"])


## An open row that leads somewhere, with a rule above it. trailing: small grey words.
static func link_row(title: String, sub := "", trailing := "", dot := false) -> Button:
	var button := Button.new()
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.accessibility_name = title
	var content := UiKit.card_button(button, &"RowButton", 52, 0, 6)
	UiKit.fit_height(button, content, 52, 6)
	var text := UiKit.vbox(2)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var name_label := UiKit.label(title, &"RowTitle", true)
	name_label.name = &"Title"
	text.add_child(name_label)
	if not sub.is_empty():
		text.add_child(UiKit.label(sub, &"Small", true))
	content.add_child(text)
	if dot:
		content.add_child(UiKit.dot(Palette.stamp, 8))
	if not trailing.is_empty():
		content.add_child(UiKit.label(trailing, &"Small"))
	content.add_child(Icons.line_rect("chevron", 18, Palette.accent_text))
	return button


func open(page: String) -> void:
	_trail = [[page, ""]]
	_show_page()
	show()


func is_open() -> bool:
	return visible


func page() -> String:
	return String(_trail.back()[0]) if visible else ""


## One page back; past the first one the pages close.
func go_back() -> void:
	_keep_draft()
	if page() == SENT:
		_trail.clear()
	else:
		_trail.pop_back()
	if _trail.is_empty():
		hide()
		closed.emit()
	else:
		_show_page()


## What became of the report: a thank-you, or where to write instead.
func show_sent(sent: bool) -> void:
	if sent:
		_draft = ""
		_draft_email = ""
		_trail = [[SENT, ""]]
		_show_page()
		return
	_send.disabled = false
	_problem.text = TextFormat.line("It couldn't be sent. Please write to %s instead.") % contact()
	_problem.show()


func _go(to: String, argument := "") -> void:
	_trail.append([to, argument])
	_show_page()


func _show_page() -> void:
	if _data.is_empty():
		_data = DataLoader.load_dict(DATA_PATH)
	UiKit.clear(_list)
	_licence = null
	_message = null
	_scroll.scroll_vertical = 0
	var argument := String(_trail.back()[1])
	match String(_trail.back()[0]):
		NEWS:
			_title(TextFormat.line("What's new"))
			_fill_news()
			news_read.emit()
		BUG:
			_title(TextFormat.line("Feedback"))
			_fill_bug()
		SENT:
			_title(TextFormat.line("Feedback"))
			_fill_sent()
		ABOUT:
			_title(TextFormat.line("About YALS"))
			_fill_about()
		PRIVACY:
			_title(TextFormat.line("Privacy policy"))
			_fill_privacy()
		LICENCES:
			_title(TextFormat.line("Licences"))
			_fill_licences()
		LICENCE:
			_title(argument)
			_fill_licence(_licence_text(argument))


func _title(text: String) -> void:
	_back.text = text


func _fill_news() -> void:
	var versions: Array = _data["changelog"]
	_list.add_child(_version(versions[0] as Dictionary))
	var older := UiKit.vbox(0)
	for entry: Dictionary in versions.slice(1):
		var details := _version(entry)
		details.hide()
		var button := link_row(String(entry["id"]), TextFormat.line(String(entry["title"])),
				TextFormat.line(String(entry["date"])))
		button.pressed.connect(func() -> void: details.visible = not details.visible)
		older.add_child(button)
		older.add_child(details)
	_list.add_child(older)


func _version(entry: Dictionary) -> VBoxContainer:
	var box := UiKit.vbox(18)
	var changes := UiKit.vbox(0)
	var head := UiKit.hbox(10)
	var title := UiKit.label(TextFormat.line(String(entry["title"])), &"CardTitle", true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var when := UiKit.label("%s · %s" % [entry["id"], TextFormat.line(String(entry["date"]))],
			&"Small")
	when.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(when)
	changes.add_child(head)
	for change: Dictionary in entry["changes"]:
		var row := UiKit.hbox(12)
		var icon := Icons.art_rect(String(change["icon"]), 28)
		icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(icon)
		var text := UiKit.vbox(2)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.add_child(UiKit.label(TextFormat.line(String(change["title"])), &"RowTitle", true))
		text.add_child(UiKit.label(TextFormat.line(String(change["text"])), &"Small", true))
		row.add_child(text)
		var pad := MarginContainer.new()
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for side: String in ["margin_top", "margin_bottom"]:
			pad.add_theme_constant_override(side, Palette.px(10))
		pad.add_child(row)
		changes.add_child(pad)
		changes.add_child(HSeparator.new())
	box.add_child(changes)
	var fixed: Array = entry["fixed"]
	if not fixed.is_empty():
		var list := UiKit.vbox(6)
		list.add_child(UiKit.section(TextFormat.line("Fixed")))
		for line: String in fixed:
			list.add_child(UiKit.label("•  " + TextFormat.line(line), &"SheetText", true))
		box.add_child(list)
	return box


func _fill_bug() -> void:
	_message = TextEdit.new()
	_message.name = &"Message"
	_message.text = _draft
	_message.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_message.custom_minimum_size.y = Palette.px(MESSAGE_LINES)
	_message.text_changed.connect(_on_message_changed)
	_list.add_child(_kinds())
	_field(" ", _message)
	_question = _message.get_parent().get_child(0) as Label
	_ask()
	_email = LineEdit.new()
	_email.name = &"Email"
	_email.text = _draft_email
	_email.placeholder_text = TextFormat.line("Optional")
	_email.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS
	_email.custom_minimum_size.y = Palette.px(48)
	_field(TextFormat.line("Your email, only if you'd like an answer"), _email)
	var facts := UiKit.vbox(6)
	facts.add_child(UiKit.section(TextFormat.line("Sent along with it")))
	for fact: Array in _facts():
		var row := UiKit.hbox(12)
		var key := UiKit.label(fact[0], &"Small")
		key.custom_minimum_size.x = Palette.px(92)
		row.add_child(key)
		var value := UiKit.label(fact[1], &"Body", true)
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(value)
		facts.add_child(row)
		facts.add_child(HSeparator.new())
	facts.add_child(UiKit.label(TextFormat.line("Your lives are not sent."), &"Small", true))
	_list.add_child(facts)
	_problem = UiKit.label("", &"SheetText", true)
	_problem.name = &"Problem"
	_problem.hide()
	_list.add_child(_problem)
	_send = _button(TextFormat.line("Send"), &"PrimaryButton", _on_send)
	_send.name = &"Send"
	_on_message_changed()


# A bug, an idea or something nice.
func _kinds() -> HBoxContainer:
	var names: Array[String] = [TextFormat.line("A bug"), TextFormat.line("An idea"),
			TextFormat.line("Something nice")]
	var row := UiKit.hbox(8)
	row.name = &"Kinds"
	for i in KINDS.size():
		var button := Button.new()
		button.name = String(KINDS[i][0]).capitalize() + "Kind"
		button.toggle_mode = true
		button.accessibility_name = names[i]
		button.custom_minimum_size.y = Palette.px(KIND_HEIGHT)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var words := UiKit.vbox(4)
		words.set_anchors_preset(Control.PRESET_FULL_RECT)
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var icon := Icons.art_rect(KINDS[i][1], 26)
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		words.add_child(icon)
		var title := UiKit.label(names[i], &"TileName", true)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		words.add_child(title)
		button.add_child(words)
		button.pressed.connect(func() -> void:
			_kind = KINDS[i][0]
			_show_kind(row)
			_ask())
		row.add_child(button)
	_show_kind(row)
	return row


func _show_kind(row: HBoxContainer) -> void:
	for i in KINDS.size():
		PickRing.dress(row.get_child(i) as Button, KINDS[i][0] == _kind)


# The question fits what I want to say.
func _ask() -> void:
	match _kind:
		"idea":
			_question.text = TextFormat.line("What's your idea?")
			_message.placeholder_text = TextFormat.line("What would you like to do in a life?")
		"nice":
			_question.text = TextFormat.line("What did you like?")
			_message.placeholder_text = TextFormat.line("We read these on bad days.")
		_:
			_question.text = TextFormat.line("What happened?")
			_message.placeholder_text = TextFormat.line("What did you do, and what went wrong?")


# [[name, value], ...]
func _facts() -> Array[Array]:
	return [
		[TextFormat.line("Game"), "%s · %s" % [latest(), TranslationServer.get_locale_name(
				TranslationServer.get_locale())]],
		[TextFormat.line("Phone"), "%s · %s" % [OS.get_model_name(), _system()]],
		[TextFormat.line("Hardware"),
				TextFormat.line("Graphics chip, memory, storage, screen, battery")],
		[TextFormat.line("Region"), TextFormat.line("Time zone and phone language")],
		[TextFormat.line("Screens"), TextFormat.line("Which ones were open, not what they said")],
		[TextFormat.line("Install ID"), TextFormat.line("A random number, not your name")],
	]


# Android gives its API level and a long build name ("36.S908BXXS…"): the level is enough.
func _system() -> String:
	if OS.get_name() == "Android":
		return "Android (API %s)" % OS.get_version().get_slice(".", 0)
	return "%s %s" % [OS.get_name(), OS.get_version()]


func _field(title: String, field: Control) -> void:
	var box := UiKit.vbox(8)
	box.add_child(UiKit.section(title))
	field.set("accessibility_name", title)
	box.add_child(field)
	_list.add_child(box)


func _button(text: String, look: StringName, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.theme_type_variation = look
	button.custom_minimum_size.y = Palette.px(48)
	button.pressed.connect(action)
	_list.add_child(button)
	return button


func _on_message_changed() -> void:
	if _message.text.length() > MESSAGE_MAX:
		_message.text = _message.text.left(MESSAGE_MAX)
	_send.disabled = _message.text.strip_edges().is_empty()


func _on_send() -> void:
	_send.disabled = true  # one tap, one report
	_keep_draft()
	bug_written.emit(_draft.strip_edges(), _draft_email.strip_edges(), _kind)


func _keep_draft() -> void:
	if _message != null:
		_draft = _message.text
		_draft_email = _email.text


func _fill_sent() -> void:
	var middle := UiKit.vbox(12)
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	middle.alignment = BoxContainer.ALIGNMENT_CENTER
	var letter := Icons.art_rect("letter", 72)
	letter.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	middle.add_child(letter)
	for line: Array in [[TextFormat.line("Thank you"), &"Title"], [TextFormat.line("Your message "
			+ "is on its way. If you're offline, it goes out the next time you play online."),
			&"ConfirmText"]]:
		var label := UiKit.label(line[0], line[1], true)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		middle.add_child(label)
	_list.add_child(middle)
	_button(TextFormat.line("Done"), &"PrimaryButton", go_back)
	_button(TextFormat.line("Write another"), &"", open.bind(BUG))


func _fill_about() -> void:
	var head := UiKit.vbox(6)
	for line: Array in [["YALS", &"Display"], [TextFormat.line("Yet Another Life Sim"), &"Small"],
			[TextFormat.line("Version %s") % latest(), &"Small"]]:
		var label := UiKit.label(line[0], line[1])
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		head.add_child(label)
	_list.add_child(head)
	var room := RoomScene.new()
	var person := LifeCharacter.new()
	person.gender = "female"
	person.age = ROOM_AGE
	_list.add_child(room)
	room.show_room("life", RoomScene.cover(person))
	for line: Array in [
		[TextFormat.line("Made by %s.") % String(_data["maker"]), &"SheetText"],
		[TextFormat.line("Thanks to everyone who makes Godot, to the people who drew the letters "
				+ "you are reading, and to anyone who ever reported a bug."), &"ConfirmText"],
		[TextFormat.line("Any likeness to a real life is a coincidence. Sorry about yours."),
				&"ConfirmText"],
	]:
		_list.add_child(UiKit.label(line[0], line[1], true))
	var write := link_row(TextFormat.line("Write to us"), contact())
	write.name = &"Write"
	write.pressed.connect(func() -> void: OS.shell_open("mailto:" + contact()))
	_list.add_child(write)


func _fill_privacy() -> void:
	var policy: Dictionary = _data["privacy"]
	_list.add_child(UiKit.label(TextFormat.line(String(policy["since"])), &"Small", true))
	for section: Dictionary in policy["sections"]:
		var box := UiKit.vbox(4)
		box.add_child(UiKit.label(TextFormat.line(String(section["title"])), &"CardTitle", true))
		box.add_child(UiKit.label(TextFormat.line(String(section["text"])), &"SheetText", true))
		_list.add_child(box)


func _fill_licences() -> void:
	_list.add_child(UiKit.label(TextFormat.line("YALS is built with work other people share "
			+ "freely. Tap one to read its licence."), &"ConfirmText", true))
	for group: Dictionary in _data["licences"]:
		var box := UiKit.vbox(0)
		box.add_child(UiKit.section(TextFormat.line(String(group["title"]))))
		for item: Dictionary in group["items"]:
			var sub := String(item.get("text", ""))
			var row := link_row(String(item["id"]), TextFormat.line(sub) if sub else "",
					TextFormat.line(String(item["licence"])))
			row.pressed.connect(_go.bind(LICENCE, String(item["id"])))
			box.add_child(row)
		_list.add_child(box)


# The engine's parts are very long: only what is about to be read gets laid out.
func _fill_licence(text: String) -> void:
	_licence = UiKit.vbox(12)
	_list.add_child(_licence)
	_paragraphs = text.split("\n\n", false)
	_next_paragraph = 0
	_read_on()


# Adds the next piece of the open licence when the end of what is there comes near.
func _read_on() -> void:
	if _licence == null or _next_paragraph >= _paragraphs.size():
		return
	var bar := _scroll.get_v_scroll_bar()
	if _next_paragraph > 0 and bar.max_value - bar.value > bar.page * (1.0 + LICENCE_AHEAD):
		return
	var piece := ""
	while _next_paragraph < _paragraphs.size() and piece.length() < LICENCE_PIECE:
		piece += ("" if piece.is_empty() else "\n\n") \
				+ _unwrapped(_paragraphs[_next_paragraph]).strip_edges()
		_next_paragraph += 1
	_licence.add_child(UiKit.label(piece, &"Small", true))


func _licence_text(id: String) -> String:
	for group: Dictionary in _data["licences"]:
		for item: Dictionary in group["items"]:
			if String(item["id"]) == id:
				match String(item["file"]):
					"godot":
						return Engine.get_license_text()
					"godot_parts":
						return _godot_parts()
					var file:
						return FileAccess.get_file_as_string(file).replace("\r", "")
	return ""


# Licence files break their lines for a wide page: joins the long ones again.
func _unwrapped(text: String) -> String:
	var lines := text.split("\n")
	var out := ""
	for i in lines.size():
		var next := lines[i + 1].strip_edges() if i + 1 < lines.size() else ""
		var goes_on := (lines[i].length() >= LICENCE_LINE and not next.is_empty()
				and not lines[i].begins_with("---") and not next.begins_with("---")
				and not next.begins_with("Copyright"))
		out += lines[i].strip_edges() + (" " if goes_on else "\n")
	return out


# Every part of the engine with who made it, then the full licences they use.
func _godot_parts() -> String:
	var out := PackedStringArray()
	for part: Dictionary in Engine.get_copyright_info():
		out.append("%s" % part["name"])
		for piece: Dictionary in part["parts"]:
			for owner_name: String in piece["copyright"]:
				out.append("© " + owner_name)
			out.append("%s" % piece["license"])
		out.append("")
	var texts := Engine.get_license_info()
	for licence: String in texts:
		out.append(licence)
		out.append(String(texts[licence]))
		out.append("")
	return "\n".join(out)
