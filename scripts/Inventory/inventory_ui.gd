
extends CanvasLayer

const PICKABLE_ITEM_SCENE: PackedScene = preload("res://scenes/Item/PickableItem.tscn")

@onready var items_grid: GridContainer = $PanelContainer/MainLayout/ItemsScroll/MarginContainer/ItemsGrid
@onready var description_label: Label = $PanelContainer/MainLayout/DescriptionMargin/DescriptionLabel
@onready var drop_button: Button = $PanelContainer/MainLayout/DropButton

@onready var inspect_button: Button = $PanelContainer/MainLayout/InspectButton

var selected_index: int = -1


func _ready() -> void:
	hide()

	# The editor instantiates this autoload before importing fonts on a fresh checkout.
	var theme := Theme.new()
	theme.default_font = ThemeDB.get_default_theme().default_font
	$PanelContainer.theme = theme

	get_tree().scene_changed.connect(_restore_chapter_drops)
	InventoryManager.inventory_updated.connect(refresh_ui)
	inspect_button.pressed.connect(_inspect_selected)
	drop_button.pressed.connect(_on_drop_button_pressed)

	drop_button.disabled = true
	refresh_ui()


func _input(event: InputEvent) -> void:
	if visible and not event.is_echo() and (
		event.is_action_pressed("inventory")
		or event.is_action_pressed("ui_cancel")
	):
		get_viewport().set_input_as_handled()
		toggle_inventory()


func _unhandled_input(event: InputEvent) -> void:
	if visible or get_tree().paused or event.is_echo():
		return

	if not event.is_action_pressed("inventory"):
		return

	var player = get_tree().get_first_node_in_group("player")
	if player == null or not player.can_move:
		return

	get_viewport().set_input_as_handled()
	toggle_inventory()


func toggle_inventory() -> void:
	if visible:
		hide()
		get_tree().paused = false
	else:
		refresh_ui()

		var player = get_tree().get_first_node_in_group("player")
		if player != null and is_instance_valid(player.interaction_prompt):
			player.interaction_prompt.hide()

		show()
		get_tree().paused = true


func refresh_ui() -> void:
	for child in items_grid.get_children():
		child.queue_free()
	
	items_grid.add_theme_constant_override("h_separation", 14)
	items_grid.add_theme_constant_override("v_separation", 14)

	description_label.text = "Выберите предмет, чтобы прочитать описание."
	drop_button.disabled = true
	selected_index = -1
	inspect_button.hide()

	var current_items = InventoryManager.items

	for i in range(current_items.size()):
		var item: Dictionary = current_items[i]
		_create_item_card(item, i)


func _create_item_card(item: Dictionary, index: int) -> void:
	var card := Button.new()
	card.custom_minimum_size = Vector2(150, 190)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_FILL
	card.focus_mode = Control.FOCUS_NONE

	var layout := VBoxContainer.new()
	layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout.add_theme_constant_override("separation", 5)
	card.add_child(layout)

	var icon := TextureRect.new()
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.custom_minimum_size = Vector2(130, 125)
	icon.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED

	var icon_path: String = str(item.get("icon_path", ""))

	if ResourceLoader.exists("res://art/paper/" + str(item.id) + ".tres") or (not icon_path.is_empty() and ResourceLoader.exists(icon_path)):
		icon.texture = ChapterItems.icon_texture(item.id, icon_path)
		icon.material = ChapterItems.mat_for(icon.texture)
	layout.add_child(icon)

	var item_label := Label.new()
	item_label.theme_type_variation = &"Caption"
	item_label.text = str(item.get("name", "Предмет"))
	item_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	item_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	layout.add_child(item_label)

	card.pressed.connect(_on_item_card_pressed.bind(index))
	card.gui_input.connect(_on_item_card_gui_input.bind(index))

	items_grid.add_child(card)


func _on_item_card_pressed(index: int) -> void:
	selected_index = index

	var current_items = InventoryManager.items

	if index >= 0 and index < current_items.size():
		description_label.text = current_items[index]["description"]
		drop_button.disabled = false
		var usable: bool = current_items[index].id in ["jump_rope", "dirty_sock", "toy_robot","evil_blaster","pencil","teddy"]
		if current_items[index].id == "evil_blaster":
			description_label.text = "Светик зарядил бластер. Выстрелами можно сбить оба замка." if GameState.get_flag("live_blaster") else ("Направь луч в три мишени." if GameState.get_flag("escape_plan") else "Игрушка из шкафа. Интересно, можно ли её зарядить?")
		inspect_button.visible = usable or current_items[index].id in ["secret_box", "photo_album"]
		inspect_button.text = "Использовать" if usable else "Осмотреть"
		if usable and current_items[index].id != "evil_blaster":
			description_label.text += " Играть можно в любой комнате."


func _inspect_selected() -> void:
	if selected_index < 0:
		return
	var game: String = InventoryManager.items[selected_index].id
	if game in ["teddy","pencil"]:
		toggle_inventory()
		await GameState.minigame(game)
		return
	if game == "evil_blaster":
		if not GameState.get_flag("escape_plan"):
			description_label.text = "Щёлк! Пока стрелять нечем."
			return
		if not GameState.svetik_has_appeared:
			description_label.text = "Внутри пусто. А если поймать туда огонёк из шкафа?"
			return
		toggle_inventory()
		get_tree().current_scene.add_child(load("res://scripts/UI/ricochet.gd").new())
		return
	if game in ["jump_rope", "dirty_sock", "toy_robot"]:
		toggle_inventory()
		SvetikWorld.play(game)
		return
	var view: ChapterView
	match InventoryManager.items[selected_index].id:
		"secret_box":
			if GameState.get_flag("secret_box_open"):
				return
			view = load("res://scripts/UI/secret_box_view.gd").new()
		"photo_album":
			view = load("res://scripts/UI/photo_album.gd").new()
		_:
			return
	$PanelContainer.hide()
	view.closed.connect($PanelContainer.show, CONNECT_ONE_SHOT)
	add_child(view)


func _on_item_card_gui_input(event: InputEvent, index: int) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.double_click:
			selected_index = index
			_on_drop_button_pressed()


func _on_drop_button_pressed() -> void:
	if selected_index>=0 and InventoryManager.items[selected_index].id=="evil_blaster" and GameState.get_flag("escape_plan"):
		description_label.text = "Без него не выбраться. Оставлю при себе."
		return
	if selected_index < 0:
		return

	var current_room := get_tree().current_scene
	var player := get_tree().get_first_node_in_group("player") as CharacterBody2D

	if current_room == null or player == null:
		return

	var item_to_drop: Dictionary = InventoryManager.remove_item_at(selected_index)

	if item_to_drop.is_empty():
		return

	var drop_direction := 1.0

	if player.global_position.x + 90.0 > float(player.get("right_limit")):
		drop_direction = -1.0

	var drop_x := clampf(
		player.global_position.x + 90.0 * drop_direction,
		float(player.get("left_limit")) + 30.0,
		float(player.get("right_limit")) - 30.0
	)

	var drop_position := Vector2(drop_x, player.global_position.y - 50.0)
	var id: String = item_to_drop.id
	if ChapterItems.ITEMS.has(id) or InventoryManager.KNOWN_ITEMS.has(id):
		var drops: Dictionary = GameState.flags.get("chapter_item_drops", {})
		drops[id] = {"room": current_room.scene_file_path, "x": drop_position.x, "y": drop_position.y}
		GameState.flags["chapter_item_drops"] = drops
	_spawn_dropped_item(current_room, item_to_drop, drop_position, true)
	refresh_ui()


func _restore_chapter_drops() -> void:
	var room := get_tree().current_scene
	var drops: Dictionary = GameState.flags.get("chapter_item_drops", {})
	for id in drops:
		var drop: Dictionary = drops[id]
		if drop.room != room.scene_file_path or InventoryManager.has_item(id):
			continue
		var item: Dictionary
		if ChapterItems.ITEMS.has(id):
			item = ChapterItems.details(id)
		elif InventoryManager.KNOWN_ITEMS.has(id):
			item = InventoryManager.KNOWN_ITEMS[id].duplicate()
			item["id"] = id
		else:
			continue
		_spawn_dropped_item(room, item, Vector2(drop.x, drop.y))


func _spawn_dropped_item(current_room: Node, item_to_drop: Dictionary, drop_position: Vector2, falling := false) -> void:
	var drop_node := PICKABLE_ITEM_SCENE.instantiate() as Area2D
	drop_node.set("dropped", true)

	drop_node.set("item_id", item_to_drop.get("id", ""))
	drop_node.set("interaction_name", item_to_drop.name)
	drop_node.set("item_name", item_to_drop.get("name", "Предмет"))
	drop_node.set("item_description", item_to_drop.get("description", ""))
	drop_node.set("icon_path", item_to_drop.get("icon_path", ""))

	var sprite := drop_node.get_node("Sprite2D") as Sprite2D
	var icon_path: String = str(item_to_drop.get("icon_path", ""))

	if ResourceLoader.exists("res://art/paper/" + str(item_to_drop.id) + ".tres") or (not icon_path.is_empty() and ResourceLoader.exists(icon_path)):
		sprite.texture = ChapterItems.icon_texture(item_to_drop.id, icon_path)
		var cutout := preload("res://scripts/core/paper_stage.gd").apply_cutout(sprite)
		# World sizes are independent of inventory card dimensions and source resolution.
		match item_to_drop.id:
			"ruler":
				if not cutout:
					sprite.material = ChapterItems.RULER_MATERIAL
				sprite.scale = Vector2.ONE * (108.0 / sprite.texture.get_width())
			"pencil":
				sprite.scale = Vector2.ONE * (84.0 / sprite.texture.get_width())
			"medallion":
				sprite.scale = Vector2.ONE * (80.0 / sprite.texture.get_height())
			_:
				sprite.scale = Vector2.ONE * (76.0 / maxf(sprite.texture.get_width(), sprite.texture.get_height()))
		# Saved drop positions are 50 pixels above the floor.
		var img := sprite.texture.get_image()
		if img and not img.is_empty():
			var bottom := img.get_used_rect().end.y
			if cutout:
				if img.is_compressed():
					img.decompress()
				for y in range(bottom - 1, -1, -1):
					var solid := 0
					for x in range(img.get_width()):
						var pixel := img.get_pixel(x, y)
						if pixel.a > 0.5 and pixel.r - pixel.b > 0.04:
							solid += 1
					if solid >= 4:
						bottom = y + 1
						break
			sprite.position.y = 50.0 - (bottom - img.get_height() * 0.5) * sprite.scale.y
			drop_node.get_node("CollisionShape2D").position = sprite.position

	current_room.add_child(drop_node)
	drop_node.global_position = drop_position
	var actor := current_room.get_node_or_null("Player") as CharacterBody2D
	if actor:
		drop_node.global_position.y = float(actor.get("floor_y")) - 50.0
	if falling:
		var floor_position := sprite.position.y
		var fall := sprite.create_tween().set_trans(Tween.TRANS_QUAD)
		fall.tween_property(sprite, "position:y", floor_position, 0.34).from(floor_position - 143).set_ease(Tween.EASE_IN)
		for height in [16.0, 3.0]:
			var duration := sqrt(2.0 * height / 2470.0)
			fall.tween_property(sprite, "position:y", floor_position - height, duration).set_ease(Tween.EASE_OUT)
			fall.tween_property(sprite, "position:y", floor_position, duration).set_ease(Tween.EASE_IN)
