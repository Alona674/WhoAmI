extends Node2D

class RoomSpot extends InteractableBase:
	var callback: Callable

	func interact() -> void:
		callback.call()

@onready var player = $Player
@onready var dialogue = $DialogueManager
var busy := false
var reflection := Sprite2D.new()
var reflecting := false
var chest := Sprite2D.new()
var bed_spot: RoomSpot
var mirror := Polygon2D.new()
const MIRROR_CENTER := Vector2(1623, 330)
const CHEST_QUEST := "Чужая смена"
@onready var clockwork := AudioStreamPlayer.new()
var light := PointLight2D.new()

func _ready() -> void:
	GameState.next_spawn_point = ""
	$Svetik.visible = can_talk_to_svetik()
	_spot(524, "Музыкальная шкатулка", "Завести", _music)
	chest.texture = preload("res://art/paper/trunk.tres")
	chest.position = Vector2(851,615)
	chest.scale = Vector2(0.48,0.40)
	chest.visible = GameState.get_flag("parents_chest_pulled") or GameState.get_flag("drawer_key")
	chest.z_index = -2
	preload("res://scripts/core/paper_stage.gd").apply_cutout(chest)
	add_child(chest)
	bed_spot = _spot(986, "Кровать", "Заглянуть под кровать", _chest)
	_refresh_bed()
	if not GameState.get_flag("drawer_key") and GameState.diary_active_quests.any(func(q): return q.title == CHEST_QUEST):
		_chest_goal()
	_spot(651,"Запертая тумбочка","Осмотреть замок",_drawer)
	_spot(1210, "Две подушки", "Осмотреть", _bed)
	_spot(1623, "Овальное зеркало", "Заглянуть", _mirror)
	SvetikWorld.restore_room(self)
	# The glass reflects the opposite dresser, including the music box and lamp.
	mirror.position = MIRROR_CENTER
	mirror.z_index = -1
	var oval := PackedVector2Array()
	for i in 96:
		oval.append(Vector2.from_angle(TAU*i/96) * Vector2(68,158))
	mirror.polygon = oval
	mirror.texture = $Background.texture
	mirror.color = Color("a6bace")
	mirror.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	add_child(mirror)
	mirror.add_child(reflection)
	reflection.modulate = Color("cad7e4")
	for x in [-42, -31, 26]:
		var sheen := Line2D.new()
		sheen.points = PackedVector2Array([Vector2(x+52,-150), Vector2(x-52,150)])
		sheen.width = 3 if x == -31 else 12
		sheen.default_color = Color("dceafa20")
		mirror.add_child(sheen)
	add_child(clockwork)
	var radial := GradientTexture2D.new()
	radial.fill = GradientTexture2D.FILL_RADIAL
	radial.fill_from = Vector2(0.5, 0.5)
	radial.fill_to = Vector2(1.0, 0.5)
	radial.gradient = Gradient.new()
	radial.gradient.colors = PackedColorArray([Color.WHITE, Color.TRANSPARENT])
	light.texture = radial
	light.texture_scale = 4
	light.color = Color("ffd597")
	light.position = Vector2(577,340)
	light.energy = 0
	add_child(light)
	if not GameState.get_flag("parents_exposed") and GameState.get_flag("asked_mom") and GameState.get_flag("asked_dad"):
		_tune()

func _process(_delta: float) -> void:
	var offset: float = player.position.x - MIRROR_CENTER.x
	var uv := PackedVector2Array()
	var center := Vector2(625 + clampf(offset * 0.21, -64, 64), 332)
	for point in mirror.polygon:
		uv.append(center + point * Vector2(-1.85, 1.85))
	mirror.uv = uv
	var walking: bool = player.walk_sprite.visible and not reflecting
	var source: Node2D = player.walk_sprite if walking else player.sprite
	reflection.texture = player.walk_sprite.sprite_frames.get_frame_texture(player.walk_sprite.animation, player.walk_sprite.frame) if walking else player.front_texture
	reflection.scale = source.scale * 0.78
	reflection.position = Vector2(0 if reflecting else offset * 0.78, 180 + source.position.y * 0.78)
	reflection.flip_h = walking and player.walk_sprite.flip_h

func _tune() -> void:
	clockwork.stream = preload("res://audio/foley/box.wav")
	clockwork.volume_db = -9
	if DisplayServer.get_name()!="headless": clockwork.play()
	var glow := create_tween().set_loops(6)
	glow.tween_property(light, "energy", 0.64, 0.06)
	glow.tween_property(light, "energy", 0.0, 0.34)

func _bed() -> void:
	if busy: return
	busy = true
	await _say("Михаил · про себя", "Под каждой подушкой по листку. Мама записала «Держал за руку семь минут». А папа — «Улыбнулся ей четыре раза. Мне два».")
	if GameState.has_item("pencil"):
		await _say("Михаил", "Закрашу оборот боком грифеля… «Сегодня очередь папы. Мама заперла дверь». Они делят мои дни!")
		GameState.set_flag("ledger_copy")
	if not GameState.get_flag("ledger"):
		GameState.set_flag("ledger")
		GameState.journal_event("Миша нашёл под подушками счёт его улыбок. Взрослые решили, что у кого больше, тот и победил.")
	busy = false

func _music() -> void:
	if busy: return
	busy = true
	_tune()
	if not GameState.get_flag("music_clue"):
		await _say("Михаил", "Здесь отломан зубчик. Поэтому в конце тишина. А мама в эту паузу всегда поёт «котлета».")
		await _say("Светик", "Видел? У шкатулки зубчик сломан, а в зеркале он цел. И отражение всё ещё поёт.")
		await _say("Михаил", "Как мальчик за окном… Я слышал его сквозь стекло. А если они так же слышат меня?")
		await _say("Светик", "Проверим! Выдумай другую концовку и шепни её зеркалу. Ни слова маме с папой.")
		GameState.set_flag("music_clue")
		GameState.objective(GameState.LAST, "Подойди к зеркалу справа от кровати. Шепни отражению новую концовку песни.")
		GameState.tip("Зеркало    Справа от кровати")
	else:
		await _say("Михаил · про себя", "Последнего звука всё равно нет.")
	busy = false

func _mirror() -> void:
	if busy: return
	busy = true
	if GameState.get_flag("parents_exposed"):
		await _say("Михаил", "Хватит. Я ухожу.")
	elif not GameState.get_flag("music_clue"):
		await _say("Михаил", "Вон что блестит на комоде. Мамина шкатулка.")
	elif not GameState.get_flag("song_test"):
		await _say("Михаил · про себя", "За дверью тихо. Шепну совсем близко к стеклу. Это буду знать только я.")
		var word := await ChapterChoice.choose(self, "Кто в окошке ждёт?", [
			{"id":"rocket", "text":"Ракета"}, {"id":"stool", "text":"Табуретка"}])
		if word != "":
			GameState.set_flag("rocket", word == "rocket")
			GameState.set_flag("song_test")
			GameState.testimony_goal()
			await _say("Михаил · шёпотом", "В окошке ждёт ракета…" if word == "rocket" else "В окошке ждёт табуретка…")
			await _say("Михаил", "Попрошу каждого шепнуть ответ на ухо. Тогда второй не услышит.")
	elif GameState.get_flag("asked_mom") and GameState.get_flag("asked_dad"):
		var decision := await ChapterChoice.choose(self, "За стеклом что-то движется. После этого начнётся побег.", [
			{"id":"wait", "text":"Сначала закончу свои дела"},
			{"id":"listen", "text":"Всмотреться в отражение"}])
		if decision == "listen":
			await _reveal()
	else:
		await _say("Михаил", "Надо услышать обоих. Оба за кухонным столом.")
	busy = false

func _reveal() -> void:
	player.can_move = false
	reflecting = true
	if not clockwork.playing: _tune()
	await _say("Михаил · про себя", "За стеклом сосны. Я знаю эту тропу…")
	player.can_move = false
	var scene := preload("res://scripts/UI/forest_memory.gd").new()
	add_child(scene)
	await scene.finished
	await _say("Михаил","Мы с папой вырезали того медвежонка до похода. Я спрятал его у корней сосны. Как он оказался дома?")
	await _say("Светик","Может, папа вернулся за ним?")
	await _say("Михаил","Я тоже так думал. А теперь они оба помнят слово, которое я придумал сегодня. И оба сушили сапоги, которых не было.")
	if GameState.get_flag("order_read"):
		await _say("Михаил","В тумбочке было написано «принять дежурство». С того утра папа больше ни разу не позвал меня в лес.")
	if GameState.get_flag("pocket_note"):
		await _say("Михаил","А та бумажка у мамы… Зачем ей подсказка, как меня зовут?")
	await _say("Михаил","Они похожи на маму и папу. Но это не они. Я хочу уйти, пока меня не заперли.")
	await _say("Светик","Тогда нам нужно что-то для защиты. В твоём шкафу был бластер. Дай мне три точных попадания, и я заряжу его. Стреляй только по замкам!")
	if not GameState.has_item("evil_blaster") and ChapterItems.taken("evil_blaster"):
		await _say("Светик","А где игрушка? Ладно, соберу из света такую же. Загляни в свой шкаф.")
	GameState.plan_escape()
	reflecting = false
	GameState.set_flag("parents_exposed")
	GameState.flags.erase("bruise")
	SvetikWorld.end_trick()
	# The adults have left their rooms. Keep only objectives the player can still reach.
	GameState.diary_active_quests = GameState.diary_active_quests.filter(func(q):
		return q.title not in ["Пропавший король","Шах и пепел","Уговор со Светиком","Три шалости Светика"])
	GameState.flags.erase("svetik_task")
	GameState.finish_diary_quest(GameState.LAST)
	GameState.objective("Пока дверь открыта", "Выйди в коридор. Для побега нужен заряженный бластер из твоей спальни.")
	GameState.journal_event("Миша вспомнил утро после встречи с медведем. Он уверен, что это не его родители. Мы не знаем, где настоящие. Я пойду с ним.")

func can_talk_to_svetik() -> bool:
	return GameState.svetik_has_appeared or GameState.bedroom_intro_completed


func _spot(x: float, title: String, verb: String, callback: Callable) -> RoomSpot:
	var spot := RoomSpot.new()
	spot.name = title
	spot.position = Vector2(x, 500.0)
	spot.collision_layer = 1
	spot.collision_mask = 0
	spot.monitoring = false
	spot.interaction_name = title
	spot.interaction_action = verb
	spot.callback = callback
	var anchor := Marker2D.new()
	anchor.name = "InteractionPromptAnchor"
	anchor.position.y = -385 if x > 1500 else -240
	spot.add_child(anchor)
	var shape := RectangleShape2D.new()
	shape.size = Vector2(130.0, 260.0)
	var collision := CollisionShape2D.new()
	collision.name = "CollisionShape2D"
	collision.shape = shape
	spot.add_child(collision)
	add_child(spot)
	return spot


func _unhandled_input(event: InputEvent) -> void:
	if not busy and not dialogue.is_open and event.is_action_pressed("ui_cancel") and not event.is_echo():
		$UILayer/PauseMenu.show()
		get_tree().paused = true
		get_viewport().set_input_as_handled()


func _say(speaker: String, words: String, chat := false) -> void:
	dialogue.show_dialogue(speaker, words, chat)
	await dialogue.dialogue_closed

func _refresh_bed() -> void:
	if chest.visible:
		bed_spot.position.x = chest.position.x
		bed_spot.get_node("CollisionShape2D").shape.size.x = 190
		bed_spot.interaction_name = "Сундук"
		bed_spot.interaction_action = "Осмотреть" if GameState.get_flag("drawer_key") else "Проверить пружины"
	elif GameState.get_flag("parents_chest_seen"):
		bed_spot.interaction_action = "Достать сундук"

func _chest_goal() -> void:
	var goal := "Загляни под кровать со стороны тумбочки."
	if chest.visible:
		goal = "Настрой пружины вытащенного сундука и забери ключ."
	elif GameState.get_flag("parents_chest_seen"):
		goal = "Подцепи ручку сундука линейкой. Поищи её на письменном столе в своей комнате."
		if GameState.get_flag("burned_ruler"):
			goal = "Зацепи ручку сундука ремнём от ранца."
		elif GameState.has_item("ruler"):
			goal = "Вернись к кровати родителей и подцепи ручку сундука линейкой."
		elif ChapterItems.taken("ruler"):
			goal = "Подбери оставленную линейку и вернись к кровати родителей."
	GameState.objective(CHEST_QUEST, goal)

func _retrieve() -> void:
	if not GameState.get_flag("parents_chest_seen"):
		await _say("Михаил · про себя", "Под кроватью что-то блестит… Там сундук! На ручке цветок. Рукой не дотянусь.")
		GameState.set_flag("parents_chest_seen")
		_refresh_bed()
	_chest_goal()
	var strap := GameState.get_flag("burned_ruler")
	if not strap and not GameState.has_item("ruler"):
		await _say("Михаил", "Линейкой я бы подцепил ручку. Где я её оставил?" if ChapterItems.taken("ruler") else "У меня на столе длинная линейка. Ею я и подцеплю ручку.")
		return
	var tool := "Зацепить ремнём от ранца" if strap else "Подцепить линейкой"
	if await ChapterChoice.choose(self, "Как достать сундук?", [{"id":"pull","text":tool}]) != "pull":
		return
	player.can_move = false
	chest.show()
	var pull := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	pull.tween_property(chest, "position", chest.position, 0.68).from(Vector2(965,555))
	pull.tween_property(chest, "modulate", Color.WHITE, 0.55).from(Color(0.35,0.25,0.25,0))
	await pull.finished
	GameState.set_flag("parents_chest_pulled")
	_refresh_bed()
	_chest_goal()
	await _say("Михаил", "Есть! Крышку держат пружины. Надо выставить их по меткам.")

func _chest() -> void:
	if busy: return
	busy = true
	if not chest.visible:
		await _retrieve()
	if not chest.visible:
		busy = false
		return
	if GameState.get_flag("drawer_key"):
		await _say("Михаил","Внутри только вмятина от ключа.")
	elif await GameState.minigame("chest")=="win":
		GameState.set_flag("drawer_key")
		_refresh_bed()
		await _say("Михаил","Крошечный ключ с цветком. На тумбочке такой же.")
		GameState.objective("Чужая смена","Открой тумбочку под шкатулкой ключом из сундука.")
	busy = false

func _drawer() -> void:
	if busy: return
	busy = true
	if not GameState.get_flag("drawer_key"):
		await _say("Михаил", "На замке такой же цветок, как на ручке сундука." if GameState.get_flag("parents_chest_seen") else "Заперто. На замке цветок… А на полу царапины. Тянутся к кровати.")
		_chest_goal()
	else:
		await _say("Распоряжение · дом у ручья","С рассвета принять дежурство в доме. Мальчику сообщить, что отец вернулся ночью. О происшествии в лесу первым не заговаривать.")
		await _say("Приписка другим почерком","Прежнюю связку ключей сдать. Домашние имена и привычки уточнять только после того, как ребёнок уснёт.")
		if not GameState.get_flag("order_read"):
			GameState.add_diary_quest("Чужая смена","Изучи распоряжение в тумбочке.")
			GameState.set_flag("order_read")
			GameState.finish_diary_quest("Чужая смена")
			GameState.journal_event("За двумя замками прятали распоряжение. Зачем папе учить домашние имена?")
	busy = false
