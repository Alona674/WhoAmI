
extends Node2D

@onready var player = $Player
@onready var walk_shape = $WalkableArea/WalkCollisionShape2D
@onready var camera: Camera2D = $Player/Camera2D
@onready var camera_shape: CollisionShape2D = $CameraArea/CameraCollisionShape2D
@onready var pause_menu = $UILayer/PauseMenu
@onready var dialogue_manager = $DialogueManager

@export var player_left_offset: float = 0.0
@export var player_right_offset: float = 0.0



var busy := false
var latch: Node2D

func _mount_latch() -> void:
	latch = Node2D.new()
	latch.position = Vector2(181,330)
	latch.z_index = -1
	add_child(latch)
	for info in [[11,Color("3c211f"),0],[7,Color("8b5132"),0],[2,Color("e7a45e"),-3]]:
		var rod := Line2D.new()
		rod.points = PackedVector2Array([Vector2(-30,info[2]),Vector2(34,info[2])])
		rod.default_color = info[1]
		rod.width = info[0]
		latch.add_child(rod)
	for x in [-22,2,25]:
		var handle := Line2D.new()
		handle.points = PackedVector2Array([Vector2(x,-10),Vector2(x,10)])
		handle.width = 6
		handle.default_color = Color("422723")
		latch.add_child(handle)
	$Door.interaction_action = "Выстрелить в замок"

func release_latch(shot := false) -> void:
	if not is_instance_valid(latch): return
	if shot:
		var burn := create_tween().set_parallel()
		burn.tween_property(latch,"modulate",Color("fff3aa00"),0.31).from(Color(3,2,1))
		burn.tween_property(latch,"position:y",385.0,0.31)
		burn.tween_property(latch,"rotation",1.3,0.31)
		await burn.finished
	else:
		return
	GameState.set_flag("latch_open")
	latch.queue_free()
	$Door.interaction_action = "Выйти"

func _ready() -> void:
	if GameState.get_flag("parents_exposed") and not GameState.get_flag("latch_open"):
		_mount_latch()
	if GameState.get_flag("parents_exposed") and not GameState.get_flag("escaped_grip"):
		busy = true
		player.can_move = false
		_intercept.call_deferred()
	elif GameState.get_flag("parents_exposed"):
		var fight := preload("res://scripts/core/intercept.gd").new()
		add_child(fight)
		fight.resume_fight(player)
	SvetikWorld.restore_room(self)
	var globe := preload("res://scripts/interaction/keepsake.gd").new()
	globe.mount(self,"Глобус",Vector2(935,408),_globe)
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
	if not busy and event.is_action_pressed("ui_cancel") and not event.is_echo():
		player.interaction_prompt.hide_prompt()
		if pause_menu.visible:
			pause_menu.hide()
			get_tree().paused = false
		else:
			pause_menu.show()
			get_tree().paused = true

		get_viewport().set_input_as_handled()



func _globe() -> void:
	if busy: return
	busy = true
	await _line("Михаил","Тут у реки дырочка. Мы с папой отмечали наши походы пуговицами. Синяя была мостом.")
	if GameState.has_item("old_button"):
		var answer := await ChapterChoice.choose(self,"Вставить пуговицу в гнездо у реки?",[{"id":"pin","text":"Надавить на неё"}])
		if answer == "pin":
			await _line("Михаил","Щёлкнуло! Внутри карта. От нашего двора к ручью проведены два пути. Короткий через мост папа зачеркнул.")
			await _line("Михаил · про себя","А на обороте папиной рукой «Если я замешкаюсь, капитан, иди вдоль воды. Я догоню».")
			if not GameState.get_flag("river_map"):
				GameState.set_flag("river_map")
				GameState.journal_event("Синяя пуговица открыла глобус. У Миши теперь есть карта тропы вдоль ручья.")
	elif not GameState.get_flag("river_map"):
		await _line("Михаил · про себя","Старые пуговицы складывали в верхний ящик комода под лампой.")
	busy = false

func _line(who: String, words: String) -> void:
	dialogue_manager.show_dialogue(who,words)
	await dialogue_manager.dialogue_closed

func _intercept() -> void:
	var scene := preload("res://scripts/core/intercept.gd").new()
	add_child(scene)
	await scene.play(player,dialogue_manager)
	GameState.set_flag("escaped_grip")
	GameState.objective("Пока дверь открыта","Выйди в левую дверь коридора." if GameState.get_flag("latch_open") else "Заряди бластер и сбей замок на левой двери коридора.")
	GameState.journal_event("Они сцепились из-за Миши. Он вырвался сам, пока оба кричали «мой».")
	player.can_move = true
	busy = false
