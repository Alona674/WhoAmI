extends Node2D

var busy: bool = false

@onready var player = $Player
@onready var dialogue_manager = $DialogueManager
@onready var pause_menu = $UILayer/PauseMenu
@onready var prompt: InteractionPrompt = $UILayer/InteractionPrompt


func _ready() -> void:
	SvetikWorld.restore_room(self)
	var robe := preload("res://scripts/interaction/keepsake.gd").new()
	robe.mount(self,"Халат",Vector2(145,410),_robe)
	if GameState.next_spawn_point != "":
		var spawn_point = get_node_or_null(GameState.next_spawn_point)
		if spawn_point != null:
			player.global_position = spawn_point.global_position
		GameState.next_spawn_point = ""


func interact_item(item_id: String) -> void:
	# E also advances dialogue; don't restart it or act during its fade-out.
	if busy or dialogue_manager.dialogue_box.visible:
		return

	if item_id == "mirror" and not GameState.get_flag("bathroom_mirror_completed"):
		play_mirror_scene()
		return
	if item_id == "basket":
		inspect_basket()
		return
	var text: String = ""
	match item_id:
		"sink":
			if GameState.get_flag("bathroom_washed"):
				text = "Я уже умылся. И волосы опять торчат."
			else:
				GameState.set_flag("bathroom_washed")
				text = "Умоюсь прохладной водой. Вот теперь я окончательно проснулся."
		"mirror":
			if GameState.get_flag("bathroom_washed"):
				text = "Ну вот, теперь на меня смотрит вполне проснувшийся Михаил. А за плечом опять этот огонёк."
			else:
				text = "Это я. Только ещё немного сонный. Надо умыться."
	if not text.is_empty():
		dialogue_manager.show_dialogue("Михаил", text)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		pause_menu.visible = not pause_menu.visible
		prompt.hide_prompt()
		get_tree().paused = pause_menu.visible
		get_viewport().set_input_as_handled()


func say(speaker: String, words: String) -> void:
	dialogue_manager.show_dialogue(speaker, words, speaker == "Светик")
	await dialogue_manager.dialogue_closed


func play_mirror_scene() -> void:
	busy = true
	await say("Михаил", "Ух ты, я как всегда выгляжу круто!")
	$MirrorGlass.enchanted = true
	$Svetik.begin_scripted_scene(Vector2(1515, 330))
	await say("Светик", "Держи уши торчком!")
	await say("Михаил", "У меня рога?! Светик, сейчас же верни как было!")
	await say("Светик", "Ладно, а то ещё свитер порвёшь.")
	$MirrorGlass.enchanted = false
	await say("Михаил", "Фух, вроде всё на месте, я опять красавчик.")
	$Svetik.end_scripted_scene()
	GameState.set_flag("bathroom_mirror_completed")
	busy = false
	player.can_move = true


func inspect_basket() -> void:
	busy = true
	if GameState.get_flag("bathroom_sock_taken"):
		await say("Михаил", "Только грязное бельё. Носок я уже забрал.")
	else:
		await say("Михаил", "Фу, зачем я туда заглянул.")
		$UILayer/ContainerPanel.open_container("Корзина с грязным бельём", [{
			"id": "dirty_sock",
			"name": "Грязный носок",
			"texture": preload("res://art/paper/dirty_sock.tres")
		}])
		await $UILayer/ContainerPanel.closed
		if GameState.has_item("dirty_sock"):
			GameState.set_flag("bathroom_sock_taken")
			await say("Михаил", "Это войдёт в мои сокровища. Кто знает, когда это может пригодиться.")
	busy = false
	player.can_move = true

func _robe() -> void:
	if busy: return
	busy = true
	await say("Михаил","Мамин халат. Я раньше засовывал в этот карман обе ноги, пока она несла меня на спине.")
	if GameState.has_item("family_drawing"):
		await say("Михаил · про себя","Приложу рисунок… Ладошка как раз помещается на заплатке. А швы свежие. Кто-то пытался пришить карман повыше.")
		if not GameState.get_flag("pocket"):
			GameState.set_flag("pocket")
			GameState.journal_event("Миша сравнил ладонь на рисунке с карманом халата. За ночь его перешили под совсем маленького мальчика.")
	else:
		await say("Михаил · про себя","На кармане остался контур ладошки. Такой же папа обводил на моём рисунке.")
	busy = false
