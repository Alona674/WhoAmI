extends SceneTree
## Run against isolated user data: this test exercises actual game save/load.
## XDG_DATA_HOME=/tmp/whoami-test-data godot --headless --path . --script res://tests/expansion_smoke.gd

const CORRIDOR := "res://scenes/rooms/corridor.tscn"
const LIVING := "res://scenes/rooms/living_room.tscn"
const YARD := "res://scenes/rooms/yard.tscn"
var failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _check(passed: bool, label: String) -> void:
	if not passed:
		failures += 1
	print(("PASS " if passed else "FAIL ") + label)


func _settle() -> void:
	await process_frame
	await process_frame


func _enter(door: Node, path: String, description: String) -> bool:
	if not is_instance_valid(door) or not door.has_method("interact"):
		_check(false, description + " (missing door)")
		return false
	var changed := {"fired": false}
	var on_change := func(): changed["fired"] = true
	scene_changed.connect(on_change, CONNECT_ONE_SHOT)
	door.call("interact")
	for i in range(90):
		if changed["fired"]:
			break
		await process_frame
	if scene_changed.is_connected(on_change):
		scene_changed.disconnect(on_change)
	await _settle()
	var arrived := current_scene != null and current_scene.scene_file_path == path
	_check(arrived, description)
	return arrived


func _expect_spawn(marker_name: String, description: String) -> void:
	var player := current_scene.get_node_or_null("Player") as Node2D
	var marker := current_scene.get_node_or_null(marker_name) as Node2D
	_check(player != null and marker != null and absf(player.global_position.x - marker.global_position.x) < 3.0, description)


func _run() -> void:
	if not OS.get_user_data_dir().contains("whoami-test-"):
		printerr("Refusing to overwrite real saves. Set XDG_DATA_HOME to an isolated directory named whoami-test-*.")
		quit(2)
		return
	var game := root.get_node("GameState")
	game.set("bedroom_intro_completed", true)
	game.set("svetik_has_appeared", true)
	_check(change_scene_to_file(CORRIDOR) == OK, "corridor loads")
	await scene_changed
	await _settle()
	var hall_door := current_scene.get_node_or_null("HallDoor")
	if not await _enter(hall_door, LIVING, "corridor door enters living room"):
		quit(1)
		return
	_expect_spawn("FromCorridor", "living room uses correct entry marker")
	var back: Node = _return_door()
	if not await _enter(back, CORRIDOR, "living room door returns to corridor"):
		quit(1)
		return
	_expect_spawn("FromLivingRoom", "living room return spawn")
	if not await _enter(current_scene.get_node_or_null("Door"), YARD, "outside door enters yard"):
		quit(1)
		return
	_expect_spawn("YardEntryPoint", "yard uses correct entry marker")
	game.call("set_flag", "test_expansion_progress")
	_check(bool(game.call("save_game")), "game saves in the yard")
	game.call("set_flag", "test_expansion_progress", false)
	if bool(game.call("load_game")):
		await scene_changed
		await _settle()
		_check(current_scene != null and current_scene.scene_file_path == YARD and bool(game.call("get_flag", "test_expansion_progress")), "save restores yard and quest flags")
	else:
		_check(false, "load yard save")
	if await _enter(_return_door(), CORRIDOR, "yard door returns to corridor"):
		_expect_spawn("FromYard", "yard return spawn")
	quit(0 if failures == 0 else 1)


func _return_door() -> Node:
	for node in current_scene.find_children("*", "Area2D", true, false):
		if node.has_method("interact_with_door") and str(node.get("target_scene")) == CORRIDOR:
			return node
	return null
