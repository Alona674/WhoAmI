extends Control


func _ready() -> void:
	# The room may already have a choice window open when the game is paused.
	visibility_changed.connect(_on_visibility_changed)


func _on_visibility_changed() -> void:
	if is_visible_in_tree():
		move_to_front()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_tree().paused = false
		hide()
		get_viewport().set_input_as_handled()


func _on_continue_button_pressed() -> void:
	get_tree().paused = false
	hide()


func _on_save_button_pressed() -> void:
	var save_menu = load("res://scenes/ui/savedzone.tscn").instantiate()
	_show_submenu(save_menu)


func _on_load_button_pressed() -> void:
	var load_menu = load("res://scenes/ui/loadzone.tscn").instantiate()
	_show_submenu(load_menu)


func _show_submenu(menu: Control) -> void:
	$VBoxContainer.hide()
	menu.tree_exiting.connect($VBoxContainer.show, CONNECT_ONE_SHOT)
	add_child(menu)
	menu.get_node("Center/Actions/back_button").grab_focus()


func _on_main_menu_button_pressed() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/ui/MainMenu.tscn")


func _on_exit_button_pressed() -> void:
	get_tree().quit()


func _on_settings_pressed() -> void:
	var settings_menu = load("res://scenes/ui/Settings.tscn").instantiate()
	settings_menu.opened_from_pause = true
	add_child(settings_menu)
