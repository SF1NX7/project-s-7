@tool
extends Resource
## Поправки к общей громкости по файлу внутри текущего ресурса.
@export_storage var clip_gains_db: Dictionary = {}

func _banks() -> Dictionary:
	return {}

func _identity(bank: String, clip: AudioStream, index: int) -> String:
	var path := clip.resource_path
	if path.is_empty() or path.contains("::"):
		path = "slot_%d" % index
	return bank + "|" + path

func clip_db(bank: String, clip: AudioStream, base: float, index := 0) -> float:
	if clip == null: return base
	return clampf(base + float(clip_gains_db.get(_identity(bank,clip,index),0.0)), -80.0,12.0)

func _fields() -> Dictionary:
	var fields := {}
	var banks := _banks()
	for bank: String in banks:
		var sounds: Array = banks[bank]
		for i in sounds.size():
			var clip := sounds[i] as AudioStream
			if clip == null: continue
			var key := _identity(bank,clip,i)
			if fields.values().has(key): continue
			var label := clip.resource_path.get_file().get_basename().validate_node_name()
			if label.is_empty(): label = "clip"
			fields["gain_%s_%d_%s_db" % [bank,i,label]] = key
	return fields

func _get_property_list() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var fields := _fields()
	if not fields.is_empty():
		list.append({"name":"Clip Gain (dB)", "type":TYPE_NIL, "usage":PROPERTY_USAGE_GROUP, "hint_string":"gain_"})
	for key in fields:
		list.append({"name":key,"type":TYPE_FLOAT,"hint":PROPERTY_HINT_RANGE,"hint_string":"-60,12,0.5,suffix:dB","usage":PROPERTY_USAGE_EDITOR})
	return list

func _get(property: StringName) -> Variant:
	if not String(property).begins_with("gain_"): return null
	var key: Variant = _fields().get(String(property))
	return clip_gains_db.get(key,0.0) if key != null else null

func _set(property: StringName, value: Variant) -> bool:
	if not String(property).begins_with("gain_"): return false
	var key: Variant = _fields().get(String(property))
	if key == null: return false
	clip_gains_db = clip_gains_db.duplicate()
	if is_zero_approx(float(value)): clip_gains_db.erase(key)
	else: clip_gains_db[key] = clampf(float(value),-60.0,12.0)
	emit_changed()
	return true

func _property_can_revert(property: StringName) -> bool:
	return String(property).begins_with("gain_")

func _property_get_revert(_property: StringName) -> Variant:
	return 0.0
