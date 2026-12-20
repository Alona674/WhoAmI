extends Node

## HTTP-клиент диалогового сервера Светика.
signal chat_reply(text: String, actions: Array)

const SERVER_URL := "http://127.0.0.1:8000"
const TIMEOUT_SEC := 1800.0

var _http: HTTPRequest


var journal_request: HTTPRequest
var journal_page := ""
var journal_session := -1
var journal_room := 0
var shadow_offer := false
var retry_after := 0.0

func _ready() -> void:
	journal_request = HTTPRequest.new()
	journal_request.timeout = 140
	add_child(journal_request)
	journal_request.request_completed.connect(_journal_response)
	if DisplayServer.get_name() == "headless" and not "--test-diary" in OS.get_cmdline_user_args():
		set_process(false)
	_http = HTTPRequest.new()
	_http.timeout = TIMEOUT_SEC
	add_child(_http)
	_http.request_completed.connect(_on_request_completed)


func send_chat(message: String) -> void:
	var scene_root := get_tree().current_scene
	var payload := {
		"message": message,
		"location": scene_root.name if scene_root else "unknown",
		"context": SvetikWorld.get_chat_context(scene_root),
	}
	payload.context.shadow_allowed = message.to_lower().contains("тен") and SvetikWorld.shadow_ready()
	var error := _http.request(
		SERVER_URL + "/chat",
		["Content-Type: application/json"],
		HTTPClient.METHOD_POST,
		JSON.stringify(payload)
	)
	if error != OK:
		chat_reply.emit("Не получается связаться с сервером. Проверь, запущен ли Светик.", [])


func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	# Если сервер упал или выдал ошибку
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		chat_reply.emit("Не получается связаться с сервером. Проверь, запущен ли Светик.", [])
		return

	var data = JSON.parse_string(body.get_string_from_utf8())
	
	# Проверяем ответ от нашего нового Python-сервера
	if data is Dictionary and data.get("speak", false) == true:
		var text_reply = data.get("text", "...")
		var actions = data.get("actions", [])
		
		# Логика спавна
		var should_spawn: bool = false
		var spawn_id: String = "ai_item"
		var spawn_name: String = "Странный предмет"
		
		for act in actions:
			var type = act.get("type", "")
			if type == "spawn_object":
				should_spawn = true
				spawn_id = act.get("id", "ai_item")
				spawn_name = act.get("name", "Загадочный артефакт")
			# Тут же обрабатываем яркость от автора, если она пришла
			elif type == "set_brightness":
				var val = act.get("value", 1.0)
				var room = get_tree().current_scene
				if room:
					var tween = create_tween()
					tween.tween_property(room, "modulate", Color(val, val, val, 1.0), 1.5)

		var final_clean_text: String = text_reply
		
		# 1. Если ИИ выдал технический блок в любом формате, отрезаем всё, что после реплики
		if final_clean_text.contains("actions"):
			var parts = final_clean_text.split("actions")
			final_clean_text = parts[0] # Берём только то, что до слова actions
			
		if final_clean_text.contains("type:"):
			var parts = final_clean_text.split("type:")
			final_clean_text = parts[0] # Подстраховка: отрезаем, если пролезло type
		
		# 2. Удаляем техническое слово text: в начале строки, если оно есть
				# Находим, где именно стоит слово text
		var text_keyword_idx = final_clean_text.find("text")
		if text_keyword_idx != -1:
			# Ищем двоеточие, которое идет сразу после слова text
			var colon_idx = final_clean_text.find(":", text_keyword_idx)
			if colon_idx != -1:
				# Отрезаем всё, что было до двоеточия включительно
				final_clean_text = final_clean_text.substr(colon_idx + 1)

		
		# 3. Полностью зачищаем кавычки, двоеточия, любые фигурные и квадратные скобки
		final_clean_text = final_clean_text.replace('"', "")
		final_clean_text = final_clean_text.replace("{", "").replace("}", "")
		final_clean_text = final_clean_text.replace("[", "").replace("]", "")
		
		# Убираем возможные двоеточия и переносы строк, оставшиеся на границе текста
		final_clean_text = final_clean_text.strip_edges()
		if final_clean_text.ends_with(":"):
			final_clean_text = final_clean_text.left(final_clean_text.length() - 1)
		
		final_clean_text = final_clean_text.strip_edges()

		
		# 4. Если Светик добавил нашу фразу про материализацию, аккуратно склеиваем их в конце
				# Находим имя создаваемого предмета, если оно есть
		var spawned_item_name = "загадочный предмет"
		for act in actions:
			if act.get("type", "") == "spawn_object":
				spawned_item_name = act.get("name", spawned_item_name)
		
		# ИСПРАВЛЕНИЕ: Дописываем фразу про материализацию ТОЛЬКО если ИИ реально создал предмет (should_spawn == true)
		if should_spawn:
			var already_has_phrase = false
			var lower_item_name = spawned_item_name.to_lower()
			
			for w in ["пол", "взгляни", "соткалось", "материализовался", lower_item_name]:
				if final_clean_text.to_lower().contains(w):
					already_has_phrase = true
					break
					
			if not already_has_phrase:
				final_clean_text += " Смотри... Из осколков твоих мыслей на полу материализовался " + spawned_item_name + ". Возьми его, если осмелишься."
				
			# Сам физический спавн на пол
			_spawn_generated_item_on_floor(spawn_id, spawn_name)
		else:
			print("[GODOT]: Получен текстовый ответ без необходимости спавна.")
		
		# Отправляем в интерфейс полностью очищенную речь!
		chat_reply.emit(final_clean_text, actions)





	else:
		chat_reply.emit("Светик задумался и не ответил на JSON.", [])

# Функция сборки предмета на полу с парящей надписью "Нажмите E"
func _spawn_generated_item_on_floor(item_id: String, item_name: String) -> void:
	var current_scene = get_tree().current_scene
	var player = current_scene.find_child("Player", true, false)
	if player == null:
		player = get_tree().get_first_node_in_group("player")
		
	if player:
		# Создаем физическую зону предмета
		var drop_node = Area2D.new()
		drop_node.name = "AI_Spawned_" + item_id
		
		# Загружаем сгенерированную на Python картинку с диска
		var img_path = ProjectSettings.globalize_path("res://art/dynamic_generated.png")
		var sprite = Sprite2D.new()
		
		if FileAccess.file_exists(img_path):
			var img = Image.load_from_file(img_path)
			if img:
				var texture = ImageTexture.create_from_image(img)
				sprite.texture = texture
				sprite.scale = Vector2(0.08, 0.08) # Ужимаем до аккуратных размеров
		
		drop_node.add_child(sprite)
		
		# СОЗДАЕМ ПАРЯЩУЮ НАДПИСЬ НАД ПРЕДМЕТОМ
		var label = Label.new()
		label.name = "PickupLabel"
		label.text = "Нажмите E, чтобы подобрать"
		
		# Центрируем текст над объектом
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		# Сдвигаем надпись вверх (примерно на 40 пикселей выше центра спрайта)
		label.position = Vector2(-100, -40) 
		# Настраиваем размер зоны текста, чтобы он не переносился некрасиво
		label.custom_minimum_size = Vector2(200, 20)
		
		# Делаем надпись изначально невидимой
		label.visible = false
		drop_node.add_child(label)
		
		# Создаем коллизию зоны взаимодействия
		var collision = CollisionShape2D.new()
		var circle_shape = CircleShape2D.new()
		circle_shape.radius = 45.0 # Комфортный радиус для шага Михаила
		collision.shape = circle_shape
		drop_node.add_child(collision)
		
		# ЛОГИКА ВЗАИМОДЕЙСТВИЯ И ПОДБОРКА НА ПРЯМОМ GDSCRIPT
		var pickup_script = GDScript.new()
		pickup_script.source_code = """
extends Area2D

var item_id: String
var item_name: String
var item_description: String = "Предмет, материализованный Светиком из подсознания."
var icon_path: String = "res://art/dynamic_generated.png"

var is_player_inside: bool = false
@onready var pickup_label: Label = $PickupLabel

func _ready():
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _process(delta):
	# Если игрок стоит вплотную и нажал кнопку взаимодействия "E"
	if is_player_inside and Input.is_action_just_pressed("interact"):
		# Добавляем предмет в глобальный инвентарь
		InventoryManager.add_item(item_id, item_name, item_description, icon_path)
		# Удаляем объект с пола
		queue_free()

func _on_body_entered(body):
	if body.name.to_lower() == "player" or body.is_in_group("player"):
		is_player_inside = true
		# Включаем парящую надпись над предметом
		if pickup_label:
			pickup_label.visible = true

func _on_body_exited(body):
	if body.name.to_lower() == "player" or body.is_in_group("player"):
		is_player_inside = false
		# Прячем надпись, когда Михаил уходит в сторону
		if pickup_label:
			pickup_label.visible = false
"""
		pickup_script.reload()
		drop_node.set_script(pickup_script)
		
		# Передаем данные в объект
		drop_node.item_id = item_id
		drop_node.item_name = item_name
		
		# Размещаем объект в комнате чуть правее игрока
		drop_node.global_position = player.global_position
		drop_node.global_position.x += 90.0
		drop_node.global_position.y -= 10.0 # Ровно на пол
		
		current_scene.add_child(drop_node)
		print("[РЕЖИССЕР]: Предмет с парящим текстом 'E' создан на полу!")


# The page itself is the durable queue. Never key by index: the prologue
# inserts a page at the beginning and the player can load another save.
func _process(delta: float) -> void:
	if journal_session != GameState.journal_session:
		journal_request.cancel_request()
		journal_session = GameState.journal_session
		journal_page = ""
		retry_after = 0.0
	retry_after -= delta
	if retry_after > 0 or not journal_page.is_empty() or not GameState.svetik_has_appeared:
		return
	retry_after = 1.0
	var room := get_tree().current_scene
	if not room or not room.has_node("Player") or _http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		return
	for page in GameState.diary_history_pages:
		if not page.begins_with(GameState.PENDING):
			continue
		journal_page = page
		journal_room = room.get_instance_id()
		shadow_offer = SvetikWorld.shadow_ready() and randf() < 0.03
		var payload := {
			"event": page.trim_prefix(GameState.PENDING).left(400),
			"relationship": clampi(GameState.get_fragment_relationship(), -10, 10),
			"shadow_allowed": shadow_offer
		}
		if journal_request.request(SERVER_URL + "/diary", ["Content-Type: application/json"],
				HTTPClient.METHOD_POST, JSON.stringify(payload)) != OK:
			journal_page = ""
			retry_after = 25.0
		return

func _journal_response(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var page := journal_page
	journal_page = ""
	if journal_session != GameState.journal_session or page.is_empty():
		return
	var index := GameState.diary_history_pages.find(page)
	if index < 0:
		return
	var data: Variant = JSON.parse_string(body.get_string_from_utf8()) if result == HTTPRequest.RESULT_SUCCESS and code == 200 else null
	if not data is Dictionary or not data.get("text") is String or data.text.strip_edges().is_empty():
		retry_after = 25.0
		return
	GameState.diary_history_pages[index] = data.text
	GameState.journal_changed.emit()
	var room := get_tree().current_scene
	if shadow_offer and room and room.get_instance_id() == journal_room and room.get("busy") != true and room.get_node("Player").can_move:
		for action in data.get("actions", []):
			if action is Dictionary and action.get("type") == "shadow_scare":
				SvetikWorld.apply_actions([action])
