extends Node2D
@onready var player = $Player
@onready var mama = $Mama
@onready var svetik = $Svetik
@onready var dialogue_manager = $DialogueManager
@onready var prompt: InteractionPrompt = $UILayer/InteractionPrompt
@onready var diary = $UILayer/Diary
var scene_stage: int = 0
var busy: bool = false


var door := preload("res://scripts/core/hinges.gd").new()

var lamp_shadow: Sprite2D
var mother_lamp_shadow: Sprite2D

func _ready() -> void:
	var stage = player.get_node("PaperStage")
	lamp_shadow = stage.silhouette()
	mother_lamp_shadow = stage.silhouette()
	var shade := ShaderMaterial.new()
	shade.shader = preload("res://scripts/effects/bedroom_shadow.gdshader")
	for shape in [stage.shadow, stage.parent_shadow, lamp_shadow, mother_lamp_shadow]:
		shape.material = shade
	$Background.add_child(door)
	door.setup($Background.texture, Rect2(58, 205, 156, 370), false)
	svetik.visible = GameState.bedroom_intro_completed
	if not GameState.bedroom_intro_completed:
		get_tree().create_timer(0.55, false).timeout.connect(GameState.play_knocks)
		GameState.add_diary_quest("Тук-тук… тук", "Проверь шкаф в спальне. Там что-то стукнуло в ответ.")
	scene_stage = 3 if GameState.bedroom_intro_completed else 0
	var intro_fade: ColorRect = $IntroFade/Fade

	if GameState.intro_fade_pending:
		intro_fade.modulate.a = 1.0
		GameState.intro_fade_pending = false

		var tween := create_tween()
		tween.tween_property(intro_fade, "modulate:a", 0.0, 0.45)

		tween.tween_callback(intro_fade.queue_free)
	else:
		intro_fade.queue_free()
		
	SvetikWorld.restore_room(self)
	
	mama.hide()
	if GameState.next_spawn_point != "":
		var spawn = get_node_or_null(GameState.next_spawn_point)
		if spawn != null:
			player.global_position = spawn.global_position
		GameState.next_spawn_point = ""

func _process(_delta: float) -> void:
	if busy or not player.can_move or $UILayer/ContainerPanel.visible or $UILayer/PauseMenu.visible or $UILayer/WindowView.visible:
		prompt.hide()
		return
	if $CorridorDoor.player_nearby:
		player.show_interaction_prompt($CorridorDoor, "Коридор", "Войти")
	elif player.current_interactable != null:
		match player.current_interactable.name:
			"Wardrobe":
				player.show_interaction_prompt(player.current_interactable, "Шкаф", "Открыть")
			"Teddy":
				player.show_interaction_prompt(player.current_interactable, "Тедди", "Осмотреть")
			"Mama":
				player.show_interaction_prompt(player.current_interactable, "Мама", "Поговорить")
			"Svetik":
				player.show_interaction_prompt(player.current_interactable, "Светик", "Поговорить")
			"WindowArea":
				player.show_interaction_prompt(player.current_interactable, "Окно", "Посмотреть")
			_:
				player.show_interaction_prompt(player.current_interactable)
	else:
		prompt.hide()
		return

func can_talk_to_svetik() -> bool:
	return scene_stage == 3 and svetik.is_visible_in_tree()


func say(speaker: String, words: String) -> void:
	dialogue_manager.show_dialogue(speaker, words, speaker == "Светик")
	await dialogue_manager.dialogue_closed


func teddy_interacted() -> void:
	if busy:
		return

	if GameState.get_flag("collected_teddy"):
		return

	busy = true

	await say("Михаил", "Это Тедди. Это мой друг, с ним весело играть в шахматы. Я всегда побеждаю!")

	if can_talk_to_svetik():
		await say("Светик", "Ха, какая рухлядь. Миша, тебе стоит завести новых друзей.")
		await say("Михаил", "Но ведь мы с ним с самого детства.")

	# Добавляем Тедди в инвентарь.
	InventoryManager.add_item(
		"teddy",
		"Тедди",
		"Друг Михаила с самого детства.",
		"res://art/items/bedroom/Teddy.png"
	)

	GameState.set_flag("collected_teddy")

	# Убираем мишку с кровати.
	$Teddy.queue_free()

	busy = false
	player.can_move = true


func wardrobe_closed() -> void:
	if busy or scene_stage >= 2:
		return
	busy = true
	scene_stage = 2
	player.can_move = false
	await door.swing(true).finished
	var entrance_x := 130.0
	var stop_x := minf(285.0, player.position.x - 116.0)
	var floor_y: float = player.floor_y
	mama.position = Vector2(entrance_x, floor_y)
	mama.modulate.a = 0.0
	var mama_sprite: Sprite2D = mama.get_node("Sprite2D")
	mama_sprite.flip_h = false
	mama.show()
	var arrival = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	arrival.set_parallel().tween_property(mama, "modulate:a", 1.0, 0.45).set_delay(0.15)
	await arrival.tween_property(mama, "position", Vector2(stop_x, floor_y), 0.76).finished

	await say("Мама", "Проснулся, соня? Папа ищет короля с вашей партии. Загляни к нему в гостиную и заходи на кухню, поможешь с ужином.")
	player.can_move = false
	mama_sprite.flip_h = true
	var departure = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	departure.set_parallel().tween_property(mama, "modulate:a", 0.0, 0.32).set_delay(0.46)
	await departure.tween_property(
		mama,
		"position",
		Vector2(entrance_x, floor_y),
		0.8
	).finished

	mama.hide()
	mama.modulate.a = 1.0
	await door.swing(false).finished
	var landing := Vector2(player.position.x - 100, floor_y - svetik.flight_height)
	var start := Vector2(455, 395)
	var arc := Vector2(player.position.x + 82, floor_y - 470)
	svetik.position = start
	svetik.hover_phase = 0.0
	svetik.modulate.a = 0.0
	svetik.show()
	var entrance := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	entrance.tween_property(svetik, "modulate:a", 1.0, 0.48)
	entrance.tween_method(func(t: float):
		svetik.position = start.bezier_interpolate(arc, landing + Vector2(-60, -55), landing, t)
		svetik.hover_phase = TAU * t
		svetik.queue_redraw()
	, 0.0, 1.0, 1.45)
	await entrance.finished
	svetik.start_following()
	player.greet()
	await say("Михаил", "Эй… Привет. Ты откуда взялся?")
	await say("Светик", "Тук-тук… тук! Я Светик. А ты всегда прячешь шахматы от собственного папы?")
	GameState.bedroom_intro_completed = true
	GameState.svetik_has_appeared = true
	GameState.finish_diary_quest("Тук-тук… тук")
	GameState.add_diary_quest("До ужина", "Папа в гостиной ищет короля. Мама ждёт на кухне. Посмотри, кто стучал в окно.")
	GameState.journal_event("Миша поздоровался со мной, когда я вылетел из шкафа. Мы познакомились.")

	await say(
		"Михаил",
		"Я ничего не прятал… Надо посмотреть в окно. А тебя, Светик, позову на Tab."
	)

	scene_stage = 3
	busy = false
	player.can_move = true

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		prompt.hide()
		$UILayer/PauseMenu.show()
		get_tree().paused = true
		get_viewport().set_input_as_handled()


# Window and lamp anchors are in background pixels. Cast along the floor,
# downstage from the furniture, with a shorter falloff for the oil lamp.
func cast_bedroom_shadows(stage, source: Node2D, lag: float) -> void:
	var visible_shadow := not GameState.get_flag("greed_pledge") or GameState.get_flag("greed_paid")
	stage.shadow.visible = visible_shadow
	lamp_shadow.visible = visible_shadow
	if visible_shadow:
		_cast_pair(stage.shadow, lamp_shadow, source, player.global_position, stage.fright, lag)
	stage.parent_shadow.visible = mama.is_visible_in_tree()
	mother_lamp_shadow.visible = stage.parent_shadow.visible
	if stage.parent_shadow.visible:
		stage.parent_shadow.texture = stage.adult.texture
		stage.parent_shadow.flip_h = stage.adult.flip_h
		_cast_pair(stage.parent_shadow, mother_lamp_shadow, stage.adult, mama.global_position, 0.0, 0.0)
		stage.parent_shadow.modulate.a *= mama.modulate.a
		mother_lamp_shadow.modulate.a *= mama.modulate.a

func _cast_pair(sun: Sprite2D, lamp: Sprite2D, source: Node2D, feet: Vector2, fright: float, lag: float) -> void:
	var window_x: float = $Background.to_global(Vector2(2070, 270)).x
	var lamp_x: float = $Background.to_global(Vector2(1438, 342)).x
	var sun_dx := feet.x - window_x
	var lamp_dx := feet.x - lamp_x
	var distance := absf(lamp_dx)
	var sunlight := 1.0 - smoothstep(450.0, 1900.0, absf(sun_dx))
	var lamp_light := 1.0 - smoothstep(40.0, 570.0, distance)
	sun.modulate.a = 0.32 + 0.25 * sunlight + 0.35 * fright
	lamp.texture = sun.texture
	lamp.flip_h = sun.flip_h
	lamp.modulate.a = 0.42 * lamp_light * (1.0 - fright)
	var reach := Vector2(clampf(sun_dx * 0.32, -185.0, 24.0), 43.0)
	reach = reach.lerp(Vector2(174 + lag, -385), fright)
	_floor_projection(sun, source, feet, reach)
	_floor_projection(lamp, source, feet, Vector2(lamp_dx * 0.43, 48.0))

func _floor_projection(shape: Sprite2D, source: Node2D, feet: Vector2, reach: Vector2) -> void:
	var h := float(shape.texture.get_height())
	var across := Vector2(source.global_scale.x, 0)
	var up := -reach * source.global_scale.y / 300.0
	var base := (feet.y - source.global_position.y) / source.global_scale.y
	shape.global_transform = Transform2D(across, up, feet - up * minf(base, h * 0.5))
