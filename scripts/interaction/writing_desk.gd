extends InteractableBase

func interact() -> void:
	get_parent().get_node("UILayer").add_child(preload("res://scripts/UI/writing_desk.gd").new())
