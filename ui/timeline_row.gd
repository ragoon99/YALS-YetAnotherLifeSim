class_name TimelineRow
extends MarginContainer
## One stretch of the Life page's timeline: the rail down the left, an optional mark on it and
## the content beside them. Rows stacked without a gap draw one unbroken rail.

## RING marks this year, DOT an earlier one. COVERED: the content lies over the rail.
enum Mark { NONE, RING, DOT, COVERED }

# Design px: the rail's middle, the marks' height (the middle of a 20 px heading), their sizes.
const RAIL_X := 7.0
const MARK_Y := 10.0
const RING_RADIUS := 5.25
const RING_WIDTH := 3.5
const DOT_RADIUS := 5.0
const HALO := 3.0
const INDENT := 24
const ENTRY_RADIUS := 2.5

@export var mark := Mark.NONE
## Design px under the content.
@export var gap := 14

## A RING in grey: not now.
var quiet := false:
	set(value):
		quiet = value
		queue_redraw()
## The rail stops at the mark: nothing came before.
var ends := false
## A DOT's colour.
var dot_color := Color.WHITE
## A list inside the content: each of its lines gets a small dot on the rail. Null for none.
var entries: VBoxContainer = null:
	set(value):
		entries = value
		entries.sort_children.connect(queue_redraw)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	add_theme_constant_override("margin_left", 0 if mark == Mark.COVERED else Palette.px(INDENT))
	add_theme_constant_override("margin_bottom", Palette.px(gap))


func _draw() -> void:
	var k := Palette.SCALE
	var middle := Vector2(RAIL_X, MARK_Y) * k
	var marked := mark == Mark.RING or mark == Mark.DOT
	var from := middle.y if mark == Mark.RING else 0.0
	# In the log the last row too: the rail runs to its bottom.
	var to := middle.y if ends else size.y
	if to > from:
		draw_line(Vector2(middle.x, from), Vector2(middle.x, to), Palette.line, 2.0 * k)
	match mark:
		Mark.RING:
			draw_circle(middle, (RING_RADIUS + RING_WIDTH / 2.0 + HALO) * k, Palette.bg, true,
					-1.0, true)
			draw_circle(middle, RING_RADIUS * k,
					Palette.control if quiet else Palette.accent_text, false, RING_WIDTH * k, true)
		Mark.DOT:
			draw_circle(middle, (DOT_RADIUS + HALO) * k, Palette.bg, true, -1.0, true)
			draw_circle(middle, DOT_RADIUS * k, dot_color, true, -1.0, true)
	if entries != null:
		draw_entry_dots(self, entries, middle.x)


## A small dot at x beside the first line of text of every row in the list. News has its icon.
static func draw_entry_dots(on: Control, list: Container, x: float) -> void:
	var k := Palette.SCALE
	var to_local := on.get_global_transform().affine_inverse()
	for row: Control in list.get_children():
		if row.has_meta(&"no_dot"):
			continue
		var text := row.find_children("*", "Label", true, false)[0] as Label
		var box := text.get_parent() as Control
		if not box.item_rect_changed.is_connected(on.queue_redraw):  # it can settle after the list
			box.item_rect_changed.connect(on.queue_redraw)
		var top := to_local * text.global_position
		var at := Vector2(x, top.y + text.get_line_height() / 2.0)
		on.draw_circle(at, (ENTRY_RADIUS + HALO) * k, Palette.bg, true, -1.0, true)
		on.draw_circle(at, ENTRY_RADIUS * k, Palette.control, true, -1.0, true)
