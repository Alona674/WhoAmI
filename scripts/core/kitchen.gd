
extends Node2D

@onready var background: Sprite2D = $Background
@onready var dinner_transition: Control = $UILayer/DinnerTransition
@onready var dinner_overlay: ColorRect = $UILayer/DinnerTransition/Background
@onready var dinner_image: TextureRect = $UILayer/DinnerTransition/DinnerImage
const DINNER := preload("res://art/paper/supper.png")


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
	if GameState.get_flag("kitchen_dinner_finished") and not GameState.get_flag("parents_exposed"):
		_seat()
	if GameState.get_flag("parents_exposed"):
		$Mama.hide()
		$Mama.monitorable = false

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
				"На чаше соль. Наверное, мама отмеряла её здесь."
			)

		"chest":
			if GameState.get_flag("kitchen_key_taken"):
				$UILayer/ContainerPanel.open_container("Хлебница", [])
				return

			busy = true
			player.can_move = false

			await say(
				"Михаил",
				"Ключ с колоском! Такой же знак был на ящике под верстаком во дворе."
			)

			$UILayer/ContainerPanel.open_container("Хлебница", [{
				"id": "old_key",
				"name": "Старый ключ",
				"description": "На головке выбит колос. Проверь ящик под верстаком во дворе.",
				"texture": preload("res://art/paper/old_key.tres")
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

			await say("Светик", "Сахар! Суп на десерт! И ни слова про синюю точку.")


func say(speaker: String, words: String) -> void:
	dialogue_manager.show_dialogue(speaker, words, speaker == "Светик" and not busy)
	await dialogue_manager.dialogue_closed


# ==========================================
# ВЗАИМОДЕЙСТВИЕ С МАМОЙ
# ==========================================


func mama_interacted() -> void:
	if not _can_interact():
		return

	busy = true
	player.can_move = false

	if GameState.get_flag("kitchen_dinner_finished") and not GameState.get_flag("room_key") and not GameState.get_flag("parents_unlocked"):
		await _pocket()
		busy = false
		player.can_move = true
		return
	if await GameState.question_parent(true):
		busy = false
		player.can_move = true
		return
	if GameState.get_flag("kitchen_dinner_finished"):
		await say("Мама","Сядь со мной, Миш. Папа всё равно уткнулся в книгу. Он даже не заметит, что ты здесь.")
		busy = false
		player.can_move = true
		return
	# ПЕРВАЯ ВСТРЕЧА
	if not GameState.get_flag("kitchen_mama_intro_done"):

		if GameState.get_flag("living_king_requested") or GameState.get_flag("father_first"):
			await say("Мама", "Ты всё-таки пошёл к нему. Я слышала дверь. Семь минут, Миша. Я ждала тебя семь минут.")
			await say("Михаил", "Мам, ты засекала?")
			await say("Мама","Я просила об одной минуте. Раз так любишь с ним играть, сам и поработай. Держи корзину. Пока не принесёшь соль, не снимай!")
			GameState.set_flag("basket")
			SvetikWorld.apply_task(self)
			await say("Михаил · про себя","Ручка впилась в ладони. Она же знает, что я с такой тяжестью еле хожу…")
		else:
			await say("Мама", "Вот и мой капитан. А за ужином скажешь папе, что первым пришёл ко мне?")
			await say("Михаил", "А какая разница, кто первый?")
		await say("Мама", "Просто хочется хоть раз выиграть. Поможешь досолить суп? Соль справа от стола, на дне синяя точка.")
		await say("Михаил · про себя", "Выиграть у папы? Они что, поспорили на меня?")

		GameState.set_flag("kitchen_mama_greeting_done")
		GameState.set_flag("kitchen_mama_salt_question_done")
		GameState.set_flag("kitchen_mama_intro_done")

		# Открываем приправы
		salt.show()
		sugar.show()
		salt.monitorable = true
		sugar.monitorable = true

		GameState.objective("До ужина", "Отдай маме соль с синей меткой справа от стола или подшути над ней и выбери сахар слева.")
		GameState.set_flag("kitchen_search_quest_started")
		GameState.set_flag("kitchen_svetik_quest_started")

		player.can_move = false
		await get_tree().create_timer(0.35).timeout

		# Светик вмешивается после разговора с мамой
		await say(
			"Светик",
			"Миш, а если дать ей сахар? Посмотрим, кто первым похвалит сладкий суп!"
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
				"Вот она, синяя точка. Ты запомнил, что я сказала."
			)
		else:
			await say(
				"Мама",
				"Ты выбрал эту? Тогда даже пробовать не буду. Я тебе верю."
			)

		await say(
			"Мама",
			"Зови папу, когда проголодаешься. Я придвину твой стул к себе."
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

		if GameState.get_flag("basket"):
			GameState.flags.erase("basket")
			SvetikWorld.apply_task(self)
			await say("Мама","Ладно, ставь корзину. В следующий раз вспомни, кто о тебе заботится.")

		dinner_trigger.show()
		salt.monitorable = false
		sugar.monitorable = false
		GameState.journal_event("Миша подсунул маме сахар вместо соли для супа." if seasoning_id == "kitchen_sugar" else "Миша честно отнёс маме соль для супа, хотя я предлагал сахар.")
		diary.update_quest("Найти соль", "Мама получила сахар вместо соли." if seasoning_id == "kitchen_sugar" else "Миша нашёл и отдал соль.")
		diary.update_quest("Подсластить этот вечер", "Подмена удалась." if seasoning_id == "kitchen_sugar" else "Миша отказался от шалости.")
		diary.complete_quest("Найти соль")
		diary.complete_quest("Подсластить этот вечер")

		# Добавляем новое задание
		GameState.objective(
			"До ужина",
			"Сядь на стул справа от стола на кухне, чтобы начать ужин."
		)
	elif GameState.get_flag("kitchen_seasoning_delivered"):
		await say("Мама", "Правый стул твой. С него я тебя лучше вижу.")
	else:
		await say("Мама", "Соль справа, Миш. Глянь на донышко.")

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
		prompt = "Сесть за стол? Во двор можно будет выйти и после ужина."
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
	dinner_image.show()
	dinner_overlay.show()
	dinner_overlay.color = Color.BLACK

	await fade_screen(0.0, 1.5)

	if sugar_dinner:
		await say("Папа", "Миша, ты когда-нибудь ел сладкий суп? А я вот только что.")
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
			await say("Мама", "Тогда вместе вымоем посуду. У нас будет целый час вдвоём.")
			GameState.change_fragment_relationship(-1)
		else:
			await say("Мама", "Это я виновата. Он всё сделал правильно. Не смей на него так смотреть.")
	else:
		await say("Мама", "Попробуй. Миша сам выбрал, сколько соли положить.")
		await say("Михаил", "Я же только банку подал…")
	if GameState.get_flag("living_king_burned"):
		await say("Папа", "Пусть вместо короля будет напёрсток. Главное, ты завтра опять сядешь со мной.")
	elif GameState.get_flag("living_king_returned"):
		await say("Папа", "Завтра утром у нас реванш. Уговор есть уговор.")
	else:
		await say("Папа", "Завтра поищем мою фигуру вместе. Только мы с тобой.")
	await say("Мама", "Завтра его очередь быть со мной. Ты и так каждый раз забираешь его от доски сонного.")
	await say("Михаил", "Погоди. Ты же сказала, сама меня отнесла.")
	await say("Папа", "Я нёс. Ты держался за рукав, капитан. Обеими руками.")
	await say("Михаил · про себя", "Я так вцепился в папин рукав, когда упал с мостика в ручей. Потом мама несла меня домой на закорках. Они что, перепутали тот день с сегодняшним?")
	await say("Михаил", "Мам, спой про кораблик. Только до самого конца." if GameState.get_flag("echo_seen") else "Мам, что ты напеваешь? Про кораблик?")
	await say("Мама", "Спи, кораблик, до рассвета. Кто в окошке ждёт…")
	await say("Папа", "Кто в окошке ждёт…")
	await say("Михаил · про себя", "Тут мама всегда пела «котлета», а я хохотал. Они оба смотрят мне на губы. Ждут подсказки?")
	await say("Мама", "Забыла. Я заперла нашу комнату. Даже не думай заводить шкатулку без меня.")
	if not GameState.get_flag("echo_seen"):
		await say("Папа", "И к окну не подходи. Опять этот мальчишка у яблони.")
	await say("Светик", "Вот и план. Проверим шкатулку." if GameState.get_flag("echo_seen") else "Сначала глянем, кто у яблони. Потом за шкатулкой. Обещал им что-нибудь? Я тоже нет!")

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
	_seat()
	busy = true
	await say("Мама · шёпотом","Не подсказывай ему конец песни. Пусть он сам вспомнит. Ключ останется у меня.")
	await say("Папа · шёпотом","Дай сюда. В прошлый раз ты чуть не оставила его в замке.")
	await say("Михаил · про себя","Мама накрыла карман ладонью. Из-под пальцев торчит колечко ключа.")
	await say("Светик","Они смотрят друг на друга. Хочешь, сделаю потемнее? Только скажи, что задумал.")
	busy = false
	player.can_move = true
	GameState.objective("Пока они спорят","На кухне попроси Светика через Tab приглушить свет ради ключа. Подойди к маме и нажми E.")
	GameState.checkpoint("После ужина")
	diary.complete_quest("Как всегда званый ужин")
	diary.complete_quest("До ужина")
	var verdict := "Миша поужинал с родителями."
	if sugar_dinner:
		verdict = "За ужином Миша признался в подмене соли." if GameState.get_flag("sugar_confessed") else "Миша промолчал о сахаре в супе."
	GameState.journal_event(verdict + " Родители оборвали песню на одном слове.")
	if not GameState.get_flag("echo_seen"):
		if GameState.get_flag("yard_bird_done"):
			GameState.objective("По ту сторону", "Посмотри в окно своей спальни через зелёное стекло.")
		else:
			GameState.objective("След на подоконнике", "Проверь, кто стоит во дворе у яблони. Осмотри вертушку.")
	GameState.advance_mystery()

func _seat() -> void:
	$Mama.position.x = 1101
	$Mama.get_node("Sprite2D").hide()
	# Each pose has a different baseline and occupies its own chair.
	_seated_parent("MotherSeated", Rect2(175,0,500,1024), Vector2(1102,582), 0.284, 1008, 24)
	_seated_parent("FatherSeated", Rect2(855,0,530,1024), Vector2(1450,583), 0.303, 1005, -12)
	var father = preload("res://scripts/interaction/keepsake.gd").new()
	father.mount(self,"Папа",Vector2(1448,455),_father)
	father.interaction_action = "Поговорить"
	dim_kitchen(GameState.get_flag("heist_dark"))

func _seated_parent(id: String, cell: Rect2, feet: Vector2, factor: float, base: int, soles: float) -> void:
	var shadow := Sprite2D.new()
	shadow.texture = $Chest/ContactShadow.texture
	shadow.scale = Vector2(123.0 / shadow.texture.get_width(),0.53)
	shadow.position = feet + Vector2(soles,0)
	shadow.z_index = -3
	add_child(shadow)
	var person := Sprite2D.new()
	person.name = id
	person.texture = preload("res://art/paper/whispers.png")
	person.region_enabled = true
	person.region_rect = cell
	person.scale = Vector2.ONE * factor
	person.position = feet - Vector2(0,base-cell.size.y/2)*factor
	person.z_index = -1
	add_child(person)

func dim_kitchen(dark: bool) -> void:
	GameState.set_flag("heist_dark",dark)
	$Mama.interaction_action = "Проверить карман" if dark else "Поговорить"
	SvetikWorld._set_brightness(GameState.svetik_brightness,self)

func _father() -> void:
	if _can_interact(): await preload("res://scripts/core/father.gd").talk(self)

func father_line(who:String,line:String) -> void:
	await say(who,line)

func _pocket() -> void:
	if not GameState.get_flag("heist_dark"):
		await say("Михаил · про себя","Мама увидит мою руку. Попрошу Светика приглушить свет, чтобы стащить ключ.")
		return
	var choice := await ChapterChoice.choose(self,"Если заметят, придётся начать с контрольной точки.",[{"id":"take","text":"Проверить карман фартука"}])
	if choice!="take": return
	var result := await GameState.minigame("pocket")
	if result=="caught":
		await say("Мама","Михаил! Руку из кармана. Закрой дверь, он всё слышал!")
		GameState.defeat("Мама поймала Мишу за руку у кармана.")
	elif result=="key":
		dim_kitchen(false)
		GameState.set_flag("room_key")
		GameState.finish_diary_quest("Пока они спорят")
		GameState.checkpoint("Ключ от спальни")
		GameState.advance_mystery()
		if GameState.get_flag("pocket_note"):
			GameState.journal_event("В фартуке записка. «При нём не сверяться с образцом. Он заметит паузу перед именем».")
		GameState.journal_event("Ключ от спальни у Миши. Пока я гасил свет, он даже не звякнул!")
		await say("Михаил · про себя","Дверь в конце гостиной. Теперь я её открою." if GameState.get_flag("echo_seen") else "Ключ есть. До того как проверю спальню, надо узнать, кто стучал в моё окно.")

func _pick(title: String, options: Array[Dictionary]) -> String:
	return await ChapterChoice.choose(self,title,options,false)
