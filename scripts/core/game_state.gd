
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
	announce(title)


func finish_diary_quest(title: String) -> void:
	for index in range(diary_active_quests.size()):
		if diary_active_quests[index].get("title", "") == title:
			diary_completed_quests.append(diary_active_quests[index])
			diary_active_quests.remove_at(index)
			checkpoint(title)
			return


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func can_save() -> bool:
	var player = get_tree().get_first_node_in_group("player")
	var room := get_tree().current_scene
	# A cutscene can consume an item before marking the quest complete.
	return room != null and player != null and player.can_move and not room.get("busy")


func save_game(path := SAVE_PATH) -> bool:
	if not can_save():
		return false
	if not flags.has("run_id"): flags.run_id = str(Time.get_unix_time_from_system())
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
	var temporary := path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return false
	var written := file.store_string(JSON.stringify(save_data))
	file.flush()
	var error := file.get_error()
	file.close()
	if written and error == OK and DirAccess.rename_absolute(temporary, path) == OK:
		return true
	DirAccess.remove_absolute(temporary)
	return false


func load_game(path := SAVE_PATH) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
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
	if not _integer_in_range(saved_flags.get("hp",3),1,3): return false
	if not saved_flags.get("stances",[]) is Array or not saved_flags.get("stances",[]).all(func(x): return x is String): return false
	for key in saved_flags:
		if str(key).begins_with("skill_") and not _integer_in_range(saved_flags[key],0,4): return false
	if not saved_flags.get("chat",[]) is Array or not saved_flags.get("chat",[]).all(func(x): return x is String): return false
	if not _integer_in_range(saved_flags.get("corridor_middle_pulls", 0), 0, 5):
		return false
	if not _integer_in_range(saved_flags.get("light_stage",0),0,2): return false
	if not _integer_in_range(saved_flags.get("bumps",0),0,2147483647): return false
	if not saved_flags.get("asked_stop",false) is bool or not saved_flags.get("relent",false) is bool: return false
	if not saved_flags.get("trick","") in ["","skates","invert","stutter","gust","shuffle"]:
		return false
	for field in ["seconds","bruise"]:
		var duration = saved_flags.get(field,0)
		if typeof(duration) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(duration) or duration < 0 or duration > 32:
			return false
	if saved_flags.has("trick") and not saved_flags.has("seconds"): return false
	if saved_flags.has("svetik_task"):
		var task = saved_flags.svetik_task
		if not task is Dictionary or not task.get("game") in ["soap","dirty_sock","toy_robot","memory","jump_rope"]:
			return false
		if not _integer_in_range(task.get("refusals",0),0,2): return false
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
	pending_checkpoint = ""
	notices.clear()
	featured = ""
	losing = false
	SvetikWorld.suggestion.clear()
	# Восстанавливаем сюжетные данные
	flags = save_data.get("flags", {})
	if not flags.has("run_id"): flags.run_id = str(Time.get_unix_time_from_system())
	notice_delay = 0

	inventory.clear()
	for item in save_data.get("inventory", []):
		inventory.append(str(item))
	inventory_details = save_data.get("inventory_details", {})
	for obsolete in ["soap", "toothbrush", "plate", "ladle", "lighter"]:
		inventory.erase(obsolete)
		inventory_details.erase(obsolete)
		flags.get("chapter_item_drops", {}).erase(obsolete)
	if flags.get("svetik_task", {}).get("game") == "soap":
		flags.svetik_task.game = "memory"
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
	if not get_flag("escape_plan") and not get_flag("parents_exposed"):
		diary_active_quests = diary_active_quests.filter(func(q): return q.title!="Поймать блик")
		flags.erase("blaster_offer")
	if get_flag("parents_unlocked"): set_flag("room_key")
	if get_flag("kitchen_dinner_finished") and not get_flag("room_key"):
		objective("Пока они спорят","На кухне попроси Светика через Tab приглушить свет ради ключа. Подойди к маме и нажми E.")
	if get_flag("parents_exposed") or get_flag("escape_plan"):
		plan_escape()
		if get_flag("latch_open") and not get_flag("latch_cut") and not get_flag("prologue_one_complete"):
			flags.erase("latch_open")
	if flags.has("svetik_task"):
		SvetikWorld.update_task()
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
			if q.description != goal: announce(title)
			q.description = goal
	journal_changed.emit()

func advance_mystery() -> void:
	if not get_flag("echo_seen") or not get_flag("kitchen_dinner_finished") or get_flag("parents_unlocked"):
		return
	if get_flag("prologue_one_complete"): set_flag("room_key")
	set_flag("prologue_one_complete", false)
	finish_diary_quest("По ту сторону")
	if not get_flag("room_key") and not get_flag("song_test"):
		objective("Пока они спорят","На кухне уговори Светика приглушить свет через Tab. Подойди к маме и вытащи ключ из кармана.")
		return
	set_flag("parents_unlocked")
	objective("Последняя нота", "Зайди в спальню родителей через дальнюю дверь гостиной. Проверь музыкальную шкатулку.")

const LAST := "Последняя нота"

func testimony_goal() -> void:
	if get_flag("asked_mom") and get_flag("asked_dad"):
		objective(LAST, "Вернись в спальню родителей. Посмотри в овальное зеркало, когда шкатулка замолчит.")
	elif get_flag("asked_mom"):
		objective(LAST, "Спроси папу за кухонным столом, как кончалась песенка. Не называй слова.")
	elif get_flag("asked_dad"):
		objective(LAST, "Спроси маму на кухне, как кончалась песенка. Не называй слова.")
	else:
		objective(LAST, "Расспроси маму на кухне и папу за кухонным столом по отдельности. Не подсказывай концовку.")

func _line(who: String, line: String) -> void:
	var dm = get_tree().current_scene.get_node("DialogueManager")
	dm.show_dialogue(who, line)
	await dm.dialogue_closed

func question_parent(mother: bool) -> bool:
	var voice := "Мама" if mother else "Папа"
	var key := "asked_mom" if mother else "asked_dad"
	if get_flag("parents_exposed"):
		return true
	if get_flag("asked_mom") and get_flag("asked_dad") and not get_flag("return_hint_" + key):
		set_flag("return_hint_" + key)
		await _line(voice, "Останься. Слышишь шкатулку? Если я замолчу, она заговорит моим голосом." if mother else "Не открывай дверь в нашу комнату. Он там всё за мной повторяет.")
		return true
	if not get_flag("song_test") or get_flag(key):
		return false
	var last := "ракета" if get_flag("rocket") else "табуретка"
	var other := get_flag("asked_dad" if mother else "asked_mom")
	if mother:
		await _line("Михаил", "Мам, шепни, чтобы папа не услышал. Кто в окошке ждёт?")
		await _line(voice, "Конечно, " + last + "! Ты ещё на мосту попросил меня так петь, пока мы сушили твои сапоги.")
		await _line("Михаил · про себя", "Тогда у меня не было сапог. Один я утопил, второй пустил вниз по течению, чтобы первому не было скучно.")
		await _line(voice, "Дай руку. Я держала вот так. Вот так. Вот так…")
		await _line("Михаил", "Мам, ты мне больно делаешь.")
	else:
		await _line("Михаил", "Пап, скажи мне на ухо, кто ждёт в окошке в конце песни?")
		await _line(voice, "«В окошке ждёт " + last + "». Это я сочинил. Помнишь, сушил твои сапоги на мосту и пел?")
		await _line("Михаил · про себя", "Оба сапога тогда уплыли. Почему он заглядывает в книгу?")
		await _line(voice, "А дальше… Дальше мы с тобой идём домой. Мы с тобой. Мы с тобой.")
		await _line("Михаил", "Пап, ты ногтем уже страницу насквозь протёр.")
	var response := await ChapterChoice.choose(get_tree().current_scene, "Её пальцы сжимаются" if mother else "На странице проступает моё имя", [
		{"id":"help","text":"Разжать её пальцы и обнять" if mother else "Закрыть книгу и взять его за руку"},
		{"id":"probe","text":"Спросить, откуда он знает новое слово" if not mother else "Спросить, откуда она знает новое слово"}])
	if response == "help":
		set_flag("helped_" + key)
		await _line(voice, "Ты сам меня обнял. Я ему расскажу. Ты сам меня выбрал." if mother else "Первый раз ты сам протянул мне руку. Ей не давай, хорошо?")
	elif response == "probe":
		await _line("Михаил", "Я только что придумал это слово. Шепнул его зеркалу.")
		await _line(voice, "Да, только что. На мосту. Шесть лет назад. Мишенька, почему я помню два разных дня сразу?" if mother else "Так вот откуда у меня на странице мокрые следы. Миша, больше ничего туда не говори.")
	else:
		await _line("Михаил · про себя", "Тихонько отойду, пока меня не держат.")
	set_flag(key)
	testimony_goal()
	if other:
		journal_event("Оба помнят слово «" + last + "» и сушили давно утонувшие сапоги. Миша проверил их по отдельности.")
		await _line("Михаил · про себя", "Оба знают моё слово. И оба придумали одни и те же сапоги. Как будто кто-то рассказал им половину истории.")
		await _line("Светик", "Оба попались! Давай ещё раз заглянем в то зеркало. Оно же первое услышало твоё слово.")
	else:
		await _line("Михаил · про себя", "Может, мой шёпот было слышно через стену? Спрошу ещё раз, пока они не успели сговориться.")
	return true


const AUTO := "user://checkpoint.json"
var pending_checkpoint := ""
var notices: Array[String] = []
var featured := ""
var notice_delay := 0.0
var losing := false

func announce(title: String) -> void:
	if not notices.has(title): notices.append(title)

func checkpoint(title: String) -> void:
	if get_flag("prologue_one_complete"): return
	pending_checkpoint = title
	flags.erase("heal_wait")

func _process(delta: float) -> void:
	if losing or get_tree().paused or not can_save(): return
	var room := get_tree().current_scene
	var dm = room.get_node_or_null("DialogueManager")
	if not dm or dm.is_open or dm.closing: return
	var ui := room.get_node_or_null("UILayer")
	if not ui: return
	for child in ui.get_children():
		if child is Control and child.visible and child.name in ["Diary","Inventory","LootPanel","ChoiceWindow"]: return
	if pending_checkpoint and hp() > 0:
		flags.checkpoint = pending_checkpoint
		if not save_game(AUTO): tip("Не удалось создать контрольную точку")
		pending_checkpoint = ""
	notice_delay -= delta
	if notice_delay > 0 or notices.is_empty() or ui.has_node("SideTip"): return
	featured = notices.pop_front()
	for q in diary_active_quests:
		if q.title == featured:
			tip(featured + "\nR    Открыть задание")
			notice_delay = 5.7
			return

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_R): return
	if get_tree().paused or not can_save() or diary_active_quests.is_empty(): return
	var book = get_tree().current_scene.get_node_or_null("UILayer/Diary")
	if not book or book.visible: return
	get_viewport().set_input_as_handled()
	if not get_flag("bedroom_diary_taken") and not diary_svetik_intro_seen:
		book.preview_task(featured)
		return
	book.focus_quest = featured
	book.open_diary()

func hp() -> int:
	return int(flags.get("hp",3))

func skill(game: String) -> int:
	return clampi(int(flags.get("skill_"+game,0)),0,4)

func train(game: String) -> void:
	flags.erase("heal_wait")
	flags["skill_"+game] = mini(4,skill(game)+1)

func hurt(game: String) -> void:
	if losing: return
	flags.hp = maxi(0,hp()-1)
	flags["skill_"+game] = maxi(0,skill(game)-1)
	if hp() == 0:
		losing = true
		if game == "jump_rope" and get_tree().paused:
			await get_tree().create_timer(0.78,true).timeout
		losing = false
		defeat("Миша выбился из сил. Светик больше не смеётся.",game)
	else:
		tip("Миша    Здоровье %d / 3" % hp())

func defeat(reason: String, game := "") -> void:
	if losing: return
	losing = true
	var panel = load("res://scripts/UI/after_dark.gd").new()
	panel.mode = "lost"
	panel.message = reason
	get_tree().current_scene.add_child(panel)
	await panel.done
	var old_skill := skill(game)
	var fallback := SAVE_PATH
	for path in [AUTO,fallback]:
		if not FileAccess.file_exists(path): continue
		var data = JSON.parse_string(FileAccess.get_file_as_string(path))
		if data is Dictionary and data.get("flags",{}) is Dictionary and data.get("flags",{}).get("run_id") == flags.get("run_id") and load_game(path):
			flags.hp = 3
			if game: flags["skill_"+game] = old_skill
			return
	flags.hp = 3
	losing = false
	get_tree().paused = false
	get_tree().reload_current_scene()

func resume_game() -> bool:
	if FileAccess.file_exists(AUTO) and (not has_save() or FileAccess.get_modified_time(AUTO) > FileAccess.get_modified_time(SAVE_PATH)):
		if load_game(AUTO): return true
	return load_game() or load_game(AUTO)

func toys() -> void:
	if not svetik_has_appeared or get_flag("toys_done"): return
	var missing: Array[String] = []
	for key in ["jump_rope","toy_robot","teddy","evil_blaster"]:
		if has_item(key) or get_flag("collected_"+key): set_flag("found_"+key)
		if not get_flag("found_"+key): missing.append({"jump_rope":"скакалка","toy_robot":"робот","teddy":"Тедди","evil_blaster":"бластер"}[key])
	var title := "Во что сыграем?"
	if missing.is_empty():
		set_flag("toys_done")
		finish_diary_quest(title)
		change_fragment_relationship(2)
		journal_event("Миша собрал все четыре игрушки. Придётся уступить ему первый ход!")
	else:
		objective(title,"Осталось найти в спальне — "+", ".join(missing)+". Загляни под кровать и в шкаф. Тедди ждёт на постели.")

func minigame(mode: String) -> String:
	var panel = load("res://scripts/UI/after_dark.gd").new()
	panel.mode = mode
	get_tree().current_scene.add_child(panel)
	var result: String = await panel.done
	return result

func plan_escape() -> void:
	set_flag("escape_plan")
	if not has_item("evil_blaster"):
		flags.erase("live_blaster")
		var drops: Dictionary = flags.get("chapter_item_drops",{})
		drops.erase("evil_blaster")
		flags.erase("collected_evil_blaster")
		flags.erase("burned_evil_blaster")
		objective("Поймать блик","Найди бластер в шкафу своей спальни. Светик восстановил игрушку, если она пропала.")
	elif not get_flag("live_blaster"):
		objective("Поймать блик","Открой Q и используй бластер. Попади светом в три цели, поворачивая зеркала.")
	else:
		ready_to_run()

func ready_to_run() -> bool:
	return get_flag("live_blaster") and has_item("evil_blaster")

func shot(room: Node, target: Vector2) -> void:
	var actor = room.get_node("Player")
	actor.can_move = false
	var gun := Sprite2D.new()
	gun.texture = preload("res://art/paper/evil_blaster.tres")
	gun.material = ChapterItems.mat_for(gun.texture)
	gun.position = actor.position+Vector2(0,-153)
	gun.scale = Vector2.ONE * (95.0/gun.texture.get_width())
	gun.z_index = 25
	gun.rotation = gun.position.angle_to_point(target)
	gun.flip_v = target.x < gun.position.x
	room.add_child(gun)
	var ray := Line2D.new()
	ray.z_index = 24
	ray.points = PackedVector2Array([gun.position,target])
	ray.default_color = Color("9bfff2")
	ray.width = 8
	room.add_child(ray)
	var sparks := CPUParticles2D.new()
	sparks.position = target
	sparks.amount = 25
	sparks.lifetime = 0.42
	sparks.one_shot = true
	sparks.spread = 180
	sparks.initial_velocity_min = 90
	sparks.initial_velocity_max = 209
	sparks.scale_amount_min = 3
	sparks.scale_amount_max = 7
	sparks.color = Color("ffc483")
	sparks.z_index = 25
	room.add_child(sparks)
	var blast := room.create_tween()
	blast.tween_property(ray,"width",0.0,0.29).from(14)
	blast.tween_interval(0.20)
	await blast.finished
	for node in [ray,gun,sparks]: node.queue_free()
	actor.can_move = true
