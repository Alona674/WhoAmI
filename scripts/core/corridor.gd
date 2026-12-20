
extends Node2D

@onready var player = $Player
@onready var walk_shape = $WalkableArea/WalkCollisionShape2D
@onready var camera: Camera2D = $Player/Camera2D
@onready var camera_shape: CollisionShape2D = $CameraArea/CameraCollisionShape2D
@onready var pause_menu = $UILayer/PauseMenu
@onready var dialogue_manager = $DialogueManager

@export var player_left_offset: float = 0.0
@export var player_right_offset: float = 0.0



func _ready() -> void:
	_end_wall()
	SvetikWorld.restore_room(self)
	if GameState.next_spawn_point != "":
		var spawn_point = get_node_or_null(GameState.next_spawn_point)
		if spawn_point != null:
			player.global_position = spawn_point.global_position
		GameState.next_spawn_point = ""

	var rect = walk_shape.shape as RectangleShape2D

	if rect == null:
		return

	# Границы движения Михаила
	var half_width = rect.size.x * walk_shape.global_transform.x.length() / 2.0
	var center_x = walk_shape.global_position.x

	var left_edge = center_x - half_width
	var right_edge = center_x + half_width

	player.left_limit = left_edge + player_left_offset
	player.right_limit = right_edge - player_right_offset

	# Границы камеры из CameraArea
	var camera_rect = camera_shape.shape as RectangleShape2D

	if camera_rect == null:
		return

	var camera_half_width = camera_rect.size.x * camera_shape.global_transform.x.length() / 2.0
	var camera_center_x = camera_shape.global_position.x

	var camera_left_edge = camera_center_x - camera_half_width
	var camera_right_edge = camera_center_x + camera_half_width

	camera.limit_left = roundi(camera_left_edge)
	camera.limit_right = roundi(camera_right_edge)
	camera.limit_smoothed = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		player.interaction_prompt.hide_prompt()
		if pause_menu.visible:
			pause_menu.hide()
			get_tree().paused = false
		else:
			pause_menu.show()
			get_tree().paused = true

		get_viewport().set_input_as_handled()



func interact_item(item_id: String) -> void:
	match item_id:
		"chair":
			dialogue_manager.show_dialogue("Михаил", "Можно немного передохнуть.")

		"picture":
			dialogue_manager.show_dialogue("Михаил", "Интересно, что это за место.")

		"flowers":
			dialogue_manager.show_dialogue("Михаил", "Какие красивые цветы.")

		"globe":
			dialogue_manager.show_dialogue("Михаил", "Мы живём на этом шаре?")


# Compress the original exit into the receding left wall. The latch remains
# inside the same Area2D so saves from the yard still land next to it.
func _end_wall() -> void:
	# Narrow strips keep the horizontal planks straight in perspective.
	var wall := Polygon2D.new()
	wall.texture = $background.texture
	wall.z_index = -4
	var vertices := PackedVector2Array()
	var coords := PackedVector2Array()
	var strips: Array[PackedInt32Array] = []
	for i in range(25):
		var a := i / 24.0
		vertices.append(Vector2(253*a, -80+149*a))
		vertices.append(Vector2(253*a, 676-64*a))
		coords.append(Vector2(255*a, 97))
		coords.append(Vector2(255*a, 620))
		var j := i * 2
		if i > 0:
			strips.append(PackedInt32Array([j-2, j, j+1, j-1]))
	wall.polygon = vertices
	wall.polygons = strips
	wall.uv = coords
	wall.color = Color("c2b1af")
	add_child(wall)
	var trim := Line2D.new()
	trim.points = PackedVector2Array([Vector2(0,-80),Vector2(253,69),Vector2(253,612),Vector2(0,676)])
	trim.width = 9
	trim.default_color = Color("382634")
	trim.z_index = -3
	add_child(trim)
