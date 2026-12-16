extends InteractableBase

@export var item_id: String

func _ready() -> void:
	if ChapterItems.taken(item_id):
		hide()
		queue_free()

func interact() -> void:
	ChapterItems.take(item_id)
	hide()
	queue_free()
