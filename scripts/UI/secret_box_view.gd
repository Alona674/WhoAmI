extends ChapterView

var box: TextureRect
var board: Control
var instructions: Label

func _ready() -> void:
	design_size = Vector2(760, 600)
	super()
	box = picture(preload("res://art/paper/box_closed.png"), Rect2(90, 0, 580, 580))
	board = preload("res://scripts/UI/secret_box_board.gd").new()
	box.add_child(board)
	board.solved.connect(_solve, CONNECT_ONE_SHOT)
	instructions = Label.new()
	instructions.text = "Щелчок — повернуть. Перетаскивание — поменять местами."
	instructions.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	instructions.position = Vector2(0, 562)
	instructions.size.x = design_size.x
	instructions.add_theme_font_size_override("font_size", 21)
	canvas.add_child(instructions)

func _solve() -> void:
	if GameState.get_flag("secret_box_open") or not GameState.has_item("secret_box"):
		return
	GameState.consume_secret_box()
	ChapterItems.take("medallion")
	board.hide()
	instructions.hide()
	var opening := create_tween()
	opening.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	opening.tween_property(box, "modulate:a", 0.0, 0.2)
	opening.tween_callback(_show_open_box)

func _show_open_box() -> void:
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
