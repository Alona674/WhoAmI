extends CanvasLayer

signal won
const GOLD := Color("f3c584")
const PAPER := Color("f7e6cc")
const MINT := Color("94e1ce")
const KEYS := [KEY_LEFT, KEY_UP, KEY_DOWN, KEY_RIGHT]
const ARROWS := ["←","↑","↓","→"]
const TIPS := {
	"jump_rope":"Пробел, когда бегунок в зелёной зоне. С каждым прыжком быстрее!",
	"dirty_sock":"Зажми левую кнопку мыши и потри каждую кляксу носком.",
	"toy_robot":"Запомни сигналы. Когда робот остановится, повтори их стрелками.",
	"memory":"Запомни шесть вещей. Нажми прежний номер пропавшей вещи (1–6)."
}
var game := ""
var goal := 4
var refusals := 0
var limit := 0.0
var faster := 0.0

func zone() -> float:
	return maxf(0.077, 0.167-0.017*score-0.013*refusals)

func speed() -> float:
	return 0.72+score*0.16+refusals*0.105

func beat() -> float:
	return 0.85-refusals*0.08

var score := 0
var page := Control.new()
var age := 0.0
var phase := 0.0
var cooldown := 0.0
var missed := false
var sequence := []
const MEMORY_POOL := [
	"teddy", "old_key", "dirty_sock", "pencil", "yard_dark_feather", "toy_robot",
	"toy_car", "chess_king", "greed_book", "medallion", "jump_rope", "old_button",
	"paperclip", "secret_box", "flower", "jug", "yard_red_thread", "evil_blaster"
]
const COUNT := 6
var order: Array = []
var missing := 0
var remaining := []
var jump_from := 0.0
var dirt := []
var showing := 0.0
var pointer := Vector2(0,100)
var pressed := -1
var ended := false
var actor := preload("res://art/paper/front.tres")
var bar := preload("res://art/paper/dirty_sock.tres")
var tiles: Array[TextureRect] = []

func _ready() -> void:
	layer = 90
	refusals = mini(5,refusals+GameState.skill(game))
	limit = 20.0-refusals*1.35
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.draw.connect(_paint)
	for i in goal:
		sequence.append(randi_range(0,3))
		dirt.append(1.0)
	if game == "memory":
		goal = 1
		for i in COUNT: _tile(MEMORY_POOL[i], 138)
		_deal()
	elif game == "toy_robot":
		_tile(game, 204)
		showing = goal*beat()
	page.queue_redraw()

func _tile(id: String, width: int) -> void:
	var icon := TextureRect.new()
	icon.texture = load("res://art/paper/"+id+".tres")
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.material = ChapterItems.mat_for(icon.texture)
	icon.size = Vector2.ONE*width
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(icon)
	tiles.append(icon)

func _deal() -> void:
	# Exclude the previous hand even after closing the panel or loading a save.
	var previous = GameState.flags.get("last_memory_items", [])
	var pool := MEMORY_POOL.filter(func(id): return not (previous is Array and id in previous))
	if pool.size() < COUNT: pool = MEMORY_POOL.duplicate()
	pool.shuffle()
	order = pool.slice(0, COUNT)
	GameState.flags.last_memory_items = order.duplicate()
	missing = randi_range(0, COUNT - 1)
	remaining = range(COUNT)
	remaining.erase(missing)
	showing = 5.5 - refusals * 0.45
	for i in COUNT:
		var tile := tiles[i]
		tile.texture = load("res://art/paper/"+order[i]+".tres")
		tile.material = ChapterItems.mat_for(tile.texture)

func _memory_x(index: int) -> float:
	var count := COUNT if showing > 0 else COUNT - 1
	return (index - (count - 1) * 0.5) * 181.0

func _spot(i: int) -> Vector2:
	return Vector2((i - (goal-1)*0.5)*155, 66 if i%2 else -75)

func _process(delta: float) -> void:
	if ended: return
	if GameState.losing:
		cooldown = maxf(0, cooldown-delta)
		page.queue_redraw()
		return
	age += delta
	if game=="dirty_sock" and score<goal:
		limit -= delta
		if limit <= 0:
			_miss()
			limit = 20.0-refusals*1.35
	faster = maxf(0,faster-delta)
	if cooldown > 0:
		cooldown = maxf(0, cooldown-delta)
		if cooldown == 0:
			if missed and game=="jump_rope":
				phase = 0.0
			if score >= goal:
				_leave(true)
				return
			if game == "memory":
				_deal()
			if game == "toy_robot" and missed:
				showing = goal*beat()
			pressed = -1
			missed = false
	else:
		showing = maxf(0, showing-delta)
		phase = fposmod(phase+delta*speed(), 2)
	var origin := page.size*0.5
	if game == "memory":
		for i in COUNT:
			var tile := tiles[i]
			var x := _memory_x(i if showing > 0 else remaining.find(i))
			tile.position = origin + Vector2(x-69,-112+6*sin(3*age+i))
			var alpha := clampf(showing*4.5,0.0,1.0) if showing > 0 else (0.0 if i == missing else 1.0)
			tile.modulate.a = alpha
	elif game == "toy_robot":
		tiles[0].position = origin + Vector2(-102,-207+7*cos(age*9))
		tiles[0].rotation = sin(age*9)*0.08 if showing > 0 else 0
	page.queue_redraw()

func _input(event: InputEvent) -> void:
	if ended or GameState.losing: return
	get_viewport().set_input_as_handled()
	if event.is_action_pressed("ui_cancel"):
		_leave(score >= goal)
		return
	if cooldown > 0 or showing > 0: return
	if game == "dirty_sock" and event is InputEventMouseMotion:
		var before := pointer
		pointer = event.position-page.size/2
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			for i in goal:
				if float(dirt[i]) > 0 and pointer.distance_to(_spot(i)) < 75:
					dirt[i] = maxf(0,float(dirt[i])-minf(before.distance_to(pointer),28)/(240+50*refusals))
					if dirt[i] == 0:
						score += 1
						if score == goal: cooldown = 0.55
		return
	if not (event is InputEventKey and event.pressed and not event.echo): return
	var key: int = event.keycode
	match game:
		"jump_rope":
			if key != KEY_SPACE: return
			missed = absf(pingpong(phase,1.0)-0.50) > zone()
			cooldown = 0.84 if missed else 0.42
			if not missed:
				score += 1
				faster = 1.12
			jump_from = phase
		"toy_robot":
			pressed = KEYS.find(key)
			if pressed < 0: return
			missed = pressed != sequence[score]
			score = 0 if missed else score+1
			cooldown = 0.68 if missed or score == goal else 0.14
		"memory":
			if key < KEY_1 or key > KEY_6: return
			missed = key-KEY_1 != missing
			if not missed: score += 1
			cooldown = 0.65

	if missed: _miss()

func _miss() -> void:
	refusals = maxi(0,refusals-1)
	if SvetikWorld.task().get("game")==game:
		SvetikWorld.task().refusals = 0
	GameState.hurt(game)
	if GameState.losing:
		if game=="jump_rope": await get_tree().create_timer(0.76,true).timeout
		ended = true
		queue_free()

func _leave(success: bool) -> void:
	if ended: return
	ended = true
	get_tree().paused = false
	if success:
		GameState.train(game)
		won.emit()
	else: SvetikWorld.refused(game)
	queue_free()

func _line(t: String, y: float, px := 28, color := PAPER, x := 0.0) -> void:
	page.draw_string(ThemeDB.fallback_font,Vector2(x-570,y),t,HORIZONTAL_ALIGNMENT_CENTER,1140,px,color)

func _paint() -> void:
	page.draw_rect(Rect2(Vector2.ZERO,page.size),Color("120f19b8"))
	var center := page.size/2
	page.draw_set_transform(center)
	var panel := Rect2(-600,-370,1200,740)
	page.draw_rect(panel,Color("28202b"))
	page.draw_rect(panel.grow(-10),Color("976948"),false,2)
	_line(SvetikWorld.GAMES[game][2]+"    ·    %d / %d" % [score,goal],-286,40,GOLD)
	_line(TIPS[game],-228)
	_line("Жизни   %d / 3      ·      Уровень %d" % [GameState.hp(),refusals+1]+("      ·      %.1f с" % limit if game=="dirty_sock" else ""),-329,22, MINT)
	match game:
		"jump_rope": _rope(center)
		"dirty_sock":
			page.draw_rect(Rect2(-459,-177,918,359),Color("4e676d"))
			for i in goal:
				var pos := _spot(i)
				var amount := float(dirt[i])
				if amount <= 0:
					page.draw_arc(pos+Vector2(0,sin(age*3+i)*8),21,0,TAU,32,MINT,2)
					continue
				for j in 8:
					page.draw_circle(pos+Vector2.from_angle(j*1.7)*25,35*sqrt(amount),Color("3b2831"))
			for i in 7:
				page.draw_circle(pointer+Vector2.from_angle(i)*45-Vector2(0,fmod(age*47+i*13,55)),8,Color("fff4df88"))
			page.draw_texture_rect(bar,Rect2(pointer-Vector2(50,44),Vector2(100,88)),false)
		"toy_robot":
			var index := clampi(goal-ceili(showing/beat()),0,goal-1)
			var lit: int = sequence[index] if showing > 0 and fmod(showing,beat())>0.12 else pressed
			for i in 4:
				var x := (i-1.5)*158
				page.draw_circle(Vector2(x,111),58,MINT if i==lit else Color("624336"))
				_line(ARROWS[i],128,55,Color("28202b") if i==lit else GOLD,x)
		"memory":
			for i in (COUNT if showing > 0 else COUNT - 1):
				var x := _memory_x(i)
				page.draw_rect(Rect2(x-74,-121,148,150),Color("49323b"))
				if showing > 0: _line(str(i+1),103,34,GOLD,x)
	var hint := "Запоминай…" if showing>0 else "Твой ход"
	if missed: hint = "Пропал номер %d. Ещё раз!" % (missing+1) if game == "memory" else "Ой! Ещё попытка?"
	if faster > 0 and not missed: hint = "Светик    Быстрее!!!"
	if score == goal: hint = "Получилось!"
	_line(hint,253,32,MINT if not missed else GOLD)
	_line("Esc    Отложить",320,23)

func _rope(center: Vector2) -> void:
	var turn := phase
	if cooldown > 0 and not missed:
		turn = lerpf(jump_from, ceilf(jump_from), 1.0-cooldown/0.42)
		phase = turn
	var value := pingpong(turn,1.0)
	var jump := sin(PI*cooldown/0.42) if not missed else 0.0
	var tilt := minf(1.0,(0.84-cooldown)*4)*minf(1.0,cooldown*4) if missed else 0.0
	var y := 62-59*jump
	page.draw_line(Vector2(-270,65),Vector2(270,65),Color("976948"),3)
	page.draw_set_transform(center+Vector2(0,y),tilt*1.49)
	page.draw_texture_rect(actor,Rect2(-68,-200,136,208),false)
	page.draw_set_transform(center)
	var rope := PackedVector2Array()
	for i in 41:
		var t := i/40.0
		rope.append(Vector2(58*t-29+sin(TAU*t)*(-26.0),y-89+sin(PI*t)*((115+57*jump)*cos(turn*TAU+PI) if not missed else 91.0)))
	page.draw_polyline(rope,GOLD,4,true)
	page.draw_rect(Rect2(-375,136,750,24),Color("624336"))
	page.draw_rect(Rect2(-750*zone(),136,1500*zone(),24),MINT)
	page.draw_rect(Rect2(-381+750*value,121,12,54),PAPER)
