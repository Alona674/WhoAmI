extends SceneTree

var failed := false
var world: Node
var state: Node

func _initialize():
	call_deferred("_run")

func check(ok: bool, label: String):
	print(("PASS " if ok else "FAIL ") + label)
	failed = failed or not ok

func enter(room: String):
	change_scene_to_file("res://scenes/rooms/"+room+".tscn")
	await scene_changed
	await process_frame
	await process_frame
	paused = false

func key(panel, code):
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	panel._input(event)

func _run():
	state = root.get_node("GameState")
	world = root.get_node("SvetikWorld")
	state.bedroom_intro_completed = true
	state.svetik_has_appeared = true
	state.set_flag("controls_tutorial_completed")
	world.prank_cooldown = true
	for game in ["jump_rope","dirty_sock","toy_robot","memory"]:
		if game != "memory": state.add_item(game)
		await enter("kitchen")
		world.suggestion = {"game":game, "session":state.journal_session, "line":"А слабо?", "goal":3}
		world.challenge(current_scene,3)
		check(world.task().game == game, "challenge " + game)
		await enter(str(world.GAMES[game][0]).to_lower())
		check(current_scene.get_node("Player").controls_reversed, "debuff survives travel")
		if game in ["jump_rope","memory"]:
			check(state.save_game(),"save debuff")
			state.reset_progress()
			check(state.load_game(),"reload debuff")
			await scene_changed
			await process_frame
			await process_frame
			check(world.task().game == game and current_scene.get_node("Player").controls_reversed,"saved task restored")
		var action := InputEventKey.new()
		action.physical_keycode = KEY_F
		action.pressed = true
		world._unhandled_input(action)
		var panel = current_scene.get_child(-1)
		check(paused and panel.game == game,"opened "+game)
		key(panel,KEY_ESCAPE)
		await process_frame
		check(not paused and not world.task().is_empty(),"cancel retains curse")
		world.play(game)
		panel = current_scene.get_child(-1)
		await process_frame
		if game == "jump_rope":
			panel.phase = 0.1
			key(panel,KEY_SPACE)
			check(panel.missed and panel.score == 0,"fall")
			await create_timer(1).timeout
		if game == "memory":
			var first: Array = panel.order.duplicate()
			panel._deal()
			check(first.size()==6 and panel.order.size()==6 and first.all(func(id):return not id in panel.order),"fresh hand")
			check(panel.remaining.size()==5 and world.task().goal==1,"one disappearance")
		for i in panel.goal:
			panel.showing = 0
			match game:
				"jump_rope":
					panel.phase = 0.5
					key(panel, KEY_SPACE)
				"toy_robot": key(panel,panel.KEYS[panel.sequence[i]])
				"memory": key(panel,KEY_1+panel.missing)
				"dirty_sock":
					for j in 14:
						var rub := InputEventMouseMotion.new()
						rub.position = panel.page.size/2 + panel._spot(i) + Vector2(30 if j%2 else -30,0)
						rub.button_mask = MOUSE_BUTTON_MASK_LEFT
						panel._input(rub)
			await create_timer(0.8).timeout
		check(not paused and world.task().is_empty() and not current_scene.get_node("Player").controls_reversed,"win "+game)
	await enter("living_room")
	world.suggestion = {"game":"jump_rope", "session":state.journal_session, "line":"А слабо?", "goal":4}
	world.challenge(current_scene,4)
	state.remove_item("jump_rope")
	check(world.task().game == "memory","lost tool has fallback")
	world.finish_task()
	state.add_item("kitchen_salt")
	state.set_flag("kitchen_salt_chosen")
	current_scene._fireplace()
	current_scene.choices._on_option_pressed("kitchen_salt")
	check(not state.has_item("kitchen_salt") and not state.get_flag("kitchen_salt_chosen") and current_scene.hearth.flare > 0,"burn salt with refill")
	current_scene.dialogue.hide_dialogue()
	await create_timer(1.6).timeout
	check(current_scene.hearth.heat == 0,"hearth returns to normal")
	await enter("bedroom")
	var book = current_scene.diary
	var open := InputEventAction.new()
	open.action = "open_diary"
	open.pressed = true
	# Previous rooms may already have announced a quest.
	state.featured = ""
	book._input(open)
	check(not book.visible,"no W before diary pickup without an announced task")
	state.set_flag("bedroom_diary_taken")
	state.diary_svetik_intro_seen = true
	book.add_history_entry("Первый лист")
	book.add_history_entry("Второй лист")
	book.add_quest("Вертушка","Во дворе")
	book._input(open)
	check(book.visible and book.history_text.text.contains("Второй лист"),"diary opens at newest")
	book.history_text.meta_clicked.emit("-1")
	await create_timer(0.3).timeout
	check(book.history_text.text.contains("Первый лист") and book.quest_text.text.contains("Вертушка"),"history independent from tasks")
	book.quest_text.meta_clicked.emit("1")
	check(book.quest_page_index == 1 and not book.quest_text.text.contains("Вертушка"),"diary archive")
	book.close_diary()
	check(current_scene.player.can_move,"diary releases movement")
	state.reset_progress()
	state.set_flag("kitchen_dinner_finished")
	state.set_flag("echo_seen")
	state.set_flag("prologue_one_complete")
	state.advance_mystery()
	check(state.get_flag("parents_unlocked") and not state.get_flag("prologue_one_complete"),"legacy ending upgrade")
	quit(1 if failed else 0)
