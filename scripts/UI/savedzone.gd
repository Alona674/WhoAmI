extends Control


@onready var status: Label = $Center/Actions/Status
@onready var save_button: Button = $Center/Actions/SaveGameButton


func _ready() -> void:
	if not GameState.can_save():
		status.text = "Дождитесь окончания сцены или диалога."
		save_button.disabled = true
	elif GameState.has_save():
		status.text = "Заменить текущее сохранение?"
		save_button.text = "Перезаписать"
	else:
		status.text = "Сохранить текущий прогресс?"


func _on_confirm_pressed() -> void:
	if GameState.save_game():
		status.text = "Игра сохранена."
		save_button.disabled = true
		$Center/Actions/back_button.grab_focus()
	else:
		status.text = "Не удалось сохранить игру."


func _on_back_button_pressed() -> void:
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		queue_free()
