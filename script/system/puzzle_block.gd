extends Node2D
class_name PuzzleBlock

## Текстура камня. Если поле пустое, используется встроенное изображение блока.
@export var sprite: Texture2D
## Разрешить игроку толкать камень на соседнюю свободную клетку.
@export var enabled := true
var origin: Vector2

func _ready() -> void:
	origin = global_position
	add_to_group("puzzle_blocks")

func _draw() -> void:
	if sprite:
		draw_texture_rect(sprite,Rect2(-16,-16,32,32),false)
	else:
		draw_rect(Rect2(-15,-15,30,30),Color("272334"))
		draw_rect(Rect2(-14,-14,28,23),Color("ccc0a6"))
		draw_rect(Rect2(-12,-12,24,20),Color("827786"))
		draw_rect(Rect2(-10,-10,20,16),Color("a69e9b"))
		draw_rect(Rect2(-14,10,28,4),Color("584e5d"))

func push(p: Node2D, direction: Vector2) -> bool:
	var host = get_parent()
	if not enabled or not host.get("enabled") or host.get("opened") or host.get("pending"): return false
	var feet: Vector2 = p.get_node("CollisionShape2D").global_position + direction*64
	var cell: Vector2i = p.world_to_cell(feet)
	if p.blocked_layer and p.blocked_layer.get_cell_source_id(cell) != -1: return false
	if p.is_chest_on_tile(feet) or p.is_npc_on_tile(feet) or p.is_closed_door_on_tile(feet): return false
	for other in get_tree().get_nodes_in_group("puzzle_blocks"):
		if p.world_to_cell(other.global_position) == cell: return false
	global_position += direction*32
	return true
