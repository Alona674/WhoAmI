extends SceneTree

const Memory := preload("res://scripts/UI/forest_memory.gd")
var ended := 0
var failed := false

func _initialize():
	call_deferred("run")

func check(ok: bool, label: String):
	print(("PASS " if ok else "FAIL ")+label)
	failed = failed or not ok

func start() -> CanvasLayer:
	var scene := Memory.new()
	root.add_child(scene)
	scene.finished.connect(func(): ended += 1)
	return scene

func run():
	var film = start()
	check(paused and film.caption.visible_characters == 0, "paused for memory")
	for frame in 6:
		check(film.frame_index == frame and film.caption.visible_characters == 0,"enter frame "+str(frame))
		film._process(1.3)
		check(film.caption.visible_characters > 0 and film.caption.visible_characters < film.caption.text.length(), "gradual caption "+str(frame))
		film._process(film.duration()-film.age-1.0)
		check(film.caption.visible_characters == film.caption.text.length(),"time to read "+str(frame))
		film._process(1.01)
	check(ended == 1 and not paused, "natural return")
	await process_frame
	film = start()
	var key := InputEventKey.new()
	key.physical_keycode = KEY_E
	key.pressed = true
	key.echo = true
	film._input(key)
	check(ended == 1, "held key ignored")
	key.echo = false
	film._input(key)
	film._input(key)
	check(ended == 2 and not paused, "single press skips all once")
	await process_frame
	quit(1 if failed else 0)
