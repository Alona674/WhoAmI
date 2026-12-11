
extends Control

var opened_from_pause: bool = false

@onready var interaction_hints_button: Button = find_child("InteractionHintsButton", true, false) as Button

@onready var general_page: Control = find_child("GeneralPage", true, false) as Control
@onready var controls_page: Control = find_child("ControlsPage", true, false) as Control

@onready var general_button: Button = find_child("GeneralButton", true, false) as Button
@onready var controls_button: Button = find_child("ControlsButton", true, false) as Button

func _ready() -> void:
	if interaction_hints_button == null or general_page == null or controls_page == null or general_button == null or controls_button == null:
		push_error("Не найдены необходимые элементы меню настроек!")
		return

	interaction_hints_button.button_pressed = GameState.interaction_hints_enabled
	interaction_hints_button.toggled.connect(_on_interaction_hints_button_toggled)

	general_button.pressed.connect(show_general_page)
	controls_button.pressed.connect(show_controls_page)

	show_general_page()
	
	if interaction_hints_button == null:
		push_error("Не найдена кнопка InteractionHintsButton!")
		return
	# Загружаем состояние подсказок.
	interaction_hints_button.button_pressed = GameState.interaction_hints_enabled
	interaction_hints_button.toggled.connect(_on_interaction_hints_button_toggled)

	# Подключаем кнопки переключения страниц.
	general_button.pressed.connect(show_general_page)
	controls_button.pressed.connect(show_controls_page)

	# При открытии настроек показываем основные.
	show_general_page()


func show_general_page() -> void:
	general_page.show()
	controls_page.hide()

	general_button.modulate = Color(1.0, 0.75, 0.5)
	controls_button.modulate = Color.WHITE


func show_controls_page() -> void:
	general_page.hide()
	controls_page.show()

	general_button.modulate = Color.WHITE
	controls_button.modulate = Color(1.0, 0.75, 0.5)


func _on_interaction_hints_button_toggled(toggled_on: bool) -> void:
	GameState.interaction_hints_enabled = toggled_on
	print("Подсказки включены: ", GameState.interaction_hints_enabled)


func _on_back_button_pressed() -> void:
	if opened_from_pause:
		queue_free()
	else:
		get_tree().change_scene_to_file("res://scenes/ui/MainMenu.tscn")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		if opened_from_pause:
			queue_free()
		else:
			get_tree().change_scene_to_file("res://scenes/ui/MainMenu.tscn")
