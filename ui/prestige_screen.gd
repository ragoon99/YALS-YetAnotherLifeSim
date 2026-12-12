class_name PrestigeScreen
extends PanelContainer
## Milestones, the skill tree and ribbons. Shows PrestigeView data; buying and resetting go up
## as signals after the player confirms.

signal back_requested
signal unlock_requested(node_id: String)
signal respec_requested

const ROW_FONT_SIZE := 24
const BRANCH_FONT_SIZE := 32
const NODE_MIN_HEIGHT := 112
const DIALOG_WIDTH := 600

# What the confirm dialog will do: a node id, or "" for a reset.
var _pending_unlock := ""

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
	var group := ButtonGroup.new()
	for i in _tabs.size():
		_tabs[i].button_group = group
		_tabs[i].pressed.connect(show_tab.bind(i))
	show_tab(0)


func show_tab(index: int) -> void:
	for i in _pages.size():
		_pages[i].visible = i == index
	_tabs[index].button_pressed = true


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
		var title := Label.new()
		title.text = branch["name"]
		title.theme_type_variation = &"Gold"
		title.add_theme_font_size_override("font_size", BRANCH_FONT_SIZE)
		_tree_list.add_child(title)
		var nodes: Array[Dictionary] = branch["nodes"]
		for node in nodes:
			_tree_list.add_child(_node_button(node))
			any_owned = any_owned or node["state"] == "owned"
	_reset.disabled = not any_owned
	_clear(_ribbon_list)
	var ribbons: Array = view.get("ribbons", [])
	for r: Dictionary in ribbons:
		_ribbon_list.add_child(_ribbon_row(r))


func _milestone_row(m: Dictionary) -> Label:
	var row := Label.new()
	var mark := "✓ " if m["earned"] else ""
	row.text = "%s%s · %s · %s\n%s" % [mark, m["name"], m["tier"], m["reward"], m["description"]]
	row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.theme_type_variation = &"DarkRow"
	row.modulate.a = 1.0 if m["earned"] else 0.7
	return row


func _ribbon_row(r: Dictionary) -> Label:
	var row := Label.new()
	var count := int(r["count"])
	var times := TextFormat.line("×%d") % count if count > 0 else ""
	row.text = "%s %s\n%s" % [r["name"], times, r["description"]]
	row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.theme_type_variation = &"DarkRow"
	row.modulate.a = 1.0 if count > 0 else 0.7
	return row


func _node_button(node: Dictionary) -> Button:
	var button := Button.new()
	button.custom_minimum_size.y = NODE_MIN_HEIGHT
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.add_theme_font_size_override("font_size", ROW_FONT_SIZE)
	button.name = String(node["id"])
	var status := ""
	match String(node["state"]):
		"owned":
			status = TextFormat.line("Owned")
			button.disabled = true
			button.theme_type_variation = &"NodeOwned"
		"available":
			status = node["cost"]
			button.theme_type_variation = &"NodeAvailable"
		_:
			status = "%s · %s" % [node["cost"], node["reason"]]
			button.disabled = true
			button.theme_type_variation = &"NodeLocked"
	button.text = "%s · %s\n%s" % [node["name"], status, node["description"]]
	button.pressed.connect(_ask_unlock.bind(String(node["id"]), String(node["name"]),
			String(node["cost"])))
	return button


func _ask_unlock(node_id: String, node_name: String, cost: String) -> void:
	_pending_unlock = node_id
	_confirm.dialog_text = TextFormat.line("Unlock %s for %s?") % [node_name, cost]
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


func _clear(container: Container) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()
