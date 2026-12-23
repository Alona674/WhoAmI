extends ChapterView

const SecretBoard := preload("res://scripts/UI/secret_box_board.gd")
var drawing_button: Button
var tile: Control
var tile_button: Button

func _ready() -> void:
	design_size = Vector2(840, 473)
	super()
	picture(preload("res://art/paper/misha_desk.png"), Rect2(Vector2.ZERO, design_size))
	# This layer sits under the drawing. Only the exposed edge is clickable.
	if GameState.box_needs_tile():
		tile = Control.new()
		tile.name = "LostNine"
		tile.position = Vector2(396, 304)
		tile.size = SecretBoard.TILE_SIZE / 3.0
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.draw.connect(_paint_nine)
		canvas.add_child(tile)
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

	if tile:
		tile_button = hotspot("Поднять деревянную плитку", Rect2(tile.position, tile.size), _find_nine)
		_fit_tile_button()

func _paint_nine() -> void:
	tile.draw_rect(Rect2(Vector2(-3,4),tile.size), Color("21141599"))
	tile.draw_set_transform(tile.size/2, 0, Vector2.ONE/3.0)
	SecretBoard.paint_face(tile, SecretBoard.LOST_DIGIT, SecretBoard.TILE_SIZE)

func _fit_tile_button() -> void:
	var covered := 30.0 if drawing_button and drawing_button.visible else 0.0
	tile_button.position = tile.position + Vector2(0, covered)
	tile_button.size = tile.size - Vector2(0, covered)

func _find_nine() -> void:
	if not GameState.box_needs_tile(): return
	tile_button.hide()
	GameState.find_box_tile()
	var label := Label.new()
	label.text = "Девятка встала на место. Осмотри шкатулку в инвентаре (Q)." if GameState.has_item("secret_box") else "Деревянная девятка. Похоже, это часть замка от шкатулки."
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.position = Vector2(0, 426)
	label.size.x = design_size.x
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_shadow_color", Color("160f16"))
	label.add_theme_constant_override("shadow_offset_y", 2)
	canvas.add_child(label)
	var lift := tile.create_tween().set_trans(Tween.TRANS_SINE)
	lift.tween_property(tile, "position", Vector2(489,350), 0.32)
	lift.tween_interval(0.5)
	lift.tween_property(tile, "modulate:a", 0.0, 0.3)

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
	if tile: _fit_tile_button()
	_refresh_surface()
