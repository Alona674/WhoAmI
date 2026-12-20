
extends Node2D

@onready var background: Sprite2D = $Background
@onready var dinner_transition: Control = $UILayer/DinnerTransition
@onready var dinner_overlay: ColorRect = $UILayer/DinnerTransition/Background
@onready var dinner_image: TextureRect = $UILayer/DinnerTransition/DinnerImage
const DINNER := preload("res://art/paper/dinner.png")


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
	dinner_transition.move_to_front()
	dinner_transition.hide()
	dinner_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dinner_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	dinner_trigger.visible = GameState.get_flag("kitchen_seasoning_delivered") and not GameState.get_flag("kitchen_dinner_finished")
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

	salt.monitorable = seasonings_unlocked and not salt_chosen and not GameState.get_flag("kitchen_seasoning_delivered")
	sugar.monitorable = seasonings_unlocked and not sugar_chosen and not GameState.get_flag("kitchen_seasoning_delivered")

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
				"На чаше две короткие царапины и одна длинная. Кто-то отбивал по ней наш стук."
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

			await say("Светик", "На донышке синяя точка. Соль. А слева от стола стоит кое-что повеселее.")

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

			await say("Светик", "Сахар! Котлеты на десерт. Звучит как изобретение века.")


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
			"Мишенька, выручай. Я пересыпала соль и сахар в одинаковые баночки.",
			"У соли синяя метка на донышке. Кажется, я оставила её справа от стола.",
			"Посмотришь? Мне от плиты не отойти."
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
				"Проверь банку справа от стола. У соли синяя метка."
			)
			GameState.set_flag("kitchen_search_quest_started")

		if not GameState.get_flag("kitchen_svetik_quest_started"):
			diary.add_quest(
				"Подсластить этот вечер",
				"Светик предлагает заменить соль сахаром. Сахар стоит слева от стола. Реши, что отдать маме."
			)
			GameState.set_flag("kitchen_svetik_quest_started")

		player.can_move = false
		await get_tree().create_timer(0.35).timeout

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

		var confirmation_message := "Отдать маме приправу? Поменять её потом не получится. К ужину можно будет сесть, когда закончишь дела."

		choice_window.move_to_front()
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

		var options: Array[Dictionary] = []
		if has_salt:
			options.append({"id": "kitchen_salt", "text": "Отдать соль"})
		if has_sugar:
			options.append({"id": "kitchen_sugar", "text": "Подменить соль сахаром"})
		if options.is_empty():
			await say("Мама", "Ты куда-то положил баночку? Посмотри, где оставил.")
		else:
			seasoning_id = await ChapterChoice.choose(self, "Что отдать маме?", options)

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
				"Спасибо! Подержи крышку, я добавлю щепотку."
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

		dinner_trigger.show()
		salt.monitorable = false
		sugar.monitorable = false
		GameState.journal_event("Миша подсунул маме сахар вместо соли для котлет." if seasoning_id == "kitchen_sugar" else "Миша честно отнёс маме соль для котлет, хотя я предлагал сахар.")
		diary.update_quest("Найти соль", "Мама получила сахар вместо соли." if seasoning_id == "kitchen_sugar" else "Миша нашёл и отдал соль.")
		diary.update_quest("Подсластить этот вечер", "Подмена удалась." if seasoning_id == "kitchen_sugar" else "Миша отказался от шалости.")
		diary.complete_quest("Найти соль")
		diary.complete_quest("Подсластить этот вечер")

		# Добавляем новое задание
		diary.add_quest(
			"Как всегда званый ужин",
			"Подойди к обеденному столу и нажми E, когда будешь готов."
		)
	elif GameState.get_flag("kitchen_dinner_finished"):
		await say("Мама", "Выбирай сказку, я скоро приду.")
	elif GameState.get_flag("kitchen_seasoning_delivered"):
		await say("Мама", "Все готовы. Садись за стол, когда закончишь дела.")
	else:
		await say("Мама", "Загляни справа от стола. Помнишь про синюю точку?")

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

func invite_dinner() -> void:
	if not _can_interact() or not GameState.get_flag("kitchen_seasoning_delivered") or GameState.get_flag("kitchen_dinner_finished"):
		return
	var prompt := "Сесть за стол?"
	if not GameState.get_flag("echo_seen"):
		prompt = "За окном стучат. Ещё можно проверить двор. Сесть за стол?"
	var answer := await ChapterChoice.choose(self, prompt, [{"id": "eat", "text": "Позвать всех к ужину"}])
	if answer == "eat":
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
	if busy or GameState.get_flag("kitchen_dinner_finished"):
		return

	busy = true
	player.can_move = false
	GameState.set_flag("kitchen_dinner_started")

	var sugar_dinner: bool = GameState.get_flag("kitchen_sugar_delivered")

	# Выбираем нужное изображение
	dinner_image.texture = DINNER
	dinner_image.modulate = Color("ffead5") if sugar_dinner else Color.WHITE

	# Скрываем Михаила и его подсказку
	player.hide()
	player.interaction_prompt.hide_prompt()

	# Показываем изображение ужина под чёрным экраном
	dinner_trigger.hide()
	dinner_transition.show()
	dinner_overlay.show()
	dinner_image.show()
	dinner_overlay.show()
	dinner_overlay.color = Color.BLACK

	await fade_screen(0.0, 1.5)

	if sugar_dinner:
		await say("Папа", "Миш, это котлеты или пряники?")
		player.can_move = false
		var options: Array[Dictionary] = [
			{"id": "admit", "text": "Признаться в подмене"},
			{"id": "quiet", "text": "Промолчать"}]
		choice_window.move_to_front()
		choice_window.open_choice("Мама растерянно смотрит на банку", options)
		var answer: String = await choice_window.option_selected
		GameState.set_flag("sugar_confessed", answer == "admit")
		if answer == "admit":
			await say("Михаил", "Мам, я нарочно дал тебе сахар. Прости. Я сам всё уберу.")
			await say("Мама", "Договорились. А завтра вместе испечём настоящие пряники.")
			GameState.change_fragment_relationship(-1)
		else:
			await say("Мама", "Наверное, я перепутала банки. Завтра подпишу обе.")
	else:
		await say("Мама", "Спасибо за соль. Ну что, ещё одна партия после ужина?")
		await say("Михаил", "Я опять выиграл! И на этот раз честно.")
	if GameState.get_flag("living_king_burned"):
		await say("Папа", "Завтра вырежем нового короля. Поможешь мне?" if GameState.get_flag("living_father_told_king") else "Странно. Из камина пахнет лаком, совсем как от моих шахмат.")
	elif GameState.get_flag("living_king_returned"):
		await say("Папа", "Спасибо, что нашёл короля. Только кто вырезал на донышке три зарубки?")
	else:
		await say("Папа", "Если найдёшь моего короля, положи на доску. А то играю напёрстком.")
	GameState.play_knocks()
	await say("Мама", "Тук-тук… тук. Миша, зачем ты опять стучишь по стеклу?")
	await say("Михаил", "Мам, я же здесь. Обе руки на столе.")
	if GameState.get_flag("echo_seen"):
		await say("Папа", "Кто-то в твоём окне машет нам." if GameState.get_flag("echo_answered") else "В твоём окне мальчик. Он приложил палец к губам.")
		await say("Михаил", "Он повторяет то, что я сделал у окна. Только теперь мы по разные стороны.")
	else:
		await say("Папа", "Я видел твою зелёную куртку в окне спальни. Секунду назад.")
	if GameState.get_flag("echo_seen"):
		await say("Михаил", "Тук-тук… тук. Так я сам себя и разбудил?")
	await say("Мама", "Проверим вместе. А потом я почитаю тебе сказку.")

	player.can_move = false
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

	dinner_overlay.hide()
	dinner_transition.hide()
	GameState.set_flag("kitchen_dinner_finished")
	diary.complete_quest("Как всегда званый ужин")
	diary.complete_quest("До ужина")
	var verdict := "Миша поужинал с родителями."
	if sugar_dinner:
		verdict = "За ужином Миша признался в подмене соли." if GameState.get_flag("sugar_confessed") else "Миша промолчал о сахаре в котлетах."
	GameState.journal_event(verdict + " Из пустой спальни постучали.")
	if GameState.get_flag("echo_seen"):
		diary.update_quest("По ту сторону", "Стук повторился с другой стороны стекла. Кто из нас был первым?")
		diary.complete_quest("По ту сторону")
	else:
		diary.add_quest("По ту сторону", "Проверь вертушку во дворе, затем посмотри в окно спальни через зелёное стёклышко.")
	GameState.set_flag("prologue_one_complete", GameState.get_flag("echo_seen"))
