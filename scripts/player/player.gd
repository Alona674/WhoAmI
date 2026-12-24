
extends CharacterBody2D

@export var speed: float = 300.0
@export var room_controls_prompt: bool = false
# Opt in per room; rooms with their own interaction flow keep the legacy path.
@export var unified_interactions: bool = false
var can_move: bool = true
var controls_reversed := false
var speed_multiplier := 1.0
var distance_walked := 0.0
const SOLES := [413, 415, 413, 408, 411, 409]

# Границы, в которых может ходить Михаил
@export var left_limit: float = 95.0
@export var right_limit: float = 2075.0
# Player.position is the feet position in every room.
@export var floor_y: float = 664.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var walk_sprite: AnimatedSprite2D = $WalkSprite
@onready var interaction_area: Area2D = $InteractionArea
var interaction_prompt: InteractionPrompt
var current_interactable: Area2D = null
var highlighted_interactable: Area2D = null

var front_texture = preload("res://art/paper/front.tres")
var back_texture = preload("res://art/paper/back.tres")
var left_texture = preload("res://art/characters/Michael_left.png")
var right_texture = preload("res://art/characters/Michael_right.png")


@onready var step_sound := AudioStreamPlayer.new()
var near_sound: AudioStreamPlayer
var step_dist := 0.0
var source_x := -5000.0

func _ready() -> void:
	step_sound.stream = preload("res://audio/foley/boot.wav")
	step_sound.volume_db = -14
	add_child(step_sound)
	var sources := {"LivingRoom":[230,preload("res://audio/foley/hearth.wav")],"Kitchen":[1460,preload("res://audio/foley/tick.wav")],"Parents":[577,preload("res://audio/foley/tick.wav")]}
	if get_parent().name in sources and DisplayServer.get_name()!="headless":
		var pair: Array = sources[get_parent().name]
		source_x = pair[0]
		near_sound = AudioStreamPlayer.new()
		near_sound.stream = pair[1]
		near_sound.volume_db = -80
		add_child(near_sound)
		near_sound.finished.connect(_repeat_nearby)
		near_sound.play()
	preload("res://scripts/core/paper_stage.gd").new().mount(self)
	global_position.y = floor_y
	if walk_sprite != null:
		walk_sprite.hide()
		var frames := SpriteFrames.new()
		frames.add_animation("walk_right")
		frames.set_animation_speed("walk_right", 10.0)
		for index in [0, 1, 2, 4, 5, 6]:
			frames.add_frame("walk_right", load("res://art/paper/stride%d.tres" % index))
		walk_sprite.sprite_frames = frames
		walk_sprite.animation = "walk_right"
		walk_sprite.position = Vector2(0, -162)
		walk_sprite.scale = Vector2.ONE * 0.81
	sprite.scale = Vector2.ONE * 0.677
	sprite.texture = front_texture

	sprite.show()
	var current_scene = get_parent()
	interaction_prompt = current_scene.find_child("InteractionPrompt", true, false) as InteractionPrompt
	if interaction_prompt == null:
		interaction_prompt = preload("res://scenes/ui/interaction_prompt.tscn").instantiate() as InteractionPrompt
		var ui_layer = current_scene.get_node_or_null("InteractionUI")
		if ui_layer == null:
			ui_layer = current_scene.get_node_or_null("UILayer")
		if ui_layer == null:
			ui_layer = CanvasLayer.new()
			ui_layer.name = "InteractionUI"
			current_scene.add_child.call_deferred(ui_layer)
		ui_layer.add_child.call_deferred(interaction_prompt)
	interaction_prompt.hide()

	if not GameState.has_pending_player_position:
		return

	if current_scene.scene_file_path != GameState.saved_scene:
		return

	global_position = GameState.saved_player_position
	# Older saves used a sprite-origin position instead of the floor anchor.
	global_position.y = floor_y
	GameState.has_pending_player_position = false


var greeting := false
var scripted_pose := false

func greet() -> void:
	greeting = true
	var pose := Sprite2D.new()
	pose.texture = preload("res://art/paper/wave.tres")
	pose.flip_h = true
	pose.scale = sprite.scale
	pose.position = sprite.position
	pose.modulate.a = 0.0
	add_child(pose)
	var wave := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	wave.tween_property(pose, "modulate:a", 1.0, 0.19)
	wave.parallel().tween_property(sprite, "modulate:a", 0.0, 0.19)
	wave.tween_callback(func():
		sprite.texture = pose.texture
		sprite.flip_h = true)
	wave.tween_property(pose, "rotation", -0.035, 0.24)
	wave.tween_property(pose, "rotation", 0.0, 0.32)
	wave.tween_interval(0.38)
	wave.tween_callback(func():
		sprite.texture = front_texture
		sprite.flip_h = false)
	wave.tween_property(pose, "modulate:a", 0.0, 0.19)
	wave.parallel().tween_property(sprite, "modulate:a", 1.0, 0.19)
	await wave.finished
	pose.queue_free()
	greeting = false

var scripted_travel := 0.0

func scripted_step(x: float) -> void:
	scripted_travel = x - position.x
	distance_walked += absf(scripted_travel)
	position.x = x

func _physics_process(delta: float) -> void:
	global_position.y = floor_y
	if source_x>0:
		near_sound.volume_db = linear_to_db(maxf(0.0001,clampf(1-absf(global_position.x-source_x)/617,0,1)*0.68))
	if not can_move:
		interaction_prompt.hide()
		velocity = Vector2.ZERO
		_update_mikhail_animation(scripted_travel)
		scripted_travel = 0.0
		move_and_slide()
		return

	var direction := Input.get_axis("move_left", "move_right")

	if SvetikWorld.timed()=="gust":
		direction += 0.49*sin(float(GameState.flags.seconds)*3.2)
	if SvetikWorld.timed()=="shuffle" and int(float(GameState.flags.seconds)/2)%2==0:
		direction *= -1
	if controls_reversed:
		direction *= -1.0
	var previous_x := global_position.x
	var acceleration := 2300.0 if direction else 3200.0
	if SvetikWorld.timed() == "skates": acceleration = 880.0 if direction else 510.0
	if SvetikWorld.timed() == "stutter" and fmod(float(GameState.flags.seconds),1.45) < 0.36:
		direction = 0.0
		acceleration = 6000.0
	velocity.x = move_toward(velocity.x, direction * speed * speed_multiplier, delta * acceleration)
	velocity.y = 0

	move_and_slide()

	# Не даём Михаилу выйти за границы комнаты
	global_position.x = clamp(
		global_position.x,
		left_limit,
		right_limit
	)

	var travel := global_position.x - previous_x
	distance_walked += absf(travel)
	step_dist += absf(travel)
	if step_dist >= 93:
		step_dist = 0
		step_sound.pitch_scale = randf_range(0.93,1.08)
		if DisplayServer.get_name()!="headless": step_sound.play()
	_update_mikhail_animation(travel)
	_update_interaction_target()
	
func _update_mikhail_animation(direction: float) -> void:
	if greeting or scripted_pose:
		return
	# Если в комнате нет WalkSprite, используем старые изображения
	if walk_sprite == null:
		sprite.show()

		if direction < 0:
			sprite.texture = left_texture
		elif direction > 0:
			sprite.texture = right_texture
		else:
			sprite.texture = front_texture

		return

	if absf(direction) > 0.01:
		sprite.hide()
		walk_sprite.show()
		walk_sprite.flip_h = direction < 0
		# Two planted steps per cycle. Skip the two exaggerated high-knee poses.
		var phase := fmod(distance_walked / 255.0, 1.0)
		var frame := int(phase * 6.0)
		walk_sprite.frame = frame
		walk_sprite.position.y = -(float(SOLES[frame]) - 212.0) * walk_sprite.scale.y
	else:
		walk_sprite.hide()
		sprite.show()
		sprite.texture = front_texture
		sprite.position.y = -160.0

func _input(event: InputEvent) -> void:
	if unified_interactions:
		return
	if not can_move:
		return
	if event.is_action_pressed("interact") and not event.is_echo():
		# Leave E to the door handler when standing in a doorway.
		for object in interaction_area.get_overlapping_areas():
			if object.has_method("interact_with_door") and object.player_nearby:
				return
		if current_interactable != null:
			if current_interactable.has_method("interact"):
				current_interactable.interact()


func _unhandled_input(event: InputEvent) -> void:
	if not unified_interactions or not can_move or get_tree().paused:
		return
	if event.is_action_pressed("interact") and not event.is_echo():
		_update_interaction_target()
		if is_instance_valid(current_interactable):
			get_viewport().set_input_as_handled()
			current_interactable.interact()


func _update_interaction_target() -> void:
	var objects := interaction_area.get_overlapping_areas()
	var nearest_object: Area2D = null
	var nearest_distance: float = INF
	var nearest_priority: int = -2147483648

	for object in objects:
		if not object.is_visible_in_tree() or not object.has_method("interact"):
			continue
		if object.has_method("interact_with_door") and not object.player_nearby:
			continue

		var distance := global_position.distance_to(
			object.global_position
		)
		if unified_interactions or room_controls_prompt:
			# In these rooms the player moves along the floor, while objects
			# sit at different heights and may have an offset collision shape.
			distance = absf(global_position.x - _get_interaction_position(object).x)

		var priority: int = object.interaction_priority if object is InteractableBase else 0
		# A nearby companion must not take E away from room objects.
		if priority > nearest_priority or (priority == nearest_priority and distance < nearest_distance):
			nearest_object = object
			nearest_distance = distance
			nearest_priority = priority

	highlighted_interactable = nearest_object
	current_interactable = nearest_object

	if room_controls_prompt:
		return

	show_interaction_prompt(current_interactable)


func _get_interaction_position(target: Area2D) -> Vector2:
	for child in target.get_children():
		if child is CollisionShape2D and child.shape != null and not child.disabled:
			return child.global_transform * child.shape.get_rect().get_center()
	return target.global_position


func show_interaction_prompt(target: Area2D, object_name: String = "", action_name: String = "") -> void:
	if not is_instance_valid(interaction_prompt) or not interaction_prompt.is_node_ready():
		return

	if not is_instance_valid(target):
		interaction_prompt.hide_prompt()
		return

	if object_name.is_empty():
		object_name = str(target.get("interaction_name"))
	if action_name.is_empty():
		action_name = str(target.get("interaction_action"))

	interaction_prompt.show_prompt(object_name, action_name)
	interaction_prompt.set_action_visible(GameState.interaction_hints_enabled)

	var camera := get_viewport().get_camera_2d()
	if camera != null:
		camera.force_update_scroll()

	interaction_prompt.position_above(_get_prompt_position(target))

func _get_prompt_position(target: Area2D) -> Vector2:
	var anchor := target.get_node_or_null("InteractionPromptAnchor") as Node2D
	if anchor != null:
		return anchor.get_global_transform_with_canvas().origin
	for child in target.get_children():
		if child is Sprite2D and child.is_visible_in_tree() and child.texture != null:
			var sprite_rect: Rect2 = child.get_rect()
			return child.get_global_transform_with_canvas() * Vector2(sprite_rect.get_center().x, sprite_rect.position.y)
	for child in target.get_children():
		if child is CollisionShape2D and child.shape != null and not child.disabled:
			var shape_rect: Rect2 = child.shape.get_rect()
			return child.get_global_transform_with_canvas() * Vector2(shape_rect.get_center().x, shape_rect.position.y)
	return target.get_global_transform_with_canvas().origin

func _repeat_nearby() -> void:
	if is_inside_tree() and near_sound: near_sound.play()

func _exit_tree() -> void:
	if is_instance_valid(near_sound): near_sound.stop()
	if is_instance_valid(step_sound): step_sound.stop()
