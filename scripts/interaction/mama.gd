
extends InteractableBase

@onready var dialogue_manager = get_node("../DialogueManager")


func _ready() -> void:
	interaction_name = "Мама"
	interaction_action = "Поговорить"


func interact() -> void:
	var current_scene = get_tree().current_scene

	# В спальне мама не запускает отдельный диалог
	if current_scene.scene_file_path == "res://scenes/rooms/bedroom.tscn":
		return

	# На кухне передаём взаимодействие сцене
	if current_scene.scene_file_path == "res://scenes/rooms/kitchen.tscn":
		current_scene.mama_interacted()
