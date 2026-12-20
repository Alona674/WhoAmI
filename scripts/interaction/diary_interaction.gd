
extends InteractableBase

@onready var diary = get_tree().current_scene.get_node("UILayer/Diary")


func _ready() -> void:
	interaction_name = "Дневник"
	interaction_action = "Открыть"

	# Если дневник уже забрали, убираем его с кровати.
	if GameState.get_flag("bedroom_diary_taken"):
		get_parent().queue_free()



func interact() -> void:
	if GameState.get_flag("bedroom_diary_taken"):
		return

	diary.open_diary()

	if not diary.visible:
		return

	# Запоминаем, что дневник уже забрали.
	GameState.set_flag("bedroom_diary_taken")
	get_parent().hide()

	# Сначала ждём закрытия дневника.
	await diary.diary_closed

	# Получаем сцену спальни.
	var bedroom = get_tree().current_scene

	# Михаил произносит реплику.
	if bedroom != null and bedroom.has_method("say"):
		await bedroom.say(
			"Михаил",
			"Теперь дневник будет со мной. Если захочу что-нибудь вспомнить, смогу заглянуть в него, нажав W."
		)

	# Только после реплики убираем дневник с кровати.
	get_parent().queue_free()
