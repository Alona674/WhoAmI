extends CanvasLayer

signal finished
const FRAMES := [
	[Rect2(4,3,758,317), "Мне было шесть. Мы с папой искали в лесу палку для мачты.", 0.88],
	[Rect2(772,3,758,317), "Папа заслонил меня. «Домой, Мишка! Беги и не оборачивайся!»", 0.44],
	[Rect2(4,328,758,335), "Я бежал, а за спиной трещали ветки. Потом стало тихо.", 0.15],
	[Rect2(772,328,758,335), "Я всё повторял маме, где оставил папу. Она гладила меня по голове.", 0.68],
	[Rect2(4,674,758,345), "«Спи, Мишенька. Завтра папа сам расскажет, как прогнал медведя».", 0.38],
	[Rect2(772,674,758,345), "Утром он стоял у моей кровати. На нём не было ни царапины.", 1.0]
]
const SHEET := preload("res://art/paper/forest_memory.png")
const FADE := 0.69
const DELAY := 0.72
const RATE := 23.0
const HOLD := 2.15

var frame_index := 0
var age := 0.0
var playing := true
var was_paused := false
var grade := ShaderMaterial.new()
var picture := ColorRect.new()
var screen := ColorRect.new()
var caption := Label.new()
var hint := Label.new()

func _ready() -> void:
	layer = 110
	process_mode = PROCESS_MODE_ALWAYS
	was_paused = get_tree().paused
	get_tree().paused = true
	add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.color = Color("0d0b10")
	grade.shader = preload("res://scripts/effects/forest_memory.gdshader")
	grade.set_shader_parameter("album",SHEET)
	picture.material = grade
	screen.add_child(picture)
	for label in [caption,hint]:
		screen.add_child(label)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	caption.add_theme_color_override("font_color",Color("f7e4c7"))
	hint.text = "E    Пропустить воспоминание"
	hint.add_theme_color_override("font_color",Color("b49e83"))
	screen.resized.connect(_layout)
	_show_frame()

func _layout() -> void:
	var bounds := screen.size
	var pixels := minf(bounds.x/1920.0,bounds.y/1080.0)
	var src: Rect2 = FRAMES[frame_index][0]
	var factor := minf(bounds.x/src.size.x, bounds.y*0.77/src.size.y)
	picture.size = src.size*factor
	picture.position = Vector2((bounds.x-picture.size.x)*0.5,(bounds.y*0.80-picture.size.y)*0.5)
	caption.add_theme_font_size_override("font_size",maxi(17,roundi(pixels*39)))
	caption.position = Vector2(bounds.x*0.052,bounds.y*0.805)
	caption.size = Vector2(bounds.x*0.896,bounds.y*0.11)
	hint.add_theme_font_size_override("font_size",maxi(13,roundi(pixels*24)))
	hint.position = Vector2(0,bounds.y*0.932)
	hint.size = Vector2(bounds.x,bounds.y*0.05)

func _show_frame() -> void:
	var frame: Array = FRAMES[frame_index]
	var rect: Rect2 = frame[0]
	var atlas := SHEET.get_size()
	grade.set_shader_parameter("crop",Vector4(rect.position.x/atlas.x,rect.position.y/atlas.y,rect.size.x/atlas.x,rect.size.y/atlas.y))
	grade.set_shader_parameter("warmth",frame[2])
	grade.set_shader_parameter("exposure",0.0)
	caption.text = frame[1]
	caption.visible_characters = 0
	_layout()

func duration() -> float:
	return DELAY + caption.text.length()/RATE + HOLD + FADE

func _process(delta: float) -> void:
	if not playing: return
	age += delta
	if age >= duration():
		age = 0.0
		if frame_index+1 == FRAMES.size():
			_finish()
			return
		frame_index += 1
		_show_frame()
	var left := duration()-age
	grade.set_shader_parameter("exposure",clampf(minf(age,left)/FADE,0.0,1.0))
	grade.set_shader_parameter("grain_frame",floorf(age*9))
	caption.visible_characters = clampi(int((age-DELAY)*RATE),0,caption.text.length())
	caption.modulate.a = smoothstep(0.0,FADE,left)

func _input(event: InputEvent) -> void:
	if not playing: return
	get_viewport().set_input_as_handled()
	if event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode==KEY_E or event.keycode==KEY_E):
		_finish()

func _finish() -> void:
	if not playing: return
	playing = false
	get_tree().paused = was_paused
	hide()
	queue_free()
	finished.emit()
