extends CanvasLayer

# Mirrors turn in-place. The trace stops at a wall, the target or a repeated ray.
const LEVELS := [
	{"start":3, "target":Vector2i(6,1), "glass":[Vector2i(2,3),Vector2i(2,1)],"walls":[Vector2i(4,3)]},
	{"start":0, "target":Vector2i(5,0), "glass":[Vector2i(1,0),Vector2i(1,4),Vector2i(5,4),Vector2i(4,2)],"walls":[Vector2i(3,0),Vector2i(2,2)]},
	{"start":4, "target":Vector2i(6,0), "glass":[Vector2i(1,4),Vector2i(1,1),Vector2i(4,1),Vector2i(4,3),Vector2i(6,3),Vector2i(2,0)],"walls":[Vector2i(5,1),Vector2i(3,4),Vector2i(3,2)]}
]
const GOLD := Color("f5c480")
const MINT := Color("91e7d2")
var field := Control.new()
var stage := 0
var mirrors := []
var ray := PackedVector2Array()
var on_target := false
var travel := 0.0
var firing := false
var selected := 0
var age := 0.0
var result := ""
var finished := false
var toy := preload("res://art/paper/evil_blaster.tres")

func _ready() -> void:
	layer = 88
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	add_child(field)
	field.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	field.draw.connect(_paint)
	stage = 0 if GameState.get_flag("live_blaster") else clampi(int(GameState.flags.get("light_stage",0)),0,2)
	_setup()

func _setup() -> void:
	selected = 0
	mirrors.clear()
	for i in LEVELS[stage].glass.size():
		mirrors.append((i+stage)%2 == 0)
	result = ["Светик    Два зеркала, один выстрел. Начнём?", "Светик    Обойди тёмные клетки снизу.", "Светик    Последний блик! Одно зеркало лишнее."][stage]
	_trace()

func _point(cell: Vector2i) -> Vector2:
	return Vector2((cell.x-3)*110,(cell.y-2)*98)

func _trace() -> void:
	var layout: Dictionary = LEVELS[stage]
	var cell := Vector2i(-1,layout.start)
	var direction := Vector2i.RIGHT
	ray = PackedVector2Array([_point(cell)])
	on_target = false
	var seen := {}
	while true:
		cell += direction
		var point := _point(cell)
		ray.append(point)
		if cell == layout.target:
			on_target = true
			return
		if cell in layout.walls or not Rect2i(0,0,7,5).has_point(cell): return
		var key := Vector4i(cell.x,cell.y,direction.x,direction.y)
		if seen.has(key): return
		seen[key] = true
		var i: int = layout.glass.find(cell)
		if i >= 0:
			direction = Vector2i(direction.y,direction.x) * (1 if mirrors[i] else -1)

func _input(event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
	if event.is_echo(): return
	if event.is_action_pressed("ui_cancel") or (finished and event.is_action_pressed("ui_accept")):
		get_tree().paused = false
		queue_free()
		return
	if firing or finished: return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for i in mirrors.size():
			if (event.position-field.size/2).distance_to(_point(LEVELS[stage].glass[i])) < 50:
				selected = i
				_turn()
				return
	if event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_LEFT, KEY_UP: selected = posmod(selected-1,mirrors.size())
			KEY_RIGHT, KEY_DOWN: selected = (selected+1)%mirrors.size()
			KEY_ENTER, KEY_KP_ENTER: _turn()
			KEY_SPACE:
				firing = true
				travel = 0.0

func _turn() -> void:
	mirrors[selected] = not mirrors[selected]
	_trace()

func _process(delta: float) -> void:
	age += delta
	field.queue_redraw()
	if not firing: return
	travel += delta*12
	if travel < ray.size()-1: return
	firing = false
	if not on_target:
		result = "Светик    Мимо! Глянь, в какую сторону уходит первый отскок."
	elif stage < 2:
		stage += 1
		if not GameState.get_flag("live_blaster"): GameState.flags.light_stage = stage
		_setup()
	else:
		finished = true
		result = "Светик    Ещё разок?    Enter — выйти"
		if GameState.get_flag("live_blaster"): return
		result = "Светик    Ещё! Ой… Я прожёг стол. Бластер теперь настоящий!    Enter — выйти"
		GameState.set_flag("live_blaster")
		GameState.finish_diary_quest("Поймать блик")
		if GameState.get_flag("escape_plan"):
			GameState.objective("Пока дверь открыта","Пройди в коридор. Выстрели в замок левой двери и в щеколду калитки.")
		GameState.change_fragment_relationship(1)
		GameState.journal_event("Миша поймал все три блика! Я зарядил его бластер настоящим лучом. Теперь он и засов прожжёт.")

func _label(words: String,y: float,px: int,color: Color) -> void:
	field.draw_string(ThemeDB.fallback_font,Vector2(-625,y),words,HORIZONTAL_ALIGNMENT_CENTER,1250,px,color)

func _paint() -> void:
	field.draw_rect(Rect2(Vector2.ZERO,field.size),Color("120e19c9"))
	field.draw_set_transform(field.size/2)
	field.draw_rect(Rect2(-660,-424,1320,848),Color("27202c"))
	_label("Поймать блик    ·    %d / 3" % (stage+1),-347,42,GOLD)
	_label("Клик — повернуть зеркало. Стрелки и Enter — с клавиатуры. Пробел — выстрел.",-286,26,Color.WHITE)
	var layout: Dictionary = LEVELS[stage]
	for x in 7:
		for y in 5:
			var cell := Vector2i(x,y)
			field.draw_rect(Rect2(_point(cell)-Vector2(53,47),Vector2(106,94)),Color("150f1e") if cell in layout.walls else Color("42333f"))
	field.draw_texture_rect(toy,Rect2(-548,layout.start*98-246,116,100),false)
	var dest := _point(layout.target)
	field.draw_arc(dest,32+4*sin(age*4),0,TAU,48,GOLD,4,true)
	field.draw_circle(dest,12,GOLD)
	for i in mirrors.size():
		var p := _point(layout.glass[i])
		var d := Vector2(32,32 if mirrors[i] else -32)
		if i==selected: field.draw_circle(p,43,Color("765456"))
		field.draw_line(p-d,p+d,Color("daeee8"),9,true)
	# Preview only the first reflection. The rest is revealed by firing.
	for i in range(1,ray.size()):
		if not firing and not finished and i > layout.glass[0].x+2: break
		if firing and i-1>travel: break
		var end := ray[i-1].lerp(ray[i],clampf(travel-i+1,0,1)) if firing else ray[i]
		field.draw_line(ray[i-1],end,Color("81ead855"),12,true)
		field.draw_line(ray[i-1],end,MINT,3,true)
		if firing and i>travel: field.draw_circle(end,10,Color.WHITE)
	_label(result,318,27,MINT)
	_label("Esc    Отложить",380,23,GOLD)
