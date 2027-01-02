extends Node2D
## Добавьте один экземпляр на нужную локацию рядом с YSortObjects.
const EFFECT = preload("res://shader/dark_vision.gdshader")
const RAYS := 360
const LIMIT := 32
@export_group("Обзор игрока")
## Отключает маску на этой карте.
@export var enabled := true
## В пикселях карты. 128 пикселей соответствуют четырём клеткам S7.
@export_range(32,640,1) var player_radius := 128.0
## Смещение центра обзора от позиции героя.
@export var center_offset := Vector2(0,-10)
## Доля радиуса, на которой обзор плавно уходит в темноту.
@export_range(0.01,1,0.01) var softness := 0.40
## Альфа регулирует плотность темноты. При 1 дальняя карта скрыта полностью.
@export var darkness := Color.BLACK
## По умолчанию ищется Player внутри этой локации.
@export var player: Node2D
@export_group("Источники света")
## Рядом — круги плавно соединяются. Все — видны и дальние огни.
@export_enum("Только игрок","Рядом","Все") var light_mode := 1
## Множитель реального радиуса LightSource. Не меняет яркость факела.
@export_range(0.1,3,0.05) var light_radius_scale := 1.0
## Учитывать также другие PointLight2D с текстурой.
@export var other_lights := false
## Расстояние плавного появления освещённого участка при приближении.
@export_range(1,128,1) var fade_distance := 32.0
@export_group("Стены")
## Закрывать обзор за первым рядом тайлов Walls. Blocked не перекрывает свет.
@export var respect_walls := true
## Высота фасада в клетках. Переносит обзор настенного факела к нижней границе стены. 0 отключает.
@export_range(0,4,1) var wall_face_rows := 2
## Пустое поле автоматически находит Walls.
@export var walls: TileMapLayer
var _rect: ColorRect
var _mat := ShaderMaterial.new()
var _map: Node
var _lights: Array[PointLight2D] = []
var _cache := {}
var _image := Image.create(RAYS,LIMIT,false,Image.FORMAT_RF)
var _texture: ImageTexture
var _circles := PackedVector4Array()
var _keys := []
var _dirty := false
var _refresh := 0.0
var _wall_count := -1

func _ready() -> void:
	process_priority = 900
	_map = get_parent()
	if not player: player = _map.find_child("Player",true,false) as Node2D
	if not walls: walls = _map.find_child("Walls",true,false) as TileMapLayer
	if walls: walls.changed.connect(_invalidate)
	_mat.shader = EFFECT
	_texture = ImageTexture.create_from_image(_image)
	_mat.set_shader_parameter("limits",_texture)
	_circles.resize(LIMIT)
	_keys.resize(LIMIT)
	_rect = ColorRect.new()
	_rect.name = "S7VisionMask"
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.material = _mat
	_rect.z_index = 4094
	_rect.hide()
	_mount.call_deferred()

func _mount() -> void:
	if not is_inside_tree(): return
	var ambient := _map.get_node_or_null("AmbientEffects") as CanvasLayer
	if ambient and ambient.visible:
		ambient.add_child(_rect)
	else:
		add_child(_rect)
	_process(0.0)

func _exit_tree() -> void:
	if is_instance_valid(_rect) and _rect.get_parent()!=self:
		_rect.queue_free()

func _invalidate() -> void:
	_cache.clear()
	_keys.fill(null)

func _scan() -> void:
	_lights.clear()
	for n in _map.find_children("*","PointLight2D",true,false):
		if n.get_viewport()==get_viewport(): _lights.append(n)

func _depth(pos: Vector2, radius: float, index: int, facade: int = 0) -> void:
	if not respect_walls or not is_instance_valid(walls) or not walls.tile_set: return
	var key := Vector4(pos.x,pos.y,radius,facade)
	if _keys[index] == key: return
	_keys[index]=key
	if not _cache.has(key):
		var row := Image.create(RAYS,1,false,Image.FORMAT_RF)
		var base := walls.to_local(pos)
		var first := walls.local_to_map(base)
		var step := 5.0
		for j in RAYS:
			var dir := Vector2.from_angle(TAU*(j+0.5)/RAYS)
			var inc := walls.to_local(pos+dir*step)-base
			var at := base
			var stop := radius+8.0
			var distance := 0.0
			var in_face := false
			while distance<radius:
				at+=inc
				distance+=step
				var cell := walls.local_to_map(at)
				if cell==first: continue
				var solid := walls.get_cell_source_id(cell)!=-1
				if facade>0 and solid and cell.y<first.y and first.y-cell.y<=facade and abs(cell.x-first.x)<=2:
					in_face=true
					continue
				if in_face:
					stop=distance
					break
				if solid:
					stop=distance+12.0
					break
			row.set_pixel(j,0,Color(stop,0,0))
		if _cache.size()>=64: _cache.clear()
		_cache[key]=row
	_image.blit_rect(_cache[key],Rect2i(0,0,RAYS,1),Vector2i(0,index))
	_dirty=true

func _process(delta: float) -> void:
	if not _rect or not _rect.is_inside_tree(): return
	_rect.visible = enabled and is_visible_in_tree() and is_instance_valid(player) and darkness.a>0
	if not _rect.visible: return
	var size := get_viewport_rect().size
	_rect.size=size
	var screen := get_global_transform_with_canvas().affine_inverse() if _rect.get_parent()==self else (_rect.get_parent() as CanvasLayer).transform.affine_inverse()
	_rect.position=screen.origin
	_rect.rotation=screen.get_rotation()
	_rect.scale=screen.get_scale()
	var camera := get_viewport().canvas_transform
	var inv := camera.affine_inverse()
	_mat.set_shader_parameter("origin",inv.origin)
	_mat.set_shader_parameter("basis",Vector4(inv.x.x*size.x,inv.x.y*size.x,inv.y.x*size.y,inv.y.y*size.y))
	_mat.set_shader_parameter("softness",softness)
	_mat.set_shader_parameter("fog",darkness)
	var use_walls := respect_walls and is_instance_valid(walls) and walls.tile_set!=null
	_mat.set_shader_parameter("walls",use_walls)
	if use_walls and _refresh<=delta:
		var total := walls.get_used_cells().size()
		if _wall_count!=total:
			_invalidate()
			_wall_count=total
	var center := player.global_position+center_offset
	_circles[0]=Vector4(center.x,center.y,player_radius,1)
	_depth(center,player_radius,0)
	var count := 1
	_refresh-=delta
	if _refresh<=0:
		_scan()
		_refresh=0.5
	if light_mode>0:
		for light in _lights:
			if not is_instance_valid(light) or not light.enabled or not light.is_visible_in_tree() or light.energy<=0: continue
			var source := light.get_parent()
			var radius := 0.0
			if light.name=="Light" and "radius" in source and "active" in source:
				if not source.active: continue
				radius=source.radius
			elif other_lights and light.texture:
				radius=light.texture.get_width()*light.texture_scale*0.5
			else: continue
			radius*=light_radius_scale*maxf(absf(light.global_scale.x),absf(light.global_scale.y))
			var pos := light.to_global(light.offset)
			var facade := 0
			if use_walls and wall_face_rows>0:
				var origin := walls.local_to_map(walls.to_local(pos))
				if walls.get_cell_source_id(origin)!=-1:
					for row in range(1,wall_face_rows+1):
						var front := origin+Vector2i(0,row)
						if walls.get_cell_source_id(front)==-1:
							var local := walls.to_local(pos)
							local.y=walls.map_to_local(front).y-walls.tile_set.tile_size.y*0.5+1
							pos=walls.to_global(local)
							facade=row
							break
			if not Rect2(Vector2.ZERO,size).grow(radius*maxf(camera.x.length(),camera.y.length())).has_point(camera*pos): continue
			var dist := center.distance_to(pos)
			var weight := 1.0
			if light_mode==1:
				weight=smoothstep(0.0,fade_distance,player_radius+radius-dist)
				if weight<=0: continue
			if use_walls and dist>1:
				var target := walls.local_to_map(walls.to_local(pos))
				var start := walls.local_to_map(walls.to_local(center))
				var occluded := false
				var steps := ceili(dist/5.0)
				for i in range(1,steps):
					var cell := walls.local_to_map(walls.to_local(center.lerp(pos,float(i)/steps)))
					if cell!=target and cell!=start and walls.get_cell_source_id(cell)!=-1:
						occluded=true
						break
				if occluded: continue
			_circles[count]=Vector4(pos.x,pos.y,radius,weight)
			_depth(pos,radius,count,facade)
			count+=1
			if count==LIMIT: break
	if _dirty:
		_texture.update(_image)
		_dirty=false
	_mat.set_shader_parameter("circles",_circles)
	_mat.set_shader_parameter("count",count)
