
extends Control

signal option_selected(option_id: String)

@onready var title_label: Label = $CenterContainer/PanelContainer/VBoxContainer/TitleLabel
@onready var options_container: VBoxContainer = $CenterContainer/PanelContainer/VBoxContainer/OptionsContainer
@onready var choice_window = $UILayer/ChoiceWindow

func _ready() -> void:
	hide()


func open_choice(window_title: String, options: Array[Dictionary]) -> void:
	title_label.text = window_title

	# Удаляем кнопки от предыдущего использования
	for child in options_container.get_children():
		child.queue_free()

	# Создаём кнопки для новых вариантов
	for option in options:
		var button := Button.new()
		button.text = str(option.get("text", "Вариант"))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		var option_id: String = str(option.get("id", ""))

		button.pressed.connect(_on_option_pressed.bind(option_id))
		options_container.add_child(button)

	show()


func _on_option_pressed(option_id: String) -> void:
	hide()
	option_selected.emit(option_id)
