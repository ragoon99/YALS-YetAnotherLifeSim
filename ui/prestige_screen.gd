class_name PrestigeScreen
extends PanelContainer
## Milestones, the skill tree and ribbons. Shows PrestigeView data; buying and resetting go up
## as signals after the player confirms.

signal back_requested
signal unlock_requested(node_id: String)
signal respec_requested

## Tab indices for show_tab().
const MILESTONES := 0
const TREE := 1
const RIBBONS := 2
const TAB_TITLES: Array[String] = ["Milestones", "Skill tree", "Ribbons"]
const NODE_ICON := 28
const NODE_MIN_HEIGHT := 58
const LOCKED_ALPHA := 0.6
## Milestone tier stamp colours by translated tier name: [on light paper, on dark].
const TIER_COLORS := {
	"Bronze": [Color("#9A5B2E"), Color("#D99A6C")],
	"Silver": [Color("#6B7480"), Color("#B4BCC6")],
	"Gold": [Color("#8A6A10"), Color("#E8C25A")],
	"Legendary": [Color("#1F6B57"), Color("#7CC9B0")],
}

# What the confirm dialog will do: a node id, or "" for a reset.
var _pending_unlock := ""

@onready var _title: Label = %Title
@onready var _balance: Label = %Balance
@onready var _earned: Label = %Earned
@onready var _milestone_list: VBoxContainer = %MilestoneList
@onready var _tree_list: VBoxContainer = %TreeList
@onready var _ribbon_list: VBoxContainer = %RibbonList
@onready var _reset: Button = %ResetButton
@onready var _confirm: ConfirmPanel = %ConfirmDialog
@onready var _pages: Array[Control] = [%MilestonesPage, %TreePage, %RibbonsPage]
@onready var _tabs: Array[Button] = [%MilestonesTab, %TreeTab, %RibbonsTab]


func _ready() -> void:
	(%BackButton as Button).pressed.connect(back_requested.emit)
	_reset.pressed.connect(_ask_reset)
	_confirm.confirmed.connect(_on_confirmed)
	var group := ButtonGroup.new()
	for i in _tabs.size():
		_tabs[i].button_group = group
		_tabs[i].pressed.connect(show_tab.bind(i))
	show_tab(TREE)


## Closes the question on screen; false when there is none.
func close_dialog() -> bool:
	var open := _confirm.visible
	_confirm.hide()
	return open


func show_tab(index: int) -> void:
	for i in _pages.size():
		_pages[i].visible = i == index
	_tabs[index].button_pressed = true
	_title.text = TextFormat.line(TAB_TITLES[index])


## view: from PrestigeView.build().
func show_view(view: Dictionary) -> void:
	_balance.text = view["balance"]
	_earned.text = view["earned"]
	_clear(_milestone_list)
	var milestones: Array[Dictionary] = view["milestones"]
	for m in milestones:
		_milestone_list.add_child(_milestone_row(m))
	_clear(_tree_list)
	var branches: Array[Dictionary] = view["branches"]
	var any_owned := false
	for branch in branches:
		if _tree_list.get_child_count() > 0:
			_tree_list.add_child(_gap(18))
		_tree_list.add_child(UiKit.section(branch["name"]))
		_tree_list.add_child(_gap(6))
		var nodes: Array[Dictionary] = branch["nodes"]
		for node in nodes:
			_tree_list.add_child(_node_button(node))
			any_owned = any_owned or node["state"] == "owned"
	_reset.disabled = not any_owned
	_clear(_ribbon_list)
	var ribbons: Array = view.get("ribbons", [])
	for r: Dictionary in ribbons:
		_ribbon_list.add_child(_ribbon_row(r))


## The tier as a small stamp ("BRONZE"). tier: its translated name.
static func tier_badge(tier: String) -> PanelContainer:
	var badge := PanelContainer.new()
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var color := Palette.muted
	for key: String in TIER_COLORS:
		if TextFormat.line(key) == tier:
			color = (TIER_COLORS[key] as Array)[1 if Palette.dark else 0]
	var style := StyleBoxFlat.new()
	style.draw_center = false
	style.border_color = color
	style.set_border_width_all(3)
	style.set_corner_radius_all(Palette.px(4))
	style.content_margin_left = Palette.px(7)
	style.content_margin_right = Palette.px(7)
	style.content_margin_top = Palette.px(2)
	style.content_margin_bottom = Palette.px(2)
	badge.add_theme_stylebox_override("panel", style)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var label := UiKit.label(tier, &"TierLabel")
	label.uppercase = true
	label.add_theme_color_override("font_color", color)
	badge.add_child(label)
	return badge


# Open row: tier stamp, name and reward, then the description. Unearned ones are dimmed.
func _milestone_row(m: Dictionary) -> VBoxContainer:
	var box := _ruled()
	box.modulate.a = 1.0 if m["earned"] else 0.7
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", Palette.px(10))
	top.add_child(tier_badge(m["tier"]))
	var name_text: String = ("✓ " if m["earned"] else "") + String(m["name"])
	var name := UiKit.label(name_text, &"RowTitle")
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top.add_child(name)
	var reward := UiKit.label(m["reward"], &"GoldChip")
	top.add_child(reward)
	box.add_child(top)
	box.add_child(UiKit.label(m["description"], &"Small", true))
	return box


func _ribbon_row(r: Dictionary) -> VBoxContainer:
	var count := int(r["count"])
	var box := _ruled()
	box.modulate.a = 1.0 if count > 0 else 0.7
	var top := UiKit.hbox(8)
	var name := UiKit.label(String(r["name"]), &"RowTitle")
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name)
	if count > 0:
		top.add_child(UiKit.label(TextFormat.line("×%d") % count, &"GoldChip"))
	box.add_child(top)
	box.add_child(UiKit.label(String(r["description"]), &"Small", true))
	return box


# A rule with room for a row's lines under it.
static func _ruled() -> VBoxContainer:
	var box := UiKit.vbox(4)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(HSeparator.new())
	return box


# Open row: state icon, the name over what it does (and needs), "Owned" or the price.
func _node_button(node: Dictionary) -> Button:
	var state := String(node["state"])
	var button := Button.new()
	button.name = String(node["id"])
	button.mouse_filter = Control.MOUSE_FILTER_PASS  # drags scroll the list
	var status := String(node["cost"])
	var look := &"NodeCost"
	var icon := Icons.art_rect("lock", NODE_ICON)
	var about := String(node["description"])
	match state:
		"owned":
			status = TextFormat.line("Owned")
			look = &"NodeOwnedText"
			icon = Icons.line_rect("check", NODE_ICON, Palette.positive)
		"available":
			status = TextFormat.line("Available · %s") % node["cost"]
			look = &"NodeAvailableText"
			icon = Icons.art_rect("star", NODE_ICON)
		_:
			about += " " + String(node["reason"])
	button.disabled = state != "available"
	button.accessibility_name = "%s, %s" % [node["name"], status]
	var content := UiKit.card_button(button, &"RowButton", NODE_MIN_HEIGHT, 0, 10)
	content.add_theme_constant_override("separation", Palette.px(12))
	content.add_child(icon)
	var text := UiKit.vbox(2)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.add_child(UiKit.label(node["name"], &"RowTitle", true))
	text.add_child(UiKit.label(about, &"Small", true))
	content.add_child(text)
	var price := UiKit.label(status, look)
	price.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	content.add_child(price)
	UiKit.fit_height(button, content, NODE_MIN_HEIGHT, 10)
	if state == "locked":
		content.modulate.a = LOCKED_ALPHA
	button.pressed.connect(_ask_unlock.bind(String(node["id"]), String(node["name"]),
			String(node["cost"]), String(node["description"])))
	return button


func _ask_unlock(node_id: String, node_name: String, cost: String, description: String) -> void:
	_pending_unlock = node_id
	_confirm.ask(TextFormat.line("Unlock %s for %s?") % [node_name, cost], description,
			TextFormat.line("Unlock"), TextFormat.line("Cancel"))


func _ask_reset() -> void:
	_pending_unlock = ""
	_confirm.ask(TextFormat.line("Reset tree"),
			TextFormat.line("Reset the whole tree? Every point is refunded."),
			TextFormat.line("Reset tree"), TextFormat.line("Cancel"))


func _on_confirmed() -> void:
	if _pending_unlock.is_empty():
		respec_requested.emit()
	else:
		unlock_requested.emit(_pending_unlock)


static func _gap(design_px: int) -> Control:
	var gap := Control.new()
	gap.custom_minimum_size.y = Palette.px(design_px)
	return gap


func _clear(container: Container) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()
