extends Node2D
## Вертушка и первая улика для сцены у окна.

const QUEST := "След на подоконнике"
const STARTED := "yard_bird_started"
const DONE := "yard_bird_done"
const THREAD := "yard_red_thread"
const FEATHER := "yard_dark_feather"
const GLASS := "yard_green_glass"
const ART := "res://art/paper/"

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
	if GameState.get_flag("parents_exposed"):
		GameState.objective("Пока дверь открыта","Беги к калитке в центре двора и сбей щеколду выстрелом.")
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
	_make_spot("Калитка", "Бежать" if GameState.get_flag("parents_exposed") else "Осмотреть", Vector2(1106, 454), _gate, "")
	var chest := preload("res://scripts/interaction/keepsake.gd").new()
	chest.mount(self,"Ящик под верстаком",Vector2(536,523),_toolbox)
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
	get_node("Ящик под верстаком").visible = not thread_spot.visible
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


func _collect(id: String, label: String, description: String, _icon: String) -> bool:
	if GameState.get_flag(DONE) or InventoryManager.has_item(id):
		return false
	InventoryManager.add_item(id, label, description, ART + id + ".tres")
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
		missing.append("красную нитку на верстаке")
	if not InventoryManager.has_item(FEATHER):
		missing.append("тёмное перо у забора")
	if missing.is_empty():
		diary.update_quest(QUEST, "Вернись к вертушке у яблони и почини её.")
	else:
		diary.update_quest(QUEST, "Для вертушки найди " + ", ".join(missing) + ".")


func _at_wind_toy() -> void:
	if GameState.get_flag(DONE):
		_say("Теперь крутится. Странно: я бы поклялся, что ветер стих.")
		return
	_begin_quest()
	if not InventoryManager.has_item(THREAD) or not InventoryManager.has_item(FEATHER):
		_update_quest()
		_say("Сломана спица. На верстаке есть нитки, у забора блестит перо. Как бы укрепить сгиб?")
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
		_say("Теперь ось зажата. Распутаю узел… Ось должна ходить свободно, как петля на калитке.")
		return
	if answer != "rib":
		return
	InventoryManager.remove_item(THREAD)
	InventoryManager.remove_item(FEATHER)
	InventoryManager.add_item(GLASS, "Зелёное стёклышко", "Выпало из ступицы. Поднести к окну в спальне.", ART + GLASS + ".tres")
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


func _toolbox() -> void:
	if busy: return
	busy = true
	var chest: Dictionary = GameState.world_object_positions.get("Kitchen/Chest",{})
	var displaced: bool = chest.has("x") or chest.get("room","Kitchen") != "Kitchen"
	if not GameState.get_flag("kitchen_key_taken") and (displaced or "Kitchen/Chest" in GameState.stolen_world_objects or "Kitchen/Chest" in GameState.broken_world_objects):
		_say("Светик, когда ты утащил хлебницу, из неё что-то выпало. Ты принёс ключ сюда?")
		await dialogue.dialogue_closed
		InventoryManager.add_item("old_key","Старый ключ","Ключ от ящика под верстаком.","res://art/paper/old_key.tres")
		GameState.set_flag("kitchen_key_taken")
	if not GameState.has_item("old_key") and not GameState.get_flag("sail"):
		_say("На замке пшеничный колос. Папа прятал ключ там, где я брал корки для уток. В хлебнице!")
		await dialogue.dialogue_closed
	else:
		if not GameState.get_flag("sail"):
			_say("Ключ подошёл. Здесь мой бумажный кораблик. А вместо паруса… лоскут от папиного рукава.")
			await dialogue.dialogue_closed
			GameState.set_flag("sail")
			GameState.journal_event("Миша нашёл под верстаком кораблик с парусом из папиной рубашки. Вот зачем ключ от ящика лежал в хлебнице.")
		_say("На борту моим почерком «Второй сапог». Так вот как я его назвал!")
		await dialogue.dialogue_closed
	busy = false

func _gate() -> void:
	if busy: return
	if GameState.get_flag("parents_exposed"):
		busy = true
		if not GameState.ready_to_run() or not GameState.get_flag("latch_open"):
			busy = false
			_say("Сначала нужен заряженный бластер. Им я собью замок в коридоре и щеколду здесь.")
			return
		var answer := await ChapterChoice.choose(self, "За калиткой темно. Уйти из дома?", [
			{"id":"escape", "text":"Сбить щеколду бластером и бежать"}])
		if answer == "escape":
			await GameState.shot(self,Vector2(1148,411))
			GameState.set_flag("gate_cut")
			await _escape()
		else:
			busy = false
		return
	_begin_quest()
	GameState.set_flag("yard_gate_seen")
	_say("Петля свободно крутится на штыре. Вертушка устроена так же. Нельзя перетягивать ось!" if not GameState.get_flag(DONE) else "Папа просил не выходить одному. Сначала разберусь, что случилось дома.")


func can_talk_to_svetik() -> bool:
	return GameState.svetik_has_appeared or GameState.bedroom_intro_completed


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not event.is_echo() and player.can_move:
		pause_menu.show()
		get_tree().paused = true
		get_viewport().set_input_as_handled()

func _escape() -> void:
	dialogue.show_dialogue("Михаил · про себя", "Из дома всё ещё доносится «мой». Никто из них так и не спросил, чего хочу я.")
	await dialogue.dialogue_closed
	player.can_move = false
	player.interaction_prompt.hide()
	var gate := preload("res://scripts/core/gate.gd").new()
	gate.wood = $Background.texture
	gate.z_index = -3
	add_child(gate)
	await create_tween().tween_method(player.scripted_step, float(player.position.x),1106.0,0.31).finished
	player.scripted_pose = true
	player.walk_sprite.hide()
	player.sprite.texture = player.back_texture
	player.sprite.show()
	await create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT).tween_property(gate,"angle",1.50,1.05).finished
	var fade := ColorRect.new()
	fade.color = Color("15121d")
	fade.modulate.a = 0
	$UILayer.add_child(fade)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var run := create_tween().set_parallel()
	run.tween_property(player,"floor_y",493.0,1.4)
	run.tween_property(player,"scale",Vector2.ONE*0.32,1.4)
	run.tween_method(func(t:float):
		player.sprite.position.y = -160.0-absf(sin(t*PI*6))*12.0
		player.sprite.rotation = sin(t*PI*6)*0.05,0.0,1.0,1.4)
	run.tween_property(fade, "modulate:a", 1.0, 0.85).set_delay(0.85)
	run.tween_property(player, "modulate:a", 0.0, 0.4).set_delay(1.0)
	await run.finished
	GameState.finish_diary_quest("Пока дверь открыта")
	GameState.set_flag("prologue_one_complete")
	var ending := VBoxContainer.new()
	fade.add_child(ending)
	ending.alignment = BoxContainer.ALIGNMENT_CENTER
	ending.add_theme_constant_override("separation",40)
	ending.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var first := "По папиной карте я вышел к ручью. Простучал наш сигнал." if GameState.get_flag("river_map") else "У ручья я постучал по столбу. Два коротких, один длинный."
	var second := "Кораблик доплыл до середины ручья. С другого берега ответили." if GameState.get_flag("sail") else "С другого берега ответили."
	for line in [first,second,"Конец пролога"]:
		var title := Label.new()
		title.text = line
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.add_theme_font_size_override("font_size", 62 if line == "Конец пролога" else 31)
		title.add_theme_color_override("font_color",Color("eacba5"))
		ending.add_child(title)
	var button := Button.new()
	button.text = "Вернуться в меню"
	button.flat = true
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ending.add_child(button)
	button.grab_focus()
	button.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/ui/MainMenu.tscn"))
	ending.create_tween().tween_property(ending,"modulate:a",1.0,0.8).from(0.0)
