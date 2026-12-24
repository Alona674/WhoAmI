extends SceneTree
var failed := false
var gs:Node
var world:Node

func _initialize():
	call_deferred("_run")

func check(ok:bool,what:String):
	print(("PASS " if ok else "FAIL ")+what)
	failed = failed or not ok

func settle():
	for i in 6: await process_frame

func enter(id:String):
	change_scene_to_file("res://scenes/rooms/"+id+".tscn")
	await scene_changed
	await settle()
	current_scene.get_node("DialogueManager").typing_speed = 0.001

func press(panel,key):
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = true
	panel._input(event)

func drive():
	for i in 500:
		await process_frame
		var dialog=current_scene.get_node("DialogueManager")
		if dialog.is_open: dialog.hide_dialogue()
		if not current_scene.busy and not dialog.closing: return
	check(false,"dialogue timeout")

func _run():
	gs=root.get_node("GameState")
	world=root.get_node("SvetikWorld")
	gs.reset_progress()
	gs.set_flag("controls_tutorial_completed")
	gs.bedroom_intro_completed=true
	gs.svetik_has_appeared=true
	world.prank_cooldown=true
	await enter("bedroom")
	gs.toys()
	check(str(gs.diary_active_quests).contains("Во что сыграем"),"toy task")
	for id in ["teddy","jump_rope","toy_robot","evil_blaster"]: gs.add_item(id)
	check(gs.get_flag("toys_done") and not gs.get_flag("blaster_offer"),"toys independent of weapon")
	world.remember("Кораблик зовут Янтарный хвост","Красиво!")
	check("Янтарный" in world.local_reply("Что я говорил?"),"recall")
	gs.flags.hp=2
	gs.flags.fragment_relationship=4
	world.local_reply("Полечи меня")
	check(gs.hp()==3,"healing")
	world.local_reply("Надо слушаться маму")
	check(gs.get_fragment_relationship()==3 and gs.get_flag("offended"),"values matter")
	world.local_reply("прости")
	check(gs.get_fragment_relationship()==4,"make up")
	for kind in ["gust","shuffle","invert"]:
		world.play_trick(kind)
		check(world.timed()==kind,"trick "+kind)
		world.end_trick()
	gs.add_diary_quest("Тест","Контрольная точка")
	gs.finish_diary_quest("Тест")
	await settle()
	check(gs.flags.get("checkpoint")=="Тест","checkpoint written")
	gs.flags.hp=2
	gs.flags.fragment_relationship=-4
	world.local_reply("похили меня")
	check(gs.hp()==1,"angry hit")
	gs.train("jump_rope")
	world.play("jump_rope")
	var trial=current_scene.get_child(-1)
	check(trial.refusals>=1,"trained difficulty")
	trial.phase=0
	press(trial,KEY_SPACE)
	check(gs.losing and gs.hp()==0 and gs.skill("jump_rope")==0,"damage defeat")
	await create_timer(0.9,true).timeout
	var lost=current_scene.get_child(-1)
	lost.age=2
	press(lost,KEY_ENTER)
	await scene_changed
	await settle()
	check(gs.hp()==3 and not gs.losing and gs.get_fragment_relationship()==4,"checkpoint restores")
	check(world.get_chat_context(current_scene).chat.size()==2,"memory survives save")
	gs.flags.living_king_requested=true
	await enter("kitchen")
	current_scene.mama_interacted()
	await drive()
	check(gs.get_flag("basket") and current_scene.player.speed_multiplier<0.6,"mom consequence")
	gs.set_flag("kitchen_dinner_finished")
	await enter("kitchen")
	for x in [1101,1448]:
		current_scene.player.position.x=x
		await settle()
		check(current_scene.player.current_interactable!=null and current_scene.player.current_interactable.name==("Mama" if x==1101 else "Папа"),"seated parent "+str(x))
	gs.checkpoint("После ужина")
	await settle()
	world.local_reply("приглуши свет ради ключа")
	current_scene.mama_interacted()
	current_scene.get_node("UILayer").get_child(-1)._on_option_pressed("take")
	await settle()
	var pocket=current_scene.get_child(-1)
	pocket.held=0
	pocket.age=4.5
	pocket._process(1.3)
	await drive()
	check(gs.losing and not gs.get_flag("room_key"),"caught")
	lost=current_scene.get_child(-1)
	lost.age=2
	press(lost,KEY_ENTER)
	await scene_changed
	await settle()
	check(not gs.get_flag("heist_dark") and current_scene.name=="Kitchen","retry pocket")
	await enter("parents")
	for x in [524,651,986]:
		current_scene.player.position.x=x
		await settle()
		check(current_scene.player.current_interactable!=null and current_scene.player.current_interactable.name=={524:"Музыкальная шкатулка",651:"Запертая тумбочка",986:"Кровать"}[x],"furniture "+str(x))
	current_scene._drawer()
	await drive()
	check(not gs.get_flag("order_read"),"locked drawer")
	check(not current_scene.chest.visible and not gs.get_flag("parents_chest_seen"),"hidden before looking")
	current_scene._chest()
	await drive()
	check(gs.get_flag("parents_chest_seen") and not current_scene.chest.visible,"seen but out of reach")
	check(gs.save_game() and gs.load_game(),"save discovered chest")
	await scene_changed
	await settle()
	check(not current_scene.chest.visible and current_scene.bed_spot.interaction_action=="Достать сундук","hidden after reload")
	gs.add_item("ruler")
	current_scene._chest()
	current_scene.get_node("UILayer").get_child(-1)._on_option_pressed("")
	await settle()
	check(not current_scene.busy and not current_scene.chest.visible and not paused,"cancel pull")
	current_scene._chest()
	current_scene.get_node("UILayer").get_child(-1)._on_option_pressed("pull")
	await create_timer(0.85).timeout
	current_scene.dialogue.hide_dialogue()
	await create_timer(0.35,true).timeout
	check(current_scene.chest.visible and gs.has_item("ruler") and gs.get_flag("parents_chest_pulled"),"pulled with reusable ruler")
	var chest=current_scene.get_child(-1)
	for i in 4:
		if chest.closed: break
		chest.focus=i
		for j in 3:
			if chest.pins[i]==chest.target[i]: break
			press(chest,KEY_UP)
	await drive()
	check(gs.get_flag("drawer_key"),"springs")
	await enter("parents")
	check(current_scene.chest.visible and current_scene.bed_spot.position.x==current_scene.chest.position.x,"pulled chest stays on floor")
	check(current_scene.bed_spot.interaction_name=="Сундук" and current_scene.bed_spot.interaction_action=="Осмотреть","retrieved chest prompt")
	current_scene.player.position.x=1623
	await settle()
	check(current_scene.mirror.texture!=null and abs(current_scene.reflection.position.x)<1,"room and player in mirror")
	current_scene._drawer()
	await drive()
	check(gs.get_flag("order_read"),"secret order")
	gs.minigame("chess")
	var board=current_scene.get_child(-1)
	for d in [Vector2i(1,-2),Vector2i(0,-1),Vector2i(2,1),Vector2i(0,-1)]: board._move(d)
	check(gs.skill("chess")==1 and not paused,"chess solution")
	gs.minigame("teddy")
	var bear=current_scene.get_child(-1)
	press(bear,KEY_SPACE)
	bear.age=5.1
	bear._process(0.01)
	check(gs.skill("teddy")==1,"teddy win")
	gs.minigame("pencil")
	var paper=current_scene.get_child(-1)
	for i in 84:
		var move := InputEventMouseMotion.new()
		move.position=paper.canvas.size/2+Vector2(-325+50*(i%14),-125+50*(i/14))
		move.button_mask=MOUSE_BUTTON_MASK_LEFT
		paper._input(move)
	paper.age=1
	press(paper,KEY_ENTER)
	check(gs.skill("pencil")==1 and not paused,"pencil win")
	gs.notices.clear()
	gs.notice_delay=0
	var tip=current_scene.get_node_or_null("UILayer/SideTip")
	if tip: tip.free()
	gs.objective("Первое","Старая цель")
	gs.notices.clear()
	gs.objective("Последнее","Открой и прочитай")
	await settle()
	var book=current_scene.get_node("UILayer/Diary")
	tip=current_scene.get_node_or_null("UILayer/SideTip")
	check(tip and "W    Открыть задание" in tip.text and gs.featured=="Последнее","W in quest notice")
	var shortcut:=InputEventKey.new()
	shortcut.physical_keycode=KEY_R
	shortcut.pressed=true
	root.push_input(shortcut)
	check(not book.visible,"R no longer opens task")
	shortcut.physical_keycode=KEY_W
	root.push_input(shortcut)
	check(book.visible and book.preview and "Открой и прочитай" in book.quest_text.text,"W previews task before pickup")
	root.push_input(shortcut)
	check(not book.visible and current_scene.player.can_move,"W closes preview")
	gs.diary_svetik_intro_seen=true
	gs.set_flag("bedroom_diary_taken")
	root.push_input(shortcut)
	check(book.visible and not book.preview and book.quest_text.text.find("Открой и прочитай")>=0 and book.quest_text.text.find("Открой и прочитай")<book.quest_text.text.find("Старая цель"),"W opens announced task first")
	root.push_input(shortcut)
	check(not book.visible and current_scene.player.can_move,"W closes diary")
	gs.reset_progress()
	check(gs.flags.get("chat",[]).is_empty(),"new story clears memory")
	quit(1 if failed else 0)
