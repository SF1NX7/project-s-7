@tool
extends Resource
const Style = preload("res://script/battle/rank_style.gd")
@export var rank_e: Style = Style.new()
@export var rank_d: Style = Style.new()
@export var rank_c: Style = Style.new()
@export var rank_b: Style = Style.new()
@export var rank_a: Style = Style.new()
@export var rank_s: Style = Style.new()

# Только для MagicPreview. Между процессами передаются значения, без объектов.
const BOOK_PATH := "res://data/battle_rules/enemy_ranks.tres"
const REQUEST := "res://.godot/s7_rank_request"
const DATA := "res://.godot/s7_rank_values"
const SLOTS := ["rank_e","rank_d","rank_c","rank_b","rank_a","rank_s"]
var _sent := PackedByteArray()
var _heartbeat := 0

func _init() -> void:
	if Engine.is_editor_hint():
		_publish.call_deferred()

func _publish() -> void:
	if not Engine.is_editor_hint() or resource_path != BOOK_PATH: return
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null: return
	tree.create_timer(0.12,true,false,true).timeout.connect(_publish,CONNECT_ONE_SHOT)
	if not FileAccess.file_exists(REQUEST): return
	var session := FileAccess.get_file_as_string(REQUEST)
	if session.is_empty(): return
	var values := snapshot()
	var bytes := var_to_bytes([session,values])
	var now := Time.get_ticks_msec()
	if bytes == _sent and now - _heartbeat < 1400: return
	var stream := FileAccess.open(DATA+".tmp",FileAccess.WRITE)
	if not stream: return
	stream.store_buffer(var_to_bytes([session,values,now]))
	stream.close()
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(DATA+".tmp"),ProjectSettings.globalize_path(DATA)) == OK:
		_sent = bytes
		_heartbeat = now

func snapshot() -> Dictionary:
	var result := {}
	for slot in SLOTS:
		var style := get(slot) as Resource
		if not style: continue
		var fields := {}
		for info in style.get_property_list():
			if not (info.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and info.usage & PROPERTY_USAGE_STORAGE): continue
			var value: Variant = style.get(info.name)
			if info.name == "portrait_frame":
				value = value.resource_path if value else ""
			fields[String(info.name)] = value
		result[slot] = fields
	return result

func apply_snapshot(values: Dictionary) -> void:
	for slot in SLOTS:
		var style := get(slot) as Resource
		if not style or not values.get(slot) is Dictionary: continue
		var fields: Dictionary = values[slot]
		for info in style.get_property_list():
			if not (info.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and info.usage & PROPERTY_USAGE_STORAGE): continue
			var key := String(info.name)
			if not fields.has(key): continue
			var value: Variant = fields[key]
			if key == "portrait_frame":
				if value == "":
					style.portrait_frame = null
				elif value is String and value.begins_with("res://") and value.get_extension().to_lower() in ["png","webp","jpg","jpeg","svg","bmp","tga","dds","ktx","avif"]:
					style.portrait_frame = load(value) as Texture2D
			elif typeof(value) == info.type:
				style.set(key,value)
