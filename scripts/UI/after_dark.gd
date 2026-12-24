extends CanvasLayer

signal done(result: String)
var mode := ""
var message := ""
var canvas := Control.new()
var age := 0.0
var cursor := Vector2(0,200)
var state := 0
var turns := 0
var pos := Vector2i(0,3)
var focus := 0
var pins := [0,0,0,0]
var target := [2,1,3,2]
var held := -1
var suspicion := 0.0
var slots := [0,1,2,3]
var balance := 0.0
var tilt := 0.0
var closed := false
var level := 0
var last_motion := 0
const PAPER := Color("f5e1bc")
const GOLD := Color("eeb16a")
const TEAL := Color("85d4c2")
const RED := Color("ef8169")
const INK := Color("201b26")
const POINTS := [Vector2(-223,90),Vector2(-74,-20),Vector2(70,132),Vector2(216,15)]
const HINT := ["Холодный металл… кольцо и зубцы. Ключ!", "Сложенная бумага. Там что-то написано.", "Гладкий кружок с дырочками. Пуговица.", "Зубчики в ряд… гребень. Зацепится!"]
const TITLE := {"pocket":"На ощупь","chest":"Пружины под крышкой","chess":"Конь, который стал ладьёй","teddy":"Не разбуди Тедди","pencil":"Прояви рисунок","lost":"Попытка окончена"}
var erased := {}


func _ready() -> void:
	layer = 99
	process_mode = PROCESS_MODE_ALWAYS
	add_child(canvas)
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.draw.connect(_paint)
	get_tree().paused = true
	level = GameState.skill(mode)
	slots.shuffle()
	if mode == "chest":
		for i in 4: target[i] = randi_range(1,3)
	if mode == "pencil": _mask()
	if mode == "teddy":
		var icon := TextureRect.new()
		icon.texture = preload("res://art/paper/teddy.tres")
		icon.material = ChapterItems.mat_for(icon.texture)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.size = Vector2(136,136)
		icon.pivot_offset = Vector2(68,127)
		icon.name = "Bear"
		canvas.add_child(icon)

func _mask() -> void:
	erased.clear()
	for i in maxi(0,12-level*3): erased[Vector2i(randi_range(0,13),randi_range(0,5))] = true

func _finish(result: String) -> void:
	if closed: return
	closed = true
	get_tree().paused = false
	if result == "win":
		GameState.train(mode)
		if mode in ["teddy","pencil","chess"] and not GameState.get_flag("won_"+mode):
			GameState.set_flag("won_"+mode)
			GameState.change_fragment_relationship(1)
			GameState.journal_event({"teddy":"Миша укачал Тедди. Теперь у нас есть спящий сторож.","pencil":"Миша проявил рисунок. На нём мама прячет ключ в карман фартука.","chess":"Миша довёл коня до короны по моим правилам!"}[mode])
		if mode == "pencil": GameState.tip("На рисунке ключ в кармане маминого фартука.")
		elif mode == "teddy": GameState.tip("Тедди уснул. А Светик просит ещё партию!")
		elif mode == "chess": GameState.tip("Мат по правилам Светика!")
	done.emit(result)
	queue_free()

func _process(dt: float) -> void:
	age += dt
	if mode == "teddy" and state == 1:
		tilt += (balance*2.4 + (1.1+level*0.17)*sin(age*3.1)+Input.get_axis("move_left","move_right")*4.2)*dt
		tilt *= exp(-dt*1.35)
		balance += tilt*dt
		if absf(balance)>1:
			state = 0
			tilt = 0
			balance = 0
			level = maxi(0,level-1)
			message = "Мишка проснулся! Пробел — ещё раз."
		elif age >= 5+level: _finish("win")
	if mode == "teddy":
		var bear := canvas.get_node("Bear") as TextureRect
		bear.position = canvas.size/2+Vector2(balance*309-68,-113)
		bear.rotation = balance*0.45
	if mode == "pocket":
		if held >= 0 and watching(): suspicion += dt*0.83
		if held < 0: suspicion = maxf(0,suspicion-dt*0.18)
		if suspicion >= 1: _finish("caught")
	canvas.queue_redraw()

func watching() -> bool:
	return fmod(age,6.0)>4.4

func _nearest() -> int:
	for i in 4:
		if slots[i] >= 0 and cursor.distance_to(POINTS[i]) < 59: return i
	return -1

func _drag(to: Vector2) -> void:
	if held >= 0:
		var step := to-cursor
		var now := Time.get_ticks_msec()
		var dt := clampf((now-last_motion)*0.001,0.008,0.055)
		last_motion = now
		suspicion += maxf(0,step.length()-maxf(10,520*dt))*0.004 + absf(step.x)*0.002
		if absf(to.x)>295: suspicion += 0.12
		if suspicion >= 1:
			_finish("caught")
			return
		if to.y <= -148:
			match slots[held]:
				0: _finish("key")
				1:
					GameState.set_flag("pocket_note")
					message = "«При нём не сверяться с образцом. Он заметит паузу перед именем»."
					slots[held] = -1
				_: suspicion += 0.55
			held = -1
	cursor = to.clamp(Vector2(-330,-170),Vector2(330,214))

func _move(d: Vector2i) -> void:
	var dest := pos+d
	var knight := turns%2 == 0
	if not Rect2i(0,0,4,4).has_point(dest): return
	if (knight and abs(d.x*d.y)!=2) or (not knight and absi(d.x)+absi(d.y)!=1):
		message = "Ход коня буквой Г." if knight else "Теперь на одну клетку по прямой."
		return
	if dest in [Vector2i(1,2),Vector2i(2,0)] or (dest == Vector2i(3,0) and not state):
		message = "Сначала возьми звезду. Красные поля под боем!"
		return
	message = ""
	pos = dest
	turns += 1
	if pos == Vector2i(1,1): state = 1
	if pos == Vector2i(3,0): _finish("win")
	elif turns >= 7-level/2:
		pos = Vector2i(0,3)
		turns = 0
		state = 0
		message = "Ходы вышли. Новая партия!"
		level = maxi(0,level-1)

func _input(e: InputEvent) -> void:
	if closed: return
	get_viewport().set_input_as_handled()
	var at := canvas.size/2
	if e is InputEventMouseMotion:
		var p: Vector2 = e.position-at
		if mode=="pocket": _drag(p)
		if mode=="pencil" and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
			var tile := Vector2i(((p+Vector2(350,150))/50).floor())
			if not erased.has(tile) and Rect2i(0,0,14,6).has_point(tile):
				erased[tile] = true
				if erased.size() >= 84:
					state = 1
					message = "Ключ в кармане фартука… Enter — запомнить."
		return
	var click: bool = e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT
	var key := 0
	if e is InputEventKey and not e.echo: key = e.physical_keycode if e.physical_keycode else e.keycode
	if not e is InputEventKey and not click: return
	if mode=="pocket" and (click or key == KEY_SPACE):
		if click and e.pressed: _drag(e.position-at)
		held = _nearest() if e.pressed else -1
		last_motion = Time.get_ticks_msec()
		return
	if not e.pressed: return
	if key == KEY_ESCAPE and mode!="lost":
		_finish("cancel")
		return
	if mode=="chess" and click:
		_move(Vector2i(((e.position-at+Vector2(200,190))/100).floor())-pos)
	if mode=="chest":
		if key in [KEY_LEFT,KEY_RIGHT]: focus = posmod(focus+(1 if key==KEY_RIGHT else -1),4)
		if key in [KEY_UP,KEY_DOWN]:
			var amount := 1 if key==KEY_UP else -1
			pins[focus] = posmod(int(pins[focus])+amount,4)
			if focus<3: pins[focus+1] = posmod(int(pins[focus+1])+amount,4)
			if pins == target: _finish("win")
	if mode=="teddy" and key == KEY_SPACE and not state:
		state = 1
		age = 0
		message = ""
	if age < 0.22: return
	if key in [KEY_E,KEY_ENTER,KEY_SPACE] or click:
		if mode=="lost": _finish("restart")
		if mode=="pencil" and state and not click: _finish("win")

func _label(words: String,y: float,px:=28,col:=PAPER) -> void:
	canvas.draw_string(ThemeDB.fallback_font,Vector2(-680,y),words,HORIZONTAL_ALIGNMENT_CENTER,1360,px,col)

func _paint() -> void:
	if closed: return
	canvas.draw_rect(Rect2(Vector2.ZERO,canvas.size),Color("0c0915da"))
	canvas.draw_set_transform(canvas.size/2)
	canvas.draw_rect(Rect2(-700,-399,1400,798),INK)
	canvas.draw_rect(Rect2(-688,-387,1376,774),Color("9d784f"),false,2)
	_label(TITLE[mode],-312,41,GOLD)
	if mode!="lost": _label("Esc    Отложить",353,22)
	if message: _label(message,291,26,TEAL)
	match mode:
		"lost":
			_label("Миша пойман" if "карман" in message else "Нужна передышка",0,46)
			_label("Enter    Вернуться к контрольной точке",92,31,TEAL)
			_label(str(GameState.flags.get("checkpoint","Начало главы")),150,24)
		"chest":
			_label("← →  Выбери пружину.   ↑ ↓  Двигай её и соседнюю справа до золотых меток.",-238)
			for i in 4:
				for h in 4:
					var v := Vector2((i-1.5)*162,164-h*99)
					canvas.draw_circle(v,37,Color("52404a"))
					if h==target[i]: canvas.draw_arc(v,41,0,TAU,40,GOLD,4)
					if h==pins[i]: canvas.draw_circle(v,27,TEAL if i==focus else PAPER)
			_label("Попробую слева направо…",260,25)
		"pocket":
			_label("Веди мышью на ощупь. Зажми ЛКМ на вещи и медленно тяни вверх. Отпусти, если мама смотрит.",-254,23)
			canvas.draw_rect(Rect2(-330,-150,660,365),Color("392832"))
			canvas.draw_line(Vector2(-330,-151),Vector2(330,-151),GOLD,4)
			canvas.draw_rect(Rect2(399,-149,17,362),Color("544050"))
			canvas.draw_rect(Rect2(399,213-362*suspicion,17,362*suspicion),RED)
			var i := held if held>=0 else _nearest()
			_label(HINT[slots[i]] if i>=0 else "Нащупаю что-нибудь…",-194,26,TEAL)
			_label("Обернулась!" if watching() else "Отвернулась на %.1f с" % (4.4-fmod(age,6)),244,27,RED if watching() else PAPER)
			for j in 4:
				if slots[j]>=0 and held!=j and POINTS[j].distance_to(cursor)<135:
					canvas.draw_arc(POINTS[j],44,0,TAU,48,Color("89684e"),3)
			canvas.draw_circle(cursor,16,TEAL if held>=0 else GOLD)
		"chess":
			_label("Кликни по клетке. Ходи конём, затем ладьёй на одно поле. Возьми звезду и доберись до короны.",-244,23)
			for i in 16:
				var p := Vector2i(i%4,i/4)
				var v := Vector2(p)*100-Vector2(150,140)
				canvas.draw_rect(Rect2(v-Vector2(48,48),Vector2(96,96)),Color("975048") if p in [Vector2i(1,2),Vector2i(2,0)] else [Color("826353"),Color("534354")][(p.x+p.y)%2])
				if pos==p: canvas.draw_circle(v,32,TEAL)
				var mark := ("К" if turns%2==0 else "Л") if pos==p else ("✦" if p==Vector2i(1,1) and not state else ("♛" if p==Vector2i(3,0) else ""))
				canvas.draw_string(ThemeDB.fallback_font,v+Vector2(-42,14),mark,HORIZONTAL_ALIGNMENT_CENTER,84,38,INK if pos==p else GOLD)
			_label(("Ход коня" if turns%2==0 else "Ход ладьи")+"    ·    осталось %d" % (7-level/2-turns),250,25)
		"teddy":
			_label("Пробел — начать. Удерживай Тедди на качелях клавишами A и D.",-234)
			canvas.draw_line(Vector2(-314,14),Vector2(314,14),GOLD,9)
			_label("Осталось %.1f с" % (maxf(0,5+level-age) if state else float(5+level)),161,32)
		"pencil":
			_label("Зажми ЛКМ и заштрихуй лист. Прояви все следы на бумаге.",-240)
			canvas.draw_rect(Rect2(-350,-150,700,300),PAPER)
			for t in erased:
				var p := Vector2(t)*50-Vector2(350,150)
				canvas.draw_rect(Rect2(p,Vector2(50,50)),Color("b19c85"))
				for k in 6: canvas.draw_line(p+Vector2(0,k*8+9),p+Vector2(50,k*8),Color("967c69"),2)
			if erased.size()>38:
				canvas.draw_rect(Rect2(-114,-104,228,210),INK,false,4)
				canvas.draw_arc(Vector2(-54,-30),28,0,TAU,36,INK,7)
				canvas.draw_polyline(PackedVector2Array([Vector2(-29,-22),Vector2(63,32),Vector2(54,56),Vector2(34,46),Vector2(41,28)]),INK,8)
