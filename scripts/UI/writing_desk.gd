extends ChapterView

var surface := ShaderMaterial.new()
var drawing_button: Button

func _ready() -> void:
	design_size = Vector2(840, 473)
	super()
	var desk := picture(preload("res://art/items/bedroom/writing_desk.png"), Rect2(Vector2.ZERO, design_size))
	surface.shader = preload("res://scripts/effects/desk_surface.gdshader")
	desk.material = surface
	_refresh_surface()
	if not ChapterItems.taken("family_drawing"):
		drawing_button = hotspot("Детский рисунок семьи", Rect2(190, 188, 346, 182), _drawing_pressed)
		_update_drawing_label()
	if not ChapterItems.taken("pencil"):
		var pencil := hotspot("Карандаш", Rect2(570, 226, 154, 97), _take.bind("pencil"))
		pencil.name = "Pencil"
	if not ChapterItems.taken("ruler"):
		# Lay the ruler along the left edge, clear of the drawing and books.
		var center := Vector2(123, 328)
		var rect := Rect2(center - Vector2(105, 36), Vector2(210, 72))
		var ruler := picture(ChapterItems.details("ruler").texture, rect)
		ruler.name = "RulerImage"
		ruler.material = ChapterItems.RULER_MATERIAL
		ruler.pivot_offset = ruler.size / 2
		ruler.rotation_degrees = 76
		# The wood is tilted by -10° inside the source image.
		var hit := hotspot("Линейка", Rect2(center - Vector2(105, 19), Vector2(210, 38)), _take.bind("ruler"))
		hit.name = "Ruler"
		hit.pivot_offset = hit.size / 2
		hit.rotation_degrees = ruler.rotation_degrees - 10

func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and not event.is_echo() and event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		close_view()
		return
	super(event)

func _refresh_surface() -> void:
	surface.set_shader_parameter("paper_taken", ChapterItems.taken("family_drawing"))
	surface.set_shader_parameter("pencil_taken", ChapterItems.taken("pencil"))

func _take(id: String) -> void:
	ChapterItems.take(id)
	if id == "ruler":
		canvas.get_node("RulerImage").hide()
		canvas.get_node("Ruler").hide()
	else:
		canvas.get_node("Pencil").hide()
	_refresh_surface()

func _update_drawing_label() -> void:
	var action := "Забрать рисунок" if GameState.get_flag("family_drawing_read") else "Осмотреть рисунок"
	drawing_button.tooltip_text = action
	drawing_button.accessibility_name = action

func _drawing_pressed() -> void:
	if not GameState.get_flag("family_drawing_read"):
		hide()
		get_tree().paused = false
		var room := get_tree().current_scene
		if not room.can_talk_to_svetik():
			# Leave the drawing here for the original conversation after the greeting.
			await room.say("Михаил", "Это я, мама и папа.")
			get_tree().paused = true
			show()
			return
		var dialogue = room.get_node("DialogueManager")
		for line in [["Светик", "А почему ты нарисовал себя таким маленьким?"], ["Михаил", "Потому что я и есть маленький!"], ["Светик", "А-а. Ну да. Наверное"]]:
			dialogue.show_dialogue(line[0], line[1])
			await dialogue.dialogue_closed
		GameState.set_flag("family_drawing_read")
		get_tree().paused = true
		_update_drawing_label()
		show()
		return
	ChapterItems.take("family_drawing")
	drawing_button.hide()
	_refresh_surface()
