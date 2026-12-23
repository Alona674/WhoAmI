extends Node2D

const FLAME_COLORS := [Color("de5625cc"), Color("ffac38dd"), Color("ffe194")]
var elapsed := 0.0
var haunted := false
var heat := 0.0
var flare := 0.0

func _ready() -> void:
	z_index = -1
	var glow := GradientTexture2D.new()
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(1, 0.5)
	glow.gradient = Gradient.new()
	glow.gradient.colors = PackedColorArray([Color("ffa235bb"), Color("fe661100")])
	var halo := Sprite2D.new()
	halo.name = "Glow"
	halo.texture = glow
	halo.material = CanvasItemMaterial.new()
	halo.material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	add_child(halo)

func _process(delta: float) -> void:
	elapsed += delta
	flare = move_toward(flare, 0.0, delta * 0.53)
	heat = move_toward(heat, 1.0 if haunted else flare, delta * 2.8)
	$Glow.scale = Vector2.ONE * (6.2 + sin(elapsed*12.0)*0.23 + heat*4.0)
	$Glow.position.y = -43 - heat*42
	if haunted:
		var apparition := get_node("../FireSilhouette") as Sprite2D
		apparition.rotation = 0.034 * sin(elapsed * 3.2)
		apparition.position.x = 239 + 9 * sin(elapsed * 2.5)
	queue_redraw()

func _draw() -> void:
	for i in range(7):
		var x := (i - 3) * 19.0
		var t := elapsed * 6.0 + i * 2.31
		var length := (96.0 - absf(x)*0.98) * (1.0 + heat * 1.6 + 0.17*sin(t) + 0.1*sin(t*2.7))
		for layer in range(3):
			var curve := PackedVector2Array()
			for j in range(25):
				var u := 1.0 - absf(j - 12) / 12.0
				var breadth := (22.0 - layer * 5.0) * pow(1.0-u, 0.78) * signf(j-12)
				var drift := 14.0*u*sin(t-6.0*u) + 6.0*u*sin(t*1.6-3.0*u)
				curve.append(Vector2(x+breadth+drift, -u*length*(1.0-layer*0.29)))
			draw_colored_polygon(curve, FLAME_COLORS[layer])
