
extends Area2D

@export var item_id: String = "old_compass"
@export var item_name: String = "Старый компас"
@export var item_description: String = "Стрелка бешено крутится во все стороны. Кажется, он указывает на что-то магическое."
@export var icon_path: String = ""

@export var interaction_name: String = "Взять предмет"
@export var interaction_action: String = "Подобрать"

var dropped := false

func _ready() -> void:
	if (not dropped and GameState.get_flag("collected_" + item_id)) or InventoryManager.has_item(item_id):
		queue_free()
		return


func interact() -> void:
	var drops: Dictionary = GameState.flags.get("chapter_item_drops", {})
	drops.erase(item_id)
	InventoryManager.add_item(item_id, item_name, item_description, icon_path)
	GameState.set_flag("collected_" + item_id)
	queue_free()
