
class_name InteractionPrompt
extends Control

@onready var object_name_label: Label = $ObjectNameLabel
@onready var action_label: Label = $ActionLabel


func _ready() -> void:
	for label in [object_name_label,action_label]:
		var paper := StyleBoxFlat.new()
		paper.bg_color = Color("251e30eb")
		paper.content_margin_left = 13
		paper.content_margin_right = 13
		label.add_theme_stylebox_override("normal", paper)
		label.add_theme_constant_override("outline_size",0)
	action_label.add_theme_color_override("font_color", Color("afe0d6"))

func show_prompt(object_name: String, action_name: String) -> void:
	object_name_label.text = object_name
	action_label.text = "E — " + action_name
	show()


func hide_prompt() -> void:
	hide()


func position_above(screen_position: Vector2) -> void:
	size = get_combined_minimum_size()
	screen_position.y = minf(screen_position.y, 460.0)
	var viewport_rect := get_viewport_rect().grow(-12.0)
	var desired_position := screen_position - Vector2(size.x / 2.0, size.y + 12.0)
	position = desired_position.clamp(viewport_rect.position, viewport_rect.end - size)


func set_action_visible(is_visible: bool) -> void:
	action_label.visible = is_visible
