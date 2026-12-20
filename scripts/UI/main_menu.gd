extends Control


func _ready() -> void:
	theme = GameState.menu_theme
	$control/VBoxContainer/continuebutton.disabled = not GameState.has_save()


func _on_continuebutton_pressed() -> void:
	if not GameState.load_game():
		$control/VBoxContainer/LoadError.show()


func _on_startbutton_pressed() -> void:
	if get_tree().change_scene_to_file("res://scenes/ui/Intro.tscn") == OK:
		GameState.reset_progress()


func _on_endbutton_pressed() -> void:
	get_tree().quit()


func _on_settingsbutton_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/Settings.tscn")
