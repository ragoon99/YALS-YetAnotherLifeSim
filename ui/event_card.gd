class_name EventCard
extends PanelContainer
## "This year" on the Life page's timeline: an event with its answers, what my answer led to,
## something that just happened, or a quiet year; or an earlier event, to read. Built once and
## refilled; it never leaves the page, so the layout doesn't jump. A swipe only moves its words.

signal choice_pressed(index: int)
## I let the card pass by (see Perks.can_daydream).
signal passed_by
signal notice_acknowledged
signal next_pressed

## How far (design px) the words slide while they fade.
const SLIDE := 48
const COMPANY_ICON := 50
const ICON := 44  # a picture that is no company
const BOSS_BADGE := 26
const SCENE := 112  # high
const FOUND := 64
const FRAMED := 56
const FRAME_WOOD := Color("#A97F58")
const FRAME_PAPER := Color("#E8EEF3")
const FOUND_DOWN := 14  # from the middle, onto the floor
const SPARK := Vector2(58, 20)
const LEAVE_SECONDS := 0.12
const ENTER_SECONDS := 0.2

var _waiting := false
var _done := false
var _told: Array[String] = []
var _question: PanelContainer
var _top: HBoxContainer
var _text: Label
var _margin: MarginContainer
var _body: VBoxContainer
var _asked: VBoxContainer
var _scene: VBoxContainer  # a wide picture above everything
var _picture: VBoxContainer  # the mascot of a company
var _sticker: EventSticker  # whoever it's about
var _chart: VBoxContainer  # its prices, under the words
var _extra: Control  # on a company's card, a tiny line or "Event 1 of 2" when there's room
var _fit: EasedHeight
var _swap: Tween
var _refill := Callable()  # puts in the words a swap is still waiting to show
var _shift := 0.0
var _used := false  # something was on the card before
var _in_sheet := false


func _init() -> void:
	theme_type_variation = &"EventCard"
	mouse_filter = Control.MOUSE_FILTER_PASS
	var column := UiKit.vbox(0)
	_fit = EasedHeight.new()
	add_child(_fit)
	_fit.add_child(column)
	_question = PanelContainer.new()
	_question.theme_type_variation = &"QuestionBlock"
	_question.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_question)
	_asked = UiKit.vbox(5)
	var asked := UiKit.vbox(6)
	_question.add_child(asked)
	_scene = UiKit.vbox(0)
	asked.add_child(_scene)
	var row := UiKit.hbox(12)
	asked.add_child(row)
	_chart = UiKit.vbox(0)
	asked.add_child(_chart)
	_picture = UiKit.vbox(0)
	row.add_child(_picture)
	_asked.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_asked.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_asked)
	_top = UiKit.hbox(8)
	_top.resized.connect(_fit_extra)
	_asked.resized.connect(_fit_sticker)
	_asked.add_child(_top)
	_text = UiKit.label("", &"CardText", true)
	_text.name = "EventText"
	_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var words := UiKit.hbox(6)
	_asked.add_child(words)
	words.add_child(_text)
	_sticker = EventSticker.new()
	words.add_child(_sticker)
	_margin = MarginContainer.new()
	_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_margin)
	_body = UiKit.vbox(8)
	_margin.add_child(_body)


## Becomes the top of a sheet instead (see EventModal.show_card): no card around it, the question
## up to the sheet's edges, and its handle.
func fill_sheet(sheet: StyleBoxFlat, handle_size: Vector2) -> void:
	_in_sheet = true
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var block := get_theme_stylebox("panel", &"QuestionBlock").duplicate() as StyleBoxFlat
	block.corner_radius_top_left = sheet.corner_radius_top_left
	block.corner_radius_top_right = sheet.corner_radius_top_right
	block.content_margin_left = sheet.content_margin_left
	block.content_margin_right = sheet.content_margin_right
	block.content_margin_top = sheet.content_margin_top
	_question.add_theme_stylebox_override("panel", block)
	var handle := ColorRect.new()
	handle.color = Palette.question.darkened(0.15) if not Palette.dark \
			else Palette.question.lightened(0.2)
	handle.custom_minimum_size = handle_size
	handle.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	handle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var column := _scene.get_parent()
	column.add_child(handle)
	column.move_child(handle, 0)


## Whether an event's card shows who it is about as a sticker, so they needn't be in my room too.
static func has_sticker(event: Dictionary) -> bool:
	return event.get("person") != null and _is_plain(event)


# Whether it has no picture of its own yet.
static func _is_plain(event: Dictionary) -> bool:
	return not (event.has("company") or event.has("icon") or event.has("scene") or event.has("boss"))


## True while an answer is needed before the next year.
func needs_answer() -> bool:
	return _waiting


## True when the year has nothing more to show here.
func is_year_done() -> bool:
	return _done


## The texts on the card, which the log under it leaves out.
func told() -> Array[String]:
	return _told


## The answer buttons, in order (empty unless needs_answer()).
func choices() -> Array[Button]:
	var out: Array[Button] = []
	if _waiting:
		for child in _body.get_children():
			if child is Button:  # not what it cost me
				out.append(child as Button)
	return out


## event: {"text", "kicker": shown without a person ("" for none), "headline"?: shown instead of
## their name, "person": LifeCharacter or
## null, "relation": "Close friend", "choices": [{"label", "hint"}], "position", "total"}, maybe
## "art": the icon of an object beside the words, or beside the person, and "from": what it came
## out of ("From volunteering"). One about a company also
## has what CompanyEvents says about a card's look; one about a pet a "relation" too, and maybe
## "photo": the pet that died, in a frame. A big moment (see BigMoments.card) has a "tone", "cost"
## (chips over the answers) and maybe "framed" or "torn". An answer may have an "icon".
func show_event(event: Dictionary) -> void:
	_fill(event)
	_pad(10, 8, 10)
	_waiting = true
	var cost: Array[Dictionary] = []
	cost.assign(event.get("cost", []) as Array)
	_add_chips(cost)
	var answers: Array = event["choices"]
	for i in answers.size():
		var answer: Dictionary = answers[i]
		var lead: Control = Icons.art_slot(answer["icon"], 30, 32) if answer.has("icon") else null
		var button := UiKit.choice(answer["label"], answer.get("hint", {}), lead, &"AnswerTile", 48,
				false, event.has("company") or event.has("scene"))  # compact, so the log under it stays in sight
		button.pressed.connect(choice_pressed.emit.bind(i))
		_body.add_child(button)
	if event.get("can_pass", false):
		var skip := _wide_button(TextFormat.line("Daydreamer: let this one pass by"))
		skip.name = "PassButton"
		skip.theme_type_variation = &"TextButton"
		skip.pressed.connect(passed_by.emit)
		_body.add_child(skip)


## Something that happened without asking: the same event without choices, plus "chips".
func show_notice(event: Dictionary) -> void:
	_fill(event, int(event.get("bond_change", 0)))
	_pad(16, 12, 14)
	_add_chips(event["chips"])
	var button := _wide_button(event.get("button", TextFormat.line("OK")))
	button.pressed.connect(notice_acknowledged.emit)
	_body.add_child(button)


## What my answer led to, under the event. info: {"event", "choice" ("" for a notice), "text",
## "tag" ("Success!", "Failed" or ""), "good", "chips", "next": more to come this year}, maybe
## "button": what leads on, instead of the next event.
func show_done(info: Dictionary) -> void:
	_fill(info["event"], int(info.get("bond_change", 0)), not String(info["choice"]).is_empty())
	_pad(16, 10, 14)
	_done = not info["next"]
	if String(info["choice"]).is_empty():
		var row := UiKit.hbox(6)
		row.add_child(Icons.line_rect("check", 16, Palette.positive))
		row.add_child(UiKit.label(TextFormat.line("Added to your life log"), &"Caption"))
		_body.add_child(row)
	else:
		_body.add_child(_chosen(info["choice"], info["tag"], info["good"]))
		_told.append(String(info["text"]))
		_body.add_child(UiKit.label(info["text"], &"CardText", true))
		_add_chips(info["chips"])
	if info.has("button"):
		var on := _wide_button(info["button"])
		on.theme_type_variation = &"PrimaryButton"
		on.pressed.connect(next_pressed.emit)
		_body.add_child(on)
		return
	if _done:
		return
	var button := _wide_button("")
	button.accessibility_name = TextFormat.line("Next event")
	var content := UiKit.card_button(button, &"PrimaryButton", 48, 16, 0)
	var label := UiKit.label(TextFormat.line("Next event"), &"OnAccentButton")
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	content.add_child(label)
	content.add_child(Icons.line_rect("arrow_right", 18, Palette.on_accent))
	button.pressed.connect(next_pressed.emit)
	_body.add_child(button)


## An event from before (see GameState.past_events), with nothing to press.
func show_past(past: Dictionary) -> void:
	_fill({"kicker": past["name"], "total": 1, "text": past["text"]})
	_question.theme_type_variation = &"PastBlock"
	if not String(past["relation"]).is_empty():
		_top.add_child(UiKit.label(past["relation"], &"Caption"))
	_pad(16, 10, 14)
	if not String(past["choice"]).is_empty():
		_body.add_child(_chosen(past["choice"], past["tag"], past["good"]))
	if not String(past["outcome"]).is_empty():
		_body.add_child(UiKit.label(past["outcome"], &"CardText", true))
	var chips: Array[Dictionary] = past["chips"]
	_add_chips(chips)
	if _body.get_child_count() == 0:
		_pad(0, 0, 0)


## held: a new sticker waits, because something covers the card.
func hold_stickers(held: bool) -> void:
	_sticker.hold(held)


## A swipe began: a button under the finger lets go without counting as pressed (switching it
## off drops the press).
func release_touch() -> void:
	for button: Button in _body.find_children("*", "Button", true, false):
		if not button.disabled:
			button.disabled = true
			button.disabled = false


## Follows a finger: the words slide a little and fade; the card stays where it is.
func drag_words(distance: float) -> void:
	if _swap != null:
		_swap.kill()
	_put_words()
	_fit.settle()
	_move_words(clampf(distance / Palette.px(SLIDE * 2), -1.0, 1.0))


## The words come back after a swipe that didn't go far enough.
func settle_words() -> void:
	if Settings.reduce_motion:
		_move_words(0.0)
		return
	_swap = create_tween()
	_swap.tween_method(_move_words, _shift, 0.0, LEAVE_SECONDS)


## The words leave to one side (1 = right, -1 = left), refill puts others in, and those come in
## from the other side while the card's height eases to fit.
func swap_words(side: int, refill: Callable) -> void:
	if _swap != null:
		_swap.kill()
	_refill = refill
	if Settings.reduce_motion:
		_put_words()
		_move_words(0.0)
		return
	_swap = create_tween()
	_swap.tween_method(_move_words, _shift, float(side), LEAVE_SECONDS * (1.0 - absf(_shift)))
	_swap.tween_callback(func() -> void:
		_fit.hold()
		_put_words()
		_move_words(-side))
	_swap.tween_method(_move_words, -float(side), 0.0, ENTER_SECONDS) \
			.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_swap.parallel().tween_property(_fit, "share", 1.0, ENTER_SECONDS) \
			.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)


## Everything back in place at once, for a card that is filled anew.
func stop_words() -> void:
	if _swap != null:
		_swap.kill()
	_refill = Callable()
	_fit.settle()
	_move_words(0.0)


## A calm line instead of an event.
func show_quiet(title: String, note: String) -> void:
	_clear()
	_question.hide()
	_pad(16, 14, 14)
	_done = true
	var row := UiKit.hbox(12)
	row.add_child(Icons.art_slot("moon", 30, 36))
	var column := UiKit.vbox(2)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	column.add_child(UiKit.label(title, &"QuietTitle", true))
	column.add_child(UiKit.label(note, &"Caption", true))
	row.add_child(column)
	_body.add_child(row)


func _put_words() -> void:
	var refill := _refill
	_refill = Callable()
	if refill.is_valid():
		refill.call()


# shift: -1 (gone to the left) to 1 (gone to the right). The question's tint only fades.
func _move_words(shift: float) -> void:
	_shift = shift
	for part: Control in [_picture, _asked, _chart, _margin]:
		part.offset_transform_enabled = shift != 0.0
		part.offset_transform_position = Vector2(shift * Palette.px(SLIDE), 0)
	_question.modulate.a = 1.0 - absf(shift)
	_margin.modulate.a = 1.0 - absf(shift)


# The attic, with what I found standing in its light.
static func _attic(icon: String) -> Control:
	var scene := Icons.art_rect("valuables/attic", SCENE)
	scene.custom_minimum_size.x = 0
	scene.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scene.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	scene.clip_contents = true
	var thing := Icons.art_rect(icon, FOUND)
	thing.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	thing.offset_top += Palette.px(FOUND_DOWN)
	thing.offset_bottom += Palette.px(FOUND_DOWN)
	scene.add_child(thing)
	return scene


# bond: the change in how close I am to whoever it's about.
func _fill(event: Dictionary, bond := 0, answered := false) -> void:
	var moving := _used and is_inside_tree() and not Settings.reduce_motion
	_clear()
	_question.show()
	if event.get("tone", "") == "sad":
		_question.theme_type_variation = &"SadBlock"
	var person := event.get("person") as LifeCharacter
	var who := String(event.get("headline", person.first_name)) if person != null \
			else String(event.get("kicker", ""))
	if not who.is_empty():
		var title := UiKit.label(who, &"CardPerson")
		_top.add_child(title)
	elif event.has("from"):
		_top.add_child(UiKit.label(event["from"], &"Caption"))
	var company := String(event.get("company", ""))
	_scene.visible = event.has("scene")
	if _scene.visible:
		_scene.add_child(_attic(event["icon"]))
	# What stands in the scene already isn't shown again beside the words.
	_picture.visible = not company.is_empty() or (event.has("icon") and not event.has("scene"))
	if event.has("icon") and not event.has("scene"):
		_picture.add_child(Icons.art_slot(event["icon"], ICON, COMPANY_ICON))
	if event.has("boss"):
		_picture.add_child(BossSheet.face(event["boss"], COMPANY_ICON, BOSS_BADGE, event["mood"]))
	elif person != null and not company.is_empty():
		_picture.add_child(Portrait.rect(person, COMPANY_ICON))
	elif not company.is_empty():
		_picture.add_child(Icons.company(company, event["mood"], COMPANY_ICON))
	if event.has("trend"):
		var trend: Array = event["trend"]
		var change := UiKit.label(trend[0], &"StatLabel")
		change.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		change.add_theme_color_override("font_color", PriceLine.color_of(int(trend[1])))
		_top.add_child(change)
	if person != null or not company.is_empty() or _names_a_pet(event):
		var relation := UiKit.label(event["relation"], &"Caption")
		relation.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		relation.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_top.add_child(relation)
	if int(event["total"]) > 1:
		var count := UiKit.label(TextFormat.line("Event %d of %d")
				% [int(event["position"]), int(event["total"])], &"CardCount")
		# Always at the right end; the relation beside a person already takes the space between.
		count.size_flags_horizontal = Control.SIZE_SHRINK_END \
				if person != null or not company.is_empty() or _names_a_pet(event) \
				else Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_top.add_child(count)
		if not company.is_empty():
			_extra = count
			_fit_extra()
	elif event.has("line"):
		var line: Array[int] = event["line"]
		_extra = PriceLine.spark(line, line[-1] - line[0])
		_extra.custom_minimum_size = SPARK * Palette.SCALE
		_top.add_child(_extra)
		_fit_extra()
	if event.get("stamp", false):
		_top.add_child(LifeLog.stamp({"kind": "milestone"}))
	if event.has("chart"):
		_chart.add_child(HoldingChart.new(event["chart"]))
	_chart.visible = event.has("chart")
	_top.visible = _top.get_child_count() > 0
	_text.text = event["text"]
	var art := String(event.get("art", ""))
	_sticker.custom_minimum_size.y = 0
	if event.has("framed") or event.has("torn"):
		_text.get_parent().add_child(_photo(event))
	elif person == null and not art.is_empty() and _is_plain(event):
		_sticker.show_object("%s %s" % [event["position"], event["text"]], art, answered, moving)
		_sticker.custom_minimum_size.y = Palette.px(EventSticker.ALONE_ROW)
		_fit_sticker()
	elif event.has("photo"):
		_sticker.hide()
		_text.get_parent().add_child(_framed(event["photo"]))
	elif has_sticker(event):
		if bond > 0 and int(event.get("closeness", 0)) >= 100:
			bond = maxi(bond, EventSticker.LIKED)  # it couldn't rise any further
		# With the age: an event may come back years later.
		_sticker.show_person(person, "%d %d %s" % [person.id, person.age, event["text"]],
				art, bond, moving)
		_fit_sticker()
	if event.has("told"):
		_told.assign(event["told"] as Array)
	else:
		_told.append(String(event.get("logged", event["text"])))


# "Biscuit  Dog, 9", without a person or a company.
static func _names_a_pet(event: Dictionary) -> bool:
	return event.get("person") == null and event.has("kicker") \
			and not String(event.get("relation", "")).is_empty()


# Everybody who died this year in a frame, or my picture with somebody who left, in two.
static func _photo(event: Dictionary) -> Control:
	var out: Control = null
	if event.has("framed"):
		out = MemoryPhoto.framed(event["framed"])
	else:
		out = MemoryPhoto.torn(GameManager.session.state.player, event["torn"])
	out.name = "Framed"
	return out


# A pet that died, grey around the nose, in a wooden frame.
static func _framed(kind: String) -> PanelContainer:
	var frame := PanelContainer.new()
	frame.name = "Framed"
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var wood := StyleBoxFlat.new()
	wood.bg_color = FRAME_PAPER
	wood.border_color = FRAME_WOOD
	wood.set_border_width_all(Palette.px(6))
	wood.set_corner_radius_all(Palette.px(3))
	wood.set_content_margin_all(Palette.px(11))
	frame.add_theme_stylebox_override("panel", wood)
	frame.add_child(IconSticker.rect("old/" + kind, FRAMED))
	return frame


# The figure takes its share of the line and may stand up beside the name when that is short.
func _fit_sticker() -> void:
	if not _sticker.visible:
		return
	_text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var line := _question.get_theme_stylebox("panel") as StyleBoxFlat
	_sticker.reach_down = line.content_margin_bottom - line.border_width_bottom
	var width := clampf(_asked.size.x * EventSticker.SHARE, Palette.px(int(EventSticker.WIDTH.x)),
			Palette.px(int(EventSticker.WIDTH.y)))
	_sticker.custom_minimum_size.x = width
	var used := 0.0
	for part: Control in _top.get_children():
		var label := part as Label
		if label == null or label.theme_type_variation == &"CardCount":
			used = INF
		else:
			used += _words_width(label) + _top.get_theme_constant("separation")
	_sticker.can_reach_up = used + width <= _asked.size.x


static func _words_width(label: Label) -> float:
	return label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			label.get_theme_font_size("font_size")).x


# The extra goes when the words beside it would be cut off.
func _fit_extra() -> void:
	if _extra == null:
		return
	var needed := _extra.get_combined_minimum_size().x
	for part: Control in _top.get_children():
		if part == _extra:
			continue
		var label := part as Label
		if label == null:  # a milestone's stamp
			needed += _top.get_theme_constant("separation") + part.get_combined_minimum_size().x
			continue
		needed += _top.get_theme_constant("separation") + _words_width(label)
	_extra.visible = needed <= _top.size.x


# "You chose “Wrestle for it”" with "✓ Success!" or "✕ Failed" at its right for a roll.
func _chosen(choice: String, tag: String, good: bool) -> HBoxContainer:
	var row := UiKit.hbox(12)
	var line := RichTextLabel.new()
	line.theme_type_variation = &"ChosenLine"
	line.fit_content = true
	line.scroll_active = false
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_text(TextFormat.line("You chose") + " ")
	line.push_bold_italics()
	line.push_color(Palette.ink)
	line.add_text("“%s”" % choice)
	line.pop_all()
	row.add_child(line)
	if tag.is_empty():
		return row
	var verdict := UiKit.hbox(4)
	verdict.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	verdict.add_child(Icons.line_rect("check" if good else "close", 18,
			Palette.positive if good else Palette.stamp))
	verdict.add_child(UiKit.label(tag, &"CardGood" if good else &"CardBad"))
	row.add_child(verdict)
	return row


func _add_chips(list: Array[Dictionary]) -> void:
	if list.is_empty():
		return
	var flow := HFlowContainer.new()
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flow.add_theme_constant_override("h_separation", Palette.px(6))
	flow.add_theme_constant_override("v_separation", Palette.px(6))
	UiKit.chips(flow, list)
	_body.add_child(flow)


static func _wide_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = Palette.px(48)
	button.mouse_filter = Control.MOUSE_FILTER_PASS  # drags scroll the page
	return button


# Space around the part under the question, in design px.
func _pad(sides: int, top: int, bottom: int) -> void:
	if _in_sheet:  # it has its own space below
		sides = 20
		top = 12
		bottom = 0
	_margin.add_theme_constant_override("margin_left", Palette.px(sides))
	_margin.add_theme_constant_override("margin_right", Palette.px(sides))
	_margin.add_theme_constant_override("margin_top", Palette.px(top))
	_margin.add_theme_constant_override("margin_bottom", Palette.px(bottom))


func _clear() -> void:
	_waiting = false
	_done = false
	_told = []
	_question.theme_type_variation = &"QuestionBlock"
	_text.text = ""
	_sticker.hide()
	var framed := _text.get_parent().get_node_or_null("Framed")
	if framed != null:
		framed.free()
	_used = true
	UiKit.clear(_top)
	UiKit.clear(_scene)
	UiKit.clear(_picture)
	UiKit.clear(_chart)
	_extra = null
	UiKit.clear(_body)


# As tall as its child; after hold(), share goes from the old height (0) to the new one (1).
class EasedHeight:
	extends Container

	var share := 1.0:
		set(value):
			share = value
			update_minimum_size()

	var _from := 0.0


	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true


	func _get_minimum_size() -> Vector2:
		var least := (get_child(0) as Control).get_combined_minimum_size() \
				if get_child_count() > 0 else Vector2.ZERO
		return Vector2(least.x, lerpf(_from, least.y, share))


	func _notification(what: int) -> void:
		if what == NOTIFICATION_SORT_CHILDREN:
			var child := get_child(0) as Control
			fit_child_in_rect(child, Rect2(Vector2.ZERO,
					Vector2(size.x, maxf(size.y, child.get_combined_minimum_size().y))))


	func hold() -> void:
		_from = size.y
		share = 0.0


	func settle() -> void:
		share = 1.0
