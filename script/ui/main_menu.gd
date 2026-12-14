extends Control
class_name MainMenuSlotsCustom

const MENU_AUDIO = preload("res://audio/ui/main_menu.tres")

# Project S-7: keyboard-only start menu.
# W/S or arrow keys: select; E/Enter: confirm; Esc: back.
# Settings: left/right changes Master audio volume.

@export_group("Scenes")
@export var start_scene_path: String = "res://scene/world/World_1.tscn"
@export_group("Visual")
@export var selected_color: Color = Color(1.0, 0.92, 0.60, 1.0)
@export var normal_color: Color = Color.WHITE
@export var disabled_color: Color = Color(0.45, 0.45, 0.45, 1.0)
@export_group("Text")
@export var empty_text: String = "Пустой слот"
@export var no_save_text: String = "Нет сохранения."
@export var hide_title_in_slot_menus: bool = true

@export_group("Developer Splash — Inspector")
@export var developer_slides: Array[IntroSlide] = []
@export_group("Story Intro — Only New Game")
@export var story_slides: Array[IntroSlide] = []

enum IntroPhase { NONE, DEVELOPER, STORY }
var _intro_phase: IntroPhase = IntroPhase.NONE
var _pending_new_game_slot: int = -1

enum MenuMode { MAIN, NEW_GAME, LOAD_GAME, SETTINGS }

var _mode: MenuMode = MenuMode.MAIN
var _selected_index: int = 0

@onready var intro_sequence: IntroSequence = $IntroSequence
@onready var main_buttons: Control = $MainButtons
@onready var start_button: Button = $MainButtons/StartButton
@onready var load_button: Button = $MainButtons/LoadButton
@onready var settings_button: Button = $MainButtons/SettingsButton
@onready var quit_button: Button = $MainButtons/QuitButton
@onready var title_node: CanvasItem = $Title
@onready var new_panel: Control = $NewGameSlotPanel
@onready var load_panel: Control = $LoadGameSlotPanel
@onready var settings_panel: Control = $SettingsPanel
@onready var master_volume_button: Button = $SettingsPanel/MasterVolumeButton
@onready var settings_back_button: Button = $SettingsPanel/SettingsBackButton

@onready var new_slot_1: Button = $NewGameSlotPanel/Newslot1
@onready var new_slot_2: Button = $NewGameSlotPanel/Newslot2
@onready var new_slot_3: Button = $NewGameSlotPanel/Newslot3
@onready var new_info_1: Label = $NewGameSlotPanel/Slot1info
@onready var new_info_2: Label = $NewGameSlotPanel/Slot2info
@onready var new_info_3: Label = $NewGameSlotPanel/Slot3info
@onready var new_back_button: Button = $NewGameSlotPanel/NewBackButton

@onready var load_slot_1: Button = $LoadGameSlotPanel/Loadslot1
@onready var load_slot_2: Button = $LoadGameSlotPanel/Loadslot2
@onready var load_slot_3: Button = $LoadGameSlotPanel/Loadslot3
@onready var load_info_1: Label = $LoadGameSlotPanel/Slot1info
@onready var load_info_2: Label = $LoadGameSlotPanel/Slot2info
@onready var load_info_3: Label = $LoadGameSlotPanel/Slot3info
@onready var load_back_button: Button = $LoadGameSlotPanel/LoadBackButton

var _main_items: Array[BaseButton] = []
var _new_items: Array[BaseButton] = []
var _load_items: Array[BaseButton] = []
var _settings_items: Array[BaseButton] = []

func _ready() -> void:
	intro_sequence.sequence_finished.connect(_on_intro_finished)
	_main_items = [start_button, load_button, settings_button, quit_button]
	_new_items = [new_slot_1, new_slot_2, new_slot_3, new_back_button]
	_load_items = [load_slot_1, load_slot_2, load_slot_3, load_back_button]
	_settings_items = [master_volume_button, settings_back_button]

	# In this game, the mouse never operates menu controls.
	for b: BaseButton in _main_items + _new_items + _load_items + _settings_items:
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(MENU_AUDIO.confirm.bind(self))

	start_button.pressed.connect(_open_new_game_slots)
	load_button.pressed.connect(_open_load_game_slots)
	settings_button.pressed.connect(_open_settings)
	quit_button.pressed.connect(_quit_game)
	new_slot_1.pressed.connect(func() -> void: _start_new_game_in_slot(1))
	new_slot_2.pressed.connect(func() -> void: _start_new_game_in_slot(2))
	new_slot_3.pressed.connect(func() -> void: _start_new_game_in_slot(3))
	new_back_button.pressed.connect(_show_main)
	load_slot_1.pressed.connect(func() -> void: _load_slot(1))
	load_slot_2.pressed.connect(func() -> void: _load_slot(2))
	load_slot_3.pressed.connect(func() -> void: _load_slot(3))
	load_back_button.pressed.connect(_show_main)
	master_volume_button.pressed.connect(func() -> void: _change_volume(3.0))
	settings_back_button.pressed.connect(_show_main)
	_show_main()
	if not developer_slides.is_empty():
		_intro_phase = IntroPhase.DEVELOPER
		intro_sequence.play_sequence(developer_slides)

func _input(event: InputEvent) -> void:
	if intro_sequence.is_playing():
		if event is InputEventKey and event.echo:
			return
		if event is InputEventKey or event is InputEventJoypadButton:
			if event.is_action_pressed("action") or event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
				intro_sequence.skip()
				get_viewport().set_input_as_handled()
		return
	# Reject all mouse events; they must never select menu entries.
	if not (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion):
		return
	if event is InputEventKey and event.echo:
		return
	if event.is_action_pressed("move_up") or event.is_action_pressed("ui_up"):
		_move_selection(-1)
	elif event.is_action_pressed("move_down") or event.is_action_pressed("ui_down"):
		_move_selection(1)
	elif _mode == MenuMode.SETTINGS and (event.is_action_pressed("move_left") or event.is_action_pressed("ui_left")):
		if _selected_index == 0:
			_change_volume(-3.0)
	elif _mode == MenuMode.SETTINGS and (event.is_action_pressed("move_right") or event.is_action_pressed("ui_right")):
		if _selected_index == 0:
			_change_volume(3.0)
	elif event.is_action_pressed("action") or event.is_action_pressed("ui_accept"):
		_activate_current()
	elif event.is_action_pressed("ui_cancel"):
		if _mode != MenuMode.MAIN:
			_show_main()
		else:
			return
	else:
		return	get_viewport().set_input_as_handled()

func _show_main() -> void:
	_set_mode(MenuMode.MAIN)

func _open_new_game_slots() -> void:
	_set_mode(MenuMode.NEW_GAME)
	_refresh_new_slot_info()

func _open_load_game_slots() -> void:
	_set_mode(MenuMode.LOAD_GAME)
	_refresh_load_slot_info()
	_ensure_valid_selection()

func _open_settings() -> void:
	_set_mode(MenuMode.SETTINGS)
	_refresh_master_volume()

func _quit_game() -> void:
	get_tree().quit()

func _set_mode(mode: MenuMode) -> void:
	_mode = mode
	_selected_index = 0
	main_buttons.visible = mode == MenuMode.MAIN
	new_panel.visible = mode == MenuMode.NEW_GAME
	load_panel.visible = mode == MenuMode.LOAD_GAME
	settings_panel.visible = mode == MenuMode.SETTINGS
	title_node.visible = (mode == MenuMode.MAIN or not hide_title_in_slot_menus)
	_update_visuals()

func _move_selection(delta: int, audible := true) -> void:
	var items: Array[BaseButton] = _current_items()
	for step: int in range(items.size()):
		var index: int = posmod(_selected_index + (step + 1) * delta, items.size())
		if not items[index].disabled:
			if audible and index != _selected_index:
				MENU_AUDIO.move(self)
			_selected_index = index
			_update_visuals()
			return

func _ensure_valid_selection() -> void:
	var items: Array[BaseButton] = _current_items()
	if not items.is_empty() and items[_selected_index].disabled:
		_move_selection(1, false)

func _current_items() -> Array[BaseButton]:
	match _mode:
		MenuMode.MAIN:
			return _main_items
		MenuMode.NEW_GAME:
			return _new_items
		MenuMode.LOAD_GAME:
			return _load_items
		MenuMode.SETTINGS:
			return _settings_items
	return _main_items

func _activate_current() -> void:
	var items: Array[BaseButton] = _current_items()
	if _selected_index >= 0 and _selected_index < items.size():
		var b: BaseButton = items[_selected_index]
		if not b.disabled:
			b.pressed.emit()

func _update_visuals() -> void:
	_apply_group_visuals(_main_items, _mode == MenuMode.MAIN)
	_apply_group_visuals(_new_items, _mode == MenuMode.NEW_GAME)
	_apply_group_visuals(_load_items, _mode == MenuMode.LOAD_GAME)
	_apply_group_visuals(_settings_items, _mode == MenuMode.SETTINGS)

func _apply_group_visuals(items: Array[BaseButton], active_group: bool) -> void:
	for i: int in range(items.size()):
		var b: BaseButton = items[i]
		b.self_modulate = disabled_color if b.disabled else (selected_color if active_group and i == _selected_index else normal_color)

func _refresh_new_slot_info() -> void:
	var labels: Array[Label] = [new_info_1, new_info_2, new_info_3]
	for slot: int in range(1, 4):
		var label: Label = labels[slot - 1]
		label.text = _slot_info(slot) if Save_Manager.slot_exists(slot) else empty_text

func _refresh_load_slot_info() -> void:
	var labels: Array[Label] = [load_info_1, load_info_2, load_info_3]
	var buttons: Array[Button] = [load_slot_1, load_slot_2, load_slot_3]
	for slot: int in range(1, 4):
		var label: Label = labels[slot - 1]
		var button: Button = buttons[slot - 1]
		var exists: bool = Save_Manager.slot_exists(slot)
		label.text = _slot_info(slot) if exists else no_save_text
		button.disabled = not exists

func _slot_info(slot: int) -> String:
	var data: Dictionary = Save_Manager.peek_slot_data(slot)
	var location_name: String = str(data.get("location_name", ""))
	if location_name.strip_edges() == "":
		var scene_path: String = str(data.get("scene_path", ""))
		location_name = scene_path.get_file().get_basename() if scene_path != "" else "Неизвестно"
	return "Локация: %s\nЗолото: %d\nДата: %s" % [
		location_name,
		int(data.get("gold", 0)),
		Save_Manager._format_save_time(int(data.get("saved_unix_time", 0)))
	]

func _start_new_game_in_slot(slot: int) -> void:
	if intro_sequence.is_playing():
		return
	if story_slides.is_empty():
		_queue_new_game(slot)
		return
	_pending_new_game_slot = slot
	_intro_phase = IntroPhase.STORY
	intro_sequence.play_sequence(story_slides)

func _on_intro_finished(_skipped: bool) -> void:
	var completed_phase: IntroPhase = _intro_phase
	_intro_phase = IntroPhase.NONE
	if completed_phase == IntroPhase.STORY and _pending_new_game_slot > 0:
		var slot: int = _pending_new_game_slot
		_pending_new_game_slot = -1
		_queue_new_game(slot)

# Do not replace the current scene from inside an input/button callback.
# Defer the transition to the next idle step, so UI/input can finish safely.
func _queue_new_game(slot: int) -> void:
	call_deferred("_enter_new_game", slot)

func _enter_new_game(slot: int) -> void:
	var path: String = start_scene_path.strip_edges()
	if path.is_empty():
		path = str(Save_Manager.get("default_start_scene_path"))
	if path.is_empty() or not ResourceLoader.exists(path, "PackedScene"):
		push_error("Main menu: cannot open the new-game scene: %s" % path)
		return
	print("Main menu: starting new game in slot %d, scene: %s" % [slot, path])
	Save_Manager.start_new_game(slot, path)

func _load_slot(slot: int) -> void:
	if Save_Manager.slot_exists(slot):
		Save_Manager.load_slot_and_enter_game(slot)

func _refresh_master_volume() -> void:
	var bus: int = AudioServer.get_bus_index("Master")
	if bus < 0:
		master_volume_button.text = "Звук: недоступен"
		master_volume_button.disabled = true
		return
	master_volume_button.text = "Громкость: %d dB   ← / →" % int(round(AudioServer.get_bus_volume_db(bus)))

func _change_volume(delta_db: float) -> void:
	var bus: int = AudioServer.get_bus_index("Master")
	if bus < 0:
		return
	var db: float = clampf(AudioServer.get_bus_volume_db(bus) + delta_db, -40.0, 0.0)
	AudioServer.set_bus_volume_db(bus, db)
	_refresh_master_volume()
