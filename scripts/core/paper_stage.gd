extends Node2D

const WAVE := preload("res://art/paper/wave.tres")
var player: CharacterBody2D
var room: Node
var shadow: Sprite2D
var second: Sprite2D
var parent_shadow: Sprite2D
var adult: Sprite2D
var history: Array[Dictionary] = []
var age := 0.0
var ink := ShaderMaterial.new()

func mount(actor: CharacterBody2D) -> void:
	name = "PaperStage"
	player = actor
	room = actor.get_parent()
	actor.add_child(self)
	ink.shader = preload("res://scripts/effects/ink.gdshader")
	shadow = silhouette()
	second = silhouette()
	second.hide()
	adult = room.get_node_or_null("PapaArt") as Sprite2D
	if adult == null:
		adult = room.get_node_or_null("Mama/Sprite2D") as Sprite2D
	if adult:
		parent_shadow = silhouette()
	second = silhouette()
	second.hide()
	call_deferred("_dress")

func silhouette() -> Sprite2D:
	var shape := Sprite2D.new()
	shape.material = ink
	shape.z_as_relative = false
	shape.z_index = -2
	add_child(shape)
	return shape

func _dress() -> void:
	for data in [
		["Chest/Sprite2D","chest",120,-1,0],
		["Scales/Sprite2D","scales",136,-1,0],
		["Jug/Sprite2D","jug",127,-1,0],
		["Pan/Sprite2D","pan",107,-1,0],
		["Salt/Sprite2D","kitchen_salt",55,-1,0],
		["Sugar/Sprite2D","kitchen_sugar",55,-1,0]]:
		var item := room.get_node_or_null(data[0]) as Sprite2D
		if not item:
			continue
		item.texture = load("res://art/paper/" + data[1] + ".tres")
		item.global_scale = Vector2.ONE * float(data[2]) / item.texture.get_width()
		# Contact points measured at the opaque base, relative to each atlas cell.
		var bases := {"chest": 94, "scales": 107, "jug": 110, "pan": 96, "kitchen_salt": 108, "kitchen_sugar": 108}
		if bases.has(data[1]):
			# Keep the offset local when Svetik restores a moved object.
			var offsets := {"chest":33, "scales":51, "jug":50, "pan":35, "kitchen_salt":24, "kitchen_sugar":24}
			var surface := (item.get_parent() as Node2D).global_position.y + float(offsets[data[1]])
			item.global_position.y = surface - float(bases[data[1]]) * item.global_scale.y
			var contact := item.get_parent().get_node_or_null("ContactShadow") as Sprite2D
			if contact:
				contact.global_position.y = surface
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
	shadow.texture = WAVE if gesture else tex
	shadow.flip_h = flip
	var lag := clampf(float(pose.x) - player.global_position.x, -65.0, 65.0)
	if room.name == "Bedroom":
		room.cast_bedroom_shadows(self, source, lag)
		return
	var side := 1.0 if room.name in ["Kitchen","Bathroom","corridor"] else -1.0
	project_shadow(shadow, source, (0.466 if walking else 0.459), side * (111.0 - 312.0 * fright) + lag)
	second.visible = GameState.get_flag("greed_double")
	shadow.visible = second.visible or not GameState.get_flag("greed_pledge") or GameState.get_flag("greed_paid")
	if second.visible:
		second.texture = tex
		second.flip_h = flip
		project_shadow(second, source, 0.459, -side * 163.0)
	if is_instance_valid(adult):
		parent_shadow.visible = adult.is_visible_in_tree()
		parent_shadow.texture = adult.texture
		parent_shadow.flip_h = adult.flip_h
		project_shadow(parent_shadow, adult, 0.47 if adult.name == "PapaArt" else 0.48, side * 135.0)
		parent_shadow.modulate.a = adult.get_parent().modulate.a

func project_shadow(shape: Sprite2D, source: Node2D, base: float, reach: float) -> void:
	var height := float(shape.texture.get_height())
	var size := source.global_scale
	var foot := source.to_global(Vector2(0, height * base))
	var vertical := Vector2(-reach / height, size.y * (1.13 + (fright * 0.55 if shape == shadow else 0.0)))
	shape.global_transform = Transform2D(Vector2(size.x, 0), vertical, foot - vertical * height * base)
