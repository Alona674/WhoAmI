extends SceneTree
var gs: Node
var world: Node
var failed := false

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

func key(panel, code):
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	panel._input(event)

func walk_to(x: float, title: String):
	current_scene.player.position.x = x
	for i in 4: await physics_frame
	var target = current_scene.player.current_interactable
	check(target != null and target.name == title,"reachable "+title)
	if target: target.interact()

func proceed(choice := ""):
	for frame in 710:
		await process_frame
		var dm = current_scene.get_node("DialogueManager")
		var last = current_scene.get_node("UILayer").get_child(-1)
		if last.has_method("_on_option_pressed") and last.visible:
			last._on_option_pressed(choice)
		elif dm.is_open:
			dm.hide_dialogue()
		elif not dm.closing and not current_scene.get("busy"):
			return
	check(false,"timeout "+current_scene.name)

func _run():
	gs = root.get_node("GameState")
	world = root.get_node("SvetikWorld")
	gs._apply_progress({"inventory":["dirty_sock","lighter","plate","ladle","soap","toothbrush"],
		"flags":{"chapter_item_drops":{"lighter":{"room":"a"}},"svetik_task":{"game":"soap","step":-1,"goal":5,"effect":2}}})
	check(gs.inventory == ["dirty_sock"] and gs.flags.chapter_item_drops.is_empty(),"old save retired items")
	check(world.task().game == "memory" and not "5" in world.instruction(),"unsupported task migration")
	gs.reset_progress()
	gs.set_flag("controls_tutorial_completed")
	gs.bedroom_intro_completed = true
	gs.svetik_has_appeared = true
	world.prank_cooldown = true
	await enter("kitchen")
	check(not current_scene.has_node("DishCabinet"),"no plate drawer")
	var dm = current_scene.dialogue_manager
	dm.typing_speed = 0.0001
	dm._open_chat()
	await create_timer(0.1).timeout
	check(dm.write_button.visible and dm.write_button.position.y > dm.text_label.position.y+100 and not dm.write_button.get_rect().intersects(dm.end_button.get_rect()),"kitchen chat buttons")
	dm._on_write_pressed()
	check(dm.message_input.visible and not dm.message_input.get_rect().intersects(dm.send_button.get_rect()),"input and send separate")
	dm.message_input.text = "Переверни всё вверх дном!"
	dm._send_message()
	await create_timer(0.15).timeout
	check(world.timed()=="invert" and world.bruise()>0 and root.get_camera_2d().rotation_degrees==180,"inversion and injury")
	dm.hide_dialogue()
	await create_timer(0.4).timeout
	check(current_scene.player.speed_multiplier < 1 and current_scene.player.controls_reversed,"injury after tab")
	check(gs.save_game(),"save trick")
	await enter("bathroom")
	check(not current_scene.has_node("BathCabinet") and current_scene.player.controls_reversed,"bath and trick after travel")
	check(gs.load_game(),"reload trick")
	await scene_changed
	await process_frame
	await process_frame
	check(world.timed()=="invert" and root.get_camera_2d().rotation_degrees==180,"preserved camera after reload")
	world.local_reply("Светик, пожалуйста, перестань!")
	check(world.timed()=="" and world.bruise()>0 and root.get_camera_2d().rotation_degrees==0,"mercy during injury")
	world._process(10)
	check(current_scene.player.speed_multiplier==1,"recovery")
	world.suggestion = {"session":gs.journal_session, "trick":"skates", "relent":false}
	world.local_reply("Устрой шалость")
	check(current_scene.player.speed_multiplier > 1,"wax")
	world.ask_to_stop()
	check(world.timed()=="skates" and gs.flags.seconds <= 6, "model can refuse once")
	world.ask_to_stop()
	check(world.timed()=="","mercy limit")
	world.play_trick("stutter")
	world._process(32)
	check(world.timed()=="","timeout")
	gs.add_item("jump_rope")
	world.suggestion = {"game":"jump_rope","session":gs.journal_session,"goal":5,"line":"Поскачем?"}
	world.challenge(current_scene,4)
	check(not "5" in world.instruction(),"no mystery digit")
	world.play("jump_rope")
	var panel = current_scene.get_child(-1)
	var initial: float = panel.zone()
	var speed: float = panel.speed()
	key(panel,KEY_ESCAPE)
	await process_frame
	world.play("jump_rope")
	panel = current_scene.get_child(-1)
	check(panel.zone() < initial and panel.speed()>speed,"refusal increases challenge")
	panel.phase = 0.5
	key(panel,KEY_SPACE)
	check(panel.faster > 0 and panel.score==1,"faster")
	key(panel,KEY_ESCAPE)
	await process_frame
	world.finish_task()
	world.play("memory")
	panel = current_scene.get_child(-1)
	check(panel.tiles.size()==6 and panel.showing>3.5 and panel.goal==1,"six objects in one round")
	key(panel,KEY_ESCAPE)
	await process_frame
	gs.add_item("evil_blaster")
	check(not gs.get_flag("blaster_offer"),"weapon waits until escape")
	gs.plan_escape()
	root.get_node("SvetikWorld").item_changed()
	check(gs.get_flag("blaster_offer") and str(gs.diary_active_quests).contains("Поймать блик"),"blaster offered")
	var game=load("res://scripts/UI/ricochet.gd").new()
	current_scene.add_child(game)
	key(game,KEY_SPACE)
	game._process(3.0)
	check(game.stage==0 and not gs.get_flag("live_blaster"),"blocked shot")
	for i in 3:
		if i==1:
			key(game,KEY_ESCAPE)
			await process_frame
			game=load("res://scripts/UI/ricochet.gd").new()
			current_scene.add_child(game)
			check(game.stage==1,"resume second stage")
		var solution = [[false,false],[true,true,false,false],[false,false,true,true,false,false]][i]
		for j in solution.size():
			if game.mirrors[j] != solution[j]: key(game,KEY_ENTER)
			key(game,KEY_RIGHT)
		check(game.on_target,"beam "+str(i))
		key(game,KEY_SPACE)
		game._process(3.0)
	check(game.finished and gs.get_flag("live_blaster") and str(gs.diary_completed_quests).contains("Поймать блик"),"live charge")
	key(game,KEY_ENTER)
	await process_frame
	gs.add_item("old_button")
	await enter("corridor")
	await walk_to(935,"Глобус")
	await proceed("pin")
	check(gs.get_flag("river_map"),"map")
	gs.add_item("old_key")
	await enter("yard")
	current_scene._take_thread()
	await proceed()
	await walk_to(536,"Ящик под верстаком")
	await proceed()
	check(gs.get_flag("sail"),"ship memory")
	gs.add_item("family_drawing")
	await enter("bathroom")
	await walk_to(145,"Халат")
	await proceed()
	check(gs.get_flag("pocket"),"patch")
	gs.add_item("pencil")
	await enter("parents")
	current_scene._bed()
	await proceed()
	check(gs.get_flag("ledger_copy"),"ledger")
	gs.set_flag("parents_exposed")
	gs.next_spawn_point = "FromLivingRoom"
	await enter("corridor")
	check(not gs.can_save() and current_scene.busy,"confrontation locks save")
	await proceed("beam")
	check(gs.get_flag("latch_cut") and gs.get_flag("escaped_grip") and gs.get_flag("latch_open"),"shot opens escape")
	await enter("corridor")
	check(not current_scene.busy,"confrontation runs once")
	for branch in ["ledger","boat"]:
		gs.set_flag("escaped_grip",false)
		gs.set_flag("latch_open",false)
		gs.set_flag("latch_cut",false)
		gs.add_item("medallion")
		await enter("corridor")
		await proceed(branch)
		check(gs.get_flag("escaped_grip") and not gs.get_flag("latch_open") and gs.flags.escape_method == branch,"escape "+branch)
	print("DECEMBER DONE")
	quit(1 if failed else 0)
