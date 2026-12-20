extends Polygon2D

@export var player_path: NodePath = NodePath("../Player/Sprite2D")
@onready var player_sprite: Sprite2D = get_node(player_path)
@onready var reflection: Sprite2D = $Reflection


func _process(_delta: float) -> void:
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
