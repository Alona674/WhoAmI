extends Control


@onready var status: Label = $Center/Actions/Status


func _ready() -> void:
	if GameState.has_save():
		status.text = "Несохранённый прогресс будет потерян."
	else:
		status.text = "Сохранений пока нет."
		$Center/Actions/LoadGameButton.disabled = true


func _on_confirm_pressed() -> void:
	if not GameState.load_game():
		status.text = "Не удалось загрузить сохранение."


func _on_back_button_pressed() -> void:
	queue_free()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		queue_free()
