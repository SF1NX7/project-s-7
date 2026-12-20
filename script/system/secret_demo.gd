extends "res://script/world/world.gd"
## Only attached to the two example maps. No game autoload.
## Включить планировку Закулисья вместо комнаты с плитами. Только для демонстрационных карт.
@export var backrooms := false
var walls: Array[Vector2i] = []

func _ready() -> void:
	super()
	$Ground.hide()
	$AmbientEffects.hide()
	$Blocked.hide()
	$LocationLightning.color = Color.WHITE
	var ts := TileSet.new()
	ts.tile_size = Vector2i(32,32)
	var atlas := TileSetAtlasSource.new()
	var img := Image.create_empty(32,32,false,Image.FORMAT_RGBA8)
	atlas.texture = ImageTexture.create_from_image(img)
	atlas.texture_region_size = Vector2i(32,32)
	ts.add_source(atlas,0)
	atlas.create_tile(Vector2i.ZERO)
	$Blocked.tile_set = ts
	for y in range(-4,5):
		for x in range(-8,9):
			if abs(x)==8 or abs(y)==4 or (backrooms and x in [-5,-2,2,5] and abs(y)<=2 and y != (1 if x<0 else -1)):
				var cell := Vector2i(x,y)
				walls.append(cell)
				$Blocked.set_cell(cell,0,Vector2i.ZERO)
	queue_redraw()

func _draw() -> void:
	var base := Color("827137" if backrooms else "30374b")
	var trim := Color("d6c06e" if backrooms else "7194a0")
	for y in range(-4,5):
		for x in range(-8,9):
			var pos := Vector2(x,y)*32
			draw_rect(Rect2(pos,Vector2(32,32)),base.darkened(0.06 if (x+y)%2 else 0.0))
			draw_rect(Rect2(pos,Vector2(32,32)),base.darkened(.18),false,1)
			if Vector2i(x,y) in walls:
				draw_rect(Rect2(pos,Vector2(32,32)),trim.darkened(.55))
				draw_rect(Rect2(pos,Vector2(32,26)),trim)
				for k in range(0,32,4):
					draw_rect(Rect2(pos+Vector2(k,4),Vector2(2,20)),trim.darkened(.13))
				draw_rect(Rect2(pos,Vector2(32,3)),trim.lightened(.32))
				draw_rect(Rect2(pos+Vector2(0,24),Vector2(32,3)),trim.darkened(.26))
	if not backrooms:
		for x in [-3,0,3]:
			var p := Vector2(32*x+16,16)
			draw_circle(p,13,Color("151e30"))
			draw_arc(p,11,0,TAU,24,Color("cda765"),2)
			for i in range(1+(x+3)/3): draw_rect(Rect2(p+Vector2(-2+x/-1.0+4*i-3,-4),Vector2(2,8)),Color("fedfa2"))
		draw_line(Vector2(15,-125),Vector2(17,-102),Color("252133"),2)
	else:
		draw_rect(Rect2(4,130,24,29),Color("251d20"))
		draw_rect(Rect2(6,132,20,3),Color("90fabb"))
		draw_rect(Rect2(230, -120,20,14),Color("693116"))
		draw_rect(Rect2(230,-116,20,3),Color("fff69a"))
