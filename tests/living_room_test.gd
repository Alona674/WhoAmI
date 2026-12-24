extends SceneTree
var bad := 0
func _initialize() -> void:
	call_deferred("_run")
func ck(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		bad += 1
func close_dialogue(dm: Node) -> void:
	await process_frame
	if dm.get("is_open"):
		dm.call("hide_dialogue")
	await create_timer(0.25).timeout
func _run() -> void:
	var gs := root.get_node("GameState")
	gs.set("bedroom_intro_completed", true)
	gs.set("svetik_has_appeared", true)
	gs.set("next_spawn_point", "FromCorridor")
	change_scene_to_file("res://scenes/rooms/living_room.tscn")
	await scene_changed
	await process_frame
	paused = false
	var room := current_scene
	var dm := room.get_node("DialogueManager")
	var choice := room.get_node("UILayer/ChoiceWindow")
	var player := room.get_node("Player") as CharacterBody2D
	ck(is_equal_approx(player.position.x, 700.0), "entry spawn")
	var inventory := root.get_node("InventoryManager")
	inventory.call("add_item", "chess_king", "Король", "Фигура")
	player.position.x = 1060.0
	for i in range(4):
		await physics_frame
	ck(player.get("current_interactable") == room.get_node("Папа"), "real player interaction detects father")
	room.get_node("Папа").call("interact")
	ck(bool(dm.get("is_open")) and bool(gs.call("get_flag", "living_king_requested")), "father opens quest")
	await close_dialogue(dm)
	await close_dialogue(dm)
	ck(choice.visible, "father choice visible")
	choice.call("_on_option_pressed", "return_king")
	await close_dialogue(dm)
	ck(bool(gs.call("get_flag", "living_king_returned")) and not bool(inventory.call("has_item", "chess_king")), "return king consumes item")
	gs.call("set_flag", "living_king_returned", false)
	inventory.call("add_item", "chess_king", "Король", "Фигура")
	player.position.x = 600.0
	await process_frame
	await process_frame
	ck(bool(gs.call("get_flag", "living_king_prank_offered")) and bool(dm.get("chat_enabled")), "walking away offers companion quest with free chat")
	await close_dialogue(dm)
	room.get_node("Камин").call("interact")
	ck(choice.visible, "fireplace choices appear")
	choice.call("_on_option_pressed", "chess_king")
	await close_dialogue(dm)
	ck(bool(gs.call("get_flag", "living_king_burned")) and not bool(inventory.call("has_item", "chess_king")), "burn king consumes item")
	room.get_node("Книжный шкаф").call("interact")
	await close_dialogue(dm)
	choice.call("_on_option_pressed", "greed_book")
	await process_frame
	ck(bool(inventory.call("has_item", "greed_book")), "bookshelf adds book")
	room.get_node("Камин").call("interact")
	choice.call("_on_option_pressed", "greed_book")
	await close_dialogue(dm)
	ck(bool(gs.call("get_flag", "living_greed_encounter")) and not bool(inventory.call("has_item", "greed_book")), "fireplace flags Greed encounter")
	room.get_node("Папа").call("interact")
	choice.call("_on_option_pressed", "tell_greed")
	await close_dialogue(dm)
	await close_dialogue(dm)
	ck(bool(gs.call("get_flag", "living_father_reassured")), "father reassures")
	quit(1 if bad else 0)
