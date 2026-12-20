
extends Control

signal option_selected(option_id: String)

@onready var title_label: Label = $CenterContainer/PanelContainer/VBoxContainer/TitleLabel
@onready var content_container: VBoxContainer = $CenterContainer/PanelContainer/VBoxContainer
@onready var options_container: VBoxContainer = $CenterContainer/PanelContainer/VBoxContainer/OptionsContainer

var can_cancel := false
var message_label: RichTextLabel


func _ready() -> void:
	var choice_theme := Theme.new()
	choice_theme.default_font = ThemeDB.get_default_theme().default_font
	choice_theme.set_stylebox("normal", "Button", _card_style(Color("29242e"), Color("735943")))
	choice_theme.set_stylebox("hover", "Button", _card_style(Color("44343a"), Color("edbd78")))
	choice_theme.set_stylebox("pressed", "Button", _card_style(Color("38271d"), Color("edbd78")))
	choice_theme.set_color("font_color", "Button", Color("fff0d6"))
	theme = choice_theme

	# Создаём универсальное поле пояснения
	message_label = RichTextLabel.new()
	message_label.bbcode_enabled = true
	message_label.fit_content = true
	message_label.scroll_active = false
	message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	message_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	message_label.add_theme_color_override("default_color", Color("fff0d6"))

	content_container.add_child(message_label)
	content_container.move_child(message_label, options_container.get_index())
	message_label.hide()

	hide()


func _card_style(fill: Color, edge: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_width_left = 3
	style.content_margin_left = 24
	style.content_margin_right = 24
	style.border_color = edge
	style.border_width_bottom = 1
	return style


func _option_texture(id: String) -> Texture2D:
	if ResourceLoader.exists("res://art/paper/" + id + ".tres"):
		return load("res://art/paper/" + id + ".tres")
	if id == "diary":
		return preload("res://art/items/bedroom/diary_closed.png")
	if ChapterItems.ITEMS.has(id):
		return ChapterItems.details(id).texture
	if InventoryManager.KNOWN_ITEMS.has(id):
		return load(InventoryManager.KNOWN_ITEMS[id].icon_path)
	return null


func open_choice(window_title: String, options: Array[Dictionary], message: String = "") -> void:
	title_label.text = window_title

	# Показываем пояснение, если оно передано
	if message.is_empty():
		message_label.clear()
		message_label.hide()
	else:
		message_label.parse_bbcode(message)
		message_label.show()

	can_cancel = options.any(func(option): return option.get("id") == "")

	# Удаляем кнопки от предыдущего использования
	for child in options_container.get_children():
		options_container.remove_child(child)
		child.queue_free()

	# Создаём кнопки для новых вариантов
	for option in options:
		var button := Button.new()
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.text = str(option.get("text", "Вариант"))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		var option_id: String = str(option.get("id", ""))

		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		if option_id.is_empty():
			button.theme_type_variation = &"SecondaryButton"
		else:
			button.add_theme_font_size_override("font_size", 28)
		button.custom_minimum_size.y = 56 if option_id.is_empty() else 84

		var texture := _option_texture(option_id)
		if texture:
			button.custom_minimum_size.y = 98
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT

			var icon := TextureRect.new()
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.texture = texture
			icon.position = Vector2(22, 10)
			icon.size = Vector2(98, 78)
			if texture is AtlasTexture and texture.atlas.resource_path.ends_with("props.png"):
				var cut := ShaderMaterial.new()
				cut.shader = preload("res://scripts/effects/cutout.gdshader")
				icon.material = cut
			button.add_child(icon)

			for state in ["normal", "hover", "pressed"]:
				var style := theme.get_stylebox(state, "Button").duplicate() as StyleBoxFlat
				style.content_margin_left = 138
				button.add_theme_stylebox_override(state, style)

		button.pressed.connect(_on_option_pressed.bind(option_id))
		options_container.add_child(button)

	show()


func _input(event: InputEvent) -> void:
	if visible and can_cancel and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_option_pressed("")


func _on_option_pressed(option_id: String) -> void:
	hide()
	option_selected.emit(option_id)
