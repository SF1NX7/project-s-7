extends Node
class_name InventoryService

# InventoryService v2
# Keeps a real global inventory list between scene changes.
#
# Autoload name should be ONE of these:
# - InventoryService
# - Inventory_Service
#
# Why this version exists:
# Old v1 delivered items into the current InventoryScreen, but did not always
# keep a global list after changing scenes. So a quest NPC inside another scene
# could fail to see an item that was picked up outside.

signal inventory_changed
signal gold_changed(new_gold: int)

# Main global inventory storage.
var items: Array[Resource] = []

# Queues when inventory UI is not loaded yet.
var _queued_items: Array[Resource] = []
var _queued_gold: int = 0

var gold: int = 0


# Equipment belongs to the session, not to a disposable menu scene.
var _equipment_by_hero: Dictionary = {}

# Scene defaults are recreated on every map. Subtract the same initial
# copies before the live inventory is merged, even after an unequip.
var _starter_ids: Array[String] = []

func _ready() -> void:
	# Direct scene runs (F6) have no main menu or equipment UI.
	begin_starting_equipment()

func begin_starting_equipment() -> void:
	clear_equipment()
	_starter_ids.clear()
	var party := load("res://data/items/party_data.tres") as PartyData
	if party == null:
		return
	for hero in party.heroes:
		if hero == null:
			continue
		var gear := {
			ItemData.EquipSlot.WEAPON: hero.starting_weapon,
			ItemData.EquipSlot.HEAD: hero.starting_head,
			ItemData.EquipSlot.ARMOR: hero.starting_armor,
			ItemData.EquipSlot.BOOTS: hero.starting_boots,
			ItemData.EquipSlot.RING: hero.starting_ring,
		}
		for slot: int in gear:
			var item := gear[slot] as ItemData
			if item == null:
				continue
			if item.equip_slot != slot or (item.required_profs_mask != 0 and (hero.allowed_profs_mask & item.required_profs_mask) == 0):
				push_warning("Starting Equipment: %s — несовместимый слот или допуск для %s" % [hero.hero_name, item.id])
				continue
			var key := _get_item_id(item)
			if key.is_empty():
				push_warning("Starting Equipment: нужен ID предмета для " + hero.hero_name)
				continue
			set_equipped_item(hero.hero_name,slot,item)
			_starter_ids.append(key)

func remove_starter_copies(defaults: Array[ItemData]) -> void:
	for key in _starter_ids:
		for i in range(defaults.size()):
			if _get_item_id(defaults[i]) == key:
				defaults.remove_at(i)
				break

func set_equipped_item(hero_name: String, slot: int, item: ItemData) -> void:
	if not _equipment_by_hero.has(hero_name):
		_equipment_by_hero[hero_name] = {}
	var slots: Dictionary = _equipment_by_hero[hero_name]
	if item == null:
		slots.erase(slot)
	else:
		slots[slot] = item

func get_equipped_items(hero_name: String) -> Dictionary:
	return (_equipment_by_hero.get(hero_name, {}) as Dictionary).duplicate()

func get_equipment_bonuses(hero_name: String) -> StatsBonus:
	var total := StatsBonus.new()
	for item: ItemData in get_equipped_items(hero_name).values():
		if item != null and item.bonuses != null:
			total = total.add(item.bonuses)
	return total

func clear_equipment() -> void:
	_equipment_by_hero.clear()

# Compatibility with weapon graphics/audio from the previous patch.
func set_equipped_weapon(hero_name: String, weapon: ItemData) -> void:
	set_equipped_item(hero_name, ItemData.EquipSlot.WEAPON, weapon)

func has_equipped_weapon_state(hero_name: String) -> bool:
	return _equipment_by_hero.has(hero_name)

func get_equipped_weapon(hero_name: String) -> ItemData:
	return get_equipped_items(hero_name).get(ItemData.EquipSlot.WEAPON) as ItemData

func clear_equipped_weapons() -> void:
	clear_equipment()


func add_item(item: Resource) -> void:
	if item == null:
		return

	items.append(item)

	if not _try_deliver_item_now(item):
		_queued_items.append(item)

	emit_signal("inventory_changed")


func add_items(new_items: Array) -> void:
	for it in new_items:
		add_item(it)


func can_accept_items(new_items: Array) -> bool:
	var incoming_count := new_items.size() - new_items.count(null)
	if incoming_count == 0:
		return true

	_import_from_inventory_screen_once()
	var inv := _find_inventory_screen()
	var capacity := 32
	var occupied := items.size()
	if inv != null:
		if "default_item_count" in inv:
			capacity = int(inv.default_item_count)
		if "starting_items" in inv:
			var displayed_items: Array = inv.starting_items
			occupied = maxi(occupied, displayed_items.size() - displayed_items.count(null))
	return occupied + incoming_count <= capacity


## InventoryScreen already removed its own selected entry.
func discard_item(item: ItemData) -> void:
	items.erase(item)
	_queued_items.erase(item)
	emit_signal("inventory_changed")


func remove_item_id(id_key: String) -> bool:
	var want: String = id_key.strip_edges()
	if want == "":
		return false

	# Remove from global list.
	for i in range(items.size()):
		if _item_matches_id(items[i], want):
			items.remove_at(i)
			_remove_from_inventory_screen(want)
			_remove_from_queue(want)
			emit_signal("inventory_changed")
			return true

	# Fallback: maybe item only exists in InventoryScreen.
	if _remove_from_inventory_screen(want):
		_remove_from_queue(want)
		emit_signal("inventory_changed")
		return true

	# Fallback: maybe item only exists in queue.
	if _remove_from_queue(want):
		emit_signal("inventory_changed")
		return true

	return false


func has_item_id(id_key: String) -> bool:
	var want: String = id_key.strip_edges()
	if want == "":
		return false

	_import_from_inventory_screen_once()

	for it in items:
		if _item_matches_id(it, want):
			return true

	for itq in _queued_items:
		if _item_matches_id(itq, want):
			return true

	var inv: Node = _find_inventory_screen()
	if inv != null:
		if inv.has_method("has_item") and bool(inv.call("has_item", want)):
			return true

		if "starting_items" in inv:
			var arr: Array = inv.starting_items
			for it2 in arr:
				if _item_matches_id(it2, want):
					return true

	return false


func set_items_from_array(new_items: Array) -> void:
	items.clear()
	_queued_items.clear()

	for it in new_items:
		if it != null:
			items.append(it)

	_sync_inventory_screen_from_items()
	emit_signal("inventory_changed")


func get_item_ids() -> Array[String]:
	_import_from_inventory_screen_once()

	var out: Array[String] = []
	for it in items:
		var id_text := _get_item_id(it)
		if id_text != "":
			out.append(id_text)
	return out


func add_gold(amount: int) -> void:
	if amount == 0:
		return

	gold += amount

	if not _try_deliver_gold_now(amount):
		_queued_gold += amount

	emit_signal("gold_changed", gold)


func _process(_delta: float) -> void:
	_flush_queues()
	_sync_inventory_screen_from_items()


func _flush_queues() -> void:
	var inv: Node = _find_inventory_screen()
	if inv == null:
		return

	if not _queued_items.is_empty():
		var pending: Array = _queued_items.duplicate()
		_queued_items.clear()
		for it in pending:
			_try_deliver_item_now(it)

	if _queued_gold != 0:
		var g := _queued_gold
		_queued_gold = 0
		_try_deliver_gold_now(g)

	if inv.has_method("_apply_filter"):
		inv.call("_apply_filter")


func _sync_inventory_screen_from_items() -> void:
	var inv: Node = _find_inventory_screen()
	if inv == null:
		return
	if not ("starting_items" in inv):
		return

	var arr: Array = inv.starting_items

	for it in items:
		if it == null:
			continue
		if not arr.has(it):
			arr.append(it)

	inv.starting_items = arr

	if inv.has_method("_apply_filter"):
		inv.call("_apply_filter")


func _import_from_inventory_screen_once() -> void:
	var inv: Node = _find_inventory_screen()
	if inv == null:
		return
	if not ("starting_items" in inv):
		return

	var arr: Array = inv.starting_items
	for it in arr:
		if it != null and not items.has(it):
			items.append(it)


func _remove_from_inventory_screen(id_key: String) -> bool:
	var inv: Node = _find_inventory_screen()
	if inv == null:
		return false
	if not ("starting_items" in inv):
		return false

	var arr: Array = inv.starting_items
	for i in range(arr.size()):
		if _item_matches_id(arr[i], id_key):
			arr.remove_at(i)
			inv.starting_items = arr
			if inv.has_method("_apply_filter"):
				inv.call("_apply_filter")
			return true

	return false


func _remove_from_queue(id_key: String) -> bool:
	for i in range(_queued_items.size()):
		if _item_matches_id(_queued_items[i], id_key):
			_queued_items.remove_at(i)
			return true
	return false


func _find_inventory_screen() -> Node:
	var inv := get_tree().get_first_node_in_group("inventory_screen")
	if inv != null:
		return inv

	var scene := get_tree().current_scene
	if scene != null:
		var found := scene.find_child("InventoryScreen", true, false)
		if found != null:
			return found

	return get_tree().root.find_child("InventoryScreen", true, false)


func _try_deliver_item_now(item: Resource) -> bool:
	var inv: Node = _find_inventory_screen()
	if inv == null:
		return false

	if inv.has_method("add_item_to_inventory"):
		inv.call("add_item_to_inventory", item)
		return true

	if inv.has_method("add_item"):
		inv.call("add_item", item)
		return true

	if "starting_items" in inv:
		var arr: Array = inv.starting_items
		if not arr.has(item):
			arr.append(item)
		inv.starting_items = arr
		return true

	return false


func _try_deliver_gold_now(amount: int) -> bool:
	var inv: Node = _find_inventory_screen()
	if inv != null and inv.has_method("add_gold"):
		inv.call("add_gold", amount)
		return true

	if typeof(Global) != TYPE_NIL:
		if "gold" in Global:
			Global.gold = int(Global.gold) + amount
			return true
		if Global.has_method("add_gold"):
			Global.call("add_gold", amount)
			return true

	return inv != null


func _item_matches_id(item, id_key: String) -> bool:
	if item == null:
		return false

	var want: String = id_key.strip_edges()
	if want == "":
		return false

	if "id" in item and str(item.id).strip_edges() == want:
		return true

	if "resource_path" in item:
		var rp: String = str(item.resource_path)
		if rp != "" and rp.get_file().get_basename() == want:
			return true

	if "title" in item and str(item.title).strip_edges() == want:
		return true

	return false


func _get_item_id(item) -> String:
	if item == null:
		return ""

	if "id" in item:
		var id_text := str(item.id).strip_edges()
		if id_text != "":
			return id_text

	if "resource_path" in item:
		var rp: String = str(item.resource_path)
		if rp != "":
			return rp.get_file().get_basename()

	return ""
