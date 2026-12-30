extends Node

const CRT = preload("res://shader/screen_filter.gdshader")
const NAMES = ["Original","Soft Pixel","Smooth Pixel","CRT Light","CRT Classic","CRT Sega","CRT Arcade","CRT Modern","Custom"]
const KEYS = ["softness","blending","sharpness","scanlines","density","mask","curvature","bleed","bloom","glow","brightness","contrast","saturation","gamma_value","vignette","noise_amount","aberration"]
const STYLES = [
	[],
	[0.24,0.04,0,0,0.5,0,0,0,0,0,1,1,1,1,0,0,0],
	[0.48,0.12,0,0,0.5,0,0,0,0,0,1,1,1,1,0,0,0],
	[0.24,0.09,0.025,0.09,0.5,0,0,0.04,0.06,0.025,1.035,1,1,1,0,0,0],
	[0.32,0.17,0,0.24,0.5,0.09,0.32,0.11,0.16,0.065,1.12,1.06,1.08,1.07,0.19,0.013,0.26],
	[0.26,0.25,0.03,0.18,0.5,0.045,0.09,0.22,0.12,0.05,1.09,1.05,1.12,1.04,0.10,0,0.12],
	[0.16,0.04,0.055,0.21,0.5,0.11,0.2,0.03,0.20,0.10,1.10,1.08,1.16,1.04,0.13,0,0.1],
	[0.20,0.07,0.035,0.075,0.5,0.02,0,0.02,0.15,0.06,1.025,1.025,1.025,1,0.04,0,0]
]
const OVERLAYS = ["FightPreviewOverlay","FightMagicOverlay","FightHealOverlay"]

@export_group("Screen Filter")
## Полностью отключает проход фильтра.
@export var enabled := true
## Для настройки отдельных ползунков выберите Custom.
@export_enum("Original","Soft Pixel","Smooth Pixel","CRT Light","CRT Classic","CRT Sega","CRT Arcade","CRT Modern","Custom") var preset := 3
## Общая сила любого пресета.
@export_range(0,1,0.01) var strength := 0.85
## Радиус выборки в экранных пикселях.
@export_range(0.25,3,0.05) var pixel_step := 1.0
## ] — следующий вариант, [ — предыдущий, обратная косая черта — вкл/выкл.
@export var test_hotkeys := true

@export_group("Apply To")
@export var world := true
@export var tactical_battle := true
@export var fight_scene := true
## Обрабатывать и интерфейс поверх игры. Действует на выбранных сценах.
@export var include_interface := false
## Отдельно включить главное меню, заставку и прочие сцены.
@export var other_scenes := false

@export_group("Custom • Pixel Processing")
@export_range(0,1,0.01) var softness := 0.24
@export_range(0,1,0.01) var blending := 0.09
@export_range(0,1,0.005) var sharpness := 0.025
@export_group("Custom • CRT")
@export_range(0,1,0.01) var scanlines := 0.09
## 0.5 — одна полоса на две строки экрана.
@export_range(0.05,0.5,0.01) var density := 0.5
@export_range(0,1,0.01) var mask := 0.0
@export_range(0,1,0.01) var curvature := 0.0
@export_range(0,1,0.01) var bleed := 0.04
@export_group("Custom • Light and Color")
@export_range(0,1,0.01) var bloom := 0.06
@export_range(0,1,0.005) var glow := 0.025
@export_range(0.1,2,0.005) var brightness := 1.035
@export_range(0,2,0.01) var contrast := 1.0
@export_range(0,2,0.01) var saturation := 1.0
@export_range(0.3,3,0.01) var gamma_value := 1.0
@export_group("Custom • Extra")
@export_range(0,1,0.01) var vignette := 0.0
@export_range(0,0.25,0.001) var noise_amount := 0.0
@export_range(0,4,0.05) var aberration := 0.0

var _mat := ShaderMaterial.new()
var _base: BackBufferCopy
var _top: BackBufferCopy
var _fight: BackBufferCopy
var _overlay: CanvasLayer
var _last := []
var _upper := CanvasLayer.new()

func _ready() -> void:
	_mat.shader = CRT
	_base = _make_pass(self)
	_upper.layer = 250
	add_child(_upper)
	_top = _make_pass(_upper)
	get_tree().root.child_entered_tree.connect(_watch)
	for node in get_tree().root.get_children():
		_watch(node)
	process_priority = 10000
	_update()

func _make_pass(parent: Node) -> BackBufferCopy:
	var copy := BackBufferCopy.new()
	copy.name = "CRTBuffer"
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	copy.z_index = 4095
	copy.visible = false
	parent.add_child(copy)
	var rect := ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.material = _mat
	rect.size = get_viewport().get_visible_rect().size
	copy.add_child(rect)
	return copy

func _watch(node: Node) -> void:
	if node is CanvasLayer and String(node.name) in OVERLAYS:
		_overlay = node
		_install.call_deferred(node)

func _install(node: CanvasLayer) -> void:
	if is_instance_valid(node) and node == _overlay and node.is_inside_tree():
		_fight = _make_pass(node)
		_update()

func _process(_delta: float) -> void:
	_update()

func _update() -> void:
	var scene := get_tree().current_scene
	var path := scene.scene_file_path if scene else ""
	var fighting := is_instance_valid(_overlay) and _overlay.is_inside_tree() and _overlay.visible
	var active := other_scenes
	if fighting or path.ends_with("/FightScene.tscn"):
		active = fight_scene
	elif path.ends_with("/BattleMap.tscn") or path.ends_with("/BattleTest.tscn") or (scene and scene.has_node("EnemySpawns")):
		active = tactical_battle
	elif path.begins_with("res://scene/world/") or (scene and scene.has_node("spawn_0")):
		active = world
	active = active and enabled and strength>0 and preset!=0
	_base.visible = active and not fighting and not include_interface
	_top.visible = active and include_interface
	if is_instance_valid(_fight):
		_fight.visible = active and fighting and not include_interface
	if not active: return
	var target := _top if include_interface else (_fight if fighting else _base)
	if not is_instance_valid(target): return
	target.transform = get_viewport().get_canvas_transform().affine_inverse() if target==_base else Transform2D.IDENTITY
	target.get_child(0).size = get_viewport().get_visible_rect().size
	var state := [preset,strength,pixel_step]
	if preset == 8:
		for key in KEYS: state.append(get(key))
	if state == _last: return
	_last = state
	_mat.set_shader_parameter("strength",strength)
	_mat.set_shader_parameter("pixel_step",pixel_step)
	for i in KEYS.size():
		_mat.set_shader_parameter(KEYS[i],float(get(KEYS[i]) if preset==8 else STYLES[preset][i]))

func _input(event: InputEvent) -> void:
	if not test_hotkeys or not event is InputEventKey or not event.pressed or event.echo: return
	var key: int = event.physical_keycode if event.physical_keycode else event.keycode
	match key:
		KEY_BRACKETLEFT, KEY_BRACKETRIGHT:
			preset = posmod(preset + (-1 if key == KEY_BRACKETLEFT else 1),NAMES.size())
			enabled = true
		KEY_BACKSLASH:
			enabled = not enabled
		_: return
	print("ScreenFilter: ",NAMES[preset] if enabled else "Off")
	get_viewport().set_input_as_handled()
