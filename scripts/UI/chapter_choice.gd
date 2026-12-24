class_name ChapterChoice
extends RefCounted

static func owned(labels: Dictionary) -> Array[Dictionary]:
	var options: Array[Dictionary] = []
	for id in labels:
		# The existing bedroom diary records possession with a story flag.
		if InventoryManager.has_item(id) or (id == "diary" and GameState.get_flag("bedroom_diary_taken")):
			options.append({"id": id, "text": labels[id]})
	return options

static func choose(source: Node, title: String, options: Array[Dictionary], cancelable := true) -> String:
	var window = preload("res://scenes/ui/ChoiceWindow.tscn").instantiate()
	window.process_mode = Node.PROCESS_MODE_ALWAYS
	source.get_tree().current_scene.get_node("UILayer").add_child(window)
	if cancelable:
		options.append({"id": "", "text": "Отмена"})
	var tree := source.get_tree()
	var paused := tree.paused
	tree.paused = true
	window.open_choice(title, options)
	var selected: String = await window.option_selected
	window.queue_free()
	tree.paused = paused
	return selected
