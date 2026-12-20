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
	elif GameState.has_item("yard_green_glass") and not GameState.get_flag("echo_seen"):
		GameState.play_knocks()
		revealing = true
		get_parent().busy = true
		window_view.get_node("CloseHint").text = "Стекло холодное. Кто-то смотрит в ответ…     E — отойти"
		var view := window_view.get_node("ViewImage") as TextureRect
		view.modulate = Color("67afa4")
		echo = TextureRect.new()
		echo.texture = preload("res://art/paper/front.tres")
		echo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		echo.size = Vector2(554, 831)
		echo.position = Vector2(274, 140)
		echo.flip_h = true
		echo.modulate = Color(0.35, 0.8, 0.68, 0)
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
		appear.tween_property(echo, "modulate:a", 0.72, 0.65)
		appear.tween_property(echo, "position:x", 358.0, 0.35)
		await appear.finished
		revealing = false
	else:
		window_view.get_node("CloseHint").text = "E — отойти от окна"

func _input(event: InputEvent) -> void:
	if not window_view.visible or event.is_echo() or not (event.is_action_pressed("interact") or event.is_action_pressed("ui_cancel")):
		return
	get_viewport().set_input_as_handled()
	if revealing:
		return
	window_view.hide()
	if not is_instance_valid(echo):
		player.can_move = true
		return
	echo.queue_free()
	echo = null
	window_view.get_node("ViewImage").modulate = Color.WHITE
	var room := get_parent()
	await room.say("Михаил", "Я не двигался. А он шагнул вбок и постучал. Два раза подряд. Потом ещё раз.")
	var choice := await ChapterChoice.choose(self, "Мальчик за стеклом ждёт", [
		{"id": "wave", "text": "Помахать ему рукой"},
		{"id": "hush", "text": "Приложить палец к губам"}])
	if choice.is_empty():
		room.busy = false
		player.can_move = true
		return
	GameState.set_flag("echo_seen")
	GameState.set_flag("echo_answered", choice == "wave")
	var gesture := "помахал рукой" if choice == "wave" else "приложил палец к губам"
	var late := GameState.get_flag("kitchen_dinner_finished")
	room.diary.add_history_entry("На полях детским почерком: «Я " + gesture + ". Мама видела меня из кухни».")
	await room.say("Светик", "Эй! Кто пишет на моей странице? И почему у него твой почерк?")
	if late:
		await room.say("Михаил", "За ужином папа видел меня здесь. Значит, тот стук, от которого я проснулся… Это был я?")
		room.diary.update_quest("По ту сторону", "Стук повторился с другой стороны стекла. Кто из нас был первым?")
		room.diary.complete_quest("По ту сторону")
		GameState.set_flag("prologue_one_complete")
	else:
		room.diary.update_quest("По ту сторону", "Запись появилась сама. Узнай за ужином, что видели родители.")
	room.busy = false
	player.can_move = true
