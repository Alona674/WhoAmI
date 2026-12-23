extends Node2D

class RoomSpot extends InteractableBase:
	var callback: Callable

	func interact() -> void:
		callback.call()

const KING := "chess_king"
const BOOK := "greed_book"
const FATHER_QUEST := "Пропавший король"
const SVETIK_QUEST := "Шах и пепел"
const WAGER := "Сдача с тени"
const FATHER_X := 982.0

@onready var player = $Player
@onready var dialogue = $DialogueManager
@onready var diary = $UILayer/Diary
@onready var choices = $UILayer/ChoiceWindow
@onready var svetik = $Svetik
var busy := false
var hearth := preload("res://scripts/core/hearth.gd").new()

func _parents_door() -> void:
	if busy:
		return
	if GameState.get_flag("parents_unlocked"):
		GameState.next_spawn_point = "Entry"
		get_tree().change_scene_to_file("res://scenes/rooms/parents.tscn")
		return
	busy = true
	if GameState.get_flag("kitchen_dinner_finished"):
		await _say("Михаил", "Дверь приоткрыта. Но сперва я хочу узнать, кого папа видел во дворе.")
	else:
		await _say("Михаил", "Заперто. Мама просила не заходить к ним без стука.")
	busy = false



func _ready() -> void:
	var spawn := get_node_or_null(GameState.next_spawn_point) if not GameState.next_spawn_point.is_empty() else null
	GameState.next_spawn_point = ""
	if spawn is Marker2D:
		player.global_position.x = spawn.global_position.x
	svetik.visible = can_talk_to_svetik()
	_spot(FATHER_X, "Папа", "Поговорить", _talk_father)
	_spot(1366.0, "Шахматный столик", "Изучить партию", _board)
	_spot(1690.0, "Книжный шкаф", "Осмотреть", _bookshelf)
	_spot(1983.0, "Комната родителей", "Проверить дверь", _parents_door)
	add_child(hearth)
	hearth.position = Vector2(230, 509)
	_spot(230.0, "Камин", "Осмотреть", _fireplace)
	SvetikWorld.restore_room(self)
	var sparks := CPUParticles2D.new()
	sparks.position = Vector2(230, 490)
	sparks.amount = 18
	sparks.lifetime = 1.4
	sparks.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	sparks.emission_rect_extents = Vector2(52, 4)
	sparks.direction = Vector2.UP
	sparks.gravity = Vector2(0, -35)
	sparks.initial_velocity_min = 50
	sparks.initial_velocity_max = 89
	sparks.scale_amount_min = 1.3
	sparks.scale_amount_max = 3.2
	sparks.color_ramp = Gradient.new()
	sparks.color_ramp.colors = PackedColorArray([Color("fff3a7"), Color("ff733000")])
	add_child(sparks)


func can_talk_to_svetik() -> bool:
	return GameState.svetik_has_appeared or GameState.bedroom_intro_completed


func _spot(x: float, title: String, verb: String, callback: Callable) -> void:
	var spot := RoomSpot.new()
	spot.name = title
	spot.position = Vector2(x, 500.0)
	spot.collision_layer = 1
	spot.collision_mask = 0
	spot.monitoring = false
	spot.interaction_name = title
	spot.interaction_action = verb
	spot.callback = callback
	var shape := RectangleShape2D.new()
	shape.size = Vector2(130.0, 260.0)
	var collision := CollisionShape2D.new()
	collision.shape = shape
	spot.add_child(collision)
	add_child(spot)


func _process(_delta: float) -> void:
	if busy or not player.can_move or not can_talk_to_svetik():
		return
	if not GameState.get_flag("song_test") and GameState.get_flag("living_king_requested") and not _king_resolved() and not GameState.get_flag("living_king_prank_offered") and absf(player.position.x - FATHER_X) > 230.0:
		_offer_prank()


func _unhandled_input(event: InputEvent) -> void:
	if not busy and not dialogue.is_open and event.is_action_pressed("ui_cancel") and not event.is_echo():
		$UILayer/PauseMenu.show()
		get_tree().paused = true
		get_viewport().set_input_as_handled()


func _say(speaker: String, words: String, chat := false) -> void:
	dialogue.show_dialogue(speaker, words, chat)
	await dialogue.dialogue_closed


func _pick(title: String, options: Array[Dictionary]) -> String:
	player.can_move = false
	choices.open_choice(title, options)
	var picked: String = await choices.option_selected
	player.can_move = true
	return picked


func _king_resolved() -> bool:
	return GameState.get_flag("living_king_returned") or GameState.get_flag("living_king_burned")


func _offer_prank() -> void:
	busy = true
	GameState.set_flag("living_king_prank_offered")
	diary.add_quest(SVETIK_QUEST, "Светик предлагает сжечь шахматного короля в камине. А можно всё-таки вернуть его папе.")
	await _say("Светик", "А давай сожжём короля! Проверим, умеет ли папа ставить мат без него?", true)
	busy = false


func _talk_father() -> void:
	if busy:
		return
	busy = true
	if await GameState.question_parent(false):
		busy = false
		return
	if not GameState.get_flag("living_king_requested") and not _king_resolved():
		GameState.set_flag("living_king_requested")
		diary.add_quest(FATHER_QUEST, "Папа потерял короля. Осмотри шахматный столик справа от дивана.")
		if InventoryManager.has_item(KING):
			diary.update_quest(FATHER_QUEST, "Король уже у тебя. Реши, вернуть ли его папе.")
		elif GameState.get_flag("board_seen"):
			diary.update_quest(FATHER_QUEST, "Проверь шкаф в спальне, где Миша построил трон Тедди.")
		await _say("Папа", "Помнишь, ты задремал, я отнёс тебя в спальню? Вернулся, а белого короля нет. Ты его не видел?")
	var options: Array[Dictionary] = [{"id": "", "text": "Уйти"}]
	if not _king_resolved() and not InventoryManager.has_item(KING):
		options.push_front({"id": "hint", "text": "Где ты видел короля в последний раз?"})
	if GameState.get_flag("bird_seen") or GameState.get_flag("yard_bird_started"):
		options.push_front({"id": "bird", "text": "Спросить о странной птице"})
	if not _king_resolved() and InventoryManager.has_item(KING):
		options.push_front({"id": "return_king", "text": "Вернуть папе шахматного короля"})
	if GameState.get_flag("living_king_burned") and not GameState.get_flag("living_father_told_king"):
		options.push_front({"id": "tell_king", "text": "Признаться, что король сгорел"})
	if GameState.get_flag("living_greed_encounter") and not GameState.get_flag("living_father_reassured"):
		options.push_front({"id": "tell_greed", "text": "Рассказать о голосе в камине"})
	var answer: String = await _pick("Поговорить с папой", options)
	match answer:
		"hint":
			await _say("Папа", "На столике у дивана. Смотри, на белой клетке что-то осталось." if not GameState.get_flag("board_seen") else "Ты ведь построил Тедди целый дворец в шкафу. Проверь там.")
		"return_king":
			if InventoryManager.remove_item(KING):
				GameState.set_flag("living_king_returned")
				GameState.change_fragment_relationship(-2)
				diary.update_quest(FATHER_QUEST, "Михаил вернул шахматного короля.")
				diary.complete_quest(FATHER_QUEST)
				diary.update_quest(SVETIK_QUEST, "Не вышло. Михаил вернул короля папе.")
				diary.complete_quest(SVETIK_QUEST)
				GameState.journal_event("Миша вернул шахматного короля папе, хотя мог его сжечь.")
				await _say("Папа", "Молодчина. Завтра дам тебе реванш. На этот раз не буду подыгрывать.")
		"tell_king":
			GameState.set_flag("living_father_told_king")
			await _say("Папа", "Эх, Миша. Это, конечно, самый верный способ убрать короля с доски. Давай в следующий раз по правилам?")
		"tell_greed":
			GameState.set_flag("living_father_reassured")
			await _say("Михаил", "Пап, там в камине кто-то был. Страшный.")
			await _say("Папа", "Иди сюда. Всё хорошо, я рядом. Главное, не бойся своего воображения.")
		"bird":
			await _say("Папа", "Чёрная, с длинным хвостом? Похоже на ворону. Они передразнивают звуки. Вчера одна у калитки так стучала, что я трижды ходил открывать.")
	busy = false


func _bookshelf() -> void:
	if busy:
		return
	busy = true
	if not GameState.get_flag("living_book_taken"):
		await _say("Михаил", "Меня как-то заставляли читать такую тягомотину, что с тех пор я даже на полки не смотрю.")
		var answer: String = await _pick("«Алчность берёт самое дорогое». Край страницы обуглен.", [{"id": BOOK, "text": "Взять книгу об Алчности"}, {"id": "", "text": "Оставить"}])
		if answer == BOOK:
			GameState.set_flag("living_book_taken")
			InventoryManager.add_item(BOOK, "Книга об Алчности", "Золотое тиснение теплее, чем должно быть.", "res://art/paper/greed_book.tres")
			GameState.journal_event("Миша взял с полки обугленную книгу об Алчности.")
	else:
		await _say("Михаил", "Другого интересного здесь не вижу.")
	busy = false


func _fireplace() -> void:
	if busy:
		return
	busy = true
	var actions: Array[Dictionary] = []
	if _in_debt() or (GameState.get_flag("living_greed_encounter") and not GameState.get_flag("greed_pledge")):
		actions.append({"id":"wager", "text":"Позвать Алчность"})
	if GameState.get_flag("living_fork_in_fire"):
		actions.append({"id":"try_fork", "text":"Попытаться достать вилку"})
	for item in InventoryManager.items:
		actions.append({"id":item.id, "text":"В огонь — " + str(item.name)})
	if actions.is_empty():
		await _say("Михаил", "Здесь можно сжечь что-нибудь ненужное. Главное, не пожалеть потом.")
	else:
		var page := 0
		var answer := "next"
		while answer == "next":
			var options := actions.slice(page, page + 3)
			if actions.size() > 3:
				options.append({"id":"next", "text":"Дальше   ›" if page + 3 < actions.size() else "К началу   ↺"})
			options.append({"id":"", "text":"Отойти"})
			answer = await _pick("Камин   ·   Брошенное уже не вернуть", options)
			page = page + 3 if page + 3 < actions.size() else 0
		if answer == "wager":
			if _in_debt():
				await _settle()
			else:
				# Older saves already consumed the book before the wager existed.
				await _burn(BOOK)
		elif answer == "try_fork":
			await _say("Михаил", "Ай, горячо… Эх, походу, её уже не вернуть.")
		elif not answer.is_empty() and InventoryManager.remove_item(answer):
			await _burn(answer)
	busy = false


func _burn(item: String) -> void:
	hearth.flare = 0.62
	GameState.set_flag("burned_" + item)
	if item == "secret_box":
		GameState.flags.erase("secret_box_board")
		GameState.diary_active_quests = GameState.diary_active_quests.filter(func(q): return q.title != GameState.TILE_QUEST)
	if item in ["kitchen_salt", "kitchen_sugar"] and not GameState.get_flag("kitchen_seasoning_delivered"):
		GameState.set_flag(item + "_chosen", false)
	if item in ["yard_dark_feather", "yard_red_thread"]:
		GameState.set_flag("collected_" + item, false)
	match item:
		KING:
			GameState.set_flag("living_king_burned")
			GameState.change_fragment_relationship(2)
			diary.update_quest(FATHER_QUEST, "Король сгорел. Можно рассказать папе.")
			diary.complete_quest(FATHER_QUEST)
			diary.update_quest(SVETIK_QUEST, "Король сгорел.")
			diary.complete_quest(SVETIK_QUEST)
			GameState.journal_event("Миша сжёг шахматного короля вместо того, чтобы вернуть его папе.")
			await _say("Светик", "Ха! Один ход, а у папы уже ни одного короля. Вот это я понимаю, шахматы.", true)
		"evil_blaster":
			await _say("Михаил", "Ха-ха-ха! Зло должно быть уничтожено вместе со своим оружием!")
		"super_weapon":
			GameState.set_flag("living_fork_in_fire")
			await _say("Михаил", "Вилка уже красная, а не горит. Вот это оружие!")
		BOOK:
			GameState.set_flag("living_greed_encounter")
			var old_color: Color = $Background.modulate
			$Background.modulate = Color(0.55, 0.43, 0.48)
			$FireSilhouette.show()
			$FireSilhouette.modulate.a = 0.0
			hearth.haunted = true
			svetik.begin_scripted_scene(Vector2(535, 302))
			# Leave the mouth of the fireplace clear as Misha backs away.
			var retreat := player.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			retreat.tween_method(player.scripted_step, float(player.position.x), 392.0, 0.39)
			var flare := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			flare.tween_property($FireSilhouette, "scale", Vector2.ONE * 0.31, 0.68).from(Vector2.ONE * 0.07)
			flare.tween_property($FireSilhouette, "modulate:a", 1.0, 0.3)
			flare.tween_property($FireSilhouette, "position:y", 334.0, 0.68).from(510.0)
			await _say("Алчность", "Ты сжёг мою книгу. Я заберу твою тень в залог. Хочешь её назад? Принеси мне две свои тени сразу. И ни одной чужой.")
			GameState.set_flag("greed_pledge")
			diary.add_quest(WAGER, "Алчность требует две мои тени сразу. На шахматном столике остался след сажи.")
			flare.kill()
			retreat.kill()
			hearth.haunted = false
			svetik.end_scripted_scene()
			$FireSilhouette.hide()
			$Background.modulate = old_color
			GameState.journal_event("Миша сжёг книгу, и дух из камина забрал его тень в залог. Миша испугался.")

		_:
			var title := str(GameState.inventory_details.get(item, {}).get("name", item))
			GameState.journal_event("Миша бросил в огонь предмет «" + title + "».")
			var words := "Вспыхнуло так, что я чуть брови не спалил!"
			if item.begins_with("kitchen_"):
				words = "Банка лопнула. Придётся взять запасную на кухне."
			elif item == "yard_green_glass":
				words = "Стекло треснуло. На раме моего окна остался ещё один зелёный осколок."
			elif item == "yard_dark_feather":
				words = "Пахнет палёным. Поищу у забора ещё одно перо."
			elif item == "yard_red_thread":
				words = "Хорошо, что на верстаке осталась целая катушка."
			elif item == "teddy":
				words = "Я думал, успею вытащить его за лапу… Прости, Тедди."
			elif item in ["old_key", "red_drawer_key", "paperclip", "medallion", "old_button"]:
				words = "Провалилось за решётку. Без кочерги не достать."
			await _say("Михаил", words)

func _in_debt() -> bool:
	return GameState.get_flag("greed_pledge") and not GameState.get_flag("greed_paid")

func _settle() -> void:
	var retreat := player.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	retreat.tween_method(player.scripted_step, float(player.position.x), 558.0, 0.62)
	hearth.haunted = true
	$FireSilhouette.show()
	$FireSilhouette.position.y = 334
	$FireSilhouette.scale = Vector2.ONE * 0.31
	$FireSilhouette.modulate.a = 1
	svetik.begin_scripted_scene(Vector2(725,302))
	var options: Array[Dictionary] = [
		{"id":"borrow","text":"Предложить тень кресла"},
		{"id":"","text":"Подумать ещё"}]
	if GameState.get_flag("greed_clue"):
		options.push_front({"id":"light","text":"Попросить Светика светить с другой стороны"})
		options.push_front({"id":"wax","text":"Отдать восковую пешку вместе с её тенью"})
	var pick := await _pick("Алчность ждёт две твои тени", options)
	if pick.is_empty():
		retreat.kill()
	if pick == "borrow":
		await _say("Алчность", "У тебя теперь четыре ноги и спинка? Я коллекционирую редкости, мальчик, но меру знаю.")
	elif pick == "wax":
		await _say("Алчность", "Фигурка твоя. А тень у неё своя. Сосчитай лучше, сколько в комнате огней.")
	elif pick == "light":
		await _say("Михаил", "Сначала верни мою. Иначе как я её удвою? Светик, свети справа!")
		GameState.set_flag("greed_double")
		svetik.scripted_target = Vector2(player.position.x + 185, 344)
		await _say("Алчность", "Одна от огня, другая от светляка… Обе твои. Беру! Какую оставишь мне?")
		var choice := await _pick("В договоре сказано только «принеси»", [
			{"id":"trick","text":"Я принёс обе. Отдавать не обещал."},
			{"id":"gift","text":"Бери вторую. Светик, погасни!"}])
		GameState.set_flag("greed_trick", choice == "trick")
		GameState.set_flag("greed_paid")
		GameState.set_flag("greed_double",false)
		if choice == "trick":
			await _say("Алчность", "Мелкий шрифт… А ведь я сам его придумал. Уноси свою тень, пока я не вписал запятую.")
			GameState.journal_event("Миша перехитрил духа: обещал принести две тени, но не обещал отдавать. Тень вернулась.")
		else:
			svetik.hide()
			await _say("Алчность", "Куда она… Ах ты ж! Первый раз мне подарили вещь, которая кончилась раньше, чем я сказал спасибо.")
			GameState.journal_event("Миша отдал духу вторую тень и попросил меня погаснуть. Подарок исчез, а своя тень вернулась.")
		diary.update_quest(WAGER,"Я принёс две тени и ушёл со своей. Алчность осталась с пустыми руками.")
		diary.complete_quest(WAGER)
	retreat.kill()
	hearth.haunted = false
	svetik.end_scripted_scene()
	$FireSilhouette.hide()

func _board() -> void:
	if busy:
		return
	busy = true
	if _in_debt() and not GameState.get_flag("greed_clue"):
		svetik.begin_scripted_scene(Vector2(1480, 355))
		await _say("Михаил", "На белой клетке восковая пешка. От окна у неё одна тень. Светик, подлети поближе… Ой, теперь две!")
		svetik.end_scripted_scene()
		GameState.set_flag("greed_clue")
		diary.update_quest(WAGER, "Два огонька дают две тени. Позови Алчность у камина и попроси Светика помочь.")
	elif _king_resolved():
		await _say("Михаил", "Король снова дома. Теперь мой ход." if GameState.get_flag("living_king_returned") else "Папа поставил на место короля напёрсток. Всё равно хочет играть.")
	else:
		GameState.set_flag("board_seen")
		diary.update_quest(FATHER_QUEST, "На сукне клочок плюша. Проверь шкаф в спальне, где лежат игрушки.")
		await _say("Михаил", "На клетке клочок плюша. Тедди! Я сделал ему трон в шкафу. Неужели там и король?")
	busy = false
