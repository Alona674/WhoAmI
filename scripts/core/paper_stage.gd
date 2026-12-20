extends Node2D

var wave: Texture2D
var player: CharacterBody2D
var room: Node
var shadow: Sprite2D
var second: Sprite2D
var parent_shadow: Sprite2D
var adult: Sprite2D
var history: Array[Dictionary] = []
var age := 0.0
var window_x := 0.0
var local_light_x := -1.0
var fill: Sprite2D
var parent_fill: Sprite2D
var ink := ShaderMaterial.new()

func mount(actor: CharacterBody2D) -> void:
	name = "PaperStage"
	player = actor
	room = actor.get_parent()
	actor.add_child(self)
	ink.shader = preload("res://scripts/effects/bedroom_shadow.gdshader")
	# Emitter centres in scene coordinates, after scaling the backdrop.
	window_x = {"Bedroom":1989.0, "Kitchen":114.0, "Bathroom":155.0,
		"corridor":396.0, "LivingRoom":984.0, "Yard":3600.0}.get(room.name, 984.0)
	local_light_x = {"Bedroom":1374.0, "corridor":1405.0, "LivingRoom":230.0}.get(room.name, -1.0)
	if local_light_x >= 0:
		fill = silhouette()
	shadow = silhouette()
	second = silhouette()
	second.hide()
	adult = room.get_node_or_null("PapaArt") as Sprite2D
	if adult == null:
		adult = room.get_node_or_null("Mama/Sprite2D") as Sprite2D
	if adult:
		parent_shadow = silhouette()
		if fill:
			parent_fill = silhouette()
	call_deferred("_dress")

func silhouette() -> Sprite2D:
	var shape := Sprite2D.new()
	shape.material = ink
	shape.z_as_relative = false
	shape.z_index = -2
	add_child(shape)
	return shape

func _dress() -> void:
	if room.name != "Kitchen":
		return
	# Node, atlas cell, width, opaque base in texels, local surface, shadow width.
	for data in [
		["Chest", "chest", 120, 94, 33, 100],
		["Scales", "scales", 136, 107, 51, 84],
		["Jug", "jug", 119, 110, 50, 49],
		["Pan", "pan", 107, 96, 35, 63],
		["Salt", "kitchen_salt", 55, 108, 24, 42],
		["Sugar", "kitchen_sugar", 55, 108, 24, 42]]:
		var prop := room.get_node(data[0]) as Node2D
		var item := prop.get_node("Sprite2D") as Sprite2D
		item.texture = load("res://art/paper/" + data[1] + ".tres")
		item.scale = Vector2.ONE * float(data[2]) / item.texture.get_width()
		item.position.y = float(data[4]) - float(data[3]) * item.scale.y
		var contact := prop.get_node("ContactShadow") as Sprite2D
		contact.position = Vector2(3, data[4])
		contact.scale = Vector2(float(data[5]) / contact.texture.get_width(), 0.32)
		apply_cutout(item)

static func apply_cutout(item: Sprite2D) -> bool:
	var atlas := item.texture as AtlasTexture
	if not atlas or not atlas.atlas.resource_path.ends_with("props.png"):
		return false
	var cut := ShaderMaterial.new()
	cut.shader = preload("res://scripts/effects/cutout.gdshader")
	item.material = cut
	return true

var fright := 0.0

func scare() -> void:
	var motion := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	motion.tween_property(self, "fright", 1.0, 0.62)
	motion.tween_interval(0.82)
	motion.tween_property(self, "fright", 0.0, 0.48)

func _process(delta: float) -> void:
	age += delta
	var walking: bool = player.walk_sprite.visible
	var tex: Texture2D = player.sprite.texture
	var flip: bool = player.sprite.flip_h
	if walking:
		var step: AnimatedSprite2D = player.walk_sprite
		tex = step.sprite_frames.get_frame_texture(step.animation, step.frame)
		flip = step.flip_h
	history.append({"x":player.global_position.x,"time":age})
	var delay := 0.3 * fright
	while history.size() > 1 and history[1].time <= age - delay:
		history.pop_front()
	var pose := history[0]
	var gesture := fright > 0.48
	# Delay only the upper body's lean. The feet follow the current frame.
	var source: Node2D = player.walk_sprite if walking else player.sprite
	if gesture and not wave:
		wave = load("res://art/paper/wave.tres")
	shadow.texture = wave if gesture else tex
	shadow.flip_h = flip
	var lag := clampf(float(pose.x) - player.global_position.x, -65.0, 65.0)
	var doubled := GameState.get_flag("greed_double")
	second.visible = doubled
	shadow.visible = doubled or not GameState.get_flag("greed_pledge") or GameState.get_flag("greed_paid")
	if fill:
		fill.visible = shadow.visible and not doubled
	if doubled:
		# The hearth is to the left, Svetik is hovering to the right.
		second.texture = tex
		second.flip_h = flip
		for shape in [shadow, second]:
			shape.modulate.a = 0.87
		_floor_projection(shadow, source, player.global_position, Vector2(192, 65))
		_floor_projection(second, source, player.global_position, Vector2(-175, 65))
	elif shadow.visible:
		_cast(shadow, fill, source, player.global_position, fright, lag)
	if is_instance_valid(adult):
		parent_shadow.visible = adult.is_visible_in_tree()
		if parent_fill:
			parent_fill.visible = parent_shadow.visible
		if parent_shadow.visible:
			parent_shadow.texture = adult.texture
			parent_shadow.flip_h = adult.flip_h
			var soles := adult.global_position + Vector2(0, 157 if adult.name == "PapaArt" else 174)
			_cast(parent_shadow, parent_fill, adult, soles, 0.0, 0.0)
			parent_shadow.modulate.a *= adult.get_parent().modulate.a
			if parent_fill:
				parent_fill.modulate.a *= adult.get_parent().modulate.a

func _cast(sun: Sprite2D, lamp: Sprite2D, source: Node2D, feet: Vector2, scare_amount: float, lag: float) -> void:
	var dx := feet.x - window_x
	var outside := room.name == "Yard"
	var depth := 32.0 if feet.y > 650 else 43.0
	var reach := Vector2(clampf(dx * 0.36, -190.0, 190.0), depth)
	sun.modulate.a = 0.3 + 0.3 * (1.0 - smoothstep(410.0, 1700.0, absf(dx)))
	if outside:
		reach = Vector2(-236, 43)
		sun.modulate.a = 0.59
	reach = reach.lerp(Vector2(174 + lag, -385), scare_amount)
	sun.modulate.a += 0.34 * scare_amount
	_floor_projection(sun, source, feet, reach)
	if lamp:
		var offset := feet.x - local_light_x
		lamp.texture = sun.texture
		lamp.flip_h = sun.flip_h
		lamp.modulate.a = 0.47 * (1.0 - smoothstep(60.0, 570.0, absf(offset))) * (1.0 - scare_amount)
		_floor_projection(lamp, source, feet, Vector2(offset * 0.46, depth + 5.0))

func _floor_projection(shape: Sprite2D, source: Node2D, feet: Vector2, reach: Vector2) -> void:
	var h := float(shape.texture.get_height())
	var across := Vector2(source.global_scale.x, 0)
	var up := -reach * source.global_scale.y / 300.0
	var base := (feet.y - source.global_position.y) / source.global_scale.y
	shape.global_transform = Transform2D(across, up, Vector2(source.global_position.x, feet.y) - up * minf(base, h * 0.5))
