extends SceneTree
var failures := 0
func _initialize() -> void:
	call_deferred("_test")
func check(result: bool, label: String) -> void:
	print(("PASS " if result else "FAIL ") + label)
	if not result:
		failures += 1
func close_dialogue(yard: Node) -> void:
	var dlg := yard.get_node("DialogueManager")
	if dlg.get("is_open"):
		dlg.call("hide_dialogue")
		await dlg.dialogue_closed
func _test() -> void:
	if not OS.get_user_data_dir().contains("whoami-test-"):
		printerr("Use an isolated XDG_DATA_HOME named whoami-test-* to exercise saves.")
		quit(2)
		return
	var game := root.get_node("GameState")
	var world := root.get_node("SvetikWorld")
	world.set("prank_cooldown", true)
	game.set("bedroom_intro_completed", true)
	game.set("next_spawn_point", "YardEntryPoint")
	var err := change_scene_to_file("res://scenes/rooms/yard.tscn")
	if err != OK:
		check(false, "load yard")
		quit(1)
		return
	await scene_changed
	await process_frame
	var yard := current_scene
	check(not yard.get_node("UILayer/PauseMenu").visible, "yard opens without pause menu")
	check(is_equal_approx(yard.get_node("Player").position.x, 172.0), "entry marker")
	var player := yard.get_node("Player") as CharacterBody2D
	for spot in [yard.get("thread_spot"), yard.get("feather_spot"), yard.get("wind_spot")]:
		player.position.x = spot.position.x
		for i in range(4):
			await physics_frame
		check(player.get("current_interactable") == spot, "player detects " + spot.interaction_name)
	yard.call("_at_wind_toy")
	check(game.call("get_flag", "yard_bird_started"), "start quest")
	await close_dialogue(yard)
	yard.call("_take_feather")
	await close_dialogue(yard)
	yard.call("_at_wind_toy")
	check(not game.call("get_flag", "yard_bird_done"), "cannot repair with one item")
	await close_dialogue(yard)
	yard.call("_take_thread")
	await close_dialogue(yard)
	yard.call("_at_wind_toy")
	yard.get_node("UILayer").get_child(-1).call("_on_option_pressed", "axis")
	check(game.call("has_item", "yard_dark_feather") and game.call("has_item", "yard_red_thread"), "bad repair keeps materials")
	await close_dialogue(yard)
	yard.call("_at_wind_toy")
	yard.get_node("UILayer").get_child(-1).call("_on_option_pressed", "rib")
	check(game.call("get_flag", "yard_bird_done"), "repair and finish quest")
	check(not game.call("has_item", "yard_dark_feather") and not game.call("has_item", "yard_red_thread") and game.call("has_item", "yard_green_glass"), "exchange quest items for reward")
	await close_dialogue(yard)
	check(game.call("save_game"), "save yard")
	game.call("reset_progress")
	check(game.call("load_game") and game.call("get_flag", "yard_bird_done") and game.call("has_item", "yard_green_glass"), "load completed quest and reward")
	await scene_changed
	check(current_scene.name == "Yard", "restore yard scene")
	var context: Dictionary = world.call("get_chat_context", current_scene)
	check(context.inventory.has("Зелёное стёклышко") and str(context.active_quests).contains("По ту сторону"), "chat sees restored reward and quest completion")
	check(str(context.events).contains("вертушку"), "chat remembers yard event")
	quit(1 if failures else 0)
