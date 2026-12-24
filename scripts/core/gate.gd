extends Node2D

const PATH := preload("res://art/paper/river_path.png")
var wood: Texture2D
var angle := 0.0:
	set(value):
		angle = value
		queue_redraw()

# Left hinge at x=1009. Project the arched plank and braces from the original yard.
func _project(p: Vector2) -> Vector2:
	var x := p.x-1009.0
	var perspective := 1.0/(1.0+x*sin(angle)/775.0)
	return Vector2(1009+x*cos(angle)*perspective, 424+(p.y-424)*perspective)

func _draw() -> void:
	var outline := PackedVector2Array([Vector2(1009,586),Vector2(1009,408),Vector2(1038,388),Vector2(1072,374),Vector2(1105,370),Vector2(1138,374),Vector2(1171,388),Vector2(1202,407),Vector2(1202,586)])
	var path_uv := PackedVector2Array()
	for p in outline:
		path_uv.append((p - Vector2(997,370))/216.0)
	draw_colored_polygon(outline,Color.WHITE,path_uv,PATH)
	var screen := PackedVector2Array()
	var uv := PackedVector2Array()
	for p in outline:
		screen.append(_project(p))
		uv.append(p/wood.get_size())
	var edge := PackedVector2Array([screen[7],screen[8],screen[8]+Vector2(8,0),screen[7]+Vector2(8,0)])
	draw_colored_polygon(edge,Color("54271b"))
	if absf(cos(angle)) > 0.01:
		draw_colored_polygon(screen,Color.WHITE.darkened(0.22*sin(angle)),uv,wood)
