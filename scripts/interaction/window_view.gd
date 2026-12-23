extends InteractableBase

@onready var window_view: Control = get_parent().get_node("UILayer/WindowView")
@onready var player = get_parent().get_node("Player")

func _ready() -> void:
	interaction_name = "Посмотреть в окно"
	window_view.hide()
	var view := window_view.get_node("ViewImage") as TextureRect
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var strip := StyleBoxFlat.new()
	strip.bg_color = Color("201b26df")
	strip.content_margin_top = 12
	window_view.get_node("CloseHint").add_theme_stylebox_override("normal", strip)

var echo: TextureRect
var revealing := false

func interact() -> void:
	if window_view.visible or get_parent().busy:
		return
	window_view.show()
	player.can_move = false
	get_viewport().set_input_as_handled()
	GameState.set_flag("bird_seen")
	if not GameState.get_flag("yard_bird_done"):
		GameState.add_diary_quest("След на подоконнике", "Ворон смотрит вниз с яблони. Проверь вертушку под деревом во дворе.")
		window_view.get_node("CloseHint").text = "За стеклом ворон. Куда он смотрит?     E — отойти"
	elif not GameState.get_flag("echo_seen"):
		GameState.play_knocks()
		revealing = true
		get_parent().busy = true
		window_view.get_node("CloseHint").text = "В дальнем конце двора кто-то стоит…"
		var view := window_view.get_node("ViewImage") as TextureRect
		view.modulate = Color("cbe4dc")
		echo = TextureRect.new()
		echo.texture = preload("res://art/paper/front.tres")
		echo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		echo.size = Vector2(207, 310)
		echo.position = Vector2(555, 535)
		echo.flip_h = true
		echo.modulate = Color(1.0, 0.98, 1.0, 0)
		echo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		view.add_child(echo)
		# Keep the apparition behind the wooden crossbar and the sill.
		for band in [Rect2(0, 435, 1672, 34), Rect2(0, 777, 1672, 164)]:
			var frame := TextureRect.new()
			var crop := AtlasTexture.new()
			crop.atlas = view.texture
			crop.region = band
			frame.texture = crop
			frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var factor: float = view.size.x / view.texture.get_width()
			frame.position = band.position * factor
			frame.size = band.size * factor
			view.add_child(frame)
			echo.tree_exiting.connect(frame.queue_free)
		var appear := echo.create_tween()
		appear.tween_property(echo, "modulate:a", 0.94, 0.65)
		appear.tween_property(echo, "position:x", 610.0, 0.35)
		await appear.finished
		window_view.get_node("CloseHint").text = ""
		await _meet()
	else:
		window_view.get_node("CloseHint").text = "E — отойти от окна"

func _input(event: InputEvent) -> void:
	if not window_view.visible or revealing or event.is_echo():
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		window_view.hide()
		player.can_move = true

func _meet() -> void:
	var room := get_parent()
	var dm := room.get_node("DialogueManager") as CanvasLayer
	var previous := dm.layer
	dm.layer = window_view.get_canvas_layer_node().layer + 1
	if not GameState.has_item("yard_green_glass"):
		await room.say("Михаил", "В щели рамы застрял осколок. Такой же зелёный, как стекло из вертушки.")
	await room.say("Мальчик", "Миш. Ты меня слышишь?")
	await room.say("Михаил · про себя", "Ого, я его так хорошо слышу… Он же вон где, за окном. А рама закрыта.")
	var choice := await ChapterChoice.choose(self, "Он ждёт ответа", [
		{"id": "wave", "text": "Помахать ему рукой"},
		{"id": "hush", "text": "Попросить его говорить тише"}])
	if not choice.is_empty():
		var wave := choice == "wave"
		if wave:
			echo.texture = preload("res://art/paper/wave.tres")
		await room.say("Мальчик", "Вижу тебя. Слушай…" if wave else "Я и так шепчу. Они меня не слышат.")
		await room.say("Мальчик", "Помнишь, как мама поёт под шкатулку? Попроси её допеть. Только сам не подсказывай.")
		await room.say("Михаил", "Откуда ты знаешь про нашу песенку?")
		await echo.create_tween().tween_property(echo, "modulate:a", 0.0, 0.38).finished
		GameState.set_flag("echo_seen")
		GameState.set_flag("echo_answered", wave)
		room.diary.add_history_entry("На полях незнакомой рукой написано одно слово. «Допой».")
		if GameState.get_flag("kitchen_dinner_finished"):
			await room.say("Михаил", "За ужином они оба сбились на одном месте. Проверю шкатулку в их комнате.")
		else:
			room.diary.update_quest("По ту сторону", "Попроси маму спеть за ужином. Не подсказывай ей слова.")
		GameState.advance_mystery()
	dm.layer = previous
	window_view.hide()
	echo.queue_free()
	echo = null
	window_view.get_node("ViewImage").modulate = Color.WHITE
	revealing = false
	room.busy = false
	player.can_move = true
