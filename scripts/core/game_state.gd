
extends Node

signal inventory_updated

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


func save_game() -> bool:
	var player = get_tree().get_first_node_in_group("player")

	if player == null:
		push_warning("Не удалось сохранить игру: Player не найден.")
		return false

	var current_scene = get_tree().current_scene

	if current_scene == null:
		push_warning("Не удалось сохранить игру: текущая сцена не найдена.")
		return false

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

	var file = FileAccess.open(SAVE_PATH, FileAccess.WRITE)

	if file == null:
		push_warning("Не удалось открыть файл сохранения.")
		return false

	file.store_string(JSON.stringify(save_data))
	file.close()

	return true


func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		push_warning("Файл сохранения не найден.")
		return false

	var file = FileAccess.open(SAVE_PATH, FileAccess.READ)

	if file == null:
		push_warning("Не удалось открыть файл сохранения.")
		return false

	var json_text = file.get_as_text()
	file.close()

	var json = JSON.new()
	var error = json.parse(json_text)

	if error != OK:
		push_warning("Не удалось прочитать файл сохранения.")
		return false

	var save_data = json.data

	if not save_data is Dictionary:
		push_warning("Файл сохранения имеет неверный формат.")
		return false

	var scene_path: String = save_data.get("scene", "")

	if scene_path == "" or not ResourceLoader.exists(scene_path):
		push_warning("Сохранённая сцена не найдена.")
		return false

	# Восстанавливаем сюжетные данные
	flags = save_data.get("flags", {})

	inventory.clear()
	for item in save_data.get("inventory", []):
		inventory.append(str(item))
	var saved_details = save_data.get("inventory_details", {})
	inventory_details = saved_details if saved_details is Dictionary else {}
	inventory_updated.emit()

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
	saved_scene = scene_path
	saved_player_position = Vector2(
		float(save_data.get("player_position_x", 0.0)),
		float(save_data.get("player_position_y", 0.0))
	)
	has_pending_player_position = true

	# При загрузке сохранения обычный переход не нужен
	next_spawn_point = ""

	var error_code = get_tree().change_scene_to_file(scene_path)

	if error_code != OK:
		has_pending_player_position = false
		push_warning("Не удалось открыть сохранённую сцену.")
		return false
		
	# Saves from before the diary used the bedroom intro as the greeting flag.
	svetik_has_appeared = save_data.get("svetik_has_appeared", bedroom_intro_completed)
	
	diary_svetik_intro_seen = save_data.get(
		"diary_svetik_intro_seen", false
	)
	_load_diary_content(save_data.get("diary", {}))

	return true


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
