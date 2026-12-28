extends Node
class_name SaveManager

# SaveManager v13
# Autoload name recommended: Save_Manager
#
# New in v13:
# - You can set a readable location name in Inspector:
#     current_location_display_name
# - It is saved into each slot as "location_name"
# - Slot descriptions use location_name instead of technical scene file name.
# - Restores inventory items from saved inventory_item_ids via Item_Database.
# - Also saves/restores items queued inside InventoryService/Inventory_Service.
# - Uses deferred inventory restore after scene loading, so UI has time to appear.
# - Detailed item restore debug: loaded ids, database hits/misses, inventory count.
# - Fallback scan in res://data/items if Item_Database autoload is missing.
# - Persistent world object state: opened chests and opened secrets.
# - Load now fully resets runtime world state before applying save file data.
# - Gold restore now updates InventoryScreen.gold_amount/set_gold and Inventory_Service.gold.
# - Party HP/MP save and restore.
# - Equipment save and restore.
#
# Example slot text:
#   Слот 1 — Деревня у реки | Золото: 100 | 20.04.2026 18:45

signal saved(slot: int)
signal loaded(slot: int)
signal save_failed(slot: int, reason: String)
signal load_failed(slot: int, reason: String)

@export_group("Slots")
@export var current_save_slot: int = 1
@export var max_slots: int = 3

@export_group("Start Scene")
@export var default_start_scene_path: String = "res://scene/world/World_1.tscn"

@export_group("Slot Description")
# This is what the save/load menu will show as location name.
# Change it from Inspector when entering a different world/scene,
# or call Save_Manager.set_location_display_name("Дом старосты") from a world script.
@export var current_location_display_name: String = "Деревня у реки"

@export var empty_slot_text: String = "Пустой слот"
@export var slot_summary_template: String = "Слот %d — %s | Золото: %d | %s"
@export var print_save_debug: bool = true

const SAVE_VERSION: int = 1

var opened_chests: Dictionary = {}
var puzzle_state: Dictionary = {}
var opened_secrets: Dictionary = {}



func set_current_slot(slot: int) -> void:
	current_save_slot = int(clamp(slot, 1, max_slots))


func set_location_display_name(value: String) -> void:
	current_location_display_name = value


func mark_chest_opened(chest_id: String) -> void:
	var key: String = chest_id.strip_edges()
	if key == "":
		return
	opened_chests[key] = true
	if print_save_debug:
		print("SaveManager: chest opened -> ", key)


func is_chest_opened(chest_id: String) -> bool:
	var key: String = chest_id.strip_edges()
	if key == "":
		return false
	return bool(opened_chests.get(key, false))


func mark_secret_opened(secret_id: String) -> void:
	var key: String = secret_id.strip_edges()
	if key == "":
		return
	opened_secrets[key] = true
	if print_save_debug:
		print("SaveManager: secret opened -> ", key)


func is_secret_opened(secret_id: String) -> bool:
	var key: String = secret_id.strip_edges()
	if key == "":
		return false
	return bool(opened_secrets.get(key, false))


func clear_world_state() -> void:
	opened_chests.clear()
	opened_secrets.clear()
	puzzle_state.clear()


func get_slot_path(slot: int = -1) -> String:
	var s: int = current_save_slot if slot <= 0 else slot
	s = int(clamp(s, 1, max_slots))
	return "user://save_slot_%d.json" % s


func slot_exists(slot: int) -> bool:
	return FileAccess.file_exists(get_slot_path(slot))


func save_game(slot: int = -1) -> bool:
	var s: int = current_save_slot if slot <= 0 else slot
	s = int(clamp(s, 1, max_slots))

	var data: Dictionary = _collect_save_data()
	data["slot"] = s
	data["saved_unix_time"] = Time.get_unix_time_from_system()

	var path: String = get_slot_path(s)
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		emit_signal("save_failed", s, "Cannot open save file.")
		return false

	var json_text: String = JSON.stringify(data, "\t")
	file.store_string(json_text)
	file.close()

	emit_signal("saved", s)
	return true


func load_game(slot: int = -1) -> Dictionary:
	var s: int = current_save_slot if slot <= 0 else slot
	s = int(clamp(s, 1, max_slots))

	var data: Dictionary = peek_slot_data(s)
	if data.is_empty():
		emit_signal("load_failed", s, "Save slot does not exist or is corrupted.")
		return {}

	current_save_slot = s
	emit_signal("loaded", s)
	return data


func peek_slot_data(slot: int) -> Dictionary:
	var s: int = int(clamp(slot, 1, max_slots))
	var path: String = get_slot_path(s)

	if not FileAccess.file_exists(path):
		return {}

	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}

	var text: String = file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}

	return parsed as Dictionary


func get_slot_summary(slot: int) -> String:
	var s: int = int(clamp(slot, 1, max_slots))
	var data: Dictionary = peek_slot_data(s)

	if data.is_empty():
		return "Слот %d — %s" % [s, empty_slot_text]

	var location_name: String = str(data.get("location_name", ""))
	if location_name.strip_edges() == "":
		# fallback for old saves created before v3
		var scene_path: String = str(data.get("scene_path", "Unknown"))
		location_name = scene_path.get_file().get_basename()

	var gold_amount: int = int(data.get("gold", 0))
	var saved_time: int = int(data.get("saved_unix_time", 0))
	var time_text: String = _format_save_time(saved_time)

	return slot_summary_template % [s, location_name, gold_amount, time_text]


func start_new_game(slot: int, scene_path: String = "") -> void:
	var s: int = int(clamp(slot, 1, max_slots))
	current_save_slot = s
	clear_world_state()
	Game_State.flags.clear()
	Game_State.quests.clear()
	_clear_runtime_inventory_before_new_game()
	Inventory_Service.items.clear()
	Inventory_Service.begin_starting_equipment()

	var path: String = scene_path
	if path.strip_edges() == "":
		path = default_start_scene_path

	get_tree().change_scene_to_file(path)


func load_slot_and_enter_game(slot: int) -> void:
	var s: int = int(clamp(slot, 1, max_slots))
	var data: Dictionary = load_game(s)
	if data.is_empty():
		return

	var scene_path: String = str(data.get("scene_path", ""))
	if scene_path.strip_edges() == "":
		scene_path = default_start_scene_path

	# Apply world state BEFORE changing scene, so chests/secrets can read it in _ready().
	_apply_world_state_from_save(data)

	var err: Error = get_tree().change_scene_to_file(scene_path)
	if err != OK:
		emit_signal("load_failed", s, "Cannot change scene to: %s" % scene_path)
		return

	# The new map must never briefly inherit a new-game loadout.
	Inventory_Service.clear_equipment()
	# Wait until the new scene is actually installed, then give it a few frames.
	await get_tree().tree_changed
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame

	apply_loaded_data(data)

	# Inventory UI/Menu may be created a bit later, so retry restoring inventory for a short time.
	_restore_inventory_deferred(data)
	_restore_equipment_deferred(data)


func apply_loaded_data(data: Dictionary) -> void:
	if data.is_empty():
		return

	if data.has("location_name"):
		current_location_display_name = str(data["location_name"])

	_apply_world_state_from_save(data)
	_apply_player_position(data)
	_apply_gold(data)
	_apply_inventory_items(data)
	_apply_equipment(data)
	_apply_party_status(data)
	_apply_game_state(data)



func _apply_world_state_from_save(data: Dictionary) -> void:
	# Important:
	# Runtime state can contain changes made AFTER the last save.
	# Example: player opens a chest, does NOT save, then loads old save.
	# Therefore loading must always reset world state first.
	opened_chests.clear()
	opened_secrets.clear()
	puzzle_state.clear()

	if data.has("opened_chests"):
		var chests_value: Variant = data["opened_chests"]
		if typeof(chests_value) == TYPE_DICTIONARY:
			opened_chests = (chests_value as Dictionary).duplicate(true)

	if data.get("puzzle_state") is Dictionary:
		puzzle_state = data["puzzle_state"].duplicate(true)
	if data.has("opened_secrets"):
		var secrets_value: Variant = data["opened_secrets"]
		if typeof(secrets_value) == TYPE_DICTIONARY:
			opened_secrets = (secrets_value as Dictionary).duplicate(true)

	if print_save_debug:
		print("SaveManager: loaded opened_chests = ", opened_chests.keys())
		print("SaveManager: loaded opened_secrets = ", opened_secrets.keys())



func _collect_save_data() -> Dictionary:
	var data: Dictionary = {}
	data["version"] = SAVE_VERSION
	data["scene_path"] = _get_current_scene_path()
	data["location_name"] = current_location_display_name
	data["player"] = _collect_player_data()
	data["gold"] = _collect_gold()
	data["party_status"] = _collect_party_status()
	data["equipment"] = _collect_equipment()
	data["inventory_item_ids"] = _collect_inventory_item_ids()
	data["opened_chests"] = opened_chests.duplicate(true)
	data["puzzle_state"] = puzzle_state.duplicate(true)
	data["opened_secrets"] = opened_secrets.duplicate(true)
	data["game_state"] = _collect_game_state()
	return data


func _format_save_time(saved_time: int) -> String:
	if saved_time <= 0:
		return "Нет даты"

	var dt: Dictionary = Time.get_datetime_dict_from_unix_time(saved_time)
	return "%02d.%02d.%04d %02d:%02d" % [
		int(dt.get("day", 0)),
		int(dt.get("month", 0)),
		int(dt.get("year", 0)),
		int(dt.get("hour", 0)),
		int(dt.get("minute", 0))
	]



func _clear_runtime_inventory_before_new_game() -> void:
	var service: Node = _get_inventory_service()
	if service != null:
		if service.has_method("clear_equipped_weapons"):
			service.call("clear_equipped_weapons")
		if "_queued_items" in service:
			service._queued_items.clear()
		if "_queued_gold" in service:
			service._queued_gold = 0

	var inv: Node = _find_inventory_screen()
	if inv != null and ("starting_items" in inv):
		var arr: Array = inv.starting_items
		arr.clear()
		inv.starting_items = arr

func _get_current_scene_path() -> String:
	var scene: Node = get_tree().current_scene
	if scene == null:
		return ""
	return scene.scene_file_path


func _collect_player_data() -> Dictionary:
	var out: Dictionary = {}
	var player: Node2D = _find_player()
	if player == null:
		return out

	out["x"] = player.global_position.x
	out["y"] = player.global_position.y

	if "last_direction" in player:
		var dir: Vector2 = player.last_direction
		out["dir_x"] = dir.x
		out["dir_y"] = dir.y

	return out


func _collect_gold() -> int:
	# Prefer the visible inventory/menu value, because your gold is shown as a number,
	# not as an item slot.
	var inv: Node = _find_inventory_screen()
	if inv != null:
		if "gold_amount" in inv:
			return int(inv.gold_amount)
		if "gold" in inv:
			return int(inv.gold)

	if typeof(Global) != TYPE_NIL:
		if "gold" in Global:
			return int(Global.gold)

	var service: Node = _get_inventory_service()
	if service != null:
		if "gold" in service:
			return int(service.gold)

	return 0


func _collect_inventory_item_ids() -> Array[String]:
	var ids: Array[String] = []

	# 1) InventoryScreen, if it exists.
	var inv: Node = _find_inventory_screen()
	if inv != null and ("starting_items" in inv):
		var arr: Array = inv.starting_items
		_append_item_ids_from_array(ids, arr)

	# 2) InventoryService queued items.
	# This is important because rewards can be stored in the service while InventoryScreen is hidden/not opened yet.
	var service: Node = _get_inventory_service()
	if service != null:
		if "_queued_items" in service:
			var queued: Array = service._queued_items
			_append_item_ids_from_array(ids, queued)

	# Remove duplicates only if the same resource accidentally exists in both places.
	# Keep quantity if player has two different instances with same ID? For now, quantities are stored as repeated IDs.
	if print_save_debug:
		print("SaveManager: saving inventory ids = ", ids)

	return ids


func _append_item_ids_from_array(out_ids: Array[String], items: Array) -> void:
	for it in items:
		if it == null:
			continue

		var id_text: String = ""
		if "id" in it:
			id_text = str(it.id).strip_edges()

		if id_text == "":
			if "resource_path" in it:
				var rp: String = str(it.resource_path)
				if rp != "":
					id_text = rp.get_file().get_basename()

		if id_text.strip_edges() != "":
			out_ids.append(id_text)



func _collect_party_status() -> Array[Dictionary]:
	var out: Array[Dictionary] = []

	var p: PartyData = _find_party_data()
	if p == null:
		return out

	for i in range(p.heroes.size()):
		var hero: HeroData = p.heroes[i]
		if hero == null:
			continue

		var max_hp: int = _get_hero_max_hp(hero)
		var max_mp: int = _get_hero_max_mp(hero)

		var hp: int = int(hero.hp_current)
		var mp: int = int(hero.mp_current)

		if mp < 0:
			mp = 0
		if max_mp > 0 and mp > max_mp:
			mp = max_mp

		out.append({
			"index": i,
			"hero_name": hero.hero_name,
			"level": hero.level, "xp": hero.xp, "xp_to_next": hero.xp_to_next,
			"growth_stats": _secret_stats(hero),
			"hp_current": clampi(hp, 0, max_hp),
			"mp_current": clampi(mp, 0, max_mp)
		})

	if print_save_debug:
		print("SaveManager: saving party_status = ", out)

	return out


func _secret_stats(hero: HeroData) -> Dictionary:
	var result := {}
	if hero.base_stats:
		for prop in hero.base_stats.get_property_list():
			if prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and prop.type == TYPE_INT:
				result[prop.name] = hero.base_stats.get(prop.name)
	return result

func _apply_party_status(data: Dictionary) -> void:
	if not data.has("party_status"):
		return

	var p: PartyData = _find_party_data()
	if p == null:
		if print_save_debug:
			print("SaveManager: party_status exists, but PartyData was not found.")
		return

	var arr: Array = data["party_status"] as Array

	for entry_value in arr:
		if typeof(entry_value) != TYPE_DICTIONARY:
			continue

		var entry: Dictionary = entry_value as Dictionary
		var index: int = int(entry.get("index", -1))
		if index < 0 or index >= p.heroes.size():
			continue

		var hero: HeroData = p.heroes[index]
		if hero == null:
			continue

		if entry.get("hero_name") == hero.hero_name and entry.has("level"):
			hero.level = int(entry.level)
			hero.xp = int(entry.xp)
			hero.xp_to_next = int(entry.xp_to_next)
			for stat in _secret_stats(hero):
				if entry.growth_stats.has(stat):
					hero.base_stats.set(stat, int(entry.growth_stats[stat]))
		var max_hp: int = _get_hero_max_hp(hero)
		var max_mp: int = _get_hero_max_mp(hero)

		hero.hp_current = clampi(int(entry.get("hp_current", hero.hp_current)), 0, max_hp)
		hero.mp_current = clampi(int(entry.get("mp_current", hero.mp_current)), 0, max_mp)

	_refresh_status_screens()

	if print_save_debug:
		print("SaveManager: restored party_status = ", arr)


func _find_party_data() -> PartyData:
	var scene: Node = get_tree().current_scene
	if scene != null:
		var node: Node = _find_node_with_party(scene)
		if node != null and "party" in node:
			var p = node.party
			if p != null and p is PartyData:
				return p as PartyData

	return null


func _find_node_with_party(root: Node) -> Node:
	if root == null:
		return null

	if "party" in root:
		var p = root.party
		if p != null and p is PartyData:
			return root

	for child in root.get_children():
		var found: Node = _find_node_with_party(child)
		if found != null:
			return found

	return null


func _get_hero_max_hp(hero: HeroData) -> int:
	if hero == null:
		return 0
	return maxi(0, hero.get_total_stats().hp)


func _get_hero_max_mp(hero: HeroData) -> int:
	if hero == null:
		return 0
	return maxi(0, hero.get_total_stats().mp)


func _refresh_status_screens() -> void:
	var scene: Node = get_tree().current_scene
	if scene == null:
		return

	_refresh_status_recursive(scene)


func _refresh_status_recursive(root: Node) -> void:
	if root == null:
		return

	if root.has_method("_render"):
		root.call("_render")
	elif root.has_method("refresh"):
		root.call("refresh")

	for child in root.get_children():
		_refresh_status_recursive(child)



func _collect_equipment() -> Array[Dictionary]:
	var out: Array[Dictionary] = []

	var equip: Node = _find_equip_screen()
	if equip == null:
		return out

	if not ("_equipped" in equip):
		return out

	var eq: Dictionary = equip._equipped

	for hero_key in eq.keys():
		var hero_idx: int = int(hero_key)
		var slots_value = eq[hero_key]
		if typeof(slots_value) != TYPE_DICTIONARY:
			continue

		var slots: Dictionary = slots_value as Dictionary
		for slot_key in slots.keys():
			var slot_int: int = int(slot_key)
			var item: Resource = slots[slot_key] as Resource
			if item == null:
				continue

			var id_text: String = _get_item_id_text(item)
			if id_text == "":
				continue

			out.append({
				"hero": hero_idx,
				"slot": slot_int,
				"item_id": id_text
			})

	if print_save_debug:
		print("SaveManager: saving equipment = ", out)

	return out


func _apply_equipment(data: Dictionary) -> void:
	if not data.has("equipment"):
		return

	var equip: Node = _find_equip_screen()
	if equip == null:
		if print_save_debug:
			print("SaveManager: equipment exists, but EquipScreen was not found yet.")
		return

	var arr: Array = data["equipment"] as Array

	equip.set("restoring_equipment", true)
	_clear_equipment(equip)

	for entry_value in arr:
		if typeof(entry_value) != TYPE_DICTIONARY:
			continue

		var entry: Dictionary = entry_value as Dictionary
		var hero_idx: int = int(entry.get("hero", -1))
		var slot_int: int = int(entry.get("slot", 0))
		var item_id: String = str(entry.get("item_id", "")).strip_edges()

		if hero_idx < 0 or slot_int <= 0 or item_id == "":
			continue

		var item: Resource = _resolve_item_resource(item_id)
		if item == null:
			push_warning("SaveManager: cannot restore equipped item id: %s" % item_id)
			continue

		if equip.has_method("set_equipped_item"):
			equip.call("set_equipped_item", hero_idx, slot_int, item)
		else:
			if not ("_equipped" in equip):
				continue
			var eq: Dictionary = equip._equipped
			if not eq.has(hero_idx):
				eq[hero_idx] = {}
			var slots: Dictionary = eq[hero_idx]
			slots[slot_int] = item
			eq[hero_idx] = slots
			equip._equipped = eq

	equip.set("restoring_equipment", false)

	if equip.has_method("_refresh_stats_panel"):
		equip.call("_refresh_stats_panel")
	elif equip.has_method("_refresh"):
		equip.call("_refresh")

	_refresh_status_screens()

	if print_save_debug:
		print("SaveManager: restored equipment = ", arr)


func _clear_equipment(equip: Node) -> void:
	if equip == null:
		return

	if "_equipped" in equip:
		var empty: Dictionary = {}
		equip._equipped = empty

	# Refresh visible slots if method exists.
	if equip.has_method("set_equipped_item"):
		for hero_idx in range(equip.party.heroes.size() if equip.party != null else 0):
			for slot_int in [1, 2, 3, 4, 5]:
				equip.call("set_equipped_item", hero_idx, slot_int, null)


func _restore_equipment_deferred(data: Dictionary) -> void:
	call_deferred("_restore_equipment_retry_loop", data, 0)


func _restore_equipment_retry_loop(data: Dictionary, attempt: int) -> void:
	if not data.has("equipment"):
		return

	if attempt > 90:
		if print_save_debug:
			print("SaveManager: equipment restore retry stopped after 90 attempts.")
		return

	var equip: Node = _find_equip_screen()
	if equip != null:
		_apply_equipment(data)
		_apply_party_status(data)
		return

	await get_tree().process_frame
	_restore_equipment_retry_loop(data, attempt + 1)


func _find_equip_screen() -> Node:
	var scene: Node = get_tree().current_scene
	if scene == null:
		return null

	var found: Node = scene.find_child("EquipScreen", true, false)
	if found != null:
		return found

	return get_tree().root.find_child("EquipScreen", true, false)


func _get_item_id_text(item: Resource) -> String:
	if item == null:
		return ""

	if "id" in item:
		var id_text: String = str(item.id).strip_edges()
		if id_text != "":
			return id_text

	if "resource_path" in item:
		var rp: String = str(item.resource_path)
		if rp != "":
			return rp.get_file().get_basename()

	return ""


func _collect_game_state() -> Dictionary:
	var out: Dictionary = {}
	var gs: Node = _find_game_state()
	if gs == null:
		return out

	if "flags" in gs:
		out["flags"] = gs.flags
	if "quests" in gs:
		out["quests"] = gs.quests

	return out


func _apply_player_position(data: Dictionary) -> void:
	if not data.has("player"):
		return

	var p_data: Dictionary = data["player"] as Dictionary
	if p_data.is_empty():
		return

	var player: Node2D = _find_player()
	if player == null:
		return

	var x: float = float(p_data.get("x", player.global_position.x))
	var y: float = float(p_data.get("y", player.global_position.y))
	player.global_position = Vector2(x, y)

	if "last_direction" in player and p_data.has("dir_x") and p_data.has("dir_y"):
		player.last_direction = Vector2(float(p_data["dir_x"]), float(p_data["dir_y"]))


func _apply_gold(data: Dictionary) -> void:
	if not data.has("gold"):
		return

	var g: int = int(data["gold"])

	# 1) Runtime service value.
	var service: Node = _get_inventory_service()
	if service != null:
		if "gold" in service:
			service.gold = g
		if "_queued_gold" in service:
			service._queued_gold = 0
		if service.has_signal("gold_changed"):
			service.emit_signal("gold_changed", g)

	# 2) Global value, if your project uses it.
	if typeof(Global) != TYPE_NIL:
		if "gold" in Global:
			Global.gold = g

	# 3) Visible inventory/menu value.
	var inv: Node = _find_inventory_screen()
	if inv != null:
		if inv.has_method("set_gold"):
			inv.call("set_gold", g)
		elif "gold_amount" in inv:
			inv.gold_amount = g
			if inv.has_method("_update_gold_label"):
				inv.call("_update_gold_label")
		elif "gold" in inv:
			inv.gold = g

	if print_save_debug:
		print("SaveManager: restored gold = ", g)


func _apply_inventory_items(data: Dictionary) -> void:
	if not data.has("inventory_item_ids"):
		if print_save_debug:
			print("SaveManager: loaded save has no inventory_item_ids field.")
		return

	var ids_raw: Array = data["inventory_item_ids"] as Array

	if print_save_debug:
		print("SaveManager: loaded inventory ids = ", ids_raw)

	var restored_items: Array[Resource] = []
	for id_value in ids_raw:
		var id_text: String = str(id_value).strip_edges()
		if id_text == "":
			continue

		var item: Resource = _resolve_item_resource(id_text)
		if item != null:
			restored_items.append(item)
			if print_save_debug:
				print("SaveManager: restored id OK: %s -> %s" % [id_text, str(item.resource_path)])
		else:
			push_warning("SaveManager: cannot restore item id: %s" % id_text)

	if print_save_debug:
		print("SaveManager: restoring inventory ids = ", ids_raw)
		print("SaveManager: restored item resources = ", restored_items.size())

	# Clear InventoryService queue first, otherwise old/new items can mix.
	var service: Node = _get_inventory_service()
	if service != null:
		if "_queued_items" in service:
			service._queued_items.clear()

	# Apply to InventoryScreen if it exists in the loaded scene.
	var inv: Node = _find_inventory_screen()
	if inv != null:
		_replace_inventory_screen_items(inv, restored_items)
		Inventory_Service.set_items_from_array(restored_items)
		return

	# If InventoryScreen does not exist yet, queue into InventoryService.
	if service != null:
		if "_queued_items" in service:
			for item in restored_items:
				if item != null:
					service._queued_items.append(item)
			if service.has_signal("inventory_changed"):
				service.emit_signal("inventory_changed")
			return

		if service.has_method("add_item"):
			for item in restored_items:
				service.call("add_item", item)



func _resolve_item_resource(id_text: String) -> Resource:
	var key: String = id_text.strip_edges()
	if key == "":
		return null

	var db: Node = _get_item_database()
	if db != null and db.has_method("get_item"):
		var item_from_db: Resource = db.call("get_item", key) as Resource
		if item_from_db != null:
			return item_from_db
	else:
		if print_save_debug:
			print("SaveManager: Item_Database not found, using folder fallback for id: ", key)

	return _find_item_resource_in_folder("res://data/items", key)


func _find_item_resource_in_folder(folder_path: String, id_text: String) -> Resource:
	var dir: DirAccess = DirAccess.open(folder_path)
	if dir == null:
		return null

	dir.list_dir_begin()
	while true:
		var file_name: String = dir.get_next()
		if file_name == "":
			break

		if file_name.begins_with("."):
			continue

		var full_path: String = folder_path.path_join(file_name)

		if dir.current_is_dir():
			var nested: Resource = _find_item_resource_in_folder(full_path, id_text)
			if nested != null:
				dir.list_dir_end()
				return nested
			continue

		var ext: String = file_name.get_extension().to_lower()
		if ext != "tres" and ext != "res":
			continue

		var res: Resource = ResourceLoader.load(full_path)
		if res == null:
			continue

		var item_id: String = ""
		if "id" in res:
			item_id = str(res.id).strip_edges()

		if item_id == "":
			item_id = file_name.get_basename()

		if item_id == id_text:
			dir.list_dir_end()
			return res

	dir.list_dir_end()
	return null

func _replace_inventory_screen_items(inv: Node, items: Array[Resource]) -> void:
	if inv == null:
		return

	if "starting_items" in inv:
		var arr: Array = inv.starting_items
		arr.clear()

		for item in items:
			if item != null:
				arr.append(item)

		inv.starting_items = arr

	if inv.has_method("_apply_filter"):
		inv.call("_apply_filter")
	elif inv.has_method("open"):
		# Do not force visible; only build/refresh if your screen needs it.
		pass

	if print_save_debug:
		print("SaveManager: InventoryScreen starting_items restored = ", items.size())


func _get_item_database() -> Node:
	var db: Node = get_node_or_null("/root/Item_Database")
	if db != null:
		return db

	db = get_node_or_null("/root/ItemDatabase")
	if db != null:
		return db

	return null


func _get_inventory_service() -> Node:
	var service: Node = get_node_or_null("/root/Inventory_Service")
	if service != null:
		return service

	service = get_node_or_null("/root/InventoryService")
	if service != null:
		return service

	return null



func _restore_inventory_deferred(data: Dictionary) -> void:
	call_deferred("_restore_inventory_retry_loop", data, 0)


func _restore_inventory_retry_loop(data: Dictionary, attempt: int) -> void:
	var expected_count: int = 0
	if data.has("inventory_item_ids"):
		var ids_raw: Array = data["inventory_item_ids"] as Array
		expected_count = ids_raw.size()

	if attempt > 90:
		if print_save_debug:
			print("SaveManager: inventory restore retry stopped after 90 attempts. expected=%d" % expected_count)
		return

	_apply_inventory_items(data)

	var inv: Node = _find_inventory_screen()
	var service: Node = _get_inventory_service()

	var inv_count: int = -1
	if inv != null and ("starting_items" in inv):
		var arr: Array = inv.starting_items
		inv_count = arr.size()

	var queued_count: int = -1
	if service != null and ("_queued_items" in service):
		var queued: Array = service._queued_items
		queued_count = queued.size()

	if print_save_debug and (attempt == 0 or attempt % 10 == 0 or inv_count >= expected_count):
		print("SaveManager: inventory restore attempt %d | expected=%d | inv=%s count=%d | service=%s queued=%d" % [
			attempt,
			expected_count,
			str(inv != null),
			inv_count,
			str(service != null),
			queued_count
		])

	# Stop only when inventory has at least as many items as the save says.
	# This avoids stopping too early when InventoryScreen exists but still has only default editor items.
	if inv != null and inv_count >= expected_count:
		return

	await get_tree().process_frame
	_restore_inventory_retry_loop(data, attempt + 1)


func _apply_game_state(data: Dictionary) -> void:
	if not data.has("game_state"):
		return

	var gs: Node = _find_game_state()
	if gs == null:
		return

	var d: Dictionary = data["game_state"] as Dictionary

	if d.has("flags") and ("flags" in gs):
		gs.flags = d["flags"]
	if d.has("quests") and ("quests" in gs):
		gs.quests = d["quests"]


func _find_player() -> Node2D:
	var p: Node = get_tree().get_first_node_in_group("player")
	if p != null and p is Node2D:
		return p as Node2D

	var scene: Node = get_tree().current_scene
	if scene == null:
		return null

	var found: Node = scene.find_child("Player", true, false)
	if found != null and found is Node2D:
		return found as Node2D

	return null


func _find_inventory_screen() -> Node:
	var inv: Node = get_tree().get_first_node_in_group("inventory_screen")
	if inv != null:
		return inv

	var scene: Node = get_tree().current_scene
	if scene == null:
		return null

	return scene.find_child("InventoryScreen", true, false)


func _find_game_state() -> Node:
	var gs: Node = get_tree().get_first_node_in_group("game_state")
	if gs != null:
		return gs

	var scene: Node = get_tree().current_scene
	if scene != null:
		var found: Node = scene.find_child("GameState", true, false)
		if found != null:
			return found

	return null

# Keep inventory quantities and party state across secret passages.
func secret_travel(destination: String, marker: String) -> void:
	var snapshot := {"gold":_collect_gold(),"party_status":_collect_party_status()}
	var screen := _find_inventory_screen()
	var loot: Array[Resource] = Inventory_Service.items.duplicate()
	if screen and "starting_items" in screen:
		loot.assign(screen.starting_items)
		loot.append_array(Inventory_Service._queued_items)
	Global.next_spawn_id = marker
	var err := get_tree().change_scene_to_file(destination)
	if err != OK:
		Global.next_spawn_id = ""
		push_error(error_string(err))
		return
	await get_tree().scene_changed
	screen = _find_inventory_screen()
	if screen: _replace_inventory_screen_items(screen,loot)
	Inventory_Service.set_items_from_array(loot)
	_apply_gold(snapshot)
	_apply_party_status(snapshot)
