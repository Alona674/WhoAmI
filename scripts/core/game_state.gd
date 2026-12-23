
extends Node

signal inventory_updated
signal journal_changed
const PENDING := "Черновик · "
var journal_session := 0

const SAVE_PATH: String = "user://savegame.json"

var flags: Dictionary = {}
var inventory: Array[String] = []
var svetik_has_appeared: bool = false
var diary_svetik_intro_seen: bool = false
var diary_history_pages: Array[String] = [""]
var diary_active_quests: Array[Dictionary] = []
var diary_completed_quests: Array[Dictionary] = []
var inventory_details: Dictionary = {}
var interaction_hints_enabled: bool = true
var intro_fade_pending: bool = false
# Состояние вступления в спальне
var bedroom_intro_completed: bool = false

# Точка появления персонажа после перехода между комнатами
var next_spawn_point: String = ""

# Данные сохранения
var saved_scene: String = ""
var saved_player_position: Vector2 = Vector2.ZERO
var has_pending_player_position: bool = false

# Изменения мира, сделанные Светиком, сохраняются при переходе между комнатами.
var world_object_positions: Dictionary = {}
var broken_world_objects: Array[String] = []
var stolen_world_objects: Array[String] = []
var svetik_brightness: float = 1.0
var svetik_screen_rotation_degrees: float = 0.0


func set_flag(flag_name: String, value: bool = true) -> void:
	flags[flag_name] = value

func get_flag(flag_name: String) -> bool:
	return flags.get(flag_name, false)
	
# Отношения с осколком
func change_fragment_relationship(amount: int) -> void:
	var current_value: int = int(flags.get("fragment_relationship", 0))
	flags["fragment_relationship"] = current_value + amount


func get_fragment_relationship() -> int:
	return int(flags.get("fragment_relationship", 0))


func add_item(item_id: String) -> void:
	if not inventory.has(item_id):
		inventory.append(item_id)
		inventory_updated.emit()


func has_item(item_id: String) -> bool:
	return inventory.has(item_id)


func remove_item(item_id: String) -> void:
	if inventory.has(item_id):
		inventory.erase(item_id)
		inventory_updated.emit()


func journal_event(fact: String) -> void:
	var page := PENDING + fact
	if diary_history_pages.has(page):
		return
	if diary_history_pages == [""]:
		diary_history_pages.clear()
	diary_history_pages.append(page)
	journal_changed.emit()


func add_diary_quest(title: String, description: String) -> void:
	for quest in diary_active_quests:
		if quest.get("title", "") == title:
			return
	diary_active_quests.append({"title": title, "description": description})


func finish_diary_quest(title: String) -> void:
	for index in range(diary_active_quests.size()):
		if diary_active_quests[index].get("title", "") == title:
			diary_completed_quests.append(diary_active_quests[index])
			diary_active_quests.remove_at(index)
			return


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func can_save() -> bool:
	var player = get_tree().get_first_node_in_group("player")
	var room := get_tree().current_scene
	# A cutscene can consume an item before marking the quest complete.
	return room != null and player != null and player.can_move and not room.get("busy")


func save_game() -> bool:
	if not can_save():
		return false
	var player = get_tree().get_first_node_in_group("player")
	var current_scene := get_tree().current_scene
	var save_data: Dictionary = {
		"diary_svetik_intro_seen": diary_svetik_intro_seen,
		"svetik_has_appeared": svetik_has_appeared,
		"diary": {
			"history": diary_history_pages,
			"active_quests": diary_active_quests,
			"completed_quests": diary_completed_quests,
		},
		"scene": current_scene.scene_file_path,
		"player_position_x": player.global_position.x,
		"player_position_y": player.global_position.y,
		"flags": flags,
		"inventory": inventory,
		"inventory_details": inventory_details,
		"bedroom_intro_completed": bedroom_intro_completed,
		"world_object_positions": world_object_positions,
		"broken_world_objects": broken_world_objects,
		"stolen_world_objects": stolen_world_objects,
		"svetik_brightness": svetik_brightness,
		"svetik_screen_rotation_degrees": svetik_screen_rotation_degrees,
	}

	# Keep the previous slot intact until the whole file is written.
	var temporary := SAVE_PATH + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return false
	var written := file.store_string(JSON.stringify(save_data))
	file.flush()
	var error := file.get_error()
	file.close()
	if written and error == OK and DirAccess.rename_absolute(temporary, SAVE_PATH) == OK:
		return true
	DirAccess.remove_absolute(temporary)
	return false


func load_game() -> bool:
	if not has_save():
		return false
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(SAVE_PATH)) != OK or not json.data is Dictionary:
		return false
	var data: Dictionary = json.data
	if not _valid_save(data):
		return false
	# Godot adds the new scene at the end of the frame. Apply the snapshot
	# only after the scene change succeeds, before the next player's _ready.
	if get_tree().change_scene_to_file(data.scene) != OK:
		return false
	_apply_progress(data)
	get_tree().paused = false
	return true


func _valid_save(data: Dictionary) -> bool:
	var path = data.get("scene")
	if not path is String or path.get_base_dir() != "res://scenes/rooms":
		return false
	if not ResourceLoader.exists(path, "PackedScene") or path.ends_with("/diary.tscn"):
		return false
	for key in ["flags", "inventory_details", "world_object_positions"]:
		if not data.get(key, {}) is Dictionary:
			return false
	for key in ["inventory", "broken_world_objects", "stolen_world_objects"]:
		var ids = data.get(key, [])
		if not ids is Array or not ids.all(func(id): return id is String):
			return false
	for key in ["player_position_x", "player_position_y", "svetik_brightness", "svetik_screen_rotation_degrees"]:
		var number = data.get(key, 0)
		if typeof(number) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(number):
			return false
	for key in ["bedroom_intro_completed", "svetik_has_appeared", "diary_svetik_intro_seen"]:
		if not data.get(key, false) is bool:
			return false
	for key in ["inventory_details", "world_object_positions"]:
		for entry in data.get(key, {}).values():
			if not entry is Dictionary:
				return false
	return _valid_chapter_flags(data.get("flags", {}))


func _valid_chapter_flags(saved_flags: Dictionary) -> bool:
	if not _integer_in_range(saved_flags.get("corridor_middle_pulls", 0), 0, 5):
		return false
	if saved_flags.has("svetik_task"):
		var task = saved_flags.svetik_task
		if not task is Dictionary or not task.get("game") in ["soap","toy_robot","memory","jump_rope"]:
			return false
		if not _integer_in_range(task.get("step"),-1,2) or not _integer_in_range(task.get("goal"),3,5) or not _integer_in_range(task.get("effect"),0,4):
			return false
	var drops = saved_flags.get("chapter_item_drops", {})
	if not drops is Dictionary:
		return false
	for drop in drops.values():
		if not drop is Dictionary or not drop.get("room") is String:
			return false
		for coord in ["x", "y"]:
			if typeof(drop.get(coord)) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(drop[coord]):
				return false
	if not saved_flags.has("secret_box_board"):
		return true
	var board = saved_flags.secret_box_board
	if not board is Dictionary:
		return false
	var order = board.get("order")
	var turns = board.get("turns")
	if not order is Array or not turns is Array or order.size() != 9 or turns.size() != 9:
		return false
	# JSON decodes numbers as floats, including the tile IDs.
	var seen: Array[int] = []
	for digit in order:
		if not _integer_in_range(digit, 1, 9):
			return false
		if seen.has(int(digit)):
			return false
		seen.append(int(digit))
	for turn in turns:
		if not _integer_in_range(turn, 0, 3):
			return false
	return true


func _integer_in_range(value: Variant, low: int, high: int) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and value >= low and value <= high and value == floor(value)


const TILE_QUEST := "Пропавшая девятка"
const TILE_HINT := "На крышке след красного карандаша. Проверь стол в спальне, где лежал рисунок семьи."

func box_needs_tile() -> bool:
	return not get_flag("secret_box_open") and not get_flag("burned_secret_box") and not get_flag("box_nine_found")

func find_box_tile() -> void:
	if not box_needs_tile():
		return
	set_flag("box_nine_found")
	finish_diary_quest(TILE_QUEST)
	journal_event("Миша нашёл на письменном столе деревянную девятку от шкатулки.")

func consume_secret_box() -> void:
	set_flag("secret_box_open")
	set_flag("collected_secret_box")
	flags.erase("secret_box_board")
	var drops: Dictionary = flags.get("chapter_item_drops", {})
	drops.erase("secret_box")
	inventory_details.erase("secret_box")
	inventory.erase("secret_box")


func reset_progress() -> void:
	_apply_progress({})


func _apply_progress(save_data: Dictionary) -> void:
	journal_session += 1
	# Восстанавливаем сюжетные данные
	flags = save_data.get("flags", {})

	inventory.clear()
	for item in save_data.get("inventory", []):
		inventory.append(str(item))
	inventory_details = save_data.get("inventory_details", {})
	# Older saves could keep or drop an already opened box.
	if get_flag("secret_box_open"):
		consume_secret_box()

	bedroom_intro_completed = save_data.get(
		"bedroom_intro_completed", false
	)
	world_object_positions = save_data.get("world_object_positions", {})
	broken_world_objects.clear()
	for object_key in save_data.get("broken_world_objects", []):
		broken_world_objects.append(str(object_key))
	stolen_world_objects.clear()
	for object_key in save_data.get("stolen_world_objects", []):
		stolen_world_objects.append(str(object_key))
	svetik_brightness = float(save_data.get("svetik_brightness", 1.0))
	svetik_screen_rotation_degrees = float(save_data.get("svetik_screen_rotation_degrees", 0.0))

	# Запоминаем комнату и позицию игрока
	saved_scene = save_data.get("scene", "")
	saved_player_position = Vector2(
		float(save_data.get("player_position_x", 0.0)),
		float(save_data.get("player_position_y", 0.0))
	)
	has_pending_player_position = not saved_scene.is_empty()
	next_spawn_point = ""
	intro_fade_pending = false

	# Saves from before the diary used the bedroom intro as the greeting flag.
	svetik_has_appeared = save_data.get("svetik_has_appeared", bedroom_intro_completed)
	
	diary_svetik_intro_seen = save_data.get(
		"diary_svetik_intro_seen", false
	)
	_load_diary_content(save_data.get("diary", {}))
	advance_mystery()
	inventory_updated.emit()


func _load_diary_content(value: Variant) -> void:
	var data: Dictionary = value if value is Dictionary else {}
	diary_history_pages.clear()
	var history = data.get("history", [])
	if history is Array:
		for entry in history:
			if entry is String:
				diary_history_pages.append(entry)
	if diary_history_pages.is_empty():
		diary_history_pages.append("")
	_load_diary_quests(data.get("active_quests", []), diary_active_quests)
	_load_diary_quests(data.get("completed_quests", []), diary_completed_quests)


func _load_diary_quests(value: Variant, target: Array[Dictionary]) -> void:
	target.clear()
	if not value is Array:
		return
	for quest in value:
		if quest is Dictionary and quest.get("title") is String and quest.get("description") is String:
			target.append({"title": quest["title"], "description": quest["description"]})


# Короткий деревянный удар с двумя резонансами и затухающим шумом.
func play_knocks() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = 22050
	var data := PackedByteArray()
	data.resize(22050 * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 481
	for start in [0, 3600, 14800]:
		for i in range(4000):
			var t := float(i) / sound.mix_rate
			var tone := sin(TAU * 318.0 * t) + 0.54 * sin(TAU * 827.0 * t)
			var sample := tone * exp(-38.0 * t) + rng.randf_range(-1.0, 1.0) * exp(-155.0 * t)
			data.encode_s16((start + i) * 2, int(sample * 6800.0))
	sound.data = data
	var audio := AudioStreamPlayer.new()
	audio.stream = sound
	add_child(audio)
	audio.finished.connect(audio.queue_free)
	audio.play()


var menu_theme: Theme

func _ready() -> void:
	var paper := ThemeDB.get_project_theme()
	if paper == null:
		paper = ThemeDB.get_default_theme()
	menu_theme = paper.duplicate() as Theme
	var typeface := SystemFont.new()
	typeface.font_names = PackedStringArray(["Georgia", "Cambria", "Times New Roman"])
	paper.default_font = typeface
	paper.set_font("normal_font", "RichTextLabel", typeface)
	paper.default_font_size = 24
	for kind in ["Button", "Label", "LineEdit", "CheckButton", "OptionButton", "CheckBox"]:
		paper.set_font("font", kind, typeface)
		paper.set_color("font_color", kind, Color("f5dab5"))
		paper.set_color("font_hover_color", kind, Color("ace1d6"))
		paper.set_color("font_pressed_color", kind, Color("eeb269"))
	for kind in ["Button","LineEdit","Panel","PanelContainer","OptionButton"]:
		for mode in ["normal","hover","pressed","disabled","focus","panel"]:
			var skin := StyleBoxFlat.new()
			skin.bg_color = Color("292535f5") if mode in ["normal","panel"] else Color("483844f5")
			skin.set_corner_radius_all(3)
			skin.border_color = Color("aa8567") if mode != "hover" else Color("a9d8d1")
			skin.set_border_width_all(1)
			if mode == "focus":
				skin.draw_center = false
			if kind == "Button":
				skin.content_margin_left = 10
				skin.content_margin_right = 10
			paper.set_stylebox(mode,kind,skin)

func tip(message: String) -> void:
	var room := get_tree().current_scene
	if not room: return
	var ui := room.get_node_or_null("UILayer")
	if not ui:
		return
	var old := ui.get_node_or_null("SideTip")
	if old:
		ui.remove_child(old)
		old.queue_free()
	var note := Label.new()
	note.name = "SideTip"
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note.text = message
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color("201b26eb")
	paper.border_color = Color("e6ad68")
	paper.border_width_left = 4
	paper.set_content_margin_all(18)
	note.add_theme_stylebox_override("normal", paper)
	ui.add_child(note)
	note.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 48)
	var motion := note.create_tween()
	motion.tween_property(note, "modulate:a", 1.0, 0.24).from(0.0)
	motion.tween_interval(5)
	motion.tween_property(note, "modulate:a", 0.0, 0.4)
	motion.tween_callback(note.queue_free)

func objective(title: String, goal: String) -> void:
	add_diary_quest(title, goal)
	for q in diary_active_quests:
		if q.title == title:
			q.description = goal
	journal_changed.emit()

func advance_mystery() -> void:
	if not get_flag("echo_seen") or not get_flag("kitchen_dinner_finished") or get_flag("parents_unlocked"):
		return
	set_flag("prologue_one_complete", false)
	set_flag("parents_unlocked")
	finish_diary_quest("По ту сторону")
	objective("Последняя нота", "Зайди в спальню родителей через дальнюю дверь гостиной. Проверь музыкальную шкатулку.")

const LAST := "Последняя нота"

func testimony_goal() -> void:
	if get_flag("asked_mom") and get_flag("asked_dad"):
		objective(LAST, "Вернись в спальню родителей. Посмотри в овальное зеркало, когда шкатулка замолчит.")
	elif get_flag("asked_mom"):
		objective(LAST, "Спроси папу в гостиной, как кончалась песенка. Не называй слова.")
	elif get_flag("asked_dad"):
		objective(LAST, "Спроси маму на кухне, как кончалась песенка. Не называй слова.")
	else:
		objective(LAST, "Расспроси маму на кухне и папу в гостиной по отдельности. Не подсказывай концовку.")

func _line(who: String, line: String) -> void:
	var dm = get_tree().current_scene.get_node("DialogueManager")
	dm.show_dialogue(who, line)
	await dm.dialogue_closed

func question_parent(mother: bool) -> bool:
	var voice := "Мама" if mother else "Папа"
	var key := "asked_mom" if mother else "asked_dad"
	if get_flag("parents_exposed"):
		await _line(voice, "Мишенька, вернись за стол. Мы ещё не… Беги, пока я могу тебя отпустить!" if mother else "Я должен закрыть калитку. Дай мне минуту, Миш. Я нарочно буду долго искать ключ.")
		return true
	if get_flag("asked_mom") and get_flag("asked_dad") and not get_flag("return_hint_" + key):
		set_flag("return_hint_" + key)
		await _line(voice, "Слышишь? Это из нашей комнаты. Закрой за собой дверь, пожалуйста.")
		return true
	if not get_flag("song_test") or get_flag(key):
		return false
	var last := "ракета" if get_flag("rocket") else "табуретка"
	var other := get_flag("asked_dad" if mother else "asked_mom")
	await _line("Михаил", "Мам, а кто у нас в окошке ждёт? Помнишь?" if mother else "Пап, как мама всегда заканчивает песню про кораблик?")
	if mother:
		await _line(voice, "Ну как же! Кто в окошке ждёт? Конечно, " + last + "! Ты ещё в кроватке смеялся, когда я так пела.")
		await _line("Михаил", "Мам, у тебя пальцы совсем белые. Что ты так сжала?")
		await _line(voice, "Ложку. Горячая… Мишенька, а где ложка? Я же до сих пор чувствую её в руке.")
	else:
		await _line(voice, "«В окошке ждёт " + last + "». Ты однажды даже нарисовал её на моём шахматном столике.")
		await _line("Михаил", "Пап, ты уже в третий раз читаешь одну и ту же строчку.")
		await _line(voice, "Знаю. Не могу перевернуть страницу. Миш, если я снова начну читать, просто отойди.")
	var response := await ChapterChoice.choose(get_tree().current_scene, "Мама не разжимает кулаки" if mother else "Папа снова открывает ту же страницу", [
		{"id":"help","text":"Осторожно разжать её пальцы" if mother else "Закрыть книгу и взять папу за руку"},
		{"id":"probe","text":"Сказать, что я только что придумал это слово"}])
	if response == "help":
		set_flag("helped_" + key)
		await _line(voice, "Спасибо, Мишенька. Уже не жжёт. Только не отпускай пока." if mother else "Спасибо. Строчки так и бегают перед глазами, а твои пальцы я чувствую.")
	elif response == "probe":
		await _line("Михаил", "Вчера этого слова в песне не было. Я придумал его минуту назад.")
		await _line(voice, "Да, минуту назад. Ты тогда ещё в кроватке лежал…" if mother else "Минуту назад. Помню. Краска на столике до сих пор не высохла.")
	await _line(voice, "Спи, кораблик, до рассвета. Кто в окошке ждёт…")
	set_flag(key)
	if other:
		journal_event("Миша придумал слово «" + last + "». Оба взрослых помнят его с самого детства. Мише страшно.")
	testimony_goal()
	if other:
		await _line("Михаил · про себя", "Слово одно и то же. Даже запнулись одинаково. Я ведь прошептал его только своему отражению…")
		await _line("Светик", "В спальне снова играет шкатулка. Пойдём. Я посвечу тебе из кармана.")
	else:
		await _line("Михаил · про себя", "Я же только что это придумал. Совпадение? Спрошу ещё кое-кого.")
	return true
