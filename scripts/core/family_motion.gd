extends Sprite2D

var pose := ShaderMaterial.new()
var previous_x := 0.0
var step := 0.0

@onready var dialogue = get_parent().get_node("DialogueManager") if name == "PapaArt" else get_parent().get_parent().get_node("DialogueManager")

func _ready() -> void:
	texture = preload("res://art/paper/father.tres") if name == "PapaArt" else preload("res://art/paper/mother.tres")
	scale = Vector2.ONE * (0.65 if name == "PapaArt" else 0.71)
	if name == "PapaArt":
		position = Vector2(973, 474)
	else:
		position.y = -174
		pose.shader = preload("res://scripts/effects/family.gdshader")
		material = pose
	previous_x = global_position.x

func _process(delta: float) -> void:
	var actor := "Папа" if name == "PapaArt" else "Мама"
	var speaking: bool = dialogue.is_open and dialogue.speaker_label.text == actor
	if name == "PapaArt":
		texture = preload("res://art/paper/listening.tres") if speaking else preload("res://art/paper/father.tres")
		return
	step = move_toward(step, 1.0 if absf(global_position.x - previous_x) > 0.05 else 0.0, delta * 7.0)
	previous_x = global_position.x
	pose.set_shader_parameter("stride", step)
