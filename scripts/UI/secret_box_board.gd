extends Control

signal solved

const INITIAL_ORDER := [6, 2, 8, 1, 9, 4, 3, 5, 7]
# Orientations are indexed by digit, independent of the cell it occupies.
const INITIAL_TURNS := [1, 0, 3, 2, 0, 1, 3, 0, 2]
const CELL := 144
const DRAG_DISTANCE := 7.0

var order: Array
var turns: Array
var textures: Array[Texture2D] = []
var pressed_cell := -1
var press_point := Vector2.ZERO
var pointer := Vector2.ZERO
var dragging := false
var press_time := 0

func _ready() -> void:
	size = Vector2.ONE * CELL * 3
	var saved: Dictionary = GameState.flags.get("secret_box_board", {})
	order = saved.get("order", INITIAL_ORDER).duplicate()
	turns = saved.get("turns", INITIAL_TURNS).duplicate()
	for digit in range(1, 10):
		textures.append(load("res://art/items/bedroom/box_tiles/tile_%02d.png" % digit))
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

func _draw() -> void:
	for cell in range(9):
		if not dragging or cell != pressed_cell:
			_draw_tile(cell, _center(cell))
	if dragging:
		_draw_tile(pressed_cell, _center(pressed_cell) + pointer - press_point)
	draw_set_transform(Vector2.ZERO)

func _center(cell: int) -> Vector2:
	return (Vector2(cell % 3, floori(cell / 3.0)) + Vector2.ONE * 0.5) * CELL

func _draw_tile(cell: int, center: Vector2) -> void:
	var digit := int(order[cell])
	draw_set_transform(center, int(turns[digit - 1]) * PI / 2)
	var extent := Vector2.ONE * (CELL - 4)
	draw_texture_rect(textures[digit - 1], Rect2(-extent / 2, extent), false)

func _cell_at(point: Vector2) -> int:
	if not Rect2(Vector2.ZERO, size).has_point(point):
		return -1
	return floori(point.x / CELL) + 3 * floori(point.y / CELL)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and pressed_cell >= 0:
		pointer = event.position
		dragging = dragging or pointer.distance_to(press_point) >= DRAG_DISTANCE
		queue_redraw()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			pressed_cell = _cell_at(event.position)
			press_point = event.position
			pointer = press_point
			press_time = Time.get_ticks_msec()
			dragging = false
		elif pressed_cell >= 0:
			_release(event.position)
		accept_event()

func _release(point: Vector2) -> void:
	var target := _cell_at(point)
	var source := pressed_cell
	pressed_cell = -1
	var moved := dragging or point.distance_to(press_point) >= DRAG_DISTANCE
	dragging = false
	if moved and target >= 0 and target != source:
		var digit := int(order[source])
		order[source] = order[target]
		order[target] = digit
	elif not moved and target == source and Time.get_ticks_msec() - press_time < 450:
		var index := int(order[source]) - 1
		turns[index] = (int(turns[index]) + 1) % 4
	GameState.flags["secret_box_board"] = {"order": order.duplicate(), "turns": turns.duplicate()}
	queue_redraw()
	for i in range(9):
		if int(order[i]) != i + 1 or int(turns[i]) != 0:
			return
	solved.emit()
