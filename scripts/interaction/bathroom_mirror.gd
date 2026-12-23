extends Polygon2D

@export var player_path: NodePath = NodePath("../Player/Sprite2D")
@onready var player_sprite: Sprite2D = get_node(player_path)
@onready var reflection: Sprite2D = $Reflection


var enchanted := false
var spell := 0.0
var ticks := 0.0

func _ready() -> void:
	for direction in [-1, 1]:
		var horn := Polygon2D.new()
		horn.name = "Horn" + str(direction)
		horn.polygon = PackedVector2Array([Vector2(12,-94), Vector2(28,-113), Vector2(31,-135), Vector2(40,-110), Vector2(34,-91), Vector2(23,-81)])
		horn.color = Color("cb8647")
		horn.scale.x = direction
		add_child(horn)

func _process(delta: float) -> void:
	_pose()
	ticks += delta
	spell = move_toward(spell, float(enchanted), delta * 2.8)
	reflection.modulate = Color("c4d2d7cc").lerp(Color("ffb29adb"), spell)
	if spell > 0:
		reflection.texture = player_sprite.get_parent().front_texture
		reflection.global_position.x = lerpf(player_sprite.global_position.x, 1397, spell * 0.93)
		reflection.rotation = sin(ticks * 3) * spell * 0.065
	else:
		reflection.rotation = 0
	for direction in [-1, 1]:
		var horn := get_node("Horn" + str(direction)) as Polygon2D
		horn.visible = spell > 0
		horn.global_transform = Transform2D(reflection.rotation, Vector2(direction * 0.78, 0.78), 0.0,
			reflection.global_position + Vector2(0, -32 + 28 * (1 - spell)))
		horn.modulate.a = spell * 0.89

func _pose() -> void:
	# A live 2D reflection, clipped to the glass inside the painted frame.
	# The background is a flat illustration, so only the character is dynamic.
	var player = player_sprite.get_parent()
	if player.walk_sprite.visible:
		var walk: AnimatedSprite2D = player.walk_sprite
		reflection.texture = walk.sprite_frames.get_frame_texture(walk.animation, walk.frame)
		reflection.flip_h = walk.flip_h
		reflection.global_scale = walk.global_scale * 0.85
		reflection.global_position = Vector2(walk.global_position.x, 294.0)
		return
	reflection.flip_h = not player_sprite.flip_h
	if player_sprite.texture == player.back_texture:
		reflection.texture = player.front_texture
	elif player_sprite.texture == player.front_texture:
		reflection.texture = player.back_texture
	else:
		reflection.texture = player_sprite.texture
		# A mirror on the back wall preserves the direction along that wall.
		reflection.flip_h = player_sprite.flip_h
	reflection.global_scale = player_sprite.global_scale * 0.85
	reflection.global_position = Vector2(player_sprite.global_position.x, 294.0)
