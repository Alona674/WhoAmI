
extends Area2D

@export var interaction_name: String = "дверь"
@export var interaction_action: String = "Открыть"
@export_group("Переход между комнатами")
@export_file("*.tscn") var target_scene: String = ""
@export var target_spawn_point: String = ""

@export_group("Диалог")
@export var dialogue_manager_path: NodePath = NodePath("../DialogueManager")
@export var dialogue_speaker: String = "Михаил"
@export_multiline var dialogue_text: String = ""

var player_nearby: bool = false
var interaction_in_progress: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node2D) -> void:
	if body.name == "Player":
		player_nearby = true


func _on_body_exited(body: Node2D) -> void:
	if body.name == "Player":
		player_nearby = false


func _unhandled_input(event: InputEvent) -> void:
	var player = get_tree().get_first_node_in_group("player")
	if player != null and player.unified_interactions:
		return
	if not player_nearby:
		return

	if interaction_in_progress:
		return

	if event.is_action_pressed("interact") and not event.is_echo():
		interact_with_door()


func interact() -> void:
	interact_with_door()


func interact_with_door() -> void:
	if interaction_in_progress:
		return
	var player = get_tree().get_first_node_in_group("player")
	if player != null and not player.can_move:
		return
	if name == "CorridorDoor" and get_parent().name == "Bedroom" and not GameState.bedroom_intro_completed:
		get_parent().get_node("DialogueManager").show_dialogue("Михаил", "Из шкафа пробивается свет. Сначала загляну туда.")
		return
	# Если указана сцена, переходим в неё.
	if target_scene != "":
		interaction_in_progress = true
		if name == "Door" and get_parent().name == "corridor" and GameState.get_flag("parents_exposed") and not GameState.get_flag("latch_open"):
			if not GameState.ready_to_run():
				interaction_in_progress = false
				GameState.plan_escape()
				get_parent().get_node("DialogueManager").show_dialogue("Михаил","Замок заклинило. Нужен заряженный бластер. Игрушка в шкафу или у меня в рюкзаке.")
				return
			await GameState.shot(get_parent(),Vector2(181,330))
			GameState.set_flag("latch_cut")
			await get_parent().release_latch(true)
		var previous_spawn_point: String = GameState.next_spawn_point
		GameState.next_spawn_point = target_spawn_point
		var error := get_tree().change_scene_to_file(target_scene)
		if error != OK:
			GameState.next_spawn_point = previous_spawn_point
			interaction_in_progress = false
			push_warning("Не удалось открыть сцену: " + target_scene)
		return

	# Если сцены нет, пробуем показать диалог.
	if dialogue_text.strip_edges() == "":
		return

	var dialogue_manager = get_node_or_null(dialogue_manager_path)

	if dialogue_manager == null:
		push_warning("У двери не найден DialogueManager: " + str(dialogue_manager_path))
		return

	if not dialogue_manager.has_method("show_dialogue"):
		push_warning("У DialogueManager отсутствует метод show_dialogue().")
		return

	interaction_in_progress = true
	dialogue_manager.show_dialogue(dialogue_speaker, dialogue_text)

	if dialogue_manager.has_signal("dialogue_closed"):
		await dialogue_manager.dialogue_closed

	interaction_in_progress = false
