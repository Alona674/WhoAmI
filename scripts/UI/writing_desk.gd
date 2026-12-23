extends ChapterView

var drawing_button: Button

func _ready() -> void:
	design_size = Vector2(840, 473)
	super()
	picture(preload("res://art/paper/misha_desk.png"), Rect2(Vector2.ZERO, design_size))
	for data in [
		["family_drawing", Rect2(237, 61, 336, 339), "Рисунок"],
		["pencil", Rect2(580, 150, 187, 190), "Карандаш"],
		["ruler", Rect2(0, 115, 300, 300), "Линейка"]
	]:
		var id: String = data[0]
		if ChapterItems.taken(id):
			continue
		var item := picture(ChapterItems.details(id).texture, data[1])
		item.name = id
		var ink := ShaderMaterial.new()
		ink.shader = preload("res://scripts/effects/cutout.gdshader")
		item.material = ink
		item.self_modulate = Color.WHITE
		# Only the solid areas of the cutouts should intercept clicks.
		var bounds: Rect2 = data[1]
		bounds = bounds.grow_individual(-24, -45, -24, -45)
		var shade := picture(item.texture, Rect2(Vector2(-3, 3), item.size), item)
		shade.show_behind_parent = true
		shade.self_modulate = Color.WHITE
		var shadow_ink := ShaderMaterial.new()
		shadow_ink.shader = preload("res://scripts/effects/desk_contact.gdshader")
		shade.material = shadow_ink
		var hit := hotspot(data[2], bounds, _drawing_pressed if id == "family_drawing" else _take.bind(id))
		if id == "family_drawing":
			drawing_button = hit
			_update_drawing_label()
		else:
			hit.pressed.connect(hit.hide)

func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and not event.is_echo() and event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		close_view()
		return
	super(event)

func _refresh_surface() -> void:
	for id in ["family_drawing", "ruler", "pencil"]:
		if canvas.has_node(id) and ChapterItems.taken(id):
			canvas.get_node(id).hide()

func _take(id: String) -> void:
	ChapterItems.take(id)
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
		for line in [["Светик", "Ты что, у папы по колено?"], ["Михаил", "Мне тут шесть. Папа обвёл мою ладонь с обратной стороны."], ["Светик", "А теперь не влезет. Придётся обводить на стене!"]]:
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
