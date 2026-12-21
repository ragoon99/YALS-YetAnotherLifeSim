class_name RaceScreen
extends Control
## Full-screen promotion race: me, the chair and the coworker who wants it too. One move decides.

signal move_chosen(index: int)
signal closed

const FACE := 48
const MOVE_HEIGHT := 52

var _moves: Array[Button] = []


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)


## The answers, in the order of the event's choices.
func moves() -> Array[Button]:
	return _moves


## labels: the event's choices.
func show_race(state: GameState, labels: Array[String]) -> void:
	var rival := Crew.contender(state)
	var boss := Crew.boss(state)
	var column := UiKit.vbox(0)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(column)
	column.add_child(_head(Advancement.next_title(state)))
	column.add_child(HSeparator.new())
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, Palette.px(20))
	margin.add_theme_constant_override("margin_top", Palette.px(12))
	margin.add_theme_constant_override("margin_bottom", Palette.px(20))
	scroll.add_child(margin)
	var page := UiKit.vbox(12)
	margin.add_child(page)
	var picture := WorkplaceScene.new()
	page.add_child(picture)
	var racing := Crew.rows(state).filter(func(row: Dictionary) -> bool:
		return int(row["id"]) == rival.person.id)
	picture.show_place(WorkplaceScene.RACE, RoomScene.describe(state), racing)
	var card := PanelContainer.new()
	card.theme_type_variation = &"FocalCard"
	var racers := UiKit.vbox(14)
	racers.add_child(_racer(Portrait.rect(state.player, FACE, true), TextFormat.line("Me"),
			Advancement.race_score(state), &"ProgressBar", Advancement.race_note(state)))
	racers.add_child(_racer(Portrait.rect(rival.person, FACE), rival.person.first_name,
			int(state.job.race["score"]), &"StatBar_high",
			TextFormat.line(String(state.job.race["line"]))))
	card.add_child(racers)
	page.add_child(card)
	var picks := boss.person.first_name if boss != null else TextFormat.line("The boss")
	page.add_child(UiKit.label(TextFormat.line("%s picks one of us. If it's %s, they become my boss.")
			% [picks, rival.person.first_name], &"CardText", true))
	var space := Control.new()
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(space)
	page.add_child(_choices(labels))


func _choices(labels: Array[String]) -> VBoxContainer:
	var box := UiKit.vbox(8)
	box.add_child(UiKit.section(TextFormat.line("My move")))
	var hints: Array[Dictionary] = [
		{"text": TextFormat.line("+%d for me, −%d health")
				% [Advancement.OUTWORK, -Advancement.OUTWORK_HEALTH], "mood": "plain"},
		{"text": TextFormat.line("+%d for me. If I'm caught, I'm out") % Advancement.SABOTAGE,
				"mood": "bad"},
		{"text": TextFormat.line("They'll owe me a big one"), "mood": "good"},
	]
	for i in labels.size():
		var button := UiKit.choice(labels[i], hints[i], Icons.art_slot(Icons.RACE[i], 24, 28),
				&"ChoiceButton", MOVE_HEIGHT)
		button.pressed.connect(move_chosen.emit.bind(i))
		_moves.append(button)
		box.add_child(button)
	return box


func _head(title: String) -> MarginContainer:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", Palette.px(8))
	margin.add_theme_constant_override("margin_right", Palette.px(20))
	margin.add_theme_constant_override("margin_top", Palette.px(6))
	margin.add_theme_constant_override("margin_bottom", Palette.px(6))
	var row := UiKit.hbox(10)
	var close := Button.new()
	close.name = "CloseButton"
	close.theme_type_variation = &"IconButton"
	close.accessibility_name = TextFormat.line("Close")
	close.icon = Icons.named("close")
	close.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	close.add_theme_constant_override("icon_max_width", Palette.px(22))
	close.custom_minimum_size = Vector2.ONE * Palette.px(48)
	close.pressed.connect(closed.emit)
	row.add_child(close)
	row.add_child(Icons.art_rect("trophy", 32))
	var text := UiKit.vbox(0)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.add_child(UiKit.label(TextFormat.line("One chair, two of us"), &"Strong", true))
	text.add_child(UiKit.label(TextFormat.line("%s · decided this year") % title, &"Caption", true))
	row.add_child(text)
	margin.add_child(row)
	return margin


static func _racer(face: Control, who: String, score: int, look: StringName,
		note: String) -> HBoxContainer:
	var row := UiKit.hbox(12)
	row.add_child(face)
	var column := UiKit.vbox(4)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(UiKit.meter(who, score, look, 5, "%"))
	column.add_child(UiKit.label(note, &"Caption", true))
	row.add_child(column)
	return row
