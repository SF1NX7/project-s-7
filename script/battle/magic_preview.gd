extends Control
## Standalone F6 test scene. No combat or save-manager calls.
const Visual = preload("res://script/battle/magic_spell_visual.gd")
const Fight = preload("res://scene/battle/FightScene.tscn")

var _caster: Resource
var _target: Resource
var _spell: SpellData
var _paths: Dictionary = {}
var _catalog_indices: Dictionary = {}
var _catalog_popup: PopupMenu
var _pending_catalog: Resource
var _pending_path: String = ""
var _pending_role: String = ""
var _controls: Dictionary = {}
var _sliders: Dictionary = {}
var _view: SubViewport
var _fight: Node2D
var _hero: AnimatedSprite2D
var _enemy: AnimatedSprite2D
var _markers: Node2D
var _visual
var _status: Label
var _fields: VBoxContainer
var _dialog: FileDialog
var _selecting: String = ""
var _syncing: bool = false
var _playing: bool = false
var _drag: String = ""
var _show_points: bool = true
var _show_path: bool = true
var _loop: bool = false
var _mode := 0
var _result := 0
var _reverse := false
var _rate := 1.0
var _original_rate := 1.0
var _weapon := ItemData.new()
var _loadouts: Dictionary = {}
var _weapon_sound := true
var _bridge := preload("res://script/battle/FightPreviewBridge.gd").new()
var _magic_fields: Array[Node] = []
var _shot_fields: Array[Node] = []
var _reaction_busy := false


const RankFX = preload("res://script/battle/rank_effects.gd")
var _rank_choice := -1

var _rank_row := HBoxContainer.new()
var _rank_info := Label.new()
var _live_count := 0
var _last_packet := 0

func _rank_status() -> void:
	var messages := PackedStringArray()
	for card in [_caster,_target]:
		if not card is EnemyData: continue
		var r := RankFX.settings(card,_rank_choice)
		if r == null:
			messages.append("Без ранга" if _rank_choice == -2 or (_rank_choice == -1 and card.default_rank < 0) else "Use Rank Visuals выключен")
			continue
		var letter := RankFX.LETTERS[_rank_choice if _rank_choice >= 0 else card.default_rank]
		var active := PackedStringArray()
		for key in ["glow","ground_glow","aura","particles","outline","pulse","tint","palette_shift","selective_color"]:
			if int(r.get(key)) & 2: active.append(key.capitalize())
		messages.append("%s · Бой · %s" % [letter,", ".join(active) if active.size() else "эффекты выключены"])
	_rank_info.visible = not messages.is_empty()
	var connected := _last_packet > 0 and Time.get_ticks_msec()-_last_packet < 3500
	var status := "Инспектор · %d" % _live_count if connected else "Из файла · сохраните изменения"
	_rank_info.text = status+"\n"+"\n".join(messages)
	_rank_info.self_modulate = Color("#9de9b4") if connected else Color("#f3cc80")


func _rank_portraits() -> void:
	for child in _rank_row.get_children():
		child.free()
	for card in [_caster,_target]:
		if not card is EnemyData: continue
		var pic := TextureRect.new()
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.custom_minimum_size = Vector2(64,64)
		pic.texture = card.portrait
		_rank_row.add_child(pic)
		var caption := Label.new()
		caption.add_theme_font_size_override("font_size",12)
		caption.text = card.display_name
		caption.clip_text = true
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_rank_row.add_child(caption)
		RankFX.portrait(pic,caption,card,2,_rank_choice)
	_rank_row.visible = _rank_row.get_child_count()>0
	_rank_status()

func _preview_rank(index: int) -> void:
	_rank_choice = -1 if index == 0 else index-2 if index >= 2 else -2
	_rank_portraits()
	RankFX.attach(_hero,_caster,2,_rank_choice)
	RankFX.attach(_enemy,_target,2,_rank_choice)
	_rebuild_shadows()

func _ready() -> void:
	_start_live_ranks()
	get_window().title = "Battle Preview"
	var root := HBoxContainer.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(left)
	_view = SubViewport.new()
	_view.size = Vector2i(640, 360)
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	add_child(_view)
	# A TextureRect displays the viewport scaled to fit without changing combat coordinates.
	var preview := TextureRect.new()
	preview.texture = _view.get_texture()
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview.mouse_filter = Control.MOUSE_FILTER_STOP
	left.add_child(preview)
	preview.gui_input.connect(_preview_input.bind(preview))
	# Keep the playback action directly below the scene viewport.
	var play_button := Button.new()
	play_button.text = "▶  Воспроизвести"
	play_button.tooltip_text = "Повторное нажатие завершает цикл после текущей атаки"
	play_button.custom_minimum_size.y = 32.0
	play_button.add_theme_font_size_override("font_size", 11)
	play_button.pressed.connect(_play)
	left.add_child(play_button)
	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 10)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.text = "Выберите участников и режим атаки."
	left.add_child(_status)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.x = 260
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_fields = VBoxContainer.new()
	_fields.add_theme_constant_override("separation", 3)
	_fields.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_fields)
	_choice("Режим", ["Магия", "Ближний бой", "Стрельба"], func(i: int): _mode = i; _sync())
	_choice("Атакует", ["Слева", "Справа"], func(i: int): _reverse = i == 1; _activate_weapon(); _sync())
	_choice("Результат", ["Попадание", "Уклонение", "Критический удар", "Гибель", "Контратака", "Двойной удар"], func(i: int): _result = i)
	_choice("Скорость", ["0.25×", "0.5×", "1×", "2×"], func(i: int): _rate = [0.25, 0.5, 1.0, 2.0][i], 2)
	for key: String in ["Caster", "Target", "Spell", "Weapon"]:
		var b := MenuButton.new()
		b.text = "▾  " + _role_label(key)
		b.flat = false
		b.clip_text = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 11)
		_fields.add_child(b)
		b.about_to_popup.connect(_fill_menu.bind(key))
		b.get_popup().index_pressed.connect(_choose_card.bind(key))
		_controls[key] = b
	_choice("Ранг врагов", ["Из карточки","Без ранга","E","D","C","B","A","S"], _preview_rank)
	_fields.add_child(_rank_row)
	_rank_info.add_theme_font_size_override("font_size",11)
	_rank_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rank_info.hide()
	_fields.add_child(_rank_info)
	_button("Тени персонажей", _toggle_shadows)
	_shadow_box = VBoxContainer.new()
	_shadow_box.hide()
	_fields.add_child(_shadow_box)
	var first := _fields.get_child_count()
	_button("Сохранить в оружие", _save_weapon)
	_texture_button("Стрела PNG", "projectile_texture")
	_button("Тестовая стрела", _clear_texture)
	_number("Кадр выпуска", "release_frame", 0, 63, 1)
	_number("Полёт, с", "flight_duration", 0.05, 3.0, 0.01)
	_number("Дуга", "shot_arc", 0, 250, 1)
	_number("Масштаб", "shot_scale", 0.1, 5, 0.1)
	_number("Вылет X", "sx", -500, 500, 1)
	_number("Вылет Y", "sy", -500, 500, 1)
	_number("Цель X", "tx", -500, 500, 1)
	_number("Цель Y", "ty", -500, 500, 1)
	_shot_fields = _fields.get_children().slice(first)
	_toggle("Звуки оружия", true, func(v: bool): _weapon_sound = v)
	_toggle("Повторять", false, func(v: bool): _loop = v)
	_controls["repeat"] = _fields.get_child(-1)
	_toggle("Показать точки", true, _toggle_points)
	_toggle("Показать траекторию", true, _toggle_path)
	first = _fields.get_child_count()
	_button("Save Settings (.tres)", _save)
	_button("Transfer shared points to spell", _migrate_shared_points)
	_section("Spell identity and battle values")
	_text_input("ID", "id")
	_text_input("Title", "title")
	_text_input("Description", "description")
	_texture_button("Icon", "icon")
	_dropdown("Element", "element", ["None", "Fire", "Ice", "Lightning", "Earth", "Wind", "Water", "Light", "Dark"])
	_dropdown("Effect Type", "effect_type", ["Damage", "Heal", "Buff", "Debuff", "Revive", "Utility"])
	_number("MP Cost", "mp_cost", 0, 999, 1)
	_number("Damage Min", "damage_min", 0, 9999, 1)
	_number("Damage Max", "damage_max", 0, 9999, 1)
	_number("Heal Min", "heal_min", 0, 9999, 1)
	_number("Heal Max", "heal_max", 0, 9999, 1)
	_number("Accuracy", "accuracy", 0, 100, 1)
	_number("Range Tiles", "range_tiles", 0, 50, 1)
	_number("Area Radius", "area_radius", 0, 30, 1)
	_section("Projectile / trajectory")
	_dropdown("Visual Mode", "visual_mode", ["Projectile", "Target Effect", "Falling", "Full Screen"])
	_texture_button("Projectile Sheet", "projectile_sheet")
	_number("Projectile Frames", "projectile_frames", 1, 64, 1)
	_number("Projectile FPS", "projectile_fps", 1, 60, 0.5)
	_number("Projectile Speed", "projectile_speed", 20, 1500, 10)
	_number("Projectile Scale", "projectile_scale", 0.1, 8, 0.1)
	_number("Projectile Rotation (deg)", "projectile_rotation_degrees", -360, 360, 1)
	_spell_toggle("Rotate Along Path", "rotate_along_path")
	_number("Spell Cast Offset X", "scx", -500, 500, 1)
	_number("Spell Cast Offset Y", "scy", -500, 500, 1)
	_number("Spell Impact Offset X", "six", -500, 500, 1)
	_number("Spell Impact Offset Y", "siy", -500, 500, 1)
	_number("Arc Height", "arc_height", 0, 150, 1)
	_number("Wave Amplitude", "wave_amplitude", 0, 150, 1)
	_number("Wave Count", "wave_count", 0, 8, 0.5)
	_section("Impact / transitions")
	_texture_button("Impact Sheet", "impact_sheet")
	_number("Impact Frames", "impact_frames", 1, 64, 1)
	_number("Impact FPS", "impact_fps", 1, 60, 0.5)
	_number("Impact Scale", "impact_scale", 0.1, 8, 0.1)
	_number("Screen Darkness", "screen_darkness", 0, 0.9, 0.05)
	_number("Darken Duration", "darken_duration", 0.05, 2, 0.05)
	_number("Target Slide Duration", "target_slide_duration", 0.05, 2, 0.05)
	_section("Lingering Effects / persistent ground fire")
	_spell_toggle("Has Lingering Effect", "has_lingering_effect")
	_texture_button("Lingering Sheet", "lingering_sheet")
	_number("Lingering Frames", "lingering_frames", 1, 64, 1)
	_number("Lingering FPS", "lingering_fps", 1, 60, 0.5)
	_number("Lingering Offset X", "lingering_x", -500, 500, 1)
	_number("Lingering Offset Y", "lingering_y", -500, 500, 1)
	_number("Lingering Scale", "lingering_scale", 0.1, 8, 0.1)
	_number("Lingering Start Delay", "lingering_start_delay", 0, 2, 0.05)
	_spell_toggle("Play Main Effect Once", "play_main_effect_once")
	_spell_toggle("Keep Between Targets", "keep_effect_between_targets")
	_number("Мин. след, с", "preview_hold", 0.0, 10, 0.1)
	_magic_fields = _fields.get_children().slice(first)
	_magic_fields.append(_controls["Spell"])
	_dialog = FileDialog.new()
	_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_dialog.access = FileDialog.ACCESS_RESOURCES
	_dialog.filters = PackedStringArray(["*.tres ; Godot resource"])
	add_child(_dialog)
	_dialog.file_selected.connect(_selected)
	_catalog_popup = PopupMenu.new()
	add_child(_catalog_popup)
	_catalog_popup.id_pressed.connect(_catalog_chosen)
	_fight = Fight.instantiate() as Node2D
	_fight.set_script(null)
	var swing := _fight.get_node_or_null("FightSwingAudio")
	if swing != null: swing.free()
	_fight.get_node("HeroAnchor/HeroVisual/Weapon").hide()
	var hud := _fight.get_node_or_null("HUD")
	if hud != null:
		_fight.remove_child(hud)
		hud.free()
	_view.add_child(_fight)
	_hero = _fight.get_node("HeroAnchor/HeroVisual/Body") as AnimatedSprite2D
	_enemy = _fight.get_node("EnemyAnchor/EnemyVisual/Body") as AnimatedSprite2D
	_idle(_hero)
	_idle(_enemy)
	ShadowFx.attach(_hero, HeroData.new())
	ShadowFx.attach(_enemy, EnemyData.new())
	_markers = Node2D.new()
	_markers.z_index = 101
	_fight.add_child(_markers)
	_markers.draw.connect(_draw_markers)
	_spell = SpellData.new()
	_activate_weapon()
	_sync()

func _button(label_text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = label_text
	button.add_theme_font_size_override("font_size", 10)
	button.pressed.connect(action)
	_fields.add_child(button)
	return button

func _section(title_text: String) -> void:
	var heading := Label.new()
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.text = title_text
	heading.add_theme_font_size_override("font_size", 11)
	heading.add_theme_color_override("font_color", Color(0.85, 0.79, 0.49))
	_fields.add_child(heading)
	var separator := HSeparator.new()
	_fields.add_child(separator)

func _spell_toggle(label_text: String, key: String) -> void:
	var toggle := CheckButton.new()
	toggle.text = label_text
	toggle.add_theme_font_size_override("font_size", 10)
	toggle.toggled.connect(_bool_changed.bind(key))
	_fields.add_child(toggle)
	_controls[key] = toggle

func _bool_changed(value: bool, key: String) -> void:
	if _syncing or _playing: return
	_spell.set(key, value)
	_markers.queue_redraw()

func _dropdown(label_text: String, key: String, values: Array[String]) -> void:
	var row := HBoxContainer.new()
	_fields.add_child(row)
	var label := Label.new()
	label.text = label_text
	label.custom_minimum_size.x = 92
	label.clip_text = true
	label.add_theme_font_size_override("font_size", 10)
	row.add_child(label)
	var option := OptionButton.new()
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	option.add_theme_font_size_override("font_size", 10)
	for value in values:
		option.add_item(value)
	option.item_selected.connect(_dropdown_changed.bind(key))
	row.add_child(option)
	_controls[key] = option

func _dropdown_changed(index: int, key: String) -> void:
	if _syncing or _playing: return
	_spell.set(key, index)
	_markers.queue_redraw()

func _texture_button(label_text: String, key: String) -> void:
	var row := HBoxContainer.new()
	_fields.add_child(row)
	var label := Label.new()
	label.text = label_text
	label.custom_minimum_size.x = 92
	label.clip_text = true
	label.add_theme_font_size_override("font_size", 10)
	row.add_child(label)
	var button := Button.new()
	button.clip_text = true
	button.text = "Select PNG"
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 10)
	button.pressed.connect(_pick_texture.bind(key))
	row.add_child(button)
	_controls[key] = button

func _pick_texture(key: String) -> void:
	if _playing: return
	_selecting = "Texture:" + key
	_dialog.filters = PackedStringArray(["*.png, *.webp, *.jpg ; Image"])
	_dialog.current_dir = "res://"
	_dialog.popup_centered_ratio(0.9)

func _text_input(label_text: String, key: String) -> void:
	var row := HBoxContainer.new()
	_fields.add_child(row)
	var label := Label.new()
	label.text = label_text
	label.custom_minimum_size.x = 92
	label.clip_text = true
	label.add_theme_font_size_override("font_size", 10)
	row.add_child(label)
	var edit := LineEdit.new()
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.add_theme_font_size_override("font_size", 10)
	edit.text_changed.connect(_text_changed.bind(key))
	row.add_child(edit)
	_controls[key] = edit

func _text_changed(value: String, key: String) -> void:
	if _syncing or _playing: return
	_spell.set(key, value)

func _toggle(label_text: String, initial: bool, action: Callable) -> void:
	var check := CheckButton.new()
	check.text = label_text
	check.add_theme_font_size_override("font_size", 10)
	check.button_pressed = initial
	check.toggled.connect(action)
	_fields.add_child(check)

func _number(label_text: String, key: String, low: float, high: float, step_size: float) -> void:
	# Compact single-row control: short label, draggable slider, exact value.
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	_fields.add_child(row)
	var label := Label.new()
	label.text = _short_label(label_text)
	label.tooltip_text = label_text
	label.custom_minimum_size.x = 92
	label.clip_text = true
	label.add_theme_font_size_override("font_size", 10)
	row.add_child(label)
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = step_size
	slider.custom_minimum_size.x = 52
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.tooltip_text = label_text
	row.add_child(slider)
	var spin := SpinBox.new()
	spin.min_value = low
	spin.max_value = high
	spin.step = step_size
	spin.custom_minimum_size.x = 66
	spin.get_line_edit().add_theme_font_size_override("font_size", 10)
	spin.size_flags_horizontal = Control.SIZE_SHRINK_END
	spin.add_theme_font_size_override("font_size", 10)
	spin.tooltip_text = label_text
	row.add_child(spin)
	_controls[key] = spin
	_sliders[key] = slider
	slider.value_changed.connect(_slider_changed.bind(key))
	spin.value_changed.connect(_changed.bind(key))

func _short_label(label_text: String) -> String:
	match label_text:
		"Cast Point X": return "Cast X"
		"Cast Point Y": return "Cast Y"
		"Impact Point X": return "Hit X"
		"Impact Point Y": return "Hit Y"
		"Spell Cast Offset X": return "Cast Offset X"
		"Spell Cast Offset Y": return "Cast Offset Y"
		"Spell Impact Offset X": return "Hit Offset X"
		"Spell Impact Offset Y": return "Hit Offset Y"
		"Arc Height": return "Arc"
		"Wave Amplitude": return "Wave Size"
		"Wave Count": return "Waves"
		"Projectile Speed": return "Speed"
		"Projectile Scale": return "Size"
		"Projectile Rotation (deg)": return "Rotation °"
		"Impact Scale": return "Impact Size"
		"Lingering Offset X": return "Fire Offset X"
		"Lingering Offset Y": return "Fire Offset Y"
		"Lingering Scale": return "Fire Size"
		"Screen Darkness": return "Darkness"
	return label_text

func _slider_changed(value: float, key: String) -> void:
	if _syncing or _playing:
		return
	var spin: SpinBox = _controls[key]
	spin.value = value

func _rotation_toggle() -> void:
	var toggle := CheckButton.new()
	toggle.text = "Rotate Along Path"
	toggle.add_theme_font_size_override("font_size", 10)
	toggle.toggled.connect(_rotation_mode_changed)
	_fields.add_child(toggle)
	_controls["rotate_along_path"] = toggle

func _rotation_mode_changed(enabled: bool) -> void:
	if _syncing or _playing:
		return
	_spell.rotate_along_path = enabled
	_markers.queue_redraw()

func _pick(key: String) -> void:
	if _playing:
		return
	_selecting = key
	_dialog.filters = PackedStringArray(["*.tres ; Godot resource"])
	_dialog.current_dir = "res://data"
	_dialog.popup_centered_ratio(0.9)

func _selected(path: String) -> void:
	if _selecting.begins_with("Texture:"):
		var key: String = _selecting.trim_prefix("Texture:")
		var tex: Texture2D = ResourceLoader.load(path, "Texture2D", ResourceLoader.CACHE_MODE_IGNORE) as Texture2D
		if tex == null:
			_status.text = "Not a valid imported image: " + path
			return
		if key == "projectile_texture":
			_weapon.projectile_texture = tex
		else:
			_spell.set(key, tex)
		_status.text = "Текстура выбрана. Сохраните настройки."
		_sync()
		return
	var data: Resource = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	if _selecting == "Weapon":
		if not _allowed(data as ItemData):
			_status.text = "Этому герою оружие недоступно."
			return
		_set_weapon(data, path)
		return
	if _selecting == "Spell":
		if not data is SpellData:
			_status.text = "Select a SpellData resource."
			return
		_spell = data as SpellData
		_paths["Spell"] = path
		var spell_button: Button = _controls["Spell"]
		spell_button.text = "▾  Магия · " + str(_spell.title) + " (" + path.get_file().get_basename() + ")"
		_status.text = "Spell selected. Save explicitly."
		_sync()
		return
	if data is EnemyCatalog:
		var entries: Array = data.get("enemies")
		_pending_catalog = data
		_pending_path = path
		_pending_role = _selecting
		_catalog_popup.clear()
		for i in range(entries.size()):
			var entry: EnemyData = entries[i] as EnemyData
			if entry != null:
				_catalog_popup.add_item(entry.display_name.strip_edges() if not entry.display_name.strip_edges().is_empty() else String(entry.enemy_id), i)
		if _catalog_popup.item_count == 0:
			_status.text = "Enemy catalog is empty."
			return
		if _catalog_popup.item_count == 1:
			_catalog_chosen(_catalog_popup.get_item_id(0))
		else:
			_catalog_popup.popup_centered(Vector2i(260, 0))
		return
	_accept_character(data, path, _selecting, -1)

func _catalog_chosen(index: int) -> void:
	if _pending_catalog == null:
		return
	var entries: Array = _pending_catalog.get("enemies")
	if index < 0 or index >= entries.size():
		return
	var card: Resource = entries[index] as Resource
	if card == null:
		return
	var card_path: String = card.resource_path
	# External cards can be saved directly; embedded cards must be saved via their catalog.
	if card_path.begins_with("res://") and not card_path.contains("::") and card_path != _pending_path:
		_accept_character(card, card_path, _pending_role, -1)
	else:
		_accept_character(card, _pending_path, _pending_role, index)

func _accept_character(data: Resource, path: String, role: String, catalog_index: int) -> void:
	if not (data is HeroData or data is EnemyData):
		_status.text = "Select a HeroData, EnemyData or EnemyCatalog resource."
		return
	var frames: SpriteFrames = data.get("battle_sprite_frames") as SpriteFrames
	if frames == null or not frames.has_animation(&"idle") or frames.get_frame_count(&"idle") == 0:
		_status.text = "This card needs Battle Sprite Frames with idle."
		return
	var sprite: AnimatedSprite2D = _hero if role == "Caster" else _enemy
	_loadouts.erase(sprite)
	_overlay(sprite, null)
	sprite.sprite_frames = frames
	_idle(sprite)
	if role == "Caster":
		_caster = data
	else:
		_target = data
	_paths[role] = path
	_rank_portraits()
	_activate_weapon()
	_catalog_indices[role] = catalog_index
	ShadowFx.attach(sprite, data)
	RankFX.attach(sprite,data,2,_rank_choice)
	_shadow_side = role
	_rebuild_shadows()
	var button: Button = _controls[role]
	var display: String = String(data.get("display_name")) if data is EnemyData else String(data.get("hero_name"))
	button.text = "▾  " + _role_label(role) + " · " + display.strip_edges()
	_status.text = "Перетащите маркеры для настройки траектории."
	_sync()

func _idle(sprite: AnimatedSprite2D) -> void:
	if sprite.sprite_frames != null and sprite.sprite_frames.has_animation(&"idle"):
		sprite.play(&"idle")

func _extra(card: Resource, field: String) -> Vector2:
	if card == null:
		return Vector2.ZERO
	var point: Variant = card.get(field)
	return point if point is Vector2 else Vector2.ZERO

func _sync() -> void:
	_syncing = true
	for field in _magic_fields:
		field.visible = _mode == 0
	for field in _shot_fields:
		field.visible = _mode == 2
	for role in ["Caster","Target","Spell","Weapon"]:
		_controls[role].disabled = _playing
	_controls["Weapon"].visible = (_target if _reverse else _caster) is HeroData
	_controls["projectile_texture"].text = _weapon.projectile_texture.resource_path.get_file() if _weapon.projectile_texture else "Тестовая"
	_markers.visible = not _playing and _mode != 1
	_drag = "" if _playing else _drag
	for key: String in _sliders:
		var spin: SpinBox = _controls[key]
		match key:
			"release_frame", "flight_duration": spin.value = _weapon.get(key)
			"shot_arc": spin.value = _weapon.arc_height
			"shot_scale": spin.value = _weapon.projectile_scale
			"sx": spin.value = _weapon.spawn_offset.x
			"sy": spin.value = _weapon.spawn_offset.y
			"tx": spin.value = _weapon.target_offset.x
			"ty": spin.value = _weapon.target_offset.y
			"scx": spin.value = _spell.cast_offset.x
			"scy": spin.value = _spell.cast_offset.y
			"six": spin.value = _spell.impact_offset.x
			"siy": spin.value = _spell.impact_offset.y
			"lingering_x": spin.value = _spell.lingering_offset.x
			"lingering_y": spin.value = _spell.lingering_offset.y
			"preview_hold": spin.value = _spell.lingering_min_hold
			_: spin.value = float(_spell.get(key))
		var enabled: bool = not _playing
		spin.editable = enabled
		var slider: HSlider = _sliders[key]
		slider.set_value_no_signal(spin.value)
		slider.editable = enabled
	for key: String in ["rotate_along_path", "has_lingering_effect", "play_main_effect_once", "keep_effect_between_targets"]:
		var toggle: CheckButton = _controls[key]
		toggle.set_pressed_no_signal(bool(_spell.get(key)))
		toggle.disabled = _playing
	for key: String in ["visual_mode", "element", "effect_type"]:
		var mode: OptionButton = _controls[key]
		mode.select(int(_spell.get(key)))
		mode.disabled = _playing
	for key: String in ["icon", "projectile_sheet", "impact_sheet", "lingering_sheet"]:
		var button: Button = _controls[key]
		var tex: Texture2D = _spell.get(key) as Texture2D
		button.text = tex.resource_path.get_file() if tex != null else "Select PNG"
		button.disabled = _playing
	for key: String in ["id", "title", "description"]:
		var edit: LineEdit = _controls[key]
		edit.text = str(_spell.get(key))
		edit.editable = not _playing
	_syncing = false
	_markers.queue_redraw()

func _changed(value: float, key: String) -> void:
	if _syncing or _playing:
		return
	var slider: HSlider = _sliders[key]
	slider.set_value_no_signal(value)
	if key in ["release_frame", "flight_duration"]:
		_weapon.set(key, value)
	elif key == "shot_arc": _weapon.arc_height = value
	elif key == "shot_scale": _weapon.projectile_scale = value
	elif key == "sx": _weapon.spawn_offset.x = value
	elif key == "sy": _weapon.spawn_offset.y = value
	elif key == "tx": _weapon.target_offset.x = value
	elif key == "ty": _weapon.target_offset.y = value
	elif key == "scx":
		_spell.cast_offset.x = value
	elif key == "scy":
		_spell.cast_offset.y = value
	elif key == "six":
		_spell.impact_offset.x = value
	elif key == "siy":
		_spell.impact_offset.y = value
	elif key == "lingering_x":
		_spell.lingering_offset.x = value
	elif key == "lingering_y":
		_spell.lingering_offset.y = value
	elif key == "preview_hold":
		_spell.lingering_min_hold = value
	else:
		_spell.set(key, value)
	_markers.queue_redraw()

func _start() -> Vector2:
	var actor := _enemy if _reverse else _hero
	var v: Vector2 = _weapon.spawn_offset if _mode == 2 else _spell.cast_offset + _extra(_target if _reverse else _caster, "magic_cast_point")
	return actor.to_global(actor.offset + _mirror(v))

func _mirror(v: Vector2) -> Vector2:
	return Vector2(-v.x, v.y) if _reverse else v

func _end() -> Vector2:
	var actor := _hero if _reverse else _enemy
	var v: Vector2 = _weapon.target_offset if _mode == 2 else _spell.impact_offset + _extra(_caster if _reverse else _target, "magic_impact_point")
	return actor.to_global(actor.offset + _mirror(v))

func _draw_markers() -> void:
	if _spell == null:
		return
	var a := _markers.to_local(_start())
	var b := _markers.to_local(_end())
	if _show_path and (_mode == 2 or _spell.visual_mode in [0, 2]):
		if _mode == 0 and _spell.visual_mode == 2:
			a = Vector2(b.x, -80)
		var points := PackedVector2Array()
		# Same formula as the running effect.
		for i in range(65):
			var t := float(i) / 64.0
			points.append(_arc(a,b,t) if _mode == 2 else Visual._point(a, b, t, _spell))
		_markers.draw_polyline(points, Color(1, 0.78, 0.25), 1.5, true)
	if _show_points:
		_cross(_markers.to_local(_start()), Color(0.2, 1, 0.5))
		_cross(b, Color(1, 0.3, 0.3))

func _cross(pt: Vector2, color: Color) -> void:
	_markers.draw_arc(pt, 9, 0, TAU, 24, color, 2, true)
	_markers.draw_line(pt - Vector2(12, 0), pt + Vector2(12, 0), color, 1.5)
	_markers.draw_line(pt - Vector2(0, 12), pt + Vector2(0, 12), color, 1.5)

func _preview_input(event: InputEvent, preview: TextureRect) -> void:
	if _playing or _mode == 1 or not _show_points:
		return
	if not (event is InputEventMouseButton or event is InputEventMouseMotion):
		return
	var factor: float = minf(preview.size.x / 640.0, preview.size.y / 360.0)
	if factor <= 0: return
	var origin: Vector2 = (preview.size - Vector2(640, 360) * factor) * 0.5
	var mouse := event as InputEventMouse
	var pt: Vector2 = (mouse.position - origin) / factor
	if event is InputEventMouseButton:
		var click := event as InputEventMouseButton
		if click.button_index != MOUSE_BUTTON_LEFT: return
		if not click.pressed:
			_drag = ""
			return
		if pt.distance_to(_start()) < 18.0: _drag = "cast"
		elif pt.distance_to(_end()) < 18.0: _drag = "hit"
	if event is InputEventMouseMotion and (mouse.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0:
		_drag = ""
	if _drag == "cast":
		var actor := _enemy if _reverse else _hero
		var v := _mirror(actor.to_local(pt) - actor.offset)
		if _mode == 2: _weapon.spawn_offset = v
		else: _spell.cast_offset = v - _extra(_target if _reverse else _caster, "magic_cast_point")
	elif _drag == "hit":
		var actor := _hero if _reverse else _enemy
		var v := _mirror(actor.to_local(pt) - actor.offset)
		if _mode == 2: _weapon.target_offset = v
		else: _spell.impact_offset = v - _extra(_caster if _reverse else _target, "magic_impact_point")
	else:
		return
	_sync()

func _migrate_shared_points() -> void:
	# Legacy previews edited the character cards instead of the selected spell.
	# Explicit one-time migration keeps the *current* on-screen trajectory
	# by transferring the character attachment positions into spell offsets.
	if _playing or _spell == null or not _paths.has("Spell"):
		_status.text = "Select a spell first."
		return
	if _reverse:
		_status.text = "Для переноса общих точек выберите атаку слева."
		return
	if _caster == null or _target == null:
		_status.text = "Select both caster and target before migrating."
		return
	var cast_shared: Vector2 = _extra(_caster, "magic_cast_point")
	var hit_shared: Vector2 = _extra(_target, "magic_impact_point")
	if cast_shared.is_zero_approx() and hit_shared.is_zero_approx():
		_status.text = "Character shared points are already zero. Nothing to transfer."
		return
	_spell.cast_offset += cast_shared
	_spell.impact_offset += hit_shared
	if _caster.get("magic_cast_point") is Vector2:
		_caster.set("magic_cast_point", Vector2.ZERO)
	if _target.get("magic_impact_point") is Vector2:
		_target.set("magic_impact_point", Vector2.ZERO)
	_sync()
	_status.text = "Transferred shared points into this spell. Save Settings now. Other spells will use their own offsets."

func _save() -> void:
	if _playing: return
	var errors := PackedStringArray()
	var loaded: Dictionary = {}
	for role: String in ["Caster", "Target", "Spell"]:
		if not _paths.has(role):
			continue
		if role == "Caster" and not (_caster.get("magic_cast_point") is Vector2):
			continue
		if role == "Target" and not (_target.get("magic_impact_point") is Vector2):
			continue
		var path: String = _paths[role]
		if not loaded.has(path):
			loaded[path] = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
		var root: Resource = loaded[path] as Resource
		if root == null:
			errors.append(path)
			continue
		var card: Resource = root
		var index: int = int(_catalog_indices.get(role, -1))
		if index >= 0:
			if not root is EnemyCatalog:
				errors.append(path)
				continue
			var entries: Array = root.get("enemies")
			if index >= entries.size():
				errors.append(path)
				continue
			card = entries[index] as Resource
			var expected: Resource = _caster if role == "Caster" else _target
			if not card is EnemyData or card.get("enemy_id") != expected.get("enemy_id"):
				errors.append(path + " (catalog changed)")
				continue
		match role:
			"Caster":
				card.set("magic_cast_point", _caster.get("magic_cast_point"))
			"Target":
				card.set("magic_impact_point", _target.get("magic_impact_point"))
			"Spell":
				for key: String in ["id", "title", "description", "icon", "element", "effect_type", "mp_cost", "damage_min", "damage_max", "heal_min", "heal_max", "accuracy", "range_tiles", "area_radius", "visual_mode", "projectile_sheet", "projectile_frames", "projectile_fps", "projectile_speed", "projectile_scale", "projectile_rotation_degrees", "rotate_along_path", "cast_offset", "impact_offset", "arc_height", "wave_amplitude", "wave_count", "impact_sheet", "impact_frames", "impact_fps", "impact_scale", "screen_darkness", "darken_duration", "target_slide_duration", "has_lingering_effect", "lingering_sheet", "lingering_frames", "lingering_fps", "lingering_offset", "lingering_scale", "lingering_start_delay", "lingering_min_hold", "play_main_effect_once", "keep_effect_between_targets"]:
					card.set(key, _spell.get(key))
	for path: String in loaded:
		var root: Resource = loaded[path] as Resource
		if root == null or ResourceSaver.save(root, path) != OK:
			errors.append(path)
	_status.text = "Saved selected .tres files." if errors.is_empty() else "Save failed: " + ", ".join(errors)

func _toggle_points(value: bool) -> void:
	_show_points = value
	_markers.queue_redraw()

func _toggle_path(value: bool) -> void:
	_show_path = value
	_markers.queue_redraw()

func _role_label(role: String) -> String:
	return {"Caster": "Слева", "Target": "Справа", "Spell": "Магия", "Weapon": "Оружие"}[role]

func _collect_cards(folder: String, groups: Dictionary) -> void:
	for file in DirAccess.get_files_at(folder):
		if file.get_extension() != "tres":
			continue
		var path := folder.path_join(file)
		var stream := FileAccess.open(path, FileAccess.READ)
		if stream == null:
			continue
		var header := stream.get_line()
		stream.close()
		for kind: String in groups:
			if header.contains('script_class="' + kind + '"'):
				groups[kind].append(path)
				break
	for sub in DirAccess.get_directories_at(folder):
		if not sub.begins_with("."):
			_collect_cards(folder.path_join(sub), groups)

func _fill_menu(role: String) -> void:
	var menu: PopupMenu = _controls[role].get_popup()
	menu.clear()
	menu.add_theme_font_size_override("font_size", 11)
	var groups := {"SpellData": []} if role == "Spell" else {"HeroData": [], "EnemyData": [], "EnemyCatalog": []}
	if role == "Weapon": groups = {"ItemData":[]}
	var names := {"ItemData":"Оружие", "HeroData": "Герои", "EnemyData": "Враги", "EnemyCatalog": "Каталоги врагов", "SpellData": "Заклинания"}
	for folder in ["res://data", "res://scene"]:
		_collect_cards(folder, groups)
	for kind: String in groups:
		var paths: Array = groups[kind]
		paths.sort()
		if paths.is_empty():
			continue
		menu.add_separator(names[kind])
		for path: String in paths:
			if role == "Weapon":
				var item := load(path) as ItemData
				if not _allowed(item): continue
			var title := path.get_file().get_basename()
			var stream := FileAccess.open(path, FileAccess.READ)
			var field: String = {"HeroData":"hero_name", "EnemyData":"display_name", "SpellData":"title","ItemData":"title"}.get(kind, "")
			if stream != null and field != "":
				var in_resource := false
				while not stream.eof_reached():
					var line := stream.get_line()
					if line == "[resource]":
						in_resource = true
					elif in_resource and line.begins_with(field + " = "):
						var display := line.split(" = ", true, 1)[1].strip_edges().trim_prefix("&").trim_prefix('"').trim_suffix('"')
						if display != "":
							title = display + " · " + title
						break
			menu.add_item(title)
			menu.set_item_metadata(menu.item_count - 1, path)
			menu.set_item_tooltip(menu.item_count - 1, path)
	menu.add_separator()
	if role == "Weapon":
		menu.add_item("Без оружия")
	menu.add_item("Открыть файл…")
	menu.reset_size()

func _choose_card(index: int, role: String) -> void:
	if _playing:
		return
	var menu: PopupMenu = _controls[role].get_popup()
	if index == menu.item_count - 1:
		_pick(role)
		return
	if role == "Weapon" and index == menu.item_count - 2:
		_set_weapon(null, "")
		return
	_selecting = role
	_selected(menu.get_item_metadata(index))

func _choice(caption: String, options: Array, action: Callable, initial := 0) -> void:
	var row := HBoxContainer.new()
	_fields.add_child(row)
	var label := Label.new()
	label.text = caption
	label.custom_minimum_size.x = 90
	label.add_theme_font_size_override("font_size", 10)
	row.add_child(label)
	var choice := OptionButton.new()
	choice.fit_to_longest_item = false
	choice.clip_text = true
	choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choice.add_theme_font_size_override("font_size", 10)
	for option in options: choice.add_item(option)
	choice.select(initial)
	row.add_child(choice)
	choice.item_selected.connect(func(i: int):
		if _playing:
			choice.select(int(choice.get_meta("last", initial)))
			return
		choice.set_meta("last", i)
		action.call(i)
	)

func _clear_texture() -> void:
	if _playing: return
	_weapon.projectile_texture = null
	_sync()

func _save_weapon() -> void:
	if _playing: return
	if not _paths.has("Weapon"):
		_status.text = "Сначала выберите оружие."
		return
	var path: String = _paths["Weapon"]
	var fresh := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as ItemData
	if fresh == null or fresh.id != _weapon.id or fresh.item_class != ItemData.ItemClass.WPN:
		_status.text = "Карточка изменилась. Выберите оружие заново."
		return
	for key in ["release_frame","flight_duration","spawn_offset","target_offset","arc_height","projectile_texture","projectile_scale"]:
		fresh.set(key, _weapon.get(key))
	_status.text = "Сохранено · " + path.get_file() if ResourceSaver.save(fresh, path) == OK else "Ошибка записи оружия."

func _arc(a: Vector2, b: Vector2, t: float) -> Vector2:
	return _bridge.arrow_point(a,b,t,_weapon.arc_height)

func _shot(actor: AnimatedSprite2D, victim: AnimatedSprite2D) -> void:
	await _bridge._fire_weapon(_fight,null,actor,victim,_weapon,_result == 1,get_tree(),_reverse,_sound.bind(actor,"swing"),_react.bind(victim))
	if _result != 1:
		_sound(actor,"impact")
		_react(victim)
	if actor.has_meta("s7_shot_timer"):
		var timer := actor.get_meta("s7_shot_timer") as SceneTreeTimer
		if timer and timer.time_left > 0: await timer.timeout
	_idle(actor)

func _react(victim: AnimatedSprite2D) -> void:
	_reaction_busy = true
	if _result == 1:
		await _bridge._play_dodge(victim,get_tree())
	else:
		if _result == 2:
			var flash := ColorRect.new()
			flash.size = Vector2(640,360)
			flash.z_index = 110
			flash.color = Color(1,0.08,0.02,0.48)
			_fight.add_child(flash)
			var tween := flash.create_tween()
			tween.tween_property(flash,"modulate:a",0.0,0.22)
			tween.tween_callback(flash.queue_free)
		await _bridge._play_hit(victim,get_tree())
		if _result == 3:
			var fade := victim.create_tween()
			fade.tween_property(victim,"modulate:a",0.0,0.4)
			await fade.finished
			await get_tree().create_timer(0.35).timeout
	_reaction_busy = false

func _strike(actor: AnimatedSprite2D, victim: AnimatedSprite2D, mode: int) -> void:
	if mode == 0:
		_visual = Visual.new()
		_visual.setup(_fight)
		await _visual.darken(_spell.screen_darkness, _spell.darken_duration)
		if _spell.audio_cast != null: _spell.audio_cast.play_one_shot(get_tree().root)
		await _bridge._magic_cast_to_release(actor,null,get_tree())
		if _spell.effect_type == SpellData.EffectType.DAMAGE:
			_visual.contact.connect(_react.bind(victim), CONNECT_ONE_SHOT)
		var hit := _end()
		var missed := _result == 1 and _spell.effect_type == SpellData.EffectType.DAMAGE
		if missed: hit += _mirror(Vector2(110,-24))
		await _visual.play_spell(_spell,_start(),hit,not missed)
		if _spell.has_lingering_effect and not missed:
			await _visual.start_lingering(_spell,hit)
			if _spell.lingering_min_hold > 0:
				await get_tree().create_timer(_spell.lingering_min_hold).timeout
			while _reaction_busy: await get_tree().process_frame
			_visual.stop_lingering()
		await _visual.darken(0.0,_spell.darken_duration)
		_visual.queue_free()
	elif mode == 1:
		_sound(actor, "swing")
		await _bridge._play_attack(actor,get_tree())
		if _result != 1: _sound(actor, "impact")
		await _react(victim)
	else:
		await _shot(actor,victim)
	while _reaction_busy: await get_tree().process_frame

func _play() -> void:
	if _playing:
		_loop = false
		_controls["repeat"].set_pressed_no_signal(false)
		_status.text = "Цикл завершится после атаки."
		return
	if _mode == 0 and not _paths.has("Spell"):
		_status.text = "Выберите заклинание."
		return
	var actor := _enemy if _reverse else _hero
	var victim := _hero if _reverse else _enemy
	var original := victim.modulate
	_playing = true
	_activate_weapon()
	_original_rate = Engine.time_scale
	Engine.time_scale = _original_rate * _rate
	_sync()
	_status.text = "Повторное нажатие завершит цикл."
	while true:
		await _strike(actor,victim,_mode)
		if _result >= 4 and (_mode != 0 or _spell.effect_type == SpellData.EffectType.DAMAGE):
			await get_tree().create_timer(0.23).timeout
			if _result == 4: await _strike(victim,actor,1)
			else: await _strike(actor,victim,_mode)
		victim.modulate = original
		_idle(actor)
		_idle(victim)
		if not _loop: break
		await get_tree().create_timer(0.35).timeout
		if not _loop: break
	Engine.time_scale = _original_rate
	_playing = false
	_sync()
	_status.text = "Просмотр завершён."

func _exit_tree() -> void:
	_stop_live_ranks()
	if _playing: Engine.time_scale = _original_rate
	_bridge.free()

func _allowed(item: ItemData) -> bool:
	var hero := (_target if _reverse else _caster) as HeroData
	if hero == null or item == null or item.equip_slot != ItemData.EquipSlot.WEAPON:
		return false
	return item.required_profs_mask == 0 or (item.required_profs_mask & hero.allowed_profs_mask) != 0

func _overlay(body: AnimatedSprite2D, item: ItemData) -> void:
	var layer := body.get_node_or_null("EquippedWeapon")
	if layer == null and item != null and item.battle_sprite_frames != null:
		layer = preload("res://script/battle/weapon_overlay.gd").new()
		layer.name = "EquippedWeapon"
		body.add_child(layer)
	if layer != null:
		layer.call("setup", body, item.battle_sprite_frames if item != null else null)

func _activate_weapon() -> void:
	var body := _enemy if _reverse else _hero
	if not _loadouts.has(body):
		_loadouts[body] = {"item":ItemData.new(), "path":""}
	_weapon = _loadouts[body].item
	var path: String = _loadouts[body].path
	var side := "справа" if _reverse else "слева"
	_paths.erase("Weapon")
	if path != "": _paths["Weapon"] = path
	_controls["Weapon"].text = "▾  Оружие " + side + " · " + (_weapon.title if path != "" else "нет")

func _set_weapon(item: ItemData, path: String) -> void:
	var body := _enemy if _reverse else _hero
	_loadouts[body] = {"item":item if item != null else ItemData.new(),"path":path}
	_activate_weapon()
	_overlay(body,item)
	_status.text = "Только для просмотра. Экипировка в игре не изменена."
	if item != null and item.battle_sprite_frames == null:
		_status.text = "Нет Battle Sprite Frames. Звуки и параметры снаряда доступны."
	_sync()

func _sound(actor: AnimatedSprite2D, event: String) -> void:
	if not _weapon_sound: return
	var card := _caster if actor == _hero else _target
	var cue: SoundCue
	if card is HeroData:
		if _loadouts.has(actor) and _loadouts[actor].path != "":
			var item: ItemData = _loadouts[actor].item
			if event == "impact" and _result == 2:
				cue = item.audio_weapon_critical
			if cue == null or cue.clips.is_empty():
				cue = item.get("audio_weapon_" + event) as SoundCue
		if cue == null or cue.clips.is_empty():
			cue = card.get("audio_default_" + event) as SoundCue
	elif card is EnemyData:
		cue = card.get("audio_weapon_" + event) as SoundCue
	if cue != null: cue.play_one_shot(self)

const ShadowFx = preload("res://script/battle/character_shadow.gd")
var _shadow_box: VBoxContainer
var _shadow_side := "Caster"
var _shadow_map := false
var _sample: AnimatedSprite2D
const SHADOW_LABELS := {
	"enabled":"Показывать тень","size_mode":"Размер","width":"Ширина","height":"Высота",
	"width_multiplier":"Множитель X","height_multiplier":"Множитель Y","offset":"Смещение",
	"follow_sprite_scale":"Учитывать масштаб","color":"Цвет","opacity":"Непрозрачность",
	"pixelated":"Пиксельный контур","pixel_size":"Шаг пикселя","soft_edges":"Мягкий край",
	"softness":"Мягкость","layers":"Градации","inner_shadow":"Затемнить центр",
	"dynamic_shadow":"Движение","attack_reaction":"Атака","evasion_reaction":"Уклонение","breathing":"Дыхание"
}

func _toggle_shadows() -> void:
	_shadow_box.visible = not _shadow_box.visible
	_rebuild_shadows()

func _shadow_options(items: Array, index: int, action: Callable, host: Control) -> void:
	var button := OptionButton.new()
	button.add_theme_font_size_override("font_size",11)
	for label in items: button.add_item(label)
	button.select(index)
	button.item_selected.connect(action)
	host.add_child(button)

func _shadow_card() -> Resource:
	return _caster if _shadow_side == "Caster" else _target

func _prefix() -> String:
	return "tactical_shadow_" if _shadow_map else "fight_shadow_"

func _shadow_number(row: Control, value: float, limits: Array, action: Callable) -> void:
	var spin := SpinBox.new()
	spin.min_value = float(limits[0])
	spin.max_value = float(limits[1])
	spin.step = float(limits[2])
	spin.value = value
	spin.get_line_edit().add_theme_font_size_override("font_size",10)
	spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spin.value_changed.connect(action)
	row.add_child(spin)

func _rebuild_shadows() -> void:
	for n in _shadow_box.get_children():
		_shadow_box.remove_child(n)
		n.queue_free()
	_sample = null
	if not _shadow_box.visible: return
	_shadow_options(["Слева","Справа"],int(_shadow_side=="Target"),func(i: int):
		_shadow_side = "Caster" if i == 0 else "Target"
		_rebuild_shadows(),_shadow_box)
	var data := _shadow_card()
	if data == null:
		var hint := Label.new()
		hint.text = "Выберите карточку персонажа"
		hint.add_theme_font_size_override("font_size",10)
		_shadow_box.add_child(hint)
		return
	_shadow_options(["Крупный план","Тактическая карта"],int(_shadow_map),func(i: int):
		_shadow_map = i == 1
		_rebuild_shadows(),_shadow_box)
	if _shadow_map:
		var bg := ColorRect.new()
		bg.custom_minimum_size.y = 94
		bg.color = Color("#899864")
		bg.clip_contents = true
		_shadow_box.add_child(bg)
		var frames := data.get("tactical_sprite_frames") as SpriteFrames
		if frames and frames.has_animation(&"Idle_down"):
			_sample = AnimatedSprite2D.new()
			_sample.sprite_frames = frames
			_sample.position = Vector2(120,69)
			_sample.scale = Vector2.ONE * 1.5
			_sample.offset = data.get("tactical_offset")
			_sample.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			bg.add_child(_sample)
			_sample.play(&"Idle_down")
			ShadowFx.attach(_sample,data,true)
			RankFX.attach(_sample,data,1,_rank_choice)
			if frames.has_animation(&"Down"):
				var walk := CheckButton.new()
				walk.text = "Проверить ходьбу"
				walk.add_theme_font_size_override("font_size",10)
				walk.toggled.connect(func(on: bool):
					if is_instance_valid(_sample): _sample.play(&"Down" if on else &"Idle_down"))
				_shadow_box.add_child(walk)
		else:
			_status.text = "Нет тактических кадров Idle_down."
	_shadow_options(["Пресеты…","Classic","Pixel","Soft","Pixel Soft","Dynamic","None"],0,_preset_shadow,_shadow_box)
	var reset := Button.new()
	reset.text = "Вернуть тень под ноги"
	reset.add_theme_font_size_override("font_size",11)
	reset.pressed.connect(_reset_shadow)
	_shadow_box.add_child(reset)
	var save := Button.new()
	save.text = "Сохранить тень · " + str(data.get("hero_name" if data is HeroData else "display_name"))
	save.clip_text = true
	save.add_theme_font_size_override("font_size",11)
	save.pressed.connect(_save_shadow)
	_shadow_box.add_child(save)
	for prop in data.get_property_list():
		var key := String(prop.name)
		if not key.begins_with(_prefix()): continue
		var field := key.trim_prefix(_prefix())
		if not SHADOW_LABELS.has(field): continue
		var value: Variant = data.get(key)
		var row := HBoxContainer.new()
		_shadow_box.add_child(row)
		var label := Label.new()
		label.text = SHADOW_LABELS[field]
		label.add_theme_font_size_override("font_size",10)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var change := _shadow_change.bind(field)
		if field == "size_mode":
			_shadow_options(["Auto","Manual"],int(value),change,row)
		elif value is bool:
			var toggle := CheckButton.new()
			toggle.button_pressed = value
			toggle.toggled.connect(change)
			row.add_child(toggle)
		elif value is Color:
			var picker := ColorPickerButton.new()
			picker.custom_minimum_size.x = 85
			picker.color = value
			picker.edit_alpha = false
			picker.color_changed.connect(change)
			row.add_child(picker)
		elif value is Vector2:
			for axis in 2:
				_shadow_number(row,value[axis],[-2048,2048,1],_shadow_axis.bind(axis))
		else:
			_shadow_number(row,float(value),Array(String(prop.hint_string).split(",")),change)

func _shadow_axis(v: float, axis: int) -> void:
	var pt: Vector2 = _shadow_card().get(_prefix()+"offset")
	pt[axis] = v
	_shadow_change(pt,"offset")

func _shadow_change(value: Variant, field: String) -> void:
	var data := _shadow_card()
	if not data: return
	var key := _prefix()+field
	if data.get(key) is int: value = int(value)
	data.set(key,value)
	var body := _hero if _shadow_side=="Caster" else _enemy
	body.get_node("S7Shadow").refresh()
	if is_instance_valid(_sample): _sample.get_node("S7Shadow").refresh()

func _reset_shadow() -> void:
	var data := _shadow_card()
	if not data: return
	var defaults := {"enabled":true,"offset":Vector2.ZERO,"size_mode":0,
		"width_multiplier":1.12,"height_multiplier":1.25,"follow_sprite_scale":true,
		"color":Color("#170f21"),"pixel_size":1 if _shadow_map else 2}
	for k in defaults: data.set(_prefix()+k,defaults[k])
	_preset_shadow(4)

func _preset_shadow(i: int) -> void:
	if i == 0: return
	_shadow_change(i != 6,"enabled")
	if i != 6:
		_shadow_change(0.60 if not _shadow_map else 0.52,"opacity")
		_shadow_change(i in [2,4,5],"pixelated")
		_shadow_change(i in [3,4,5],"soft_edges")
		_shadow_change(8 if i==3 else 3,"layers")
		_shadow_change(0.55,"softness")
		for key in ["dynamic_shadow","attack_reaction","evasion_reaction","breathing","inner_shadow"]:
			_shadow_change(i==5,key)
	_rebuild_shadows()
	var body := _sample if _shadow_map else (_hero if _shadow_side=="Caster" else _enemy)
	if is_instance_valid(body):
		var shadow := body.get_node("S7Shadow") as Sprite2D
		var names := ["","Classic","Pixel","Soft","Pixel Soft","Dynamic","None"]
		_status.text = "%s · %s · %s" % [_role_label(_shadow_side),"Карта" if _shadow_map else "Бой",names[i]]
		if shadow.visible and shadow.texture:
			_status.text += " · %d×%d" % [shadow.texture.get_width(),shadow.texture.get_height()]

func _save_shadow() -> void:
	var data := _shadow_card()
	if data == null: return
	var path: String = _paths[_shadow_side]
	var root := ResourceLoader.load(path,"",ResourceLoader.CACHE_MODE_IGNORE)
	var dest: Resource = root
	var index: int = _catalog_indices[_shadow_side]
	_status.text = "Карточка изменилась или недоступна. Загрузите её заново."
	if index >= 0:
		if not root is EnemyCatalog or index >= root.enemies.size(): return
		dest = root.enemies[index]
		if dest and not dest.is_built_in(): return
	if not dest or dest.get_script() != data.get_script(): return
	var keys := ["hero_id","hero_name"] if data is HeroData else ["enemy_id","display_name"]
	for key in keys:
		if dest.get(key) != data.get(key): return
	for field in SHADOW_LABELS:
		var key := _prefix()+str(field)
		dest.set(key,data.get(key))
	if ResourceSaver.save(root,path) == OK:
		_status.text = ("Тень карты" if _shadow_map else "Тень боя") + " сохранена · " + path.get_file()
	else: _status.text = "Ошибка записи " + path
var _rank_session := ""
var _rank_bytes := PackedByteArray()
var _rank_disk := ""
var _rank_pending := false
var _current_snapshot := {}

func _start_live_ranks() -> void:
	if not OS.has_feature("editor"): return
	var book := RankFX.BOOK
	_current_snapshot = book.snapshot()
	_rank_disk = FileAccess.get_md5(book.BOOK_PATH)
	var request := FileAccess.open(book.REQUEST,FileAccess.WRITE)
	if request:
		_rank_session = "%s-%s" % [OS.get_process_id(), Time.get_unix_time_from_system()]
		request.store_string(_rank_session)
		request.close()
	var poll := Timer.new()
	poll.ignore_time_scale = true
	poll.wait_time = 0.12
	poll.timeout.connect(_poll_live_ranks)
	add_child(poll)
	poll.start()

func _poll_live_ranks() -> void:
	var book := RankFX.BOOK
	var digest := FileAccess.get_md5(book.BOOK_PATH)
	if not digest.is_empty() and digest != _rank_disk:
		var disk := ResourceLoader.load(book.BOOK_PATH,"",ResourceLoader.CACHE_MODE_IGNORE)
		if disk and disk.has_method("snapshot"):
			book.apply_snapshot(disk.snapshot())
			_rank_disk = digest
			_rank_pending = true
	if not _rank_session.is_empty() and FileAccess.file_exists(book.DATA):
		var bytes := FileAccess.get_file_as_bytes(book.DATA)
		if bytes != _rank_bytes and not bytes.is_empty():
			_rank_bytes = bytes
			var packet: Variant = bytes_to_var(bytes)
			if packet is Array and packet.size()>=2 and packet[0]==_rank_session and packet[1] is Dictionary:
				_last_packet = Time.get_ticks_msec()
				if packet[1] != _current_snapshot:
					book.apply_snapshot(packet[1])
					_rank_pending = true
	var actual := book.snapshot()
	if not _rank_pending and actual == _current_snapshot:
		_rank_status()
		return
	_current_snapshot = actual
	_live_count += 1
	_rank_pending = false
	_rank_portraits()
	RankFX.attach(_hero,_caster,2,_rank_choice)
	RankFX.attach(_enemy,_target,2,_rank_choice)
	if is_instance_valid(_sample):
		RankFX.attach(_sample,_shadow_card(),1,_rank_choice)

func _stop_live_ranks() -> void:
	var book := RankFX.BOOK
	if _rank_session.is_empty() or not FileAccess.file_exists(book.REQUEST): return
	if FileAccess.get_file_as_string(book.REQUEST) == _rank_session:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(book.REQUEST))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(book.DATA))
