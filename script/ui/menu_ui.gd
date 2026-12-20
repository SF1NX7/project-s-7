extends CanvasLayer

const MENU_AUDIO = preload("res://audio/ui/world_menu.tres")

@onready var ui_root: Node = $UiRoot
@onready var menu_root: Control = ui_root.get_node_or_null("MenuRoot")

@onready var inventory_screen: Node = ui_root.get_node_or_null("InventoryScreen")
@onready var equip_screen: Node = ui_root.get_node_or_null("EquipScreen")
@onready var status_screen: Node = ui_root.get_node_or_null("StatusScreen")
@onready var magic_screen: Node = ui_root.get_node_or_null("MagicScreen")

@onready var panel_inventory: Control = menu_root.get_node_or_null("InventoryPanel") if menu_root else null
@onready var panel_magic: Control = menu_root.get_node_or_null("MagicPanel") if menu_root else null
@onready var panel_equip: Control = menu_root.get_node_or_null("EquipPanel") if menu_root else null
@onready var panel_status: Control = menu_root.get_node_or_null("StatusPanel") if menu_root else null

var panels: Array[Control] = []
var selected_index := 0
var is_open := false
var selection_frame: Panel

# --- Slide animation for the cross menu ---
@export_group("Cross Menu Slide")
@export var cross_menu_slide_time: float = 0.18
@export var cross_menu_hidden_offset: Vector2 = Vector2(0, 220) # moves down when hidden

var _menu_shown_pos: Vector2
var _menu_hidden_pos: Vector2
var _menu_tween: Tween


# Equip pick context
var _pending_hero_idx: int = -1
var _pending_slot: ItemData.EquipSlot = ItemData.EquipSlot.NONE


func _ready() -> void:
	if menu_root == null:
		push_error("menu_ui.gd: UiRoot/MenuRoot not found. Check node paths.")
		return
	if inventory_screen == null:
		push_error("menu_ui.gd: UiRoot/InventoryScreen not found. Check node paths.")
		return

	panels = [panel_inventory, panel_magic, panel_equip, panel_status]

	menu_root.visible = false
	inventory_screen.visible = false
	if equip_screen:
		equip_screen.visible = false
	if status_screen:
		status_screen.visible = false
	if magic_screen:
		magic_screen.visible = false

	# Equip connections
	if equip_screen:
		if equip_screen.has_signal("request_equip_pick") and not equip_screen.request_equip_pick.is_connected(_on_request_equip_pick):
			equip_screen.request_equip_pick.connect(_on_request_equip_pick)

		if equip_screen.has_signal("request_unequip") and not equip_screen.request_unequip.is_connected(_on_request_unequip):
			equip_screen.request_unequip.connect(_on_request_unequip)

		if equip_screen.has_signal("closed") and not equip_screen.closed.is_connected(_on_equip_closed):
			equip_screen.closed.connect(_on_equip_closed)

	# Status connection
	if status_screen and status_screen.has_signal("closed") and not status_screen.closed.is_connected(_on_status_closed):
		status_screen.closed.connect(_on_status_closed)

	# Magic connection
	if magic_screen and magic_screen.has_signal("closed") and not magic_screen.closed.is_connected(_on_magic_closed):
		magic_screen.closed.connect(_on_magic_closed)

	# Inventory picker result
	if inventory_screen.has_signal("equip_item_selected") and not inventory_screen.equip_item_selected.is_connected(_on_equip_item_selected):
		inventory_screen.equip_item_selected.connect(_on_equip_item_selected)
	if inventory_screen.has_signal("equip_selection_canceled") and not inventory_screen.equip_selection_canceled.is_connected(_on_equip_pick_canceled):
		inventory_screen.equip_selection_canceled.connect(_on_equip_pick_canceled)

	is_open = false
	selected_index = 0
	Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)

	# Selection frame (menu cursor)
	selection_frame = Panel.new()
	selection_frame.name = "SelectionFrame"
	selection_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 2
	sb.border_color = Color(1, 1, 1, 1)

	selection_frame.add_theme_stylebox_override("panel", sb)
	menu_root.add_child(selection_frame)
	# Cache editor position as shown position, and define hidden position (slide down)
	_menu_shown_pos = menu_root.position
	_menu_hidden_pos = _menu_shown_pos + cross_menu_hidden_offset
	# Start hidden off-screen
	menu_root.position = _menu_hidden_pos
	_update_selection_frame()



	_update_crossmenu_visuals()
func _unhandled_input(event: InputEvent) -> void:
	# If another UI screen is open, let it handle Tab itself.
	if equip_screen and equip_screen.visible:
		return
	if inventory_screen and inventory_screen.visible:
		return
	if status_screen and status_screen.visible:
		return
	if magic_screen and magic_screen.visible:
		return

	if event.is_action_pressed("menu"):
		_toggle_menu()
		get_viewport().set_input_as_handled()
		return

	if not is_open:
		return

	var previous := selected_index
	if event.is_action_pressed("move_up"):
		selected_index = 0
		_update_selection_frame()
		_update_crossmenu_visuals()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("move_left"):
		selected_index = 1
		_update_selection_frame()
		_update_crossmenu_visuals()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("move_right"):
		selected_index = 2
		_update_selection_frame()
		_update_crossmenu_visuals()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("move_down"):
		selected_index = 3
		_update_selection_frame()
		_update_crossmenu_visuals()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("action"):
		MENU_AUDIO.confirm(self)
		_activate_selected()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel"):
		_close_menu()
		get_viewport().set_input_as_handled()
	if selected_index != previous:
		MENU_AUDIO.move(self)


func _toggle_menu() -> void:
	if is_open:
		_close_menu()
	else:
		_open_menu()


func _open_menu() -> void:
	is_open = true
	_slide_cross_menu(true)
	_update_selection_frame()


	_update_crossmenu_visuals()
func _close_menu() -> void:
	is_open = false
	_slide_cross_menu(false)


	_update_crossmenu_visuals()
func _activate_selected() -> void:
	match selected_index:
		0:
			_open_inventory()
		1:
			_open_magic()
		2:
			_open_equip()
		3:
			_open_status()


func _open_inventory() -> void:
	_close_menu()
	inventory_screen.visible = true
	if inventory_screen.has_method("open"):
		inventory_screen.call("open")


func _open_magic() -> void:
	_close_menu()
	if magic_screen == null:
		print("Magic selected (no MagicScreen node found)")
		return
	magic_screen.visible = true
	if magic_screen.has_method("open"):
		magic_screen.call("open")
	else:
		push_warning("MagicScreen missing open() method.")


func _open_equip() -> void:
	_close_menu()
	if equip_screen == null:
		print("Equip selected (no EquipScreen node found)")
		return
	equip_screen.visible = true
	if equip_screen.has_method("open"):
		equip_screen.call("open")


func _open_status() -> void:
	_close_menu()
	if status_screen == null:
		print("Status selected (no StatusScreen node found)")
		return
	status_screen.visible = true
	if status_screen.has_method("open"):
		status_screen.call("open")
	else:
		push_warning("StatusScreen missing open() method.")


# ---- Equip picking ----
func _on_request_equip_pick(hero_idx: int, slot: ItemData.EquipSlot) -> void:
	_pending_hero_idx = hero_idx
	_pending_slot = slot

	equip_screen.visible = false
	inventory_screen.visible = true

	if inventory_screen.has_method("open_equip_selection"):
		if equip_screen == null or not equip_screen.has_method("get_allowed_mask_for_hero"):
			push_error("EquipScreen: permission lookup is unavailable.")
			_on_equip_pick_canceled()
			return
		var allowed_mask: int = int(equip_screen.call("get_allowed_mask_for_hero", hero_idx))
		inventory_screen.call("open_equip_selection", slot, allowed_mask)
	else:
		push_error("InventoryScreen: open_equip_selection() not found.")


func _on_equip_item_selected(item: ItemData) -> void:
	# Validate and commit the full exchange before changing either container.
	var valid: bool = item != null and _pending_hero_idx >= 0
	valid = valid and equip_screen != null and inventory_screen != null
	if valid:
		valid = equip_screen.has_method("can_equip_item") and bool(equip_screen.call(
			"can_equip_item", _pending_hero_idx, _pending_slot, item))
	if valid:
		valid = inventory_screen.has_method("has_item_for_equipment") and bool(inventory_screen.call(
			"has_item_for_equipment", item))

	if not valid:
		push_warning("MenuUI: equipment swap rejected (permission, slot or inventory).")
		_on_equip_pick_canceled()
		return

	var previous: ItemData = equip_screen.call("get_equipped_item", _pending_hero_idx, _pending_slot) as ItemData
	if not bool(inventory_screen.call("take_item_for_equipment", item)):
		push_warning("MenuUI: equipment swap rejected (item not in inventory).")
		_on_equip_pick_canceled()
		return

	# The UI already removed exactly one copy. Stop the service restoring it next frame.
	Inventory_Service.discard_item(item)
	# Preserve the previous item and publish the replacement to Inventory_Service.
	equip_screen.call("set_equipped_item", _pending_hero_idx, _pending_slot, item)
	if previous != null:
		Inventory_Service.add_item(previous)

	inventory_screen.visible = false
	equip_screen.visible = true
	_pending_hero_idx = -1
	_pending_slot = ItemData.EquipSlot.NONE


func _on_equip_pick_canceled() -> void:
	inventory_screen.visible = false
	equip_screen.visible = true
	_pending_hero_idx = -1
	_pending_slot = ItemData.EquipSlot.NONE


func _on_request_unequip(hero_idx: int, slot: ItemData.EquipSlot, item: ItemData) -> void:
	if item == null:
		return
	if inventory_screen and inventory_screen.has_method("add_item_to_inventory"):
		Inventory_Service.add_item(item)
	else:
		push_warning("InventoryScreen missing add_item_to_inventory().")


func _on_equip_closed() -> void:
	if equip_screen:
		equip_screen.visible = false
	_open_menu()


# ---- Status ----
func _on_status_closed() -> void:
	if status_screen:
		status_screen.visible = false
	_open_menu()


# ---- Magic ----
func _on_magic_closed() -> void:
	if magic_screen:
		magic_screen.visible = false
	_open_menu()


func _update_selection_frame() -> void:
	if not is_open:
		return
	var p := panels[selected_index]
	if p == null:
		return
	selection_frame.position = p.position
	selection_frame.size = p.size
	selection_frame.visible = true


func is_ui_blocking() -> bool:
	return (menu_root and menu_root.visible) \
		or (inventory_screen and inventory_screen.visible) \
		or (equip_screen and equip_screen.visible) \
		or (status_screen and status_screen.visible) \
		or (magic_screen and magic_screen.visible)


# ---- Cross menu visuals (blink + dim) ----
func _update_crossmenu_visuals() -> void:
	# Panels array is already used by selection frame.
	# Each panel should have CrossMenuBlink attached (or at least a method set_selected(bool)).
	for i in range(panels.size()):
		var p: Control = panels[i]
		if p == null:
			continue
		var is_sel: bool = (is_open and i == selected_index)
		if p.has_method("set_selected"):
			p.call("set_selected", is_sel)


func _slide_cross_menu(show: bool) -> void:
	if menu_root == null:
		return
	if show:
		menu_root.visible = true
	if _menu_tween != null and _menu_tween.is_running():
		_menu_tween.kill()
	_menu_tween = create_tween()
	_menu_tween.set_trans(Tween.TRANS_SINE)
	_menu_tween.set_ease(Tween.EASE_OUT if show else Tween.EASE_IN)
	var target: Vector2 = _menu_shown_pos if show else _menu_hidden_pos
	_menu_tween.tween_property(menu_root, "position", target, cross_menu_slide_time)
	if not show:
		_menu_tween.tween_callback(func(): menu_root.visible = false)
