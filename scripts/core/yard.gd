extends Node2D
## Вертушка и первая улика для сцены у окна.

const QUEST := "След на подоконнике"
const STARTED := "yard_bird_started"
const DONE := "yard_bird_done"
const THREAD := "yard_red_thread"
const FEATHER := "yard_dark_feather"
const GLASS := "yard_green_glass"
const ART := "res://art/rooms/yard/"

class YardSpot extends Area2D:
	var interaction_name: String
	var interaction_action: String
	var callback: Callable

	func interact() -> void:
		callback.call()

@onready var player = $Player
@onready var dialogue = $DialogueManager
@onready var diary = $UILayer/Diary
@onready var pause_menu = $UILayer/PauseMenu

var busy: bool = false
var wind_spot: YardSpot
var thread_spot: YardSpot
var feather_spot: YardSpot
var wind_icon: Sprite2D


func _ready() -> void:
	if not GameState.next_spawn_point.is_empty():
		var marker := get_node_or_null(NodePath(GameState.next_spawn_point)) as Node2D
		if marker != null:
			player.global_position = marker.global_position
		GameState.next_spawn_point = ""
	$Svetik.visible = GameState.svetik_has_appeared or GameState.bedroom_intro_completed
	SvetikWorld.restore_room(self)
	thread_spot = _make_spot("Катушка", "Осмотреть", Vector2(534, 416), _take_thread, "thread.tres")
	feather_spot = _make_spot("Перо на заборе", "Осмотреть", Vector2(1342, 427), _take_feather, "feather.tres")
	wind_spot = _make_spot("Вертушка", "Осмотреть", Vector2(1732, 426), _at_wind_toy, "pinwheel.tres")
	_make_spot("Калитка", "Осмотреть", Vector2(1106, 454), _gate, "")
	var pole := Line2D.new()
	pole.points = PackedVector2Array([Vector2(1732, 426), Vector2(1732, 612)])
	pole.width = 9
	pole.default_color = Color("754222")
	pole.z_index = -1
	var pole_shadow := Line2D.new()
	pole_shadow.points = PackedVector2Array([Vector2(1732,612), Vector2(1594,639)])
	pole_shadow.width = 7
	pole_shadow.default_color = Color("381e3555")
	pole_shadow.z_index = -3
	add_child(pole_shadow)
	add_child(pole)
	wind_icon = wind_spot.get_node("Sprite2D")
	_refresh_spots()
	if GameState.get_flag(STARTED) and not GameState.get_flag(DONE):
		_update_quest()


func _draw() -> void:
	# The father's incised repair sketch, above the diagonal brace on the gate.
	var centre := Vector2(1072, 464)
	for pass_index in range(2):
		var colour := Color("e8ac69") if pass_index == 0 else Color("632e22")
		var hub := centre + Vector2(0, 1.6 if pass_index == 0 else 0.0)
		draw_arc(hub, 4, 0, TAU, 18, colour, 1.8, true)
		for blade in range(4):
			var axis := Vector2.RIGHT.rotated(blade * PI / 2)
			var tip := hub + axis * 26
			draw_polyline(PackedVector2Array([hub + axis * 5, tip, tip + axis.orthogonal() * 14, hub + axis * 5]), colour, 1.7, true)
			for knot in [9, 21]:
				var pin: Vector2 = hub + axis * float(knot)
				draw_line(pin - axis.orthogonal() * 3, pin + axis.orthogonal() * 3, colour, 1.6, true)


func _make_spot(label: String, verb: String, where: Vector2, handler: Callable, icon: String) -> YardSpot:
	var spot := YardSpot.new()
	spot.interaction_name = label
	spot.interaction_action = verb
	spot.callback = handler
	spot.position = where
	spot.collision_layer = 1
	spot.collision_mask = 0
	spot.monitoring = false
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(115, 150)
	collider.shape = shape
	spot.add_child(collider)
	var sprite := Sprite2D.new()
	sprite.name = "Sprite2D"
	if not icon.is_empty():
		var paper_icon: String = {"thread.tres": THREAD, "feather.tres": FEATHER, "pinwheel.tres": "rotor"}[icon]
		sprite.texture = load("res://art/paper/" + paper_icon + ".tres")
		var size := 142.0 if icon == "pinwheel.tres" else (87.0 if icon == "feather.tres" else 61.0)
		sprite.scale = Vector2.ONE * size / sprite.texture.get_width()
	spot.add_child(sprite)
	add_child(spot)
	return spot


func _refresh_spots() -> void:
	var started := GameState.get_flag(STARTED)
	var done := GameState.get_flag(DONE)
	thread_spot.visible = not done and not ChapterItems.taken(THREAD)
	feather_spot.visible = not done and not ChapterItems.taken(FEATHER)
	thread_spot.interaction_action = "Подобрать" if started else "Осмотреть"
	feather_spot.interaction_action = "Подобрать" if started else "Осмотреть"
	wind_spot.interaction_action = "Починить" if started and not done else "Осмотреть"
	wind_icon.skew = 0.0 if done else 0.22
	wind_icon.rotation_degrees = 18.0 if done else -21.0

var wind_time := 0.0
var angular_velocity := 0.0

func _physics_process(delta: float) -> void:
	wind_time += delta
	var gust := 1.8 + 1.4 * sin(wind_time * 1.7) + 0.8 * sin(wind_time * 3.2)
	if GameState.get_flag(DONE):
		# Torque from the breeze, axle drag and rotational inertia.
		angular_velocity += (gust - 0.84 * angular_velocity) * delta
	else:
		var deflection := wind_icon.rotation - deg_to_rad(-21.0)
		angular_velocity += (gust - 28.0 * deflection - 3.4 * angular_velocity) * delta
	wind_icon.rotation += angular_velocity * delta


func _say(words: String) -> void:
	dialogue.show_dialogue("Михаил", words)


func _take_thread() -> void:
	_begin_quest()
	if not _collect(THREAD, "Катушка красной нитки", "Развяжет ли это узел или только добавит ещё один?", "thread.tres"):
		return
	_say("Этой ниткой мама подвязывает цветы. Такой же обрывок болтается на вертушке.")


func _take_feather() -> void:
	_begin_quest()
	if not _collect(FEATHER, "Тёмное перо", "На солнце отливает зелёным. В тени совсем чёрное.", "feather.tres"):
		return
	_say("Перо застряло между досками. Стержень тонкий и жёсткий. Как папины спицы для моделей.")


func _collect(id: String, label: String, description: String, icon: String) -> bool:
	if GameState.get_flag(DONE) or InventoryManager.has_item(id):
		return false
	InventoryManager.add_item(id, label, description, ART + icon)
	_refresh_spots()
	_update_quest()
	return true


func _begin_quest() -> void:
	if GameState.get_flag(STARTED):
		return
	GameState.set_flag(STARTED)
	diary.add_quest(QUEST, "Осмотри вертушку у яблони. Для починки нужны красная нитка и тёмное перо.")
	_refresh_spots()


func _update_quest() -> void:
	var missing := PackedStringArray()
	if not InventoryManager.has_item(THREAD):
		missing.append("красная нитка на верстаке")
	if not InventoryManager.has_item(FEATHER):
		missing.append("тёмное перо у забора")
	if missing.is_empty():
		diary.update_quest(QUEST, "Вернись к вертушке у яблони и почини её.")
	else:
		diary.update_quest(QUEST, "Нужно найти: " + ", ".join(missing) + ".")


func _at_wind_toy() -> void:
	if GameState.get_flag(DONE):
		_say("Теперь крутится. Странно: я бы поклялся, что ветер стих.")
		return
	_begin_quest()
	if not InventoryManager.has_item(THREAD) or not InventoryManager.has_item(FEATHER):
		_update_quest()
		_say("Сломана спица. На верстаке есть нитки, у забора блестит перо. Папа вырезал схему на калитке.")
		return
	if busy:
		return
	busy = true
	var answer := await ChapterChoice.choose(self, "Как укрепить лопасть, чтобы она вращалась?", [
		{"id": "axis", "text": "Туго обмотать ось ниткой"},
		{"id": "rib", "text": "Привязать стержень пера вдоль сгиба"},
	])
	busy = false
	if answer == "axis":
		_say("Теперь ось зажата. Распутаю узел… Может, посмотреть рисунок на калитке?")
		return
	if answer != "rib":
		return
	InventoryManager.remove_item(THREAD)
	InventoryManager.remove_item(FEATHER)
	InventoryManager.add_item(GLASS, "Зелёное стёклышко", "Выпало из ступицы. Поднести к окну в спальне.", ART + "glass.tres")
	GameState.set_flag(DONE)
	diary.update_quest(QUEST, "Вертушка снова крутится. В ступице нашлось зелёное стёклышко.")
	diary.complete_quest(QUEST)
	if GameState.svetik_has_appeared or GameState.bedroom_intro_completed:
		GameState.journal_event("Миша починил вертушку ниткой и пером и нашёл зелёное стёклышко.")
	_refresh_spots()
	if not GameState.get_flag("echo_seen"):
		diary.add_quest("По ту сторону", "Поднеси зелёное стёклышко к окну в спальне.")
		diary.update_quest("По ту сторону", "Поднеси зелёное стёклышко к окну в спальне.")
	GameState.play_knocks()
	_say("Тук-тук… тук. Из ступицы выпало зелёное стёклышко! В нём видно моё окно. Только почему там кто-то стоит?")


func _gate() -> void:
	_begin_quest()
	GameState.set_flag("yard_gate_seen")
	_say("На калитке папин рисунок. Спица идёт по сгибу бумаги, нитка держит её за концы. А ось должна крутиться свободно." if not GameState.get_flag(DONE) else "Тук-тук… тук. Задвижка даже не шевельнулась. Звук идёт из дома.")


func can_talk_to_svetik() -> bool:
	return GameState.svetik_has_appeared or GameState.bedroom_intro_completed


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not event.is_echo() and player.can_move:
		pause_menu.show()
		get_tree().paused = true
		get_viewport().set_input_as_handled()
