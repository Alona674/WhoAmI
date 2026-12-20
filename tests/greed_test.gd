extends SceneTree

var failed := false
func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	failed = failed or not ok

func close_line() -> void:
	var dm := current_scene.get_node("DialogueManager")
	check(dm.get("is_open"), "dialogue active")
	dm.call("hide_dialogue")
	await create_timer(0.26).timeout

func pick(id: String) -> void:
	var options := current_scene.get_node("UILayer/ChoiceWindow")
	check(options.visible, "choice " + id)
	options.call("_on_option_pressed", id)

func _run() -> void:
	var gs := root.get_node("GameState")
	gs.set("bedroom_intro_completed", true)
	gs.set("svetik_has_appeared", true)
	change_scene_to_file("res://scenes/rooms/living_room.tscn")
	await scene_changed
	await process_frame
	gs.call("set_flag","living_greed_encounter")
	current_scene.call("_fireplace")
	pick("wager")
	await close_line()
	await process_frame
	check(not current_scene.get_node("Player/PaperStage").shadow.visible, "pledged shadow missing")
	current_scene.call("_board")
	await close_line()
	check(gs.call("get_flag","greed_clue"), "two lights clue")
	check(gs.call("save_game"), "save debt")
	for ending in ["trick","gift"]:
		if not gs.call("load_game"):
			quit(1)
			return
		await scene_changed
		await process_frame
		check(current_scene.call("_in_debt"), "debt restored")
		current_scene.call("_fireplace")
		pick("wager")
		pick("wax")
		await close_line()
		check(current_scene.call("_in_debt"), "wrong answer can retry")
		current_scene.call("_fireplace")
		pick("wager")
		pick("light")
		await close_line()
		check(current_scene.get_node("Player/PaperStage").second.visible, "second shadow appears")
		await close_line()
		pick(ending)
		await close_line()
		check(gs.call("get_flag","greed_paid") and gs.call("get_flag","greed_trick") == (ending=="trick"), ending)
		check(current_scene.get_node("Player/PaperStage").shadow.visible and not current_scene.get_node("Player/PaperStage").second.visible, "one shadow restored")
	var world := root.get_node("SvetikWorld")
	world.call("apply_actions",[{"type":"shadow_scare"}])
	await create_timer(0.75).timeout
	check(current_scene.get_node("Player/PaperStage").fright > 0.9 and not world.call("shadow_ready"), "shadow prank and cooldown")
	await create_timer(1.4).timeout
	check(current_scene.get_node("Player/PaperStage").fright == 0.0, "shadow prank ends")
	quit(1 if failed else 0)
