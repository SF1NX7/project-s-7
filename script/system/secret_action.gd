extends Resource
class_name SecretAction

enum Kind { OPEN_DOOR, HIDE, SHOW, ERASE_BLOCK, LIGHT, ANIMATION, SOUND, FLAG, ENABLE, UNLOCK_CHEST, TELEPORT, BATTLE, ROTATE, MOVE }
## Что произойдёт при успехе. Для прохода через стену добавьте Hide для графики и Erase Block для препятствия.
@export var kind: Kind
## Путь от тайника или контроллера к объекту действия. Например ../Door для соседней двери.
@export var target: NodePath
## Для Flag укажите имя флага, для Animation имя анимации, для Teleport имя маркера в корне карты, например spawn_0.
@export var key: String
## Клетка слоя для Erase Block или локальная клетка для Move. Для Rotate координата X задаёт число четвертей оборота.
@export var cell: Vector2i
## Включить или выключить свет, флаг либо другой секрет.
@export var value := true
## Цвет источника света для действия Light.
@export var color := Color.WHITE
## Интенсивность источника света для действия Light.
@export var energy := 1.0
## Карточка SoundCue для действия Sound.
@export var sound: SoundCue
## Сцена назначения для Teleport. В поле Key укажите корневой маркер появления.
@export_file("*.tscn") var destination: String

func valid(host: Node) -> bool:
	var n := host.get_node_or_null(target)
	match kind:
		Kind.TELEPORT:
			if not ResourceLoader.exists(destination,"PackedScene") or key.is_empty(): return false
			var world := (load(destination) as PackedScene).instantiate()
			var marker := world.get_node_or_null(NodePath(key))
			var ok := marker is Node2D
			world.free()
			return ok
		Kind.FLAG: return not key.is_empty()
		Kind.SOUND: return sound != null
		Kind.OPEN_DOOR: return n != null and "is_open" in n and n.has_method("update_visual")
		Kind.LIGHT: return n is Light2D
		Kind.ERASE_BLOCK: return n is TileMapLayer
		Kind.ANIMATION: return n is AnimationPlayer and n.has_animation(key)
		Kind.ENABLE: return n != null and "enabled" in n
		Kind.UNLOCK_CHEST: return n != null and "secret_locked" in n
		Kind.BATTLE: return n != null and n.has_method("_on_body_entered")
		Kind.MOVE,Kind.ROTATE: return n is Node2D
	return n is CanvasItem

func apply(host: Node, restore := false) -> void:
	var n = host.get_node_or_null(target)
	if kind == Kind.FLAG:
		Game_State.set_flag(key,value)
		return
	if kind == Kind.SOUND:
		if not restore: sound.play_one_shot(host)
		return
	if n == null: return
	match kind:
		Kind.OPEN_DOOR:
			if not n.is_open and not restore: n.interact()
			else:
				n.is_open = true
				n.update_visual()
		Kind.HIDE: n.hide()
		Kind.SHOW: n.show()
		Kind.ERASE_BLOCK: n.erase_cell(cell)
		Kind.LIGHT:
			n.enabled = value
			n.color = color
			n.energy = energy
		Kind.ANIMATION:
			if not restore: n.play(key)
		Kind.ENABLE: n.enabled = value
		Kind.UNLOCK_CHEST: n.secret_locked = false
		Kind.ROTATE: n.rotation_degrees = 90 * cell.x
		Kind.MOVE: n.position = Vector2(cell) * 32 + Vector2(16,16)

func depart(host: Node, player: Node) -> void:
	if kind == Kind.BATTLE:
		host.get_node(target)._on_body_entered(player)
	elif kind == Kind.TELEPORT:
		Save_Manager.secret_travel(destination,key)
