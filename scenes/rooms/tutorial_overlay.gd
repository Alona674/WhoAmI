
extends Control

var tutorial_active: bool = true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	show()
	get_tree().paused = true

func _input(event: InputEvent) -> void:
	if not tutorial_active:
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			return

		get_viewport().set_input_as_handled()
		close_tutorial()


func close_tutorial() -> void:
	tutorial_active = false

	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.4)
	await tween.finished

	hide()
	get_tree().paused = false
