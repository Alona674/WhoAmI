extends SceneTree

var failed := false
var state: Node

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, label: String) -> void:
	print(("PASS " if value else "FAIL ") + label)
	failed = failed or not value

func enter(room: String) -> void:
	change_scene_to_file("res://scenes/rooms/" + room + ".tscn")
	await scene_changed
	await process_frame
	paused = false
	current_scene.get_node("DialogueManager").typing_speed = 0.001

func advance(options: Array) -> void:
	for frame in range(1100):
		await process_frame
		var dm := current_scene.get_node("DialogueManager")
		var last := current_scene.get_node("UILayer").get_child(-1)
		var panel = current_scene.get_child(-1)
		if panel.get_script() == preload("res://scripts/UI/forest_memory.gd"):
			if panel.age > 0.25:
				var next := InputEventKey.new()
				next.pressed = true
				next.physical_keycode = KEY_E
				panel._input(next)
		elif last.has_method("_on_option_pressed") and last.visible and not options.is_empty():
			last.call("_on_option_pressed", options.pop_front())
		elif dm.get("is_open"):
			dm.call("hide_dialogue")
		elif not dm.get("closing") and not current_scene.get("busy") and options.is_empty():
			return
	check(false, "scene timed out: " + current_scene.name)

func window(gesture: String) -> void:
	await enter("bedroom")
	var spot := current_scene.get_node("WindowArea")
	spot.call("interact")
	await create_timer(1.2).timeout
	var event := InputEventAction.new()
	event.action = "interact"
	event.pressed = true
	spot.call("_input", event)
	await advance([gesture])
	check(state.call("get_flag", "echo_seen") and state.call("get_flag", "echo_answered") == (gesture == "wave"), "window " + gesture)

func dinner(spice: String) -> void:
	await enter("kitchen")
	current_scene.call("mama_interacted")
	await advance([])
	check(state.call("get_flag", "kitchen_mama_intro_done"), "mom unlocks jars")
	current_scene.call("interact_item", spice)
	await advance([])
	current_scene.call("mama_interacted")
	await advance(["continue", "kitchen_" + spice])
	check(state.call("get_flag", "kitchen_seasoning_delivered"), "deliver " + spice)
	var player := current_scene.get_node("Player") as CharacterBody2D
	player.position.x = 1454
	for i in range(5):
		await physics_frame
	check(player.get("current_interactable") == current_scene.get_node("DinnerTrigger"), "table reachable")
	current_scene.get_node("DinnerTrigger").call("interact")
	await advance(["eat", "admit"] if spice == "sugar" else ["eat"])
	check(state.call("get_flag", "kitchen_dinner_finished") and player.visible and player.get("can_move"), "dinner restores control")
	check(state.call("get_flag", "sugar_confessed") == (spice == "sugar"), "dinner outcome")

func _run() -> void:
	Engine.time_scale = 2.0
	state = root.get_node("GameState")
	root.get_node("SvetikWorld").set("prank_cooldown", true)
	for early in [true, false]:
		state.call("reset_progress")
		state.call("set_flag", "controls_tutorial_completed")
		await enter("bedroom")
		current_scene.get_node("CorridorDoor").call("interact")
		check(current_scene.get_node("DialogueManager").get("is_open"), "door hints at wardrobe before intro")
		await advance([])
		current_scene.get_node("Wardrobe").call("interact")
		current_scene.get_node("UILayer/ContainerPanel").call("close")
		await advance([])
		check(state.get("svetik_has_appeared") and not current_scene.get_node("Mama").visible, "intro finishes")
		state.call("set_flag", "yard_bird_done")
		state.call("add_item", "yard_green_glass")
		state.call("add_diary_quest", "По ту сторону", "Окно")
		if early:
			await window("wave")
			await dinner("salt")
		else:
			await dinner("sugar")
			await window("hush")
		check(not state.get_flag("parents_unlocked"),"bedroom still locked")
		await enter("kitchen")
		var w := root.get_node("SvetikWorld")
		w.local_reply("Приглуши свет")
		check(not state.get_flag("heist_dark"),"explain the plan")
		w.local_reply("Хочу стащить ключ")
		check(state.get_flag("heist_dark"),"persuade Svetik")
		current_scene.mama_interacted()
		current_scene.get_node("UILayer").get_child(-1)._on_option_pressed("take")
		await process_frame
		var pocket = current_scene.get_child(-1)
		for loot in [1,0]:
			var index = pocket.slots.find(loot)
			pocket.cursor = pocket.POINTS[index]
			pocket.held = pocket._nearest()
			for i in 35:
				pocket._drag(pocket.cursor-Vector2(0,10))
				if pocket.held < 0 or pocket.closed: break
		await advance([])
		check(state.get_flag("pocket_note") and state.get_flag("parents_unlocked"), "key and secret note")
		await enter("living_room")
		current_scene.call("_parents_door")
		await scene_changed
		await process_frame
		check(current_scene.name == "Parents","parents room reachable")
		current_scene.call("_music")
		await advance([])
		current_scene.call("_mirror")
		await advance(["rocket" if early else "stool"])
		check(state.call("get_flag","song_test"),"secret word chosen")
		check(state.call("save_game"), "save in parents bedroom")
		state.call("reset_progress")
		check(state.call("load_game"), "reload parents room")
		await scene_changed
		await process_frame
		check(current_scene.name == "Parents" and state.call("get_flag","rocket") == early, "restored choice")
		for room in (["kitchen","living_room"] if early else ["living_room","kitchen"]):
			await enter("kitchen")
			current_scene.call("mama_interacted" if room == "kitchen" else "_father")
			await advance(["help" if early else "probe"])
			check(state.call("get_flag","helped_asked_mom" if room == "kitchen" else "helped_asked_dad") == early, "parent response")
		await enter("parents")
		current_scene.call("_mirror")
		await advance(["wait"])
		check(not state.get_flag("parents_exposed") and current_scene.player.can_move, "can postpone escape and keep exploring")
		current_scene.call("_mirror")
		await advance(["listen"])
		check(state.call("get_flag","parents_exposed"), "both parents exposed")
		await enter("corridor")
		await advance(["rival" if early else "seam"])
		check(state.get_flag("escaped_grip") and current_scene.player.can_move, "break free")
		current_scene.get_node("Door").interact()
		await advance([])
		check(not state.get_flag("latch_open") and current_scene.name=="corridor","no escape without blaster")
		state.add_item("evil_blaster")
		state.set_flag("live_blaster")
		current_scene.get_node("Door").interact()
		await advance_door()
		check(state.get_flag("latch_open") and current_scene.name=="Yard", "blast mandatory lock")
		current_scene.dialogue.typing_speed = 0.001
		current_scene.call("_gate")
		current_scene.get_node("UILayer").get_child(-1).call("_on_option_pressed","escape")
		for frame in 100:
			await process_frame
			if current_scene.dialogue.is_open: break
		current_scene.get_node("DialogueManager").call("hide_dialogue")
		await create_timer(4.0).timeout
		check(state.get_flag("gate_cut") and state.call("get_flag","prologue_one_complete"), "escaped through gate")
		check(not str(state.get("diary_active_quests")).contains("По ту сторону"), "mystery resolved")
	quit(1 if failed else 0)

func advance_door() -> void:
	for i in 250:
		await process_frame
		if current_scene == null: continue
		if current_scene.name == "Yard": return
		var dm = current_scene.get_node("DialogueManager")
		if dm.is_open: dm.hide_dialogue()
	check(false, "exit timeout")
