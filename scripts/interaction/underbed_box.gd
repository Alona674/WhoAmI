extends InteractableBase

@onready var sprite: Sprite2D = $Sprite2D
@onready var room = get_parent()

func _ready() -> void:
	_update_box()

func _update_box() -> void:
	if GameState.get_flag("underbed_box_retrieved"):
		interaction_action = "Открыть"
		sprite.modulate = Color.WHITE
		sprite.position = Vector2(0, 39)
		$Shadow.position = Vector2(-2, 69)
		sprite.scale = Vector2.ONE * 0.10
		$Shadow.scale = Vector2.ONE * 1.9

func interact() -> void:
	if GameState.get_flag("underbed_box_retrieved"):
		var contents := ChapterItems.remaining(["toy_robot", "jump_rope", "secret_box"])
		room.get_node("UILayer/ContainerPanel").open_container("Коробка под кроватью", contents)
		return
	if not GameState.get_flag("underbed_box_seen"):
		await room.say("Михаил", "О! А это что там? Кажется, моя коробка! Только вот достать её не получается, надо что-то придумать...")
		GameState.set_flag("underbed_box_seen")
	var options := ChapterChoice.owned({
		"ruler": "Линейка",
		"super_weapon": "Супероружие (вилка)",
		"bent_fork": "Погнутая вилка",
		"diary": "Дневник"
	})
	if options.is_empty():
		room.dialogue_manager.show_dialogue("Михаил", "Надо поискать что-нибудь подходящее.")
		return
	var id := await ChapterChoice.choose(self, "Чем достать коробку?", options)
	match id:
		"ruler":
			GameState.set_flag("underbed_box_retrieved")
			_update_box()
			await room.say("Михаил", "Так... Кажется, получится. Ещё немного... Есть!")
		"super_weapon":
			if not InventoryManager.remove_item("super_weapon"):
				return
			GameState.set_flag("collected_super_weapon")
			ChapterItems.take("bent_fork")
			await room.say("Михаил", "Ай! Кажется, я перестарался...")
			await room.say("Михаил", "Блин, я погнул вилку!")
		"bent_fork":
			await room.say("Михаил", "Вилка уже погнута. Ею коробку не достать.")
		"diary":
			await room.say("Михаил", "Нет, так только хуже. Дневник слишком толстый, да и испортить жалко.")
