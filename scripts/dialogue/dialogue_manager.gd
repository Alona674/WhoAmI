extends CanvasLayer

signal dialogue_closed

@onready var continue_hint: Label = $DialogueBox/ContinueHint
@onready var dialogue_box: Control = $DialogueBox
@onready var text_label: Label = $DialogueBox/Text
@onready var speaker_label: Label = $DialogueBox/Speaker
@onready var end_button: Button = $DialogueBox/EndButton
@onready var write_button: Button = $DialogueBox/WriteButton
@onready var message_input: LineEdit = $DialogueBox/MessageInput
@onready var send_button: Button = $DialogueBox/SendButton

var pages: Array[String] = []
var prank_button: Button
var player: CharacterBody2D
var is_open: bool = false
var typing: bool = false
var closing: bool = false
var waiting_for_chat: bool = false
var chat_enabled: bool = false
var temporarily_summoned_svetik: bool = false
var typing_speed: float = 0.03
var typing_tween: Tween
var dialogue_sequence: Array[String] = []
var dialogue_sequence_index: int = 0


func _ready() -> void:
	dialogue_box.offset_left = 0
	dialogue_box.offset_right = 0
	dialogue_box.offset_bottom = 0
	dialogue_box.offset_top = -360
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color("241f2ef7")
	dialogue_box.add_theme_stylebox_override("panel",paper)
	var torn := Polygon2D.new()
	var edge := PackedVector2Array([Vector2(0,3)])
	var random := RandomNumberGenerator.new()
	random.seed = 134
	for x in range(0,1921,12):
		edge.append(Vector2(x,random.randf_range(-10,-3)))
	edge.append(Vector2(1920,3))
	torn.polygon = edge
	torn.color = paper.bg_color
	dialogue_box.add_child(torn)
	speaker_label.add_theme_color_override("font_color", Color("a4d7d1"))
	speaker_label.add_theme_font_size_override("font_size",32)
	text_label.add_theme_font_size_override("font_size",31)
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.offset_left = 80
	speaker_label.offset_left = 80
	continue_hint.text = "E   ·   Дальше"
	dialogue_box.hide()
	continue_hint.hide()
	end_button.pressed.connect(hide_dialogue)
	write_button.pressed.connect(_on_write_pressed)
	send_button.pressed.connect(_send_message)
	message_input.text_submitted.connect(_on_message_submitted)
	SvetikClient.chat_reply.connect(_on_chat_reply)
	prank_button = Button.new()
	prank_button.name = "PrankQuestButton"
	prank_button.position = Vector2(30, 180)
	prank_button.custom_minimum_size = Vector2(320, 45)
	prank_button.hide()
	dialogue_box.add_child(prank_button)
	prank_button.pressed.connect(_on_prank_quest_pressed)


func show_dialogue(speaker: String, text: String, allow_chat: bool = false) -> void:
	if is_open or closing:
		return

	dialogue_sequence.clear()
	dialogue_sequence_index = 0
	_start_dialogue(speaker, text, allow_chat)


func show_dialogue_sequence(speaker: String, lines: Array[String]) -> void:
	if is_open or closing or lines.is_empty():
		return

	dialogue_sequence = lines
	dialogue_sequence_index = 0
	_start_dialogue(speaker, dialogue_sequence[0])


func _start_dialogue(speaker: String, text: String, allow_chat: bool = false) -> void:
	player = get_tree().get_first_node_in_group("player")
	if player != null:
		player.can_move = false

	is_open = true
	chat_enabled = allow_chat
	dialogue_box.custom_minimum_size.y = 360 if allow_chat else 230
	dialogue_box.offset_top = -dialogue_box.custom_minimum_size.y
	dialogue_box.offset_bottom = 0
	continue_hint.position.y = 172
	waiting_for_chat = false
	speaker_label.text = speaker
	_set_dialogue_text(text)
	prank_button.hide()
	end_button.hide()
	write_button.hide()
	message_input.hide()
	send_button.hide()
	continue_hint.hide()
	dialogue_box.modulate.a = 1.0
	dialogue_box.show()


func _set_dialogue_text(text: String) -> void:
	pages.clear()
	# Leave room for two lines above the actions, even for long server replies.
	if chat_enabled:
		var font := text_label.get_theme_font("font")
		var line := ""
		var page := ""
		for word in text.replace("\n"," ").split(" ", false):
			var chunk := String(word)
			while chunk.length() > 65:
				if not line.is_empty(): pages.append((page+" "+line).strip_edges())
				pages.append(chunk.left(65))
				chunk = chunk.substr(65)
				page = ""
				line = ""
			if font.get_string_size(line+" "+chunk,HORIZONTAL_ALIGNMENT_LEFT,-1,31).x > 1660:
				if page.is_empty():
					page = line
				else:
					pages.append(page+"\n"+line)
					page = ""
				line = ""
			line = (line+" "+chunk).strip_edges()
		pages.append((page+"\n"+line).strip_edges())
		text = pages.pop_front()
	_type_page(text)

func _type_page(text: String) -> void:
	text_label.text = text
	text_label.visible_characters = 0
	typing = true
	continue_hint.hide()
	if typing_tween:
		typing_tween.kill()
	typing_tween = create_tween()
	typing_tween.tween_property(text_label, "visible_characters", text.length(), minf(text.length() * typing_speed, 2.4 if chat_enabled else 6.0))
	typing_tween.tween_callback(_on_typing_finished)


func _on_typing_finished() -> void:
	if not is_open:
		return
	typing = false
	if chat_enabled:
		end_button.show()
		write_button.text = "Написать сообщение" if pages.is_empty() else "Читать дальше"
		write_button.show()
		if not pages.is_empty(): return
		prank_button.text = SvetikWorld.prank_quest_label(get_tree().current_scene)
		prank_button.visible = not prank_button.text.is_empty()
	else:
		continue_hint.show()


func hide_dialogue() -> void:
	if closing or not is_open:
		return
	closing = true
	if waiting_for_chat: SvetikClient.cancel_chat()
	message_input.clear()
	is_open = false
	waiting_for_chat = false
	typing = false
	if typing_tween:
		typing_tween.kill()
	continue_hint.hide()
	prank_button.hide()
	end_button.hide()
	write_button.hide()
	message_input.hide()
	send_button.hide()
	await create_tween().tween_property(dialogue_box, "modulate:a", 0.0, 0.2).finished
	dialogue_box.hide()
	closing = false
	if is_instance_valid(player):
		player.can_move = true
	if temporarily_summoned_svetik:
		var svetik = get_tree().current_scene.get_node_or_null("Svetik")
		if svetik != null:
			svetik.hide()
		temporarily_summoned_svetik = false
	# Record ownership before listeners advance the scene or release its lock.
	var room := get_tree().current_scene
	var allow_interrupt: bool = speaker_label.text != "Светик" and not chat_enabled and room != null and room.get("busy") != true
	var last_line := text_label.text
	dialogue_closed.emit()
	if allow_interrupt and is_inside_tree() and room == get_tree().current_scene:
		SvetikWorld.maybe_interrupt_after_action(last_line)


func _open_chat() -> void:
	if is_open or closing:
		return
	var room := get_tree().current_scene
	if room == null or room.get("busy") == true:
		return
	for path in ["UILayer/ChoiceWindow","UILayer/ContainerPanel","UILayer/Diary","UILayer/DinnerTransition"]:
		var panel := room.get_node_or_null(path) as CanvasItem
		if panel and panel.is_visible_in_tree():
			return
	if room.has_method("can_talk_to_svetik") and not room.can_talk_to_svetik():
		return
	var current_player = get_tree().get_first_node_in_group("player")
	if current_player != null and not current_player.can_move:
		return
	var svetik = get_tree().current_scene.get_node_or_null("Svetik")
	if svetik != null and not svetik.visible:
		temporarily_summoned_svetik = true
		svetik.show()
	SvetikWorld.prepare_task()
	var reminder := SvetikWorld.instruction()
	if not reminder or GameState.get_flag("parents_exposed"):
		reminder = "Ну что, Миша, будем вести себя прилично? Только не говори, что да."
		if GameState.get_flag("escape_plan") and GameState.has_item("evil_blaster") and not GameState.get_flag("live_blaster"):
			reminder = "Достань бластер через Q! Попадёшь моим лучом в три цели, сделаю его настоящим."
		if GameState.get_flag("kitchen_dinner_finished"):
			reminder = "Они просили не подходить к окну. Так чего мы ждём?" if not GameState.get_flag("echo_seen") else "Спорим, в их спальне найдётся что-то поинтереснее запретов?"
		if GameState.get_flag("song_test"): reminder = "Пусть сами назовут слово. Не подсказывай, даже если попросят."
		if GameState.get_flag("parents_exposed"): reminder = "Не жди их разрешения. Выход слева в коридоре, потом к калитке!"
		if not SvetikWorld.timed().is_empty(): reminder = "Уже сдаёшься? Можешь попросить меня перестать."
	var past: Array = GameState.flags.get("chat",[])
	if not past.is_empty() and SvetikWorld.timed().is_empty() and SvetikWorld.instruction().is_empty():
		reminder = "Слушаю. Продолжим?" if not GameState.get_flag("offended") else "Я всё ещё здесь. И всё ещё немного дуюсь."
		if GameState.get_flag("resume_chat") and not GameState.get_flag("offended"):
			reminder = "Мы остановились на твоём «"+str(past[-2]).trim_prefix("Миша: ").left(54)+"». Что дальше?" if past.size()>=2 else "Я слушаю."
		GameState.set_flag("resume_chat",not GameState.get_flag("resume_chat"))
	if GameState.get_flag("escape_plan"):
		reminder = "Заряди игрушку через Q. Потом стреляй в замки." if GameState.has_item("evil_blaster") else "Хватай бластер в шкафу твоей спальни! Я прикрою."
		if GameState.ready_to_run(): reminder = "Целься в замок левой двери. Потом в щеколду калитки!"
	if get_tree().current_scene.name=="Kitchen" and GameState.get_flag("kitchen_dinner_finished") and not GameState.get_flag("room_key") and not GameState.get_flag("parents_exposed"):
		reminder = "Я держу полумрак. Иди к маме!" if GameState.get_flag("heist_dark") else "Могу приглушить свет. Только объясни, зачем тебе темнота."
	show_dialogue("Светик", reminder, true)


func _input(event: InputEvent) -> void:
	if get_tree().paused or event.is_echo():
		return
	# E advances/closes ordinary dialogue. Svetik's chat stays open until Tab,
	# so typing or trying to dismiss his reply never eats the player's message.
	if is_open and not chat_enabled and event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		if typing:
			if typing_tween:
				typing_tween.kill()
			text_label.visible_characters = -1
			_on_typing_finished()
		else:
			if dialogue_sequence_index < dialogue_sequence.size() - 1:
				dialogue_sequence_index += 1
				_set_dialogue_text(dialogue_sequence[dialogue_sequence_index])
			else:
				dialogue_sequence.clear()
				dialogue_sequence_index = 0
				hide_dialogue()
		return
	if event.is_action_pressed("chat"):
		if is_open:
			if chat_enabled:
				get_viewport().set_input_as_handled()
				hide_dialogue()
		else:
			get_viewport().set_input_as_handled()
			_open_chat()


func _on_write_pressed() -> void:
	prank_button.hide()
	if not pages.is_empty():
		write_button.hide()
		_type_page(pages.pop_front())
		return
	end_button.hide()
	message_input.show()
	send_button.show()
	write_button.hide()
	message_input.grab_focus()


var question := ""
func _send_message() -> void:
	var message := message_input.text.strip_edges()
	if message.is_empty() or waiting_for_chat:
		return
	question = message
	waiting_for_chat = true
	message_input.clear()
	message_input.hide()
	send_button.hide()
	write_button.hide()
	text_label.text = "Светик думает..."
	text_label.visible_characters = -1
	continue_hint.hide()
	var local := SvetikWorld.local_reply(message)
	if not local.is_empty():
		_on_chat_reply(local,[])
	else:
		SvetikClient.send_chat(message)


func _on_message_submitted(_text: String) -> void:
	_send_message()


func _on_chat_reply(text: String, actions: Array) -> void:
	if not is_open or not waiting_for_chat or not chat_enabled:
		return
	waiting_for_chat = false
	if question and not text.begins_with("Не получается связаться"):
		SvetikWorld.remember(question,text)
		question = ""
	SvetikWorld.apply_actions(actions)
	speaker_label.text = "Светик"
	_set_dialogue_text(text)


func _on_prank_quest_pressed() -> void:
	if not is_open or not chat_enabled or waiting_for_chat or typing:
		return
	var reply: String = SvetikWorld.run_prank_quest(get_tree().current_scene)
	prank_button.hide()
	end_button.hide()
	write_button.hide()
	_set_dialogue_text(reply)
