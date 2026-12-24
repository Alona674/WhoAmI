extends InteractableBase

var action: Callable

func mount(room: Node, title: String, where: Vector2, handler: Callable) -> void:
	name = title
	interaction_name = title
	interaction_action = "Осмотреть"
	position = where
	action = handler
	monitoring = false
	collision_mask = 0
	var hit := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(102,184)
	hit.shape = shape
	add_child(hit)
	var anchor := Marker2D.new()
	anchor.name = "InteractionPromptAnchor"
	anchor.position.y = -157
	add_child(anchor)
	room.add_child(self)

func interact() -> void:
	action.call()
