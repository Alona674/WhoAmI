
extends InteractableBase

@export_enum("scales", "chest", "jug", "pan", "salt", "sugar") var item_id: String = "scales"

func interact() -> void:
	get_parent().interact_item(item_id)
