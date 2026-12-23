extends SceneTree

var state: Node
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1

func view(kind: String):
	var panel = load("res://scripts/UI/" + kind + ".gd").new()
	current_scene.get_node("UILayer").add_child(panel)
	return panel

func move_tile(board, source: int, target: int) -> void:
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.position = board._center(source if down else target)
		board._gui_input(click)

func _run() -> void:
	state = root.get_node("GameState")
	state.bedroom_intro_completed = true
	state.svetik_has_appeared = true
	state.set_flag("controls_tutorial_completed")
	change_scene_to_file("res://scenes/rooms/bedroom.tscn")
	await scene_changed
	await process_frame
	state.add_item("secret_box")
	# Older saves may contain an unfinished arrangement. The hole follows the nine.
	var initial := [9,2,3,4,5,6,7,8,1]
	state.flags.secret_box_board = {"order":initial, "turns":[0,0,0,0,0,0,0,0,1]}
	var panel = view("secret_box_view")
	check(not panel.board.unlocked() and panel.board.order == initial, "missing tile preserves old layout")
	move_tile(panel.board,0,8)
	move_tile(panel.board,1,1)
	panel.board.solved.emit()
	check(panel.board.order == initial and panel.board.turns[1] == 0, "locked input ignored")
	check(not state.has_item("medallion") and state.has_item("secret_box"), "no reward without tile")
	check(str(state.diary_active_quests).contains(state.TILE_QUEST), "clue in journal")
	panel.close_view()
	await process_frame
	current_scene.get_node("WritingDesk").interact()
	var desk = current_scene.get_node("UILayer").get_child(-1)
	await process_frame
	check(desk.tile_button.visible and desk.tile_button.size.y > 25 and desk.drawing_button.visible, "tile exposed under drawing")
	var point = desk.tile_button.get_global_rect().get_center()
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.pressed = down
		root.push_input(event,true)
		await process_frame
	check(state.get_flag("box_nine_found") and not desk.tile_button.visible, "real click picks up tile")
	check(not str(state.diary_active_quests).contains(state.TILE_QUEST), "quest completed")
	desk.close_view()
	await process_frame
	check(state.save_game(), "save tile and board")
	state.reset_progress()
	if not state.load_game():
		check(false, "load tile")
		quit(1)
		return
	await scene_changed
	await process_frame
	desk = view("writing_desk")
	check(desk.tile == null, "tile does not respawn")
	desk.close_view()
	panel = view("secret_box_view")
	check(panel.board.unlocked() and panel.board.order[0] == 9, "unlocked after load")
	move_tile(panel.board,0,8)
	check(not state.has_item("medallion"), "orientation still required")
	for i in 3:
		move_tile(panel.board,8,8)
	check(state.has_item("medallion") and not state.has_item("secret_box") and state.get_flag("secret_box_open"), "solved after pickup")
	panel.close_view()
	await process_frame
	state.reset_progress()
	state.set_flag("collected_family_drawing")
	desk = view("writing_desk")
	check(not desk.drawing_button and desk.tile_button.size == desk.tile.size, "tile accessible without drawing")
	desk.tile_button.pressed.emit()
	desk.close_view()
	state.add_item("secret_box")
	panel = view("secret_box_view")
	check(panel.board.unlocked() and state.diary_active_quests.is_empty(), "tile found before box")
	panel.close_view()
	state.reset_progress()
	state.set_flag("secret_box_open")
	desk = view("writing_desk")
	check(desk.tile == null, "old solved save stays solved")
	desk.close_view()
	await process_frame
	state.reset_progress()
	state.add_item("secret_box")
	change_scene_to_file("res://scenes/rooms/living_room.tscn")
	await scene_changed
	await process_frame
	panel = view("secret_box_view")
	panel.close_view()
	current_scene._fireplace()
	current_scene.choices._on_option_pressed("secret_box")
	check(not state.box_needs_tile() and state.diary_active_quests.is_empty(), "burning box cancels search")
	current_scene.dialogue.hide_dialogue()
	await create_timer(0.3).timeout
	quit(1 if failures else 0)
