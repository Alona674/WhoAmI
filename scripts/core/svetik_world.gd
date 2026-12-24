extends Node

## Действия Светика в комнатах. Доступные объекты намеренно перечислены явно:
## двери, персонажи и сюжетные узлы командами модели не изменяются.
const ROOM_OBJECTS := {
	"Kitchen": ["Scales", "Chest", "Jug"],
}
## Имена должны совпадать с корневыми узлами сцен (включая lowercase corridor).
const ROOM_NAMES := ["Bedroom", "corridor", "Kitchen", "Bathroom", "LivingRoom", "Yard", "Parents"]
const MOVED_OBJECT_SCRIPT := preload("res://scripts/core/svetik_moved_object.gd")
const OBJECT_VISUAL_DEFAULTS := {
	"Kitchen/Scales": {"texture_path": "res://art/paper/scales.tres", "sprite_scale_x": 0.12545, "sprite_scale_y": 0.12545, "shape_width": 120.0, "shape_height": 150.0, "shape_type": "RectangleShape2D"},
	"Kitchen/Chest": {"texture_path": "res://art/paper/chest.tres", "sprite_scale_x": 0.10102, "sprite_scale_y": 0.10102, "shape_width": 84.0, "shape_height": 48.0, "shape_type": "RectangleShape2D"},
	"Kitchen/Jug": {"texture_path": "res://art/paper/jug.tres", "sprite_scale_x": 0.391, "sprite_scale_y": 0.391, "shape_width": 100.0, "shape_height": 120.0, "shape_type": "RectangleShape2D"},

}

var brightness: float = 1.0
var screen_rotation_degrees: float = 0.0
var prank_cooldown: bool = false
var prank_rng := RandomNumberGenerator.new()


func _ready() -> void:
	prank_rng.randomize()
	GameState.inventory_updated.connect(item_changed)
	brightness = GameState.svetik_brightness
	screen_rotation_degrees = GameState.svetik_screen_rotation_degrees


func maybe_interrupt_after_action(_context: String) -> void:
	if not GameState.svetik_has_appeared or prank_cooldown or prank_rng.randf() > 0.22:
		return
	var scene := get_tree().current_scene
	if scene == null or scene.get("busy") == true or get_tree().paused:
		return
	var dialogue = scene.get_node_or_null("DialogueManager")
	if dialogue == null or dialogue.is_open or dialogue.closing:
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null or not bool(player.get("can_move")):
		return
	var diary := scene.get_node_or_null("UILayer/Diary") as Control
	if GameState.get_flag("heist_dark") or not timed().is_empty() or not task().is_empty() or GameState.get_flag("parents_unlocked") or (diary and diary.visible):
		return
	prank_cooldown = true
	var words: String
	if prank_rng.randf() < 0.65:
		var tricks := ["invert","skates","stutter","gust","shuffle"]
		var kind: String = tricks.pick_random()
		if suggestion.get("session") == GameState.journal_session and suggestion.get("trick") in tricks:
			kind = suggestion.trick
		words = play_trick(kind)
	else:
		words = challenge(scene, prank_rng.randi_range(0,4))
	dialogue.show_dialogue("Светик", words, true)
	await get_tree().create_timer(50.0).timeout
	prank_cooldown = false

# A model may choose a goal, but only the game can change state or award a win.
const GAMES := {
	"jump_rope":["Yard", "Во дворе", "Прыгни через скакалку", "А ну-ка, попрыгай! Только не взлети выше меня."],
	"dirty_sock":["Bathroom", "В ванной", "Сотри носком кляксы", "Держу пари, моя клякса переживёт твой носок!"],
	"toy_robot":["Bedroom", "В спальне", "Повтори команды робота", "Твой робот уверяет, что ты разучился маршировать. Проверим?"],
	"memory":["corridor", "В коридоре", "Найди пропажу", "Я спрячу одну вещь. Моргнёшь и пропустишь!"]
}
const EFFECTS := ["Перепутал ноги и спрятал свет!", "Дом чуть-чуть набок!", "Пол в карамели! Ноги вязнут?", "Поменял лево и право!", "Приклеил подошвы!"]
var suggestion := {}
var preparing := false

func task() -> Dictionary:
	return GameState.flags.get("svetik_task", {})

func available() -> Array:
	var pool := []
	for id in GAMES:
		if id == "memory" or GameState.has_item(id):
			pool.append(id)
	return pool

func prepare_task() -> void:
	if GameState.get_flag("parents_exposed") and (not GameState.has_item("evil_blaster") or GameState.get_flag("live_blaster")): return
	if GameState.get_flag("escape_plan") and GameState.has_item("evil_blaster") and not GameState.get_flag("blaster_offer") and not GameState.get_flag("live_blaster"):
		item_changed()
	if preparing or (suggestion.get("session") == GameState.journal_session and suggestion.get("pool") == available()) or not task().is_empty() or DisplayServer.get_name() == "headless":
		return
	var session := GameState.journal_session
	var pool := available()
	var req := HTTPRequest.new()
	req.timeout = 45
	add_child(req)
	var data := JSON.stringify({"relationship":clampi(GameState.get_fragment_relationship(),-10,10), "games":pool, "last":GameState.flags.get("last_game", "")})
	if req.request(SvetikClient.SERVER_URL + "/challenge", ["Content-Type: application/json"], HTTPClient.METHOD_POST, data) != OK:
		req.queue_free()
		return
	preparing = true
	var response: Array = await req.request_completed
	req.queue_free()
	preparing = false
	if session != GameState.journal_session or pool != available():
		if GameState.svetik_has_appeared:
			prepare_task.call_deferred()
		return
	if response[1] != 200 or not task().is_empty():
		return
	var draft = JSON.parse_string(response[3].get_string_from_utf8())
	if draft is Dictionary and draft.get("game") in pool and draft.get("line") is String and draft.get("goal") is float:
		draft.pool = pool
		draft.session = session
		suggestion = draft

func instruction() -> String:
	var data := task()
	if data.is_empty():
		return ""
	return "Нажми F. " + str(GAMES[data.game][2]) + "."

func challenge(room: Node, effect: int, step := -1) -> String:
	if not task().is_empty():
		return instruction()
	if not timed().is_empty(): return "Погоди, я ещё с этой забавой не закончил!"
	var pool := available()
	if pool.size() > 1:
		pool.erase(GameState.flags.get("last_game","memory"))
	var planned: bool = suggestion.get("session") == GameState.journal_session and suggestion.get("game") in pool
	var game: String = suggestion.game if planned else pool.pick_random()
	var goal := clampi(int(suggestion.goal),3,5) if planned else randi_range(3,5)
	if game == "memory": goal = 1
	var words: String = suggestion.line.left(78) if planned else GAMES[game][3]
	suggestion.clear()
	GameState.flags.svetik_task = {"game":game, "effect":effect, "goal":goal, "step":step}
	apply_task(room)
	update_task()
	return EFFECTS[effect] + " " + words + " " + instruction()

func update_task() -> void:
	if int(task().step) >= 0:
		_prank_quest_update_diary(instruction())
	else:
		GameState.objective("Уговор со Светиком",instruction())

func item_changed() -> void:
	GameState.toys()
	if GameState.has_item("chess_king") and GameState.get_flag("living_king_requested") and not GameState.get_flag("parents_exposed"):
		GameState.objective("Пропавший король","Отдай белого короля папе.")
	if GameState.get_flag("escape_plan") and GameState.has_item("evil_blaster") and not GameState.get_flag("live_blaster"):
		if not GameState.get_flag("blaster_offer"):
			GameState.set_flag("blaster_offer")
			GameState.journal_event("Я пообещал Мише настоящий заряд, если он поймает три блика игрушечным бластером.")
		GameState.objective("Поймать блик","Выбери бластер в инвентаре (Q). Поворотами зеркал направь луч в три мишени.")
	elif not GameState.get_flag("escape_plan") and not GameState.has_item("evil_blaster") and GameState.get_flag("blaster_offer") and not GameState.get_flag("live_blaster"):
		GameState.diary_active_quests = GameState.diary_active_quests.filter(func(q): return q.title != "Поймать блик")
	if task().is_empty() and GameState.svetik_has_appeared and get_tree().current_scene:
		prepare_task.call_deferred()
	if task().is_empty() or task().game in available():
		return
	task().game = "memory"
	task().goal = 1
	update_task()
	GameState.tip("Светик изменил условие!  " + instruction())

func active_effect() -> int:
	if GameState.get_flag("parents_exposed"): return -1
	return int(task().get("effect",-1))

func apply_task(room: Node) -> void:
	var actor = room.get_node_or_null("Player")
	if actor == null: return
	var effect := active_effect()
	actor.controls_reversed = effect in [0,3] or timed() == "invert"
	actor.speed_multiplier = 0.62 if effect in [2,4] else 1.0
	if timed() == "skates": actor.speed_multiplier = 1.45
	if GameState.get_flag("basket"): actor.speed_multiplier *= 0.53
	if bruise() > 0: actor.speed_multiplier *= 0.68
	_set_brightness(brightness,room)
	_rotate_screen(screen_rotation_degrees)

func finish_task() -> void:
	if task().is_empty(): return
	var step := int(task().step)
	GameState.flags.last_game = task().game
	GameState.flags.erase("svetik_task")
	apply_task(get_tree().current_scene)
	GameState.journal_event("Миша выиграл у меня в игре «%s». Пришлось снять заклятие." % GAMES[GameState.flags.last_game][2])
	if step >= 0:
		GameState.set_flag("svetik_quest_" + PRANK_ROOMS[step])
		GameState.checkpoint(PRANK_QUEST+" · "+str(step+1))
		if step == 2:
			_prank_quest_update_diary("3/3. Позови Светика и выбери «Отчитаться Светику».")
		else:
			_prank_quest_update_diary("Побед %d из 3. Открой чат на Tab и выбери «Устроить шалость»." % (step+1))
	else:
		GameState.finish_diary_quest("Уговор со Светиком")
	prepare_task()
	GameState.tip("Светик    Ладно, уговор есть уговор. Всё вернул!")

func timed() -> String:
	return str(GameState.flags.get("trick",""))

func bruise() -> float:
	return float(GameState.flags.get("bruise",0.0))

func play_trick(kind: String) -> String:
	if not kind in ["invert","skates","stutter","gust","shuffle"]: return ""
	if not timed().is_empty() or not task().is_empty(): return "Дай сначала доиграть!"
	if GameState.get_flag("parents_exposed"): return "Никаких фокусов. Беги к калитке!"
	var room := get_tree().current_scene
	if not room or not room.has_node("Player"): return ""
	GameState.flags.trick = kind
	GameState.flags.seconds = prank_rng.randf_range(19,31)
	GameState.flags.asked_stop = false
	if suggestion.get("session") == GameState.journal_session and suggestion.get("relent") is bool:
		GameState.flags.relent = suggestion.relent
		suggestion.clear()
	var line := ""
	match kind:
		"invert":
			GameState.flags.bruise = 9.0
			GameState.flags.bumps = int(GameState.flags.get("bumps",0))+1
			line = "Потолок теперь пол! Ой. Локтем стукнулся? Давай пока потише."
			GameState.journal_event("Я перевернул дом, а Миша ушиб локоть и теперь идёт медленнее. С этим я переборщил.")
		"skates": line = "Намазал подошвы воском. Попробуй теперь остановиться у двери!"
		"gust": line = "Сквозняк заказывал? Теперь против ветра придётся идти боком!"
		"shuffle": line = "Теперь каждые два удара сердца лево и право меняются местами!"
		"stutter": line = "Раз, два, замри! Теперь ноги делают паузу после каждого рывка."
	apply_task(room)
	return line + " Надоест — попроси меня остановиться."

func ask_to_stop() -> String:
	if timed().is_empty(): return "Я уже всё убрал."
	var chance := clampf(0.52+0.07*GameState.get_fragment_relationship(),0.20,0.92)
	var agrees: bool = GameState.flags.get("relent",prank_rng.randf() < chance)
	if GameState.get_flag("asked_stop") or bruise() > 0 or agrees:
		end_trick()
		return "Ладно. Раз тебе не смешно, убираю."
	GameState.set_flag("asked_stop")
	GameState.flags.seconds = minf(6,float(GameState.flags.seconds))
	return "Ещё чуточку! Ну ладно, если ещё раз попросишь — уберу сразу."

func end_trick() -> void:
	GameState.flags.erase("trick")
	GameState.flags.erase("seconds")
	GameState.flags.erase("asked_stop")
	GameState.flags.erase("relent")
	apply_task(get_tree().current_scene)

func local_reply(message: String) -> String:
	var words := message.to_lower().replace("ё","е")
	for key in ["хватит","переста","прекрати","останов","верни как","отмени","убери","не надо","сними","отпусти","стоп"]:
		if key in words and not timed().is_empty(): return ask_to_stop()
	var response := converse(words)
	if response: return response
	if words.begins_with("не ") or " не " in words: return ""
	if "шалость" in words or "напакости" in words or "пакость" in words:
		if not task().is_empty(): return instruction()
		var prank: String = ["invert","skates","stutter","gust","shuffle"].pick_random()
		if suggestion.get("session") == GameState.journal_session and suggestion.get("trick") in ["invert","skates","stutter","gust","shuffle"]:
			prank = suggestion.trick
		return play_trick(prank)
	if ("переверни" in words or "вверх дном" in words) and not words.contains("градус") and not words.contains("°"): return play_trick("invert")
	if "вверх дном" in words or "вверх тормашками" in words or "переверни все" in words or "переверни дом" in words or "переверни мир" in words:
		return play_trick("invert")
	if "коньки" in words or "скользкий пол" in words: return play_trick("skates")
	if "замри" in words or "заморозь ноги" in words: return play_trick("stutter")
	if "бластер" in words and GameState.get_flag("escape_plan") and GameState.has_item("evil_blaster"):
		return "Бей по засову, только не по людям!" if GameState.get_flag("live_blaster") else "Открой Q и достань бластер! Дотяни луч через зеркала до моих мишеней. Получится — заряжу по-настоящему."
	return ""

func _process(delta: float) -> void:
	if timed().is_empty() and bruise() <= 0: return
	var room := get_tree().current_scene
	if get_tree().paused or room == null or room.get("busy") == true or not room.has_node("Player") or not room.get_node("Player").can_move: return
	if bruise() > 0:
		GameState.flags.bruise = maxf(0,bruise()-delta)
		if bruise() <= 0:
			apply_task(room)
			GameState.tip("Михаил    Локоть больше не болит. Можно бежать.")
	if timed().is_empty(): return
	GameState.flags.seconds = float(GameState.flags.seconds)-delta
	if GameState.flags.seconds <= 0:
		end_trick()
		GameState.tip("Светик    Всё, мне надоело. Скучно ты падаешь!")

func refused(game: String) -> void:
	if task().get("game") != game: return
	task().refusals = mini(2,int(task().get("refusals",0))+1)
	GameState.tip("Светик    Сбегаешь? Тогда в следующий раз будет посложнее!    F")

func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused or task().is_empty() or not (event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F):
		return
	var room := get_tree().current_scene
	if not room or not room.has_node("Player") or room.get("busy") or not room.get_node("Player").can_move:
		return
	get_viewport().set_input_as_handled()
	play(task().game)

func play(game: String) -> void:
	var room := get_tree().current_scene
	if not game in available() or get_tree().paused: return
	var match_task: bool = task().get("game") == game
	var panel = load("res://scripts/UI/trial.gd").new()
	panel.game = game
	panel.goal = int(task().goal) if match_task else 4
	if game == "memory": panel.goal = 1
	panel.refusals = int(task().get("refusals",0)) if match_task else 0
	room.add_child(panel)
	if match_task:
		panel.won.connect(finish_task, CONNECT_ONE_SHOT)

func get_chat_context(scene_root: Node) -> Dictionary:
	var room := str(scene_root.name) if scene_root != null else "unknown"
	var quests: Array[String] = []
	for quest in GameState.diary_active_quests:
		quests.append("%s — %s" % [quest.get("title", ""), quest.get("description", "")])
	var items: Array[String] = []
	for item in InventoryManager.items:
		items.append(str(item.name))
	var objects: Array[Dictionary] = []
	for room_name in ROOM_OBJECTS:
		for object_name in ROOM_OBJECTS[room_name]:
			var key := _object_key(room_name, object_name)
			var object_state: Dictionary = GameState.world_object_positions.get(key, {"room": room_name})
			objects.append({
				"room": room_name,
				"object": object_name,
				"located_in": object_state.get("room", room_name),
				"x": object_state.get("x", null),
				"y": object_state.get("y", null),
				"broken": GameState.broken_world_objects.has(key),
				"stolen": GameState.stolen_world_objects.has(key),
			})
	return {
		"room": room,
		"rooms": ROOM_NAMES,
		"objects": objects,
		"brightness": brightness,
		"screen_rotation_degrees": screen_rotation_degrees,
		"relationship": clampi(GameState.get_fragment_relationship(), -10, 10),
		"active_quests": quests,
		"inventory": items,
		"events": GameState.diary_history_pages.slice(-5),
		"chat":GameState.flags.get("chat",[]),
		"coordinate_bounds": {"x": [30, 2150], "y": [30, 850]},
	}


var next_shadow_time := 0

func shadow_ready() -> bool:
	return GameState.svetik_has_appeared and (not GameState.get_flag("greed_pledge") or GameState.get_flag("greed_paid")) and Time.get_ticks_msec() >= next_shadow_time

func apply_actions(actions: Array) -> void:
	for action in actions:
		if not action is Dictionary:
			continue
		match action.get("type", ""):
			"shadow_scare":
				var actor := get_tree().get_first_node_in_group("player")
				if actor and shadow_ready() and actor.has_node("PaperStage"):
					next_shadow_time = Time.get_ticks_msec() + 300000
					actor.get_node("PaperStage").scare()
			"set_brightness":
				_set_brightness(float(action.get("value", 1.0)))
			"rotate_screen":
				_rotate_screen(float(action.get("degrees", 0.0)))
			"move_object":
				_move_object(action)
			"break_object":
				_break_object(action)
			"steal_object":
				_steal_object(action)


func restore_room(scene_root: Node) -> void:
	if scene_root == null:
		return
	call_deferred("_restore_room_deferred", scene_root)


func _restore_room_deferred(scene_root: Node) -> void:
	if not is_instance_valid(scene_root):
		return
	_set_brightness(GameState.svetik_brightness, scene_root)
	_rotate_screen(GameState.svetik_screen_rotation_degrees)
	var room := str(scene_root.name)
	var saved_positions: Dictionary = GameState.world_object_positions
	var broken: Array = GameState.broken_world_objects
	for object_name in ROOM_OBJECTS.get(room, []):
		var key := _object_key(room, object_name)
		var item := scene_root.get_node_or_null(NodePath(object_name))
		if item == null:
			continue
		var object_state: Dictionary = saved_positions.get(key, _default_object_visual(room, object_name))
		object_state.merge(_capture_object_visual(item), true)
		if not object_state.has("room"):
			object_state["room"] = room
		saved_positions[key] = object_state
		if broken.has(key) or GameState.stolen_world_objects.has(key):
			_set_item_visible(item, false)
			continue
		var should_show: bool = str(object_state.get("room", room)) == room
		_set_item_visible(item, should_show)
		if should_show and object_state.has("x") and object_state.has("y"):
			var item_2d := item as Node2D
			if item_2d != null:
				item_2d.global_position = Vector2(float(object_state.x), float(object_state.y))
	_restore_moved_proxies(scene_root)
	apply_task(scene_root)
	if not task().is_empty() and not GameState.get_flag("parents_exposed"):
		GameState.tip(instruction())
	elif GameState.svetik_has_appeared:
		prepare_task()


func _set_brightness(value: float, scene_root: Node = null) -> void:
	brightness = clampf(value, 0.2, 1.8)
	GameState.svetik_brightness = brightness
	if scene_root == null:
		scene_root = get_tree().current_scene
	if scene_root == null:
		return
	var modulation := scene_root.get_node_or_null("SvetikLightModulation") as CanvasModulate
	if modulation == null:
		modulation = CanvasModulate.new()
		modulation.name = "SvetikLightModulation"
		scene_root.add_child(modulation)
	var tint := Color.WHITE
	match active_effect():
		0: tint = Color(0.60,0.60,0.75)
		2: tint = Color(1.15,0.90,0.65)
	modulation.color = Color("67618c") if scene_root.name=="Kitchen" and GameState.get_flag("heist_dark") else tint * Color(brightness, brightness, brightness, 1.0)


func _rotate_screen(degrees: float) -> void:
	screen_rotation_degrees = fposmod(degrees, 360.0)
	GameState.svetik_screen_rotation_degrees = screen_rotation_degrees
	var camera := get_viewport().get_camera_2d()
	if camera == null and get_tree().current_scene != null:
		camera = get_tree().current_scene.find_child("Camera2D", true, false) as Camera2D
	if camera != null:
		# Camera2D игнорирует собственный поворот по умолчанию.
		camera.ignore_rotation = false
		camera.rotation_degrees = screen_rotation_degrees + (8 if active_effect() == 1 else 0) + (180 if timed() == "invert" else 0)


func _move_object(action: Dictionary) -> void:
	var origin_room := str(action.get("room", ""))
	var object_name := str(action.get("object", ""))
	var destination_room := str(action.get("to_room", origin_room))
	if not _is_allowed_object(origin_room, object_name) or not (destination_room in ROOM_NAMES):
		return
	var x := clampf(float(action.get("x", 1000.0)), 30.0, 2150.0)
	var y := clampf(float(action.get("y", 500.0)), 30.0, 850.0)
	var key := _object_key(origin_room, object_name)
	if GameState.broken_world_objects.has(key) or GameState.stolen_world_objects.has(key):
		return
	var saved: Dictionary = GameState.world_object_positions.get(key, _default_object_visual(origin_room, object_name))
	var scene_root := get_tree().current_scene
	if scene_root != null and str(scene_root.name) == origin_room:
		var source := scene_root.get_node_or_null(NodePath(object_name))
		if source != null:
			saved.merge(_capture_object_visual(source), true)
	saved["room"] = destination_room
	saved["x"] = x
	saved["y"] = y
	GameState.world_object_positions[key] = saved
	if scene_root != null:
		var item := scene_root.get_node_or_null(NodePath(object_name))
		if item != null:
			if str(scene_root.name) == destination_room:
				var item_2d := item as Node2D
				if item_2d != null:
					item_2d.global_position = Vector2(x, y)
				_set_item_visible(item, true)
			else:
				_set_item_visible(item, false)
		_restore_moved_proxies(scene_root)
	apply_task(scene_root)
	if not task().is_empty() and not GameState.get_flag("parents_exposed"):
		GameState.tip(instruction())
	elif GameState.svetik_has_appeared:
		prepare_task()


func _break_object(action: Dictionary) -> void:
	var room := str(action.get("room", ""))
	var object_name := str(action.get("object", ""))
	if not _is_allowed_object(room, object_name):
		return
	var key := _object_key(room, object_name)
	if GameState.stolen_world_objects.has(key):
		return
	if not GameState.broken_world_objects.has(key):
		GameState.broken_world_objects.append(key)
	var scene_root := get_tree().current_scene
	if scene_root != null:
		var item := scene_root.get_node_or_null(NodePath(object_name))
		if item != null:
			_animate_item_removal(item)


func _steal_object(action: Dictionary) -> void:
	var room := str(action.get("room", ""))
	var object_name := str(action.get("object", ""))
	if not _is_allowed_object(room, object_name):
		return
	var key := _object_key(room, object_name)
	if GameState.broken_world_objects.has(key) or GameState.stolen_world_objects.has(key):
		return
	GameState.stolen_world_objects.append(key)
	var object_state: Dictionary = GameState.world_object_positions.get(key, _default_object_visual(room, object_name))
	object_state["stolen"] = true
	GameState.world_object_positions[key] = object_state
	var scene_root := get_tree().current_scene
	if scene_root != null:
		var item := scene_root.get_node_or_null(NodePath(object_name))
		if item != null:
			_animate_item_removal(item)


func _animate_item_removal(item: Node) -> void:
	if item is Area2D:
		item.monitoring = false
		item.monitorable = false
	if item is CanvasItem:
		var tween := item.create_tween()
		tween.set_parallel(true)
		var item_2d := item as Node2D
		if item_2d != null:
			tween.tween_property(item_2d, "scale", item_2d.scale * 0.08, 0.3)
		tween.tween_property(item, "modulate:a", 0.0, 0.3)
		tween.finished.connect(func(): _set_item_visible(item, false))
	else:
		_set_item_visible(item, false)


func _set_item_visible(item: Node, should_show: bool) -> void:
	if item is CanvasItem:
		item.visible = should_show
	if item is Area2D:
		item.monitoring = should_show
		item.monitorable = should_show


func _restore_moved_proxies(scene_root: Node) -> void:
	var room := str(scene_root.name)
	for origin_room in ROOM_OBJECTS:
		for object_name in ROOM_OBJECTS[origin_room]:
			if origin_room == room:
				continue
			var key := _object_key(origin_room, object_name)
			if GameState.broken_world_objects.has(key) or GameState.stolen_world_objects.has(key):
				continue
			var object_state: Dictionary = GameState.world_object_positions.get(key, {})
			if object_state.get("room", origin_room) != room:
				continue
			if scene_root.get_node_or_null(NodePath(object_name)) != null:
				continue
			var texture_path: String = object_state.get("texture_path", "")
			if texture_path != OBJECT_VISUAL_DEFAULTS[key]["texture_path"]:
				var defaults: Dictionary = OBJECT_VISUAL_DEFAULTS[key]
				texture_path = defaults.texture_path
				object_state.merge(defaults, true)
			if texture_path.is_empty() or not ResourceLoader.exists(texture_path, "Texture2D"):
				texture_path = OBJECT_VISUAL_DEFAULTS[key]["texture_path"]
			var texture := load(texture_path) as Texture2D
			if texture == null:
				continue
			var proxy := Area2D.new()
			proxy.name = object_name
			proxy.set_script(MOVED_OBJECT_SCRIPT)
			proxy.set("interaction_name", object_name)
			proxy.set("interaction_action", "Осмотреть")
			proxy.scale = Vector2(
				float(object_state.get("root_scale_x", 1.0)),
				float(object_state.get("root_scale_y", 1.0))
			)
			var sprite := Sprite2D.new()
			sprite.texture = texture
			preload("res://scripts/core/paper_stage.gd").apply_cutout(sprite)
			sprite.scale = Vector2(
				float(object_state.get("sprite_scale_x", 1.0)),
				float(object_state.get("sprite_scale_y", 1.0))
			)
			sprite.position = Vector2(
				float(object_state.get("sprite_x", 0.0)),
				float(object_state.get("sprite_y", 0.0))
			)
			proxy.add_child(sprite)
			var collision := CollisionShape2D.new()
			collision.position = Vector2(
				float(object_state.get("shape_x", 0.0)),
				float(object_state.get("shape_y", 0.0))
			)
			if object_state.get("shape_type", "") == "CircleShape2D":
				var circle := CircleShape2D.new()
				circle.radius = float(object_state.get("shape_radius", 40.0))
				collision.shape = circle
			else:
				var rectangle := RectangleShape2D.new()
				rectangle.size = Vector2(
					float(object_state.get("shape_width", 80.0)),
					float(object_state.get("shape_height", 80.0))
				)
				collision.shape = rectangle
			proxy.add_child(collision)
			scene_root.add_child(proxy)
			proxy.global_position = Vector2(float(object_state.get("x", 1000.0)), float(object_state.get("y", 500.0)))


func _capture_object_visual(item: Node) -> Dictionary:
	var data: Dictionary = {}
	var sprite := item.find_child("Sprite2D", true, false) as Sprite2D
	if sprite != null and sprite.texture != null:
		data["texture_path"] = sprite.texture.resource_path
		data["root_scale_x"] = item.scale.x if item is Node2D else 1.0
		data["root_scale_y"] = item.scale.y if item is Node2D else 1.0
		data["sprite_scale_x"] = sprite.scale.x
		data["sprite_scale_y"] = sprite.scale.y
		data["sprite_x"] = sprite.position.x
		data["sprite_y"] = sprite.position.y
	var collision := item.find_child("CollisionShape2D", true, false) as CollisionShape2D
	if collision != null and collision.shape != null:
		data["shape_x"] = collision.position.x
		data["shape_y"] = collision.position.y
		if collision.shape is CircleShape2D:
			data["shape_type"] = "CircleShape2D"
			data["shape_radius"] = collision.shape.radius
		elif collision.shape is RectangleShape2D:
			data["shape_type"] = "RectangleShape2D"
			data["shape_width"] = collision.shape.size.x
			data["shape_height"] = collision.shape.size.y
	return data


func _is_allowed_object(room: String, object_name: String) -> bool:
	return ROOM_OBJECTS.has(room) and object_name in ROOM_OBJECTS[room]


func _default_object_visual(room: String, object_name: String) -> Dictionary:
	var defaults: Dictionary = OBJECT_VISUAL_DEFAULTS.get(_object_key(room, object_name), {}).duplicate()
	defaults["root_scale_x"] = 1.0
	defaults["root_scale_y"] = 1.0
	return defaults


func _object_key(room: String, object_name: String) -> String:
	return room + "/" + object_name


# This is a scripted opt-in quest: it must work even when Ollama is offline.
const PRANK_QUEST := "Три шалости Светика"
const PRANK_ROOMS := ["bedroom", "corridor", "kitchen"]

func _prank_count() -> int:
	var count := 0
	for place in PRANK_ROOMS:
		if GameState.get_flag("svetik_quest_" + place):
			count += 1
	return count


func prank_quest_label(room: Node) -> String:
	if not timed().is_empty(): return "Хватит шалить"
	if GameState.get_flag("parents_exposed"): return ""
	if not task().is_empty(): return "Напомни условие"
	if room == null or not GameState.svetik_has_appeared or GameState.get_flag("svetik_quest_finished"):
		return ""
	if not GameState.get_flag("svetik_quest_started"):
		return "Взяться за три шалости"
	var step := _prank_count()
	if step == PRANK_ROOMS.size():
		return "Отчитаться Светику"
	return "Устроить шалость"


func _prank_quest_update_diary(description: String, completed := false) -> void:
	for i in range(GameState.diary_active_quests.size() - 1, -1, -1):
		if GameState.diary_active_quests[i].get("title") == PRANK_QUEST:
			GameState.diary_active_quests.remove_at(i)
	var entry := {"title": PRANK_QUEST, "description": description}
	if completed:
		GameState.diary_completed_quests.append(entry)
		GameState.checkpoint(PRANK_QUEST)
	else:
		GameState.diary_active_quests.append(entry)
		GameState.announce(PRANK_QUEST)


func run_prank_quest(room: Node) -> String:
	if not timed().is_empty(): return ask_to_stop()
	if not task().is_empty(): return instruction()
	if prank_quest_label(room).is_empty():
		return "На сегодня хватит. Не хочу, чтобы нас поймали на повторе."
	if not GameState.get_flag("svetik_quest_started"):
		GameState.set_flag("svetik_quest_started")
		_prank_quest_update_diary("В чате на Tab выбери «Устроить шалость». Выиграй три испытания.")
		GameState.journal_event("Миша согласился устроить со мной три шалости.")
		return "Жми «Устроить шалость». Хоть три раза подряд, если не струсишь!"
	var step := _prank_count()
	if step == PRANK_ROOMS.size():
		GameState.set_flag("svetik_quest_finished")
		GameState.change_fragment_relationship(2)
		_prank_quest_update_diary("3/3. Три комнатные шалости выполнены. Светик стал чуть ближе к Мише.", true)
		GameState.journal_event("Миша прошёл все три испытания и согласился хранить наш секрет.")
		return "Теперь это наш секрет. И не смей говорить, что я сентиментальный."
	return challenge(room, step, step)

func remember(question: String, reply: String) -> void:
	var chat: Array = GameState.flags.get("chat",[])
	chat.append("Миша: "+question.left(240))
	chat.append("Светик: "+reply.left(240))
	GameState.flags.chat = chat.slice(-16)

func converse(words: String) -> String:
	var room := get_tree().current_scene
	var rel := GameState.get_fragment_relationship()
	var f := GameState.flags
	if room and room.name=="Kitchen" and GameState.get_flag("kitchen_dinner_finished") and not GameState.get_flag("room_key") and not GameState.get_flag("parents_exposed"):
		if words.contains("светле") or words.contains("включи свет"):
			room.dim_kitchen(false)
			return "Вот и свет. Теперь они нас увидят."
		if "приглуш" in words or "потемнее" in words or "темн" in words or "затемн" in words or "сделай тише свет" in words or "свет послабее" in words or "уменьши яркость" in words or "погаси" in words or "выключи свет" in words or "потуши" in words or "убавь свет" in words or (GameState.get_flag("asked_dark") and ("ключ" in words or "стащ" in words or "укра" in words or "карман" in words)):
			if "не гаси" in words or "не выключай" in words or "не приглуш" in words: return "Пусть горит. Только ключ они так просто не отдадут."
			if not ("ключ" in words or "карман" in words or "стащ" in words or "укра" in words):
				GameState.set_flag("asked_dark")
				return "Чтобы они уснули? Скука. А если ты хочешь стащить кое-что из кармана… Ну-ка, что именно?"
			room.dim_kitchen(true)
			if not GameState.get_flag("heist_help"): GameState.change_fragment_relationship(1)
			GameState.set_flag("heist_help")
			GameState.objective("Пока они спорят","Подойди к маме слева от стола и нажми E. Нащупай кольцо с зубцами и медленно тяни вверх.")
			return "Стащить ключ у мамы? Вот это я понимаю! Я прикрою. Ищи кольцо с зубцами, не дёргай."
	if "похил" in words or "хил" in words or "подлеч" in words or "лечи" in words or "вылеч" in words or "исцел" in words or "полеч" in words or "восстанови здоровь" in words or "дай жизнь" in words or "верни жизнь" in words:
		if GameState.hp()>=3: return "Целёхонький! Дай-ка пересчитаю… Все три жизни на месте."
		if rel <= -3 and not GameState.get_flag("struck"):
			GameState.set_flag("struck")
			GameState.hurt(str(task().get("game","")))
			return "А сам меня обзывал! Вот тебе щелчок… Ой. Миш, я не хотел так сильно."
		if GameState.get_flag("heal_wait"): return "Сначала сыграй со мной или закончи дело. Потом снова попросишь."
		GameState.set_flag("heal_wait")
		if rel>=3 or (rel>=-2 and prank_rng.randf() < 0.58+0.12*rel):
			f.hp = GameState.hp()+1
			f.erase("bruise")
			apply_task(room)
			GameState.tip("Миша    Здоровье %d / 3" % GameState.hp())
			return "Закрой глаза. Щекотно? Это одна жизнь обратно влезает."
		return "Я всё ещё дуюсь. Давай сначала сыграем. Или закончи что-нибудь из дневника."
	if words in ["привет","привет!","привет светик","привет, светик","здравствуй"]:
		return "Да я никуда и не улетал! Что придумал?" if f.get("chat",[]).size()>0 else "Тише, я как раз придумываю нам игру!"
	if "о чем мы" in words or "что я говорил" in words or "что я писал" in words or "что я сказал" in words:
		var past: Array = f.get("chat",[])
		return "Ты говорил: «"+str(past[-2]).trim_prefix("Миша: ")+"»." if past else "Пока ты только позвал меня."
	if words.begins_with("не ") and ("перевер" in words or "ветер" in words): return "Ладно. Пока не буду."
	if "ветер" in words or "сквозняк" in words: return play_trick("gust")
	if "путаниц" in words or "перепутай" in words: return play_trick("shuffle")
	var intent := ""
	for part in ["буду слушаться","хочу быть хорошим","не буду воровать","не хочу пакостить","не хочу играть","игры для малышей","играть скучно","игры скучные","я за порядок","не надо шалить","шалить плохо","слушаться родителей","слушаться мам","пакостить плохо","не буду пакостить","не хочу шалить","не буду шалить","надо слушаться","расскажу маме","нельзя воровать","буду послушным","ты дурак","ты тупой","ненавижу тебя","отвали","идиот"]:
		if part in words: intent = "oppose"
	for part in ["обманем","давай украдем","давай стащим","давай пошалим","давай пакостить","не буду слушаться","не надо слушаться","не нужно слушаться"]:
		if part in words: intent = "ally"
	if "прости" in words or "извини" in words:
		if GameState.get_flag("offended"):
			GameState.change_fragment_relationship(1)
			f.erase("offended")
			f.erase("heal_wait")
		return "Ладно, мир. Только не сдавай меня взрослым."
	if intent:
		var recent: Array = f.get("stances",[])
		if not recent.has(words.strip_edges().left(90)):
			GameState.change_fragment_relationship(-1 if intent=="oppose" else 1)
			recent.append(words.strip_edges().left(90))
			f.stances = recent.slice(-8)
		if intent=="ally": return "По рукам! Ты отвлекаешь взрослых, я беру на себя свет."
		GameState.set_flag("offended")
		if "ты " in words or "отвали" in words or "идиот" in words or "ненавижу" in words:
			return "Я вообще-то тебя слышу. Хотел с тобой играть, а теперь даже светить не хочется."
		if "игр" in words: return "Скучно? Это потому, что ты ещё ни разу не сыграл конём, который думает, что он ладья."
		if "пакост" in words or "шалить" in words: return "А сахар в супе тоже считается? Жаль. Я уже придумал название для этого десерта."
		return "Даже когда они запрещают заглянуть в собственное окно? Я бы сначала выяснил, чего они так боятся."
	return ""
