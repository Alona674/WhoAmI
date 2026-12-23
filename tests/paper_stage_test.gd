extends SceneTree

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1

func _run() -> void:
	var gs := root.get_node("GameState")
	gs.call("set_flag", "controls_tutorial_completed")
	change_scene_to_file("res://scenes/ui/Intro.tscn")
	await scene_changed
	for i in range(4):
		var event := InputEventAction.new()
		event.action = "interact"
		event.pressed = true
		current_scene.call("_input", event)
		await process_frame
	await create_timer(0.35).timeout
	check(current_scene.name == "Bedroom", "fast E reaches bedroom")
	if failures:
		quit(1)
		return
	var targets := {
		"bedroom": {466:"Wardrobe", 927:"Teddy", 1150:"UnderbedBox", 1250:"InteractionArea", 1750:"WritingDesk", 1930:"WindowArea"},
		"kitchen": {320:"Mama", 623:"DishCabinet", 790:"Scales", 943:"Sugar", 1380:"Chest", 1713:"Salt", 1835:"Jug", 2020:"CorridorDoor"},
		"bathroom": {818:"BathCabinet", 1116:"CorridorDoor", 1345:"Sink", 1448:"Mirror", 1701:"Basket"},
		"corridor": {120:"Door", 698:"HallDoor", 1190:"BathroomDoor", 1425:"FirstDresser", 1654:"KitchenDoor", 1850:"SecondDresser", 2046:"BedroomDoor"},
		"parents": {210:"ReturnDoor",577:"Музыкальная шкатулка",1120:"Две подушки",1623:"Овальное зеркало"},
		"living_room": {175:"Камин", 982:"Папа", 1366:"Шахматный столик", 1690:"Книжный шкаф", 2010:"Комната родителей"}
	}
	gs.call("set_flag", "kitchen_mama_intro_done")
	for room in targets:
		if room != "bedroom":
			change_scene_to_file("res://scenes/rooms/" + room + ".tscn")
			await scene_changed
		var player := current_scene.get_node("Player") as CharacterBody2D
		for x in targets[room]:
			player.position = Vector2(x, 630)
			for i in range(4):
				await physics_frame
			var target := player.get("current_interactable") as Area2D
			check(target != null and target.name == targets[room][x] and is_equal_approx(player.position.y, player.get("floor_y")), targets[room][x])
	current_scene.get_node("Комната родителей").call("interact")
	check(current_scene.get_node("DialogueManager").get("is_open") and current_scene.name == "LivingRoom", "parents door remains locked")
	quit(1 if failures else 0)
