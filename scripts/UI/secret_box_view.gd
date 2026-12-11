extends ChapterView

var box: TextureRect
var board: Control
var instructions: Label

func _ready() -> void:
	design_size = Vector2(940, 530)
	super()
	box = picture(preload("res://art/items/bedroom/secret_box.png"), Rect2(0, 40, 440, 440))
	if GameState.get_flag("secret_box_open"):
		_show_open_box(false)
		return
	board = preload("res://scripts/UI/secret_box_board.gd").new()
	board.position = Vector2(488, 32)
	canvas.add_child(board)
	board.solved.connect(_solve, CONNECT_ONE_SHOT)
	instructions = Label.new()
	instructions.text = "Щелчок — повернуть. Перетаскивание — поменять местами."
	instructions.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	instructions.position = Vector2(0, 486)
	instructions.size.x = design_size.x
	canvas.add_child(instructions)

func _solve() -> void:
	GameState.set_flag("secret_box_open")
	ChapterItems.take("medallion")
	board.hide()
	instructions.hide()
	var opening := create_tween()
	opening.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	opening.tween_property(box, "position", Vector2(270, 0), 0.30)
	opening.parallel().tween_property(box, "size", Vector2(400, 530), 0.30)
	opening.tween_property(box, "modulate:a", 0.0, 0.16)
	opening.tween_callback(_show_open_box.bind(true))

func _show_open_box(animate: bool) -> void:
	box.texture = preload("res://art/items/bedroom/secret_box_open.png")
	box.position = Vector2(270, 0)
	box.size = Vector2(400, 530)
	var medallion := picture(preload("res://art/items/bedroom/medallion.png"), Rect2(413, 315, 115, 105))
	if animate:
		medallion.modulate.a = 0.0
		var reveal := create_tween()
		reveal.tween_property(box, "modulate:a", 1.0, 0.32)
		reveal.tween_property(medallion, "modulate:a", 1.0, 0.24)
