extends SceneTree

var failed := false

func _initialize() -> void:
	call_deferred("_run")

func require_test(value: bool, label: String) -> void:
	print(("PASS " if value else "FAIL ") + label)
	failed = failed or not value

func _run() -> void:
	var game := root.get_node("GameState")
	var world := root.get_node("SvetikWorld")
	game.set("bedroom_intro_completed", true)
	game.set("svetik_has_appeared", true)
	if change_scene_to_file("res://scenes/rooms/bedroom.tscn") != OK:
		quit(1)
		return
	await scene_changed
	await process_frame
	paused = false
	var dm := current_scene.get_node("DialogueManager")
	var event := InputEventKey.new()
	event.physical_keycode = KEY_TAB
	event.pressed = true
	dm.call("_input", event)
	await create_timer(2.8).timeout
	var button := dm.get_node("DialogueBox/PrankQuestButton") as Button
	require_test(button.visible and button.text == "Взяться за три шалости", "Tab reveals offline quest button")
	button.pressed.emit()
	require_test(game.call("get_flag", "svetik_quest_started"), "button starts personal quest")
	await create_timer(3.2).timeout
	button.pressed.emit()
	require_test(not game.call("get_flag", "svetik_quest_bedroom"), "no early bedroom reward")
	var tint := current_scene.get_node("SvetikLightModulation") as CanvasModulate
	require_test(tint.color.r < 1.0, "bedroom trial persistently darkens")
	await create_timer(0.75).timeout
	require_test(not world.call("task").is_empty(), "task persists")
	world.call("finish_task")
	require_test(is_equal_approx(tint.color.r, 1.0), "lighting restored")
	await _load_room("res://scenes/rooms/kitchen.tscn")
	world.call("run_prank_quest", current_scene)
	require_test(not game.call("get_flag", "svetik_quest_kitchen"), "starting the next task does not award an early kitchen victory")
	await _load_room("res://scenes/rooms/corridor.tscn")
	world.call("run_prank_quest", current_scene)
	require_test(not game.call("get_flag", "svetik_quest_corridor"), "no early corridor reward")
	var camera := root.get_camera_2d()
	require_test(camera != null and is_equal_approx(camera.rotation_degrees, 8.0), "camera persistently rotated")
	await create_timer(0.75).timeout
	require_test(not world.call("task").is_empty(), "task persists")
	world.call("finish_task")
	require_test(camera != null and is_zero_approx(camera.rotation_degrees), "camera rotation restored")
	await _load_room("res://scenes/rooms/kitchen.tscn")
	world.call("run_prank_quest", current_scene)
	require_test(not game.call("get_flag", "svetik_quest_kitchen"), "no early kitchen reward")
	var kitchen_tint := current_scene.get_node("SvetikLightModulation") as CanvasModulate
	require_test(kitchen_tint.color.r > 1.0, "kitchen still glows")
	await create_timer(0.75).timeout
	require_test(not world.call("task").is_empty(), "task persists")
	world.call("finish_task")
	require_test(kitchen_tint.color.is_equal_approx(Color.WHITE), "kitchen tint restored")
	world.call("run_prank_quest", current_scene)
	require_test(game.call("get_flag", "svetik_quest_finished"), "quest finishes")
	require_test(game.call("get_fragment_relationship") == 2, "relationship reward once")
	world.call("run_prank_quest", current_scene)
	require_test(game.call("get_fragment_relationship") == 2, "repeat cannot grant reward")
	require_test(game.get("diary_active_quests").is_empty() and game.get("diary_completed_quests").size() == 1, "journal moves quest to completed")
	quit(1 if failed else 0)


func _load_room(path: String) -> void:
	if change_scene_to_file(path) != OK:
		require_test(false, "load " + path)
		return
	await scene_changed
	await process_frame
	await process_frame
	paused = false
