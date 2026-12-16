extends InteractableBase


func _ready() -> void:
	interaction_name = "Тедди"
	if ChapterItems.taken("teddy"):
		hide()
		queue_free()


func interact() -> void:
	var bedroom = get_parent()

	if bedroom.has_method("teddy_interacted"):
		bedroom.teddy_interacted()
