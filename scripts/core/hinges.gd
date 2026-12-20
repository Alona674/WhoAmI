extends Node2D

var wood: Texture2D
var region: Rect2
var paired: bool
var motion: Tween
var angle := 0.0:
	set(value):
		angle = value
		queue_redraw()

func setup(texture: Texture2D, area: Rect2, double: bool) -> void:
	wood = texture
	region = area
	paired = double
	position = area.position

func swing(open: bool) -> Tween:
	if motion:
		motion.kill()
	motion = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	motion.tween_property(self, "angle", 1.38 if open else 0.0, 0.4)
	return motion

func _draw() -> void:
	if not wood or angle <= 0.0:
		return
	var w := region.size.x
	var h := region.size.y
	draw_rect(Rect2(0,0,w,h), Color("211924"))
	if paired:
		draw_texture_rect(preload("res://art/paper/wardrobe_lining.png"), Rect2(0,0,w,h), false)
	else:
		draw_rect(Rect2(0,h-50,w,50),Color("463039"))
	var span := w * 0.5 if paired else w
	for i in range(2 if paired else 1):
		var side := 1.0 if i == 0 else -1.0
		var hinge := Vector2(0 if i == 0 else w,0)
		var dx := span * cos(angle) * side
		var lift := sin(angle) * 13.0
		var edge := hinge + Vector2(dx, -lift)
		var quad := PackedVector2Array([hinge, edge, edge+Vector2(0,h+lift*2), hinge+Vector2(0,h)])
		var uv := PackedVector2Array()
		for p in [hinge, hinge+Vector2(span*side,0), hinge+Vector2(span*side,h), hinge+Vector2(0,h)]:
			uv.append((region.position+p)/wood.get_size())
		draw_colored_polygon(quad, Color.WHITE.darkened(angle*0.15), uv, wood)
		draw_line(quad[1],quad[2],Color("583325"),6)
