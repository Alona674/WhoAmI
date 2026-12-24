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

func _ready() -> void:
	$Background.add_child(door)
	door.setup($Background.texture, Rect2(58, 205, 156, 370), false)
	svetik.visible = GameState.bedroom_intro_completed
	if not GameState.bedroom_intro_completed:
		GameState.add_diary_quest("Тук-тук… тук", "Проверь шкаф в спальне. За дверцами мелькнул огонёк.")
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

	await say("Михаил", "У Тедди опять мокрая лапа. Хотя я его на улицу не брал.")

	if can_talk_to_svetik():
		await say("Светик", "Капитан, а у этого матроса тоже есть трон?")
		await say("Михаил", "Я ему в шкафу целый трон устроил. На всякий случай.")

	# Добавляем Тедди в инвентарь.
	InventoryManager.add_item(
		"teddy",
		"Тедди",
		"Друг Михаила с самого детства.",
		"res://art/paper/teddy.tres"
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

	await say("Мама", "Тише, капитан. Я только уложила тебя. Даже не проснулся, пока я несла тебя из гостиной.")
	await say("Михаил", "Мам, ты меня сюда несла? Мне же двенадцать. Я уже с тебя ростом.")
	await say("Мама", "А для меня всё маленький. Заглянешь сначала ко мне на кухню? Папа со своими шахматами подождёт.")
	await say("Михаил · про себя", "Мама обычно зовёт нас обоих. Они опять поссорились?")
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
	await say("Светик", "Я Светик! Обожаю играть. Соберёшь Тедди, робота, скакалку и бластер? Ставлю свой хвост, под кровать ты ещё не заглядывал!")
	GameState.bedroom_intro_completed = true
	GameState.svetik_has_appeared = true
	GameState.finish_diary_quest("Тук-тук… тук")
	GameState.add_diary_quest("До ужина", "Зайди на кухню и спроси маму, чем ей помочь.")
	GameState.journal_event("Миша поздоровался со мной, когда я вылетел из шкафа. Мы познакомились.")

	await say(
		"Михаил",
		"Последнее, что помню, я держал короля в руке. А потом услышал стук. Это был ты?"
	)

	await say("Светик", "В шкафу я. А за окном кто-то другой. Кстати, велели сначала к маме? Я бы заглянул к папе!")
	GameState.toys()
	GameState.checkpoint("Знакомство со Светиком")
	SvetikWorld.prepare_task()
	GameState.tip("Tab    Поговорить со Светиком")
	scene_stage = 3
	busy = false
	player.can_move = true

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		prompt.hide()
		$UILayer/PauseMenu.show()
		get_tree().paused = true
		get_viewport().set_input_as_handled()
