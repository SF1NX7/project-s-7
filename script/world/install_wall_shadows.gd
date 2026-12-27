@tool
extends EditorScript

func _run() -> void:
	var scene := get_scene()
	if not scene or not scene.get_node_or_null("Ground") is TileMapLayer:
		push_error("Откройте сцену локации со слоем Ground.")
		return
	var ground := scene.get_node("Ground") as TileMapLayer
	if not ground.tile_set or scene.has_node("EnvironmentShadows"):
		push_warning("Проверьте TileSet пола или уже установленный EnvironmentShadows.")
		return
	var walls := scene.get_node_or_null("Walls") as TileMapLayer
	if not walls and scene.has_node("Walls"):
		push_error("Имя Walls занято другим типом узла.")
		return
	if not walls:
		walls = TileMapLayer.new()
		walls.name = "Walls"
		walls.tile_set = ground.tile_set
		walls.transform = ground.transform
		walls.z_index = ground.z_index
		var decor := scene.get_node_or_null("GroundDecor")
		scene.add_child(walls)
		scene.move_child(walls,maxi(ground.get_index(),decor.get_index() if decor else 0)+1)
		walls.owner = scene
	var shadows := preload("res://script/world/environment_shadows.gd").new()
	shadows.name = "EnvironmentShadows"
	shadows.wall_layer = walls
	shadows.floor_layer = ground
	shadows.z_index = ground.z_index
	scene.add_child(shadows)
	scene.move_child(shadows,ground.get_index()+1)
	shadows.owner = scene
	EditorInterface.mark_scene_as_unsaved()
	print("Тени установлены. Сохраните сцену. Рисуйте стены на Walls.")
