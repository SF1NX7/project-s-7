extends Area2D

@export var target_scene: String
@export var target_spawn_id: String

@export_group("Player Fade")
## Плавно скрыть героя одновременно с затемнением экрана при выходе через этот портал.
@export var fade_player := true
## Доля времени затемнения до полного исчезновения героя. 0,75 означает 75 % длительности перехода.
@export_range(0.05, 1.0, 0.05) var player_fade_ratio := 0.75

var is_transitioning: bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node) -> void:
	if is_transitioning or body.name != "Player" or not body is Node2D:
		return
	var player := body as Node2D
	if player.has_meta(&"_s7_portal_busy"):
		return
	if target_scene.is_empty() or not ResourceLoader.exists(target_scene, "PackedScene"):
		push_error("Portal: проверьте Target Scene у %s (%s)" % [get_path(), target_scene])
		return

	is_transitioning = true
	player.set_meta(&"_s7_portal_busy", true)
	var old_alpha := player.modulate.a
	var old_can_move: bool = body.can_move
	body.can_move = false
	body.moving = false
	body.target_position = body.global_position

	var tree := get_tree()
	var fade := tree.current_scene.get_node_or_null("FadeLayer")
	if fade != null:
		if fade_player and "fade_duration" in fade:
			var duration := maxf(0.0, float(fade.get("fade_duration")))
			var tween := player.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			tween.tween_property(player, "modulate:a", 0.0, duration * player_fade_ratio)
		await fade.fade_out()

	var previous_spawn := Global.next_spawn_id
	Global.next_spawn_id = target_spawn_id
	var err := tree.change_scene_to_file(target_scene)
	if err == OK:
		return

	Global.next_spawn_id = previous_spawn
	if is_instance_valid(player):
		player.modulate.a = old_alpha
		body.can_move = old_can_move
		player.remove_meta(&"_s7_portal_busy")
	is_transitioning = false
	if is_instance_valid(fade):
		fade.fade_in()
	push_error("Portal: %s — %s" % [target_scene, error_string(err)])
