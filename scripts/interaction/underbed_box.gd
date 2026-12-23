extends InteractableBase

@onready var sprite: Sprite2D = $Sprite2D
@onready var room = get_parent()

func _ready() -> void:
	preload("res://scripts/core/paper_stage.gd").apply_cutout(sprite)
	if GameState.get_flag("underbed_box_retrieved"):
		_update_box()
	else:
		_place_box(0.0)

func _update_box(animate := false) -> void:
	interaction_action = "Открыть"
	if animate:
		var pull := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		pull.tween_method(_place_box, 0.0, 1.0, 0.46)
	else:
		_place_box(1.0)

func _place_box(progress: float) -> void:
	sprite.position = Vector2(-54, 65) * progress
	sprite.scale = Vector2(0.355, 0.27).lerp(Vector2.ONE * 0.42, progress)
	sprite.self_modulate = Color("ac9f97").lerp(Color.WHITE, progress)
	$CollisionShape2D.position = sprite.position
	# Atlas lower edge is 78 texels below the centre, excluding transparency.
	$Shadow.position = sprite.position + Vector2(-4, 78 * sprite.scale.y)
	$Shadow.scale = Vector2(1.35, 0.65).lerp(Vector2(1.62, 0.85), progress)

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
	if GameState.get_flag("burned_ruler"):
		options.append({"id":"hook","text":"Зацепить ручку ремнём от ранца"})
	if options.is_empty():
		room.dialogue_manager.show_dialogue("Михаил", "Надо поискать что-нибудь подходящее.")
		return
	var id := await ChapterChoice.choose(self, "Чем достать коробку?", options)
	match id:
		"ruler", "hook":
			GameState.set_flag("underbed_box_retrieved")
			_update_box(true)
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
