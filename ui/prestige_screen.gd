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
const NODE_WIDTH := 150
const NODE_MIN_HEIGHT := 64
const DIALOG_WIDTH := 600
## Milestone tier badge colours (text is dark on all of them).
const TIER_COLORS := {
	"Bronze": Color("#DDB48A"),
	"Silver": Color("#D4CCC2"),
	"Gold": Color("#E8CB98"),
	"Legendary": Color("#CFE3D6"),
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
@onready var _confirm: ConfirmationDialog = %ConfirmDialog
@onready var _pages: Array[Control] = [%MilestonesPage, %TreePage, %RibbonsPage]
@onready var _tabs: Array[Button] = [%MilestonesTab, %TreeTab, %RibbonsTab]


func _ready() -> void:
	(%BackButton as Button).pressed.connect(back_requested.emit)
	_reset.pressed.connect(_ask_reset)
	_confirm.confirmed.connect(_on_confirmed)
	UiKit.style_dialog(_confirm)
	get_viewport().size_changed.connect(_fit_widths)
	var group := ButtonGroup.new()
	for i in _tabs.size():
		_tabs[i].button_group = group
		_tabs[i].pressed.connect(show_tab.bind(i))
	show_tab(TREE)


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
		var title := UiKit.section(branch["name"], true)
		if _tree_list.get_child_count() > 0:
			title.add_theme_constant_override("line_spacing", 0)
			_tree_list.add_child(_gap(30))
		_tree_list.add_child(title)
		_tree_list.add_child(_gap(12))
		var nodes: Array[Dictionary] = branch["nodes"]
		var tier_row: HBoxContainer = null
		var tier := -1
		for node in nodes:
			if tier_row == null or int(node["tier"]) != tier:
				if tier_row != null:
					_tree_list.add_child(_connector())
				tier = int(node["tier"])
				tier_row = HBoxContainer.new()
				tier_row.alignment = BoxContainer.ALIGNMENT_CENTER
				tier_row.add_theme_constant_override("separation", Palette.px(12))
				_tree_list.add_child(tier_row)
			tier_row.add_child(_node_button(node))
			any_owned = any_owned or node["state"] == "owned"
	_reset.disabled = not any_owned
	_fit_widths()
	_clear(_ribbon_list)
	var ribbons: Array = view.get("ribbons", [])
	for r: Dictionary in ribbons:
		_ribbon_list.add_child(_ribbon_row(r))


## Small uppercase tier label on its tier colour ("BRONZE").
static func tier_badge(tier: String) -> PanelContainer:
	var badge := PanelContainer.new()
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = TIER_COLORS.get(tier, Palette.DARK_MUTED)
	style.set_corner_radius_all(Palette.px(6))
	style.content_margin_left = Palette.px(7)
	style.content_margin_right = Palette.px(7)
	style.content_margin_top = Palette.px(1)
	style.content_margin_bottom = Palette.px(1)
	badge.add_theme_stylebox_override("panel", style)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var label := UiKit.label(tier, &"TierLabel")
	label.uppercase = true
	badge.add_child(label)
	return badge


# Card: tier badge, name and reward, then the description. Unearned ones are dimmed.
func _milestone_row(m: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_PASS  # let drags reach the scroll
	card.theme_type_variation = &"DarkTile"
	card.modulate.a = 1.0 if m["earned"] else 0.7
	var box := UiKit.vbox(4)
	card.add_child(box)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", Palette.px(10))
	top.add_child(tier_badge(m["tier"]))
	var name_text: String = ("✓ " if m["earned"] else "") + String(m["name"])
	var name := UiKit.label(name_text, &"RowTitleOnDark")
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top.add_child(name)
	var reward := UiKit.label(m["reward"], &"GoldChip")
	top.add_child(reward)
	box.add_child(top)
	box.add_child(UiKit.label(m["description"], &"SmallOnDark", true))
	return card


func _ribbon_row(r: Dictionary) -> Label:
	var row := Label.new()
	var count := int(r["count"])
	var times := TextFormat.line("×%d") % count if count > 0 else ""
	row.text = "%s %s\n%s" % [r["name"], times, r["description"]]
	row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.theme_type_variation = &"DarkRow"
	row.modulate.a = 1.0 if count > 0 else 0.7
	return row


# Node tiles keep the design's 150 px unless a row of them is wider than the screen.
func _fit_widths() -> void:
	var tiles: Array[Control] = []
	var per_row := 1
	for row in _tree_list.get_children():
		if row is HBoxContainer:
			per_row = maxi(per_row, row.get_child_count())
			for tile in row.get_children():
				tiles.append(tile as Control)
	if not tiles.is_empty():
		UiKit.fit_width(tiles, self, NODE_WIDTH, per_row)


# A 150 px tile: the node name on top (a child label), its state as the button text below.
func _node_button(node: Dictionary) -> Button:
	var button := Button.new()
	button.mouse_filter = Control.MOUSE_FILTER_PASS  # drags scroll the list
	button.custom_minimum_size = Vector2(Palette.px(NODE_WIDTH), Palette.px(NODE_MIN_HEIGHT))
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.name = String(node["id"])
	button.tooltip_text = node["description"]
	var status := ""
	match String(node["state"]):
		"owned":
			status = TextFormat.line("Owned")
			button.disabled = true
			button.theme_type_variation = &"NodeOwned"
		"available":
			status = TextFormat.line("Available · %s") % node["cost"]
			button.theme_type_variation = &"NodeAvailable"
		_:
			status = "%s · %s" % [String(node["reason"]).trim_suffix("."), node["cost"]]
			button.disabled = true
			button.theme_type_variation = &"NodeLocked"
	button.text = status
	var name := UiKit.label(node["name"], &"NodeName", true)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name.add_theme_color_override("font_color",
			Palette.DARK_MUTED if node["state"] == "locked" else Palette.ON_DARK)
	name.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	name.offset_top = Palette.px(10)
	name.offset_left = Palette.px(8)
	name.offset_right = -Palette.px(8)
	button.add_child(name)
	button.pressed.connect(_ask_unlock.bind(String(node["id"]), String(node["name"]),
			String(node["cost"]), String(node["description"])))
	return button


func _ask_unlock(node_id: String, node_name: String, cost: String, description: String) -> void:
	_pending_unlock = node_id
	_confirm.dialog_text = TextFormat.line("Unlock %s for %s?") % [node_name, cost] \
			+ "\n\n" + description
	_confirm.popup_centered(Vector2i(DIALOG_WIDTH, 0))


func _ask_reset() -> void:
	_pending_unlock = ""
	_confirm.dialog_text = TextFormat.line("Reset the whole tree? Every point is refunded.")
	_confirm.popup_centered(Vector2i(DIALOG_WIDTH, 0))


func _on_confirmed() -> void:
	if _pending_unlock.is_empty():
		respec_requested.emit()
	else:
		unlock_requested.emit(_pending_unlock)


static func _gap(design_px: int) -> Control:
	var gap := Control.new()
	gap.custom_minimum_size.y = Palette.px(design_px)
	return gap


# 2 x 20 line between tiers.
static func _connector() -> CenterContainer:
	var center := CenterContainer.new()
	var line := ColorRect.new()
	line.color = Color("#5E5550")
	line.custom_minimum_size = Vector2(Palette.px(2), Palette.px(20))
	center.add_child(line)
	return center


func _clear(container: Container) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()
