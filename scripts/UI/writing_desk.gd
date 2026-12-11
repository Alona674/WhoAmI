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
		var rect := Rect2(76, 353, 133, 45)
		var ruler := picture(ChapterItems.details("ruler").texture, rect)
		ruler.name = "RulerImage"
		ruler.material = ChapterItems.RULER_MATERIAL
		hotspot("Линейка", rect, _take.bind("ruler")).name = "Ruler"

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
		var dialogue = get_tree().current_scene.get_node("DialogueManager")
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
