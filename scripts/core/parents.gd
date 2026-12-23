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
var clockwork := AudioStreamPlayer.new()
var light := PointLight2D.new()

func _ready() -> void:
	GameState.next_spawn_point = ""
	$Svetik.visible = can_talk_to_svetik()
	_spot(577, "Музыкальная шкатулка", "Завести", _music)
	_spot(1120, "Две подушки", "Осмотреть", _bed)
	_spot(1623, "Овальное зеркало", "Заглянуть", _mirror)
	SvetikWorld.restore_room(self)
	var frame := Polygon2D.new()
	frame.position = Vector2(1623,330)
	var oval := PackedVector2Array()
	for i in 64:
		oval.append(Vector2.from_angle(TAU*i/64) * Vector2(61,148))
	frame.polygon = oval
	frame.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	frame.z_index = -1
	add_child(frame)
	frame.add_child(reflection)
	reflection.texture = preload("res://art/paper/front.tres")
	reflection.scale = Vector2.ONE * 0.52
	reflection.modulate = Color("a6c5d6b3")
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
	reflection.position = Vector2(0 if reflecting else (player.position.x-1623)*0.75, 58)
	if not reflecting:
		reflection.texture = player.walk_sprite.sprite_frames.get_frame_texture("walk_right",player.walk_sprite.frame) if player.walk_sprite.visible else player.front_texture
		reflection.flip_h = player.walk_sprite.flip_h

func _tune() -> void:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	var samples := PackedByteArray()
	var notes := [659.26, 587.33, 493.88, 392.0, 440.0, 493.88, 0.0]
	samples.resize(notes.size()*17640)
	for i in notes.size():
		var freq: float = notes[i]
		for j in 8820:
			var t := j/22050.0
			var a := TAU*freq*t
			var amp := minf(1, t*180) * exp(-10*t) * minf(1,(0.4-t)*100)
			samples.encode_s16((i*8820+j)*2, int(5200*amp*(sin(a)+0.28*sin(a*2.01))))
	clockwork.stream = stream
	clockwork.play()
	var glow := create_tween().set_loops(6)
	glow.tween_property(light, "energy", 0.64, 0.06)
	glow.tween_property(light, "energy", 0.0, 0.34)

func _bed() -> void:
	if busy: return
	busy = true
	await _say("Михаил · про себя", "Мамина подушка пахнет папиным табаком. Папина — маминым мылом. Они поменялись местами?")
	busy = false

func _music() -> void:
	if busy: return
	busy = true
	_tune()
	if not GameState.get_flag("music_clue"):
		await _say("Михаил", "Здесь отломан зубчик. Поэтому в конце тишина. А мама в эту паузу всегда поёт «котлета».")
		await _say("Светик", "А если в тишину спеть что-нибудь своё? Такое, чего они точно не знают.")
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
			await _say("Михаил", "Теперь спрошу их по одному. И ни слова про зеркало.")
	elif GameState.get_flag("asked_mom") and GameState.get_flag("asked_dad"):
		await _reveal()
	else:
		await _say("Михаил", "Надо услышать обоих. Мама на кухне, папа в гостиной.")
	busy = false

func _reveal() -> void:
	player.can_move = false
	reflecting = true
	if clockwork.playing:
		await clockwork.finished
	reflection.texture = preload("res://art/paper/wave.tres")
	var flash := create_tween().set_loops(2)
	flash.tween_property(reflection,"modulate", Color("ffe6ae"),0.3)
	flash.tween_property(reflection,"modulate", Color("a6c5d6b3"),0.45)
	await _say("Михаил · про себя", "Я не поднимал руку. Тихо… Там, за стеклом, кто-то разговаривает.")
	var word := "ракета" if GameState.get_flag("rocket") else "табуретка"
	await _say("Мамин голос из зеркала", "«В окошке ждёт " + word + "». Так правильно? Можно я теперь останусь его мамой?")
	await _say("Папин голос из зеркала", "Ты забыла, что было вчера. Его мама бы помнила. Мы можем только повторять за ним.")
	await _say("Михаил", "Вы заняли их места?.. А мои мама и папа где?")
	await _say("Мамин голос из зеркала", "Мы не твои родители, Мишенька. Я не знаю, где они.")
	if GameState.get_flag("helped_asked_mom"):
		await _say("Мамин голос из зеркала", "Я бы сейчас обняла тебя. Ты разжал мне пальцы, а я даже не могу…")
	await _say("Папин голос из зеркала", "Запри его. Нет… Это не я сказал.")
	await _say("Папин голос из зеркала", "Миш, помнишь, ты закрыл книгу? Сделай то же с дверью. С той стороны. Беги!" if GameState.get_flag("helped_asked_dad") else "Миша, пока я ещё могу тебя отпустить, беги!")
	reflection.texture = preload("res://art/paper/front.tres")
	await _say("Светик", "Через гостиную в коридор. Дальше во двор, к калитке. Я с тобой.")
	reflecting = false
	GameState.set_flag("parents_exposed")
	GameState.finish_diary_quest(GameState.LAST)
	GameState.objective("Пока дверь открыта", "Выйди через гостиную в коридор, потом во двор. Подними засов калитки.")
	GameState.journal_event("Миша услышал, что это не его родители. Мы не знаем, где настоящие. Я пойду с ним.")

func can_talk_to_svetik() -> bool:
	return GameState.svetik_has_appeared or GameState.bedroom_intro_completed


func _spot(x: float, title: String, verb: String, callback: Callable) -> void:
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
	collision.shape = shape
	spot.add_child(collision)
	add_child(spot)


func _unhandled_input(event: InputEvent) -> void:
	if not busy and not dialogue.is_open and event.is_action_pressed("ui_cancel") and not event.is_echo():
		$UILayer/PauseMenu.show()
		get_tree().paused = true
		get_viewport().set_input_as_handled()


func _say(speaker: String, words: String, chat := false) -> void:
	dialogue.show_dialogue(speaker, words, chat)
	await dialogue.dialogue_closed
