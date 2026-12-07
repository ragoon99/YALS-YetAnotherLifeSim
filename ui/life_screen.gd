class_name LifeScreen
extends Control
## Main play screen: header, life feed, stats, attributes and the Age Up button.

signal age_up_requested
signal choice_made(index: int)
signal result_closed

@onready var _name: Label = %NameLabel
@onready var _info: Label = %InfoLabel
@onready var _scroll: ScrollContainer = %FeedScroll
@onready var _feed: VBoxContainer = %FeedList
@onready var _stats: GridContainer = %StatsGrid
@onready var _attributes: GridContainer = %AttributesGrid
@onready var _modal: EventModal = %EventModal

var _bars: Dictionary = {}  # stat/attribute key -> {"label": Label, "bar": ProgressBar}
var _rendered_entries := 0
var _last_feed_age := -1
var _follow_feed := false  # scroll to the newest entry once the layout has grown


func _ready() -> void:
	_build_bars(_stats, LifeConst.BASIC_STATS)
	_build_bars(_attributes, LifeConst.ATTRIBUTES)
	%AgeUpButton.pressed.connect(age_up_requested.emit)
	_scroll.get_v_scroll_bar().changed.connect(_on_feed_range_changed)
	%AttributesToggle.toggled.connect(_attributes.set_visible)
	_modal.choice_selected.connect(choice_made.emit)
	_modal.dismissed.connect(result_closed.emit)
	_modal.hide()


func show_state(state: GameState) -> void:
	var p := state.player
	_name.text = p.full_name()
	var traits: Array = p.traits.map(func(t: String) -> String: return t.capitalize())
	_info.text = "Age %d  ·  %s  ·  %s" % [p.age, Format.money(p.money), ", ".join(traits)]
	for key: String in _bars:
		var value := Attributes.value_of(p, key)
		_bars[key]["bar"].value = value
		_bars[key]["label"].text = "%s %d" % [key.capitalize(), value]
	_append_feed(state.life_log)


func show_event(text: String, labels: Array[String]) -> void:
	_modal.show_event(text, labels)


func show_result(text: String, tag: String) -> void:
	_modal.show_result(text, tag)


func hide_modal() -> void:
	_modal.hide()


func _append_feed(entries: Array[Dictionary]) -> void:
	if _rendered_entries > entries.size():  # a different life was loaded
		for child in _feed.get_children():
			child.queue_free()
		_rendered_entries = 0
		_last_feed_age = -1
	for i in range(_rendered_entries, entries.size()):
		var entry := entries[i]
		if entry["age"] != _last_feed_age:
			_last_feed_age = entry["age"]
			var header := Label.new()
			header.text = "Age %d" % _last_feed_age
			header.add_theme_font_size_override("font_size", 26)
			header.add_theme_color_override("font_color", Color(0.55, 0.75, 1.0))
			_feed.add_child(header)
		var line := Label.new()
		line.text = entry["text"]
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_feed.add_child(line)
	_rendered_entries = entries.size()
	_follow_feed = true


# New labels only change the scroll range after layout, so scroll when the range updates.
func _on_feed_range_changed() -> void:
	if _follow_feed:
		_follow_feed = false
		_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)


func _build_bars(grid: GridContainer, keys: Array[String]) -> void:
	for key in keys:
		var label := Label.new()
		label.custom_minimum_size.x = 200
		label.add_theme_font_size_override("font_size", 22)
		var bar := ProgressBar.new()
		bar.max_value = LifeConst.STAT_MAX
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 24)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		grid.add_child(label)
		grid.add_child(bar)
		_bars[key] = {"label": label, "bar": bar}
