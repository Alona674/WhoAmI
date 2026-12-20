class_name ChapterView
extends ColorRect

signal closed
var canvas := Control.new()
var design_size := Vector2(1000, 620)
var close_button := Button.new()
var was_paused: bool

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color("231e2ff7")
	add_child(canvas)
	canvas.size = design_size
	close_button.text = "Закрыть"
	close_button.pressed.connect(close_view)
	add_child(close_button)
	resized.connect(_layout)
	_layout()
	was_paused = get_tree().paused
	get_tree().paused = true

func _layout() -> void:
	var factor := minf(size.x / (design_size.x + 48), size.y / (design_size.y + 110))
	canvas.scale = Vector2.ONE * factor
	canvas.position = (size - design_size * factor) / 2
	close_button.position = Vector2(canvas.position.x + design_size.x * factor - close_button.size.x, canvas.position.y + design_size.y * factor + 5)

func picture(texture: Texture2D, rect: Rect2, parent: Control = canvas) -> TextureRect:
	var image := TextureRect.new()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.self_modulate = Color("e6c6b3")
	image.texture = texture
	image.position = rect.position
	image.size = rect.size
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	return image

func hotspot(label: String, rect: Rect2, callback: Callable) -> Button:
	var button := Button.new()
	button.flat = true
	button.tooltip_text = label
	button.accessibility_name = label
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.position = rect.position
	button.size = rect.size
	button.pressed.connect(callback)
	canvas.add_child(button)
	return button

func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and not event.is_echo() and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("inventory")):
		get_viewport().set_input_as_handled()
		close_view()

func close_view() -> void:
	if is_queued_for_deletion():
		return
	get_tree().paused = was_paused
	hide()
	closed.emit()
	queue_free()
