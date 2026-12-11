extends "res://scripts/interaction/cabinet.gd"

func interact() -> void:
	contents = ChapterItems.remaining(["plate", "ladle"])
	super()
