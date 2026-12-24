extends ChapterView

const SecretBoard := preload("res://scripts/UI/secret_box_board.gd")

var box: TextureRect
var board: SecretBoard
var instructions: Label

func _ready() -> void:
	design_size = Vector2(760, 600)
	super()
	box = picture(preload("res://art/paper/box_closed.png"), Rect2(90, 0, 580, 580))
	board = SecretBoard.new()
	box.add_child(board)
	board.solved.connect(_solve)
	instructions = Label.new()
	if GameState.box_needs_tile():
		GameState.add_diary_quest(GameState.TILE_QUEST, GameState.TILE_HINT)
		instructions.text = "Не хватает девятки. На крышке след красного карандаша.\nКажется, я рисовал за своим столом…"
	else:
		instructions.text = "Собери числа от 1 до 9, точками вверх.\nЩелчок — поворот. Перетаскивание — обмен местами."
	instructions.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	instructions.position = Vector2(0, 547)
	instructions.size.x = design_size.x
	instructions.add_theme_font_size_override("font_size", 21)
	canvas.add_child(instructions)

func _solve() -> void:
	if not board.is_solved():
		return
	GameState.consume_secret_box()
	ChapterItems.take("medallion")
	GameState.checkpoint("Шкатулка Михаила")
	if DisplayServer.get_name()!="headless":
		var tune := AudioStreamPlayer.new()
		tune.stream = preload("res://audio/foley/box.wav")
		tune.volume_db = -10
		tune.process_mode = PROCESS_MODE_ALWAYS
		get_tree().current_scene.add_child(tune)
		tune.finished.connect(tune.queue_free)
		tune.play()
	board.hide()
	instructions.hide()
	var opening := create_tween()
	opening.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	opening.tween_property(box, "modulate:a", 0.0, 0.2)
	opening.tween_callback(_show_open_box)

func _show_open_box() -> void:
	instructions.hide()
	box.texture = preload("res://art/paper/box_open.png")
	box.position = Vector2(180, 0)
	box.size = Vector2(400, 580)
	var medallion := picture(ChapterItems.details("medallion").texture, Rect2(328, 312, 104, 142))
	medallion.self_modulate = Color.WHITE
	medallion.material = ChapterItems.mat_for(medallion.texture)
	medallion.modulate.a = 0.0
	var reveal := create_tween()
	reveal.tween_property(box, "modulate:a", 1.0, 0.32)
	reveal.tween_property(medallion, "modulate:a", 1.0, 0.24)
