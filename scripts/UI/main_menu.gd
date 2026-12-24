extends Control


func _ready() -> void:
	theme = GameState.menu_theme
	for node in $control/VBoxContainer.get_children():
		if not node is Button:
			continue
		for state in ["normal","disabled","focus","hover","pressed","hover_pressed"]:
			var style := StyleBoxFlat.new()
			style.bg_color = Color("211924bc") if state in ["hover","pressed","hover_pressed"] else Color("100f18b0")
			if state == "focus": style.bg_color = Color("54374338")
			style.set_content_margin_all(12)
			node.add_theme_stylebox_override(state,style)
		node.add_theme_constant_override("outline_size",0)
		node.add_theme_color_override("font_color", Color("d9c6ae"))
		node.add_theme_color_override("font_disabled_color", Color("978787"))
		node.add_theme_color_override("font_hover_color", Color("ffdca0"))
	$control/VBoxContainer/continuebutton.disabled = not GameState.has_save() and not FileAccess.file_exists(GameState.AUTO)


func _on_continuebutton_pressed() -> void:
	if not GameState.resume_game():
		$control/VBoxContainer/LoadError.show()


func _on_startbutton_pressed() -> void:
	if get_tree().change_scene_to_file("res://scenes/ui/Intro.tscn") == OK:
		GameState.reset_progress()


func _on_endbutton_pressed() -> void:
	get_tree().quit()


func _on_settingsbutton_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/Settings.tscn")
