extends Node2D

const SHEET := preload("res://art/paper/struggle.png")
const CELLS := [
	[Rect2(50,15,365,466), Rect2(493,12,488,470), Rect2(1027,23,475,459)],
	[Rect2(61,520,380,480), Rect2(474,532,535,470), Rect2(1011,522,516,480)]
]
var mom := Sprite2D.new()
var dad := Sprite2D.new()
var dm
var struggle: Tween
var center := 698.0

func _pose(actor: Sprite2D, frame: int) -> void:
	var cell: Rect2 = CELLS[int(actor == dad)][frame]
	var part := AtlasTexture.new()
	part.atlas = SHEET
	part.region = cell
	actor.texture = part
	actor.offset = Vector2(0,-cell.size.y/2)
	actor.scale = Vector2.ONE * (0.82 if actor == dad else 0.79)

func _say(who: String, line: String) -> void:
	dm.show_dialogue(who,line)
	await dm.dialogue_closed
	get_parent().player.can_move = false

func _draw() -> void:
	for actor in [mom,dad]:
		draw_set_transform(actor.position,0,Vector2(1,0.12))
		draw_circle(Vector2.ZERO,123,Color("22121f80"))
	draw_set_transform(Vector2.ZERO)

func _process(_delta: float) -> void:
	queue_redraw()

func play(player, dialogue) -> void:
	dm = dialogue
	player.can_move = false
	center = clampf(player.position.x, 560, 1650)
	for actor in [mom,dad]:
		add_child(actor)
		actor.position = Vector2(center + (-550 if actor == mom else 550),player.floor_y-11)
		_pose(actor,0)
		actor.modulate.a = 0
	var rush := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	rush.tween_method(player.scripted_step,float(player.position.x),center,0.4)
	for actor in [mom,dad]:
		var sign_x := -1 if actor == mom else 1
		rush.tween_property(actor,"modulate:a",1.0,0.18)
		rush.tween_property(actor,"position:x",center+sign_x*203,0.78)
		rush.tween_callback(_pose.bind(actor,1)).set_delay(0.61)
	await rush.finished
	await _say("Мама","Стой! Я заперла выход. Скажи ему, что хочешь остаться со мной.")
	await _say("Папа","Убери от него руки. Ты считаешь каждую его улыбку. Даже во сне!")
	await _say("Мама","А ты стираешь мои чёрточки! Он мой сын!")
	await _say("Папа","Мой! Ты даже не знаешь, как он зовёт свой кораблик!")
	var grasp := create_tween().set_parallel()
	grasp.tween_property(mom, "rotation", 0.21, 0.32)
	grasp.tween_property(dad, "rotation", -0.22, 0.32)
	grasp.tween_property(mom, "position:x", center-241, 0.32)
	grasp.tween_property(dad, "position:x", center+250, 0.32)
	await _say("Михаил · про себя","Левую руку тянет она, правую он. Ещё чуть-чуть, и треснет шов. Как тогда, на мосту.")
	if GameState.get_flag("sail"):
		await _say("Михаил · про себя","«Второй сапог». Этого я вам не скажу.")
	var options: Array[Dictionary] = [
		{"id":"seam","text":"Выскользнуть из рукавов и пригнуться"},
		{"id":"rival","text":"Крикнуть, что кто-то из них стёр весь счёт"}]
	if GameState.get_flag("ledger_copy"):
		options.push_front({"id":"ledger","text":"Бросить между ними листок с подсчётами"})
	if GameState.has_item("medallion"):
		options.push_front({"id":"boat","text":"Отразить свет медальоном на двери"})
	if GameState.get_flag("live_blaster") and GameState.has_item("evil_blaster"):
		options.push_front({"id":"beam","text":"Выстрелить светом в засов у них за спиной"})
	var trick := await ChapterChoice.choose(self,"Оба тянут меня к себе", options, false)
	GameState.flags.escape_method = trick
	match trick:
		"beam","boat":
			var ray := Line2D.new()
			add_child(ray)
			ray.width = 9
			ray.default_color = Color("99fff2")
			ray.points = PackedVector2Array([Vector2(center,480),Vector2(181,330)])
			await create_tween().tween_property(ray,"modulate:a",0.0,0.46).finished
			if trick == "beam":
				GameState.set_flag("latch_cut")
				await get_parent().release_latch(true)
				await _say("Светик", "Попал! Засов пополам! Я же сказал, теперь он настоящий!")
			else:
				await _say("Мама","Кораблик! Он у двери! Ты его выпустил?!")
		"ledger":
			var slip := Polygon2D.new()
			slip.polygon = PackedVector2Array([Vector2(-40,-31),Vector2(40,-31),Vector2(40,31),Vector2(-40,31)])
			slip.color = Color("e6c891")
			slip.position = Vector2(center,475)
			add_child(slip)
			for i in 7:
				var mark := Line2D.new()
				mark.points = PackedVector2Array([Vector2(7*i-25,-17),Vector2(7*i-29,13)])
				mark.default_color = Color("6c4735")
				mark.width = 2
				slip.add_child(mark)
			var throw := create_tween().set_parallel()
			throw.tween_property(slip,"position:y",285.0,0.33)
			throw.tween_property(slip,"rotation",1.2,0.33)
			await throw.finished
			var fall := create_tween().set_parallel()
			fall.tween_property(slip,"position",Vector2(center+91,639),0.94)
			fall.tween_property(slip,"rotation",TAU,0.94)
			await _say("Михаил","А вот что я нашёл! Кто из вас вычеркнул целый день?")
			await _say("Мама","Ты обещал, что по воскресеньям он мой!")
			slip.queue_free()
		"rival":
			await _say("Михаил","А вы видели, что у вас на листках? Там теперь одни нули!")
			await _say("Папа","Ты стёрла даже тот день, когда он впервые меня обнял?!")
		_:
			await _say("Светик","Локти к себе, ныряй! Сейчас они схватят друг друга.")
	player.can_move = false
	var dodge := create_tween().set_parallel()
	dodge.tween_property(mom, "rotation", 0.0, 0.21)
	dodge.tween_property(dad, "rotation", 0.0, 0.21)
	dodge.tween_property(player,"floor_y",float(player.floor_y)+34,0.19)
	dodge.tween_method(player.scripted_step,center,center-342,0.68)
	dodge.tween_callback(_pose.bind(mom,2)).set_delay(0.18)
	dodge.tween_callback(_pose.bind(dad,2)).set_delay(0.18)
	dodge.tween_property(mom,"position:x",center-164,0.26).set_delay(0.18)
	dodge.tween_property(dad,"position:x",center+180,0.26).set_delay(0.18)
	await dodge.finished
	player.floor_y -= 34
	_push()
	await _say("Мама","Отдай мне сына! Отдай!")
	await _say("Папа","Руки прочь! Он мой!")
	await _say("Михаил · про себя","Они толкают друг друга прямо на дверь. А я уже здесь. Они даже не заметили.")
	await _say("Светик", "Калитка прямо по дорожке, беги!" if trick == "beam" else ("Бей по замку слева!" if GameState.ready_to_run() else "Пока они дерутся, заряди бластер! Без него не сбить замок."))

func resume_fight(player) -> void:
	for actor in [mom,dad]:
		add_child(actor)
		actor.position = Vector2(center+(-164 if actor==mom else 180),player.floor_y-11)
		_pose(actor,2)
	_push()

func _push() -> void:
	struggle = create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	for push in [-45,61,-22,0]:
		struggle.tween_property(self,"position:x",float(push),0.29)
		struggle.parallel().tween_property(mom,"rotation",push*0.0014,0.29)
		struggle.parallel().tween_property(dad,"rotation",push*0.0012,0.29)
