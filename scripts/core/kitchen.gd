
extends Node2D

@onready var background: Sprite2D = $Background
@onready var dinner_transition: Control = $UILayer/DinnerTransition
@onready var dinner_overlay: ColorRect = $UILayer/DinnerTransition/Background
@onready var dinner_image: TextureRect = $UILayer/DinnerTransition/DinnerImage
var dinner_salt_texture = preload("res://art/rooms/kutchen/dinner_sugar.png")
var dinner_sugar_texture = preload("res://art/rooms/kutchen/dinner_salt.png")


@onready var dialogue_manager = $DialogueManager
@onready var player = $Player

@onready var salt: InteractableBase = $Salt
@onready var sugar: InteractableBase = $Sugar
@onready var diary = $UILayer/Diary
@onready var choice_window = $UILayer/ChoiceWindow
@onready var dinner_trigger: Area2D = $DinnerTrigger

# Прогресс кухни
var scene_stage: int = 0
var chest_opened: bool = false
var busy: bool = false

# Выбор приправы
var seasoning_chosen: bool = false
var salt_chosen: bool = false
var sugar_chosen: bool = false


func _ready() -> void:
	dinner_trigger.body_entered.connect(_on_dinner_trigger_body_entered)
	SvetikWorld.restore_room(self)

	scene_stage = 1 if GameState.get_flag("kitchen_scales_inspected") else 0
	chest_opened = GameState.get_flag("kitchen_chest_opened")

	
	# Восстанавливаем выбор приправы
	salt_chosen = GameState.get_flag("kitchen_salt_chosen")
	sugar_chosen = GameState.get_flag("kitchen_sugar_chosen")
	seasoning_chosen = salt_chosen or sugar_chosen

	# До завершения разговора с мамой приправы недоступны
	var seasonings_unlocked: bool = GameState.get_flag("kitchen_mama_intro_done")

	# Приправы видны с самого начала
	salt.show()
	sugar.show()

	salt.monitorable = seasonings_unlocked and not salt_chosen
	sugar.monitorable = seasonings_unlocked and not sugar_chosen

	if salt_chosen:
		salt.hide()

	if sugar_chosen:
		sugar.hide()

	# Точка появления игрока
	if GameState.next_spawn_point != "":
		var spawn_point = get_node_or_null(GameState.next_spawn_point)

		if spawn_point != null:
			player.global_position = spawn_point.global_position

		GameState.next_spawn_point = ""


# ==========================================
# ЕДИНАЯ СИСТЕМА ВЗАИМОДЕЙСТВИЯ С ПРЕДМЕТАМИ
# ==========================================

func interact_item(item_id: String) -> void:
	if not _can_interact():
		return

	match item_id:

		"scales":
			scene_stage = 1
			GameState.set_flag("kitchen_scales_inspected")

			dialogue_manager.show_dialogue(
				"Михаил",
				"Старые весы. Стрелка застыла на странном числе..."
			)

		"chest":
			if GameState.get_flag("kitchen_key_taken"):
				$UILayer/ContainerPanel.open_container("Хлебница", [])
				return

			busy = true
			player.can_move = false

			await say(
				"Михаил",
				"О, а это что? Старый ключ. Интересно, от чего он?"
			)

			$UILayer/ContainerPanel.open_container("Хлебница", [{
				"id": "old_key",
				"name": "Старый ключ",
				"description": "Старый ключ, найденный в хлебнице. Интересно, от чего он?",
				"texture": preload("res://art/items/kitchen/key.png")
			}])

			await $UILayer/ContainerPanel.closed

			if GameState.has_item("old_key"):
				GameState.set_flag("kitchen_key_taken")
				GameState.set_flag("kitchen_chest_opened")
				chest_opened = true

			busy = false
			player.can_move = true

		"jug":
			dialogue_manager.show_dialogue(
				"Михаил",
				"В кувшине стоят свежие ромашки. Они пахнут домом."
			)

		"pan":
			dialogue_manager.show_dialogue(
				"Михаил",
				"Тяжелая чугунная сковорода. На ней явно готовили что-то вкусное."
			)

		"salt":
			if not GameState.get_flag("kitchen_mama_intro_done"):
				return

			if salt_chosen:
				return

			salt_chosen = true
			seasoning_chosen = true
			GameState.set_flag("kitchen_salt_chosen")

			salt.hide()
			salt.monitorable = false

			var salt_sprite := salt.get_node_or_null("Sprite2D") as Sprite2D
			var salt_icon := ""

			if salt_sprite != null and salt_sprite.texture != null:
				salt_icon = salt_sprite.texture.resource_path

			InventoryManager.add_item(
				"kitchen_salt",
				"Соль",
				"Обычная соль. Мама искала её для ужина.",
				salt_icon
			)

			await say("Светик", "Ну и скукота.")

		"sugar":
			if not GameState.get_flag("kitchen_mama_intro_done"):
				return

			if sugar_chosen:
				return

			sugar_chosen = true
			seasoning_chosen = true
			GameState.set_flag("kitchen_sugar_chosen")

			sugar.hide()
			sugar.monitorable = false

			var sugar_sprite := sugar.get_node_or_null("Sprite2D") as Sprite2D
			var sugar_icon := ""

			if sugar_sprite != null and sugar_sprite.texture != null:
				sugar_icon = sugar_sprite.texture.resource_path

			InventoryManager.add_item(
				"kitchen_sugar",
				"Сахар",
				"Сахар. Светик считает, что с ним ужин будет интереснее.",
				sugar_icon
			)

			await say("Светик", "Давай-давай, испорти ужин!!")


func say(speaker: String, words: String) -> void:
	dialogue_manager.show_dialogue(speaker, words)
	await dialogue_manager.dialogue_closed


# ==========================================
# ВЗАИМОДЕЙСТВИЕ С МАМОЙ
# ==========================================


func mama_interacted() -> void:
	if not _can_interact():
		return

	busy = true
	player.can_move = false

	# ПЕРВАЯ ВСТРЕЧА
	if not GameState.get_flag("kitchen_mama_intro_done"):

		var mama_lines: Array[String] = [
			"Ну вот, как быстро пришёл! Садись за стол.",
			"Почти всё готово, нужно только посолить. Куда же я поставила соль?",
			"Мишенька, ты случайно не видел солонку?"
		]

		dialogue_manager.show_dialogue_sequence("Мама", mama_lines)

		await dialogue_manager.dialogue_closed

		GameState.set_flag("kitchen_mama_greeting_done")
		GameState.set_flag("kitchen_mama_salt_question_done")
		GameState.set_flag("kitchen_mama_intro_done")

		# Открываем приправы
		salt.show()
		sugar.show()
		salt.monitorable = true
		sugar.monitorable = true

		# Добавляем задания
		if not GameState.get_flag("kitchen_search_quest_started"):
			diary.add_quest(
				"Найти соль",
				"Мама готовит ужин, но не может найти соль. Помоги ей с поисками."
			)
			GameState.set_flag("kitchen_search_quest_started")

		if not GameState.get_flag("kitchen_svetik_quest_started"):
			diary.add_quest(
				"Подсластить этот вечер",
				"Светик предлагает заменить соль сахаром. Найди приправы и реши, что отдать маме."
			)
			GameState.set_flag("kitchen_svetik_quest_started")

		await get_tree().create_timer(1.0).timeout

		# Светик вмешивается после разговора с мамой
		await say(
			"Светик",
			"Фу, соль, я больше люблю сахар, давай подсластим этот вечер."
		)

		busy = false
		player.can_move = true
		return

	# ПОДТВЕРЖДЕНИЕ ПЕРЕД ПЕРЕДАЧЕЙ ПРИПРАВЫ
	if seasoning_chosen and not GameState.get_flag("kitchen_seasoning_delivered"):

		var confirmation_options: Array[Dictionary] = [
			{"id": "", "text": "Отмена"},
			{"id": "continue", "text": "Продолжить"}
		]

		var confirmation_message := "[font_size=19][i]Мама уже ждёт тебя за столом, а отец скоро вернётся домой.[/i][/font_size]\n\nПосле того как ты отдашь ей приправу, начнётся семейный ужин, и вернуться к незавершённым делам на кухне уже не получится.\n\n[b]Вы уверены, что хотите продолжить?[/b]"

		choice_window.open_choice(
			"Ужин почти готов",
			confirmation_options,
			confirmation_message
		)

		var confirmation_id: String = await choice_window.option_selected

		# Если игрок отменил разговор
		if confirmation_id != "continue":
			busy = false
			player.can_move = true
			return

		# ВТОРАЯ ВСТРЕЧА: ПЕРЕДАЧА ПРИПРАВЫ

		var has_salt: bool = GameState.has_item("kitchen_salt")
		var has_sugar: bool = GameState.has_item("kitchen_sugar")
		var seasoning_id: String = ""

		if has_salt and has_sugar:
			var seasoning_options: Array[Dictionary] = [
				{"id": "kitchen_salt", "text": "Отдать соль"},
				{"id": "kitchen_sugar", "text": "Отдать сахар"}
			]

			choice_window.open_choice("Что отдать маме?", seasoning_options)
			seasoning_id = await choice_window.option_selected

		elif has_salt:
			seasoning_id = "kitchen_salt"

		elif has_sugar:
			seasoning_id = "kitchen_sugar"

		if seasoning_id.is_empty():
			busy = false
			player.can_move = true
			return

		InventoryManager.remove_item(seasoning_id)

		if seasoning_id == "kitchen_salt":
			await say(
				"Мама",
				"Спасибо, Мишенька!"
			)
		else:
			await say(
				"Мама",
				"Ой, я совсем невнимательная… Ну ничего страшного, сейчас подслащу и можно присаживаться за стол."
			)

		await say(
			"Мама",
			"Ну вот, теперь всё готово. Иди садись за стол, сейчас отец придёт."
		)

		# Изменяем отношения со Светиком
		if seasoning_id == "kitchen_salt":
			GameState.change_fragment_relationship(-2)
		elif seasoning_id == "kitchen_sugar":
			GameState.change_fragment_relationship(2)

		# Запоминаем выбранную приправу
		GameState.set_flag(
			"kitchen_sugar_delivered",
			seasoning_id == "kitchen_sugar"
		)
		GameState.set_flag("kitchen_seasoning_delivered")

		print("Отношения со Светиком: ", GameState.get_fragment_relationship())

		# Закрываем оба предыдущих задания
		diary.complete_quest("Найти соль")
		diary.complete_quest("Подсластить этот вечер")

		# Добавляем новое задание
		diary.add_quest(
			"Как всегда званый ужин",
			"Мама закончила готовить. Пора присоединиться к семейному ужину."
		)

	busy = false
	player.can_move = true



# ==========================================
# ПРОВЕРКА ВЗАИМОДЕЙСТВИЯ
# ==========================================

func _can_interact() -> bool:
	return (
		not busy
		and player.can_move
		and not get_tree().paused
		and not dialogue_manager.is_open
		and not dialogue_manager.closing
	)


# ==========================================
# ПАУЗА
# ==========================================

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		var pause_menu = get_node_or_null("UILayer/PauseMenu")

		if pause_menu == null:
			return

		pause_menu.visible = not pause_menu.visible
		player.interaction_prompt.hide_prompt()
		get_tree().paused = pause_menu.visible

		get_viewport().set_input_as_handled()


func _on_continuebutton_pressed() -> void:
	get_tree().paused = false

	var pause_menu = get_node_or_null("UILayer/PauseMenu")

	if pause_menu != null:
		pause_menu.visible = false


# ==========================================
# КАТ-СЦЕНА УЖИНА
# ==========================================

func _on_dinner_trigger_body_entered(body: Node2D) -> void:
	if body != player:
		return

	if not GameState.get_flag("kitchen_seasoning_delivered"):
		return

	if GameState.get_flag("kitchen_dinner_started"):
		return

	start_dinner()


func fade_screen(target_alpha: float, duration: float) -> void:
	var tween = create_tween()
	tween.tween_property(
		dinner_overlay,
		"color:a",
		target_alpha,
		duration
	)
	await tween.finished


func start_dinner() -> void:
	if busy:
		return

	busy = true
	player.can_move = false
	GameState.set_flag("kitchen_dinner_started")

	var sugar_dinner: bool = GameState.get_flag("kitchen_sugar_delivered")

	# Выбираем нужное изображение
	if sugar_dinner:
		dinner_image.texture = dinner_sugar_texture
	else:
		dinner_image.texture = dinner_salt_texture

	# Скрываем Михаила и его подсказку
	player.hide()
	player.interaction_prompt.hide_prompt()

	# Показываем изображение ужина под чёрным экраном
	dinner_image.show()
	dinner_overlay.show()
	dinner_overlay.color = Color.BLACK

	await fade_screen(0.0, 1.5)

	var dinner_dialogues: Array[Dictionary]

	if sugar_dinner:
		dinner_dialogues = [
			{
				"speaker": "Папа",
				"text": "А почему у нас такие странные на вкус котлеты?"
			},
			{
				"speaker": "Мама",
				"text": "Мне кажется, я их пересол… пересластила?"
			},
			{
				"speaker": "Папа",
				"text": "Будь повнимательнее в следующий раз."
			},
			{
				"speaker": "Мама",
				"text": "Прости, что-то в последнее время я какая-то рассеянная. Так, время уже позднее, Михаил, иди ложись спать! Я скоро приду и почитаю твою любимую сказку."
			}
		]
	else:
		dinner_dialogues = [
			{
				"speaker": "Михаил",
				"text": "Я опять выиграл!"
			},
			{
				"speaker": "Мама",
				"text": "Да ты жульничал!"
			},
			{
				"speaker": "Папа",
				"text": "Странно, я этого не заметил."
			},
			{
				"speaker": "Михаил",
				"text": "Ха-ха-ха, как говорится, не пойман — не вор!"
			},
			{
				"speaker": "Мама",
				"text": "Ну и ладно! Время уже позднее, иди ложись спать. Я скоро приду и почитаю твою любимую сказку."
			}
		]

	# Показываем диалоги
	for line in dinner_dialogues:
		await say(line["speaker"], line["text"])

	# Затемняем экран перед завершением кат-сцены
	await fade_screen(1.0, 2.0)

	# Убираем изображение ужина
	dinner_image.hide()
	dinner_image.texture = null

	# Возвращаем Михаила
	player.show()

	# Возвращаем обычный фон кухни
	await fade_screen(0.0, 2.0)

	# Возвращаем управление
	player.can_move = true
	busy = false

	GameState.set_flag("kitchen_dinner_finished")
