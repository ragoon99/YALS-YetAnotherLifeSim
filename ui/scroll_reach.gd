class_name ScrollReach
extends RefCounted
## Lets a finger scroll a list from anywhere: from the empty edge of its page or sheet, which lies
## outside the ScrollContainer, and from buttons and cards in it, which would keep the touch.
## The audit (tools/audit_a11y.gd) looks for places this misses.
## A shaky tap on a button is no scroll: gui/common/default_scroll_deadzone in the project settings.

## Marks the lists that ask for as much width as their content.
const ASKS := &"asks_for_width"


## Takes care of every list from now on. Call it before anything is added.
static func watch(tree: SceneTree) -> void:
	if not tree.node_added.is_connected(_on_node_added):
		tree.node_added.connect(_on_node_added)


## For code that changes a width in a list and measures the page right away: the list around the
## control otherwise only asks for its new width when it is next laid out.
static func ask_now(control: Control) -> void:
	var above := control.get_parent()
	while above is Control:
		if above.has_meta(ASKS):
			_ask_for_width(above as ScrollContainer)
			return
		above = above.get_parent()


static func _on_node_added(node: Node) -> void:
	var control := node as Control
	if control is ScrollContainer:
		if (control as ScrollContainer).horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED:
			_widen(control as ScrollContainer)
	elif control != null and control.mouse_filter == Control.MOUSE_FILTER_STOP \
			and not (control is LineEdit or control is TextEdit or control is Range) \
			and _is_in_list(control):
		control.mouse_filter = Control.MOUSE_FILTER_PASS


static func _is_in_list(control: Control) -> bool:
	var above := control.get_parent()
	while above is Control:
		if above is ScrollContainer:
			return true
		above = above.get_parent()
	return false


# Has a list stretched over the empty sides of the page it is on.
static func _widen(scroll: ScrollContainer) -> void:
	var page := scroll.get_parent()
	while page is Control and not page is PanelContainer:
		if not (page is VBoxContainer or page is MarginContainer):
			return  # it only has a part of the width
		page = page.get_parent()
	if not page is PanelContainer:
		return
	# Its padding would count for how wide the page has to be. A list that could scroll sideways
	# asks for no width at all, so it can be told what to ask for: as much as its content.
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.set_meta(ASKS, true)
	scroll.sort_children.connect(_ask_for_width.bind(scroll))
	# Two lists in one box each need a connection of their own, and either may be gone later.
	var id := scroll.get_instance_id()
	var page_id := page.get_instance_id()
	(scroll.get_parent() as Container).sort_children.connect(func() -> void: _stretch(id, page_id))


static func _ask_for_width(scroll: ScrollContainer) -> void:
	if scroll.get_child_count() > 0:
		scroll.custom_minimum_size.x = \
				(scroll.get_child(0) as Control).get_combined_minimum_size().x


# Runs right after the page has put the list in its place. The list grows and pads its content by as
# much, so that doesn't move.
static func _stretch(scroll_id: int, page_id: int) -> void:
	var scroll := instance_from_id(scroll_id) as ScrollContainer
	var page := instance_from_id(page_id) as PanelContainer
	if scroll == null or page == null or not scroll.is_inside_tree() or not scroll.visible:
		return
	var side := maxf(scroll.global_position.x - page.global_position.x, 0.0)
	if not scroll.has_theme_stylebox_override(&"panel") \
			or scroll.get_theme_stylebox(&"panel").get_margin(SIDE_LEFT) != side:
		var padding := StyleBoxEmpty.new()
		padding.content_margin_left = side
		padding.content_margin_right = side
		padding.content_margin_top = 0.0
		padding.content_margin_bottom = 0.0
		scroll.add_theme_stylebox_override(&"panel", padding)
	scroll.position.x -= side
	scroll.size.x += side * 2.0
