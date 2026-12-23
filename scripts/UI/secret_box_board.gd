extends Control

signal solved

const LOST_DIGIT := 9
const INITIAL_ORDER := [6, 2, 8, 1, 9, 4, 3, 5, 7]
# Orientations are indexed by digit, independent of the cell it occupies.
const INITIAL_TURNS := [1, 0, 3, 2, 0, 1, 3, 0, 2]
# Socket layout in pixels of the original 1254 × 1254 lid.
const GRID_ORIGIN := Vector2(194, 134)
const CELL := Vector2(289, 221)
const TILE_SIZE := Vector2(264, 203)
const DRAG_DISTANCE := 7.0

var order: Array
var turns: Array

var pressed_cell := -1
var press_point := Vector2.ZERO
var pointer := Vector2.ZERO
var dragging := false
var press_time := 0

func _ready() -> void:
	var lid := get_parent() as TextureRect
	scale = lid.size / lid.texture.get_size()
	position = GRID_ORIGIN * scale
	size = CELL * 3
	var saved: Dictionary = GameState.flags.get("secret_box_board", {})
	order = saved.get("order", INITIAL_ORDER).duplicate()
	turns = saved.get("turns", INITIAL_TURNS).duplicate()
	if not unlocked():
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	else:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

func unlocked() -> bool:
	return GameState.get_flag("box_nine_found") and not GameState.get_flag("secret_box_open") and GameState.has_item("secret_box")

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
	# Keep all nine IDs in saves so a missing tile cannot shift a previous layout.
	if digit == LOST_DIGIT and not unlocked():
		draw_set_transform(center)
		var recess := Rect2(-TILE_SIZE / 2, TILE_SIZE)
		draw_rect(recess, Color("21151b"))
		draw_rect(recess.grow(-6), Color("62352a"), false, 5)
		draw_circle(Vector2.ZERO, 16, Color("100c11"))
		draw_line(Vector2(50,84),Vector2(103,64),Color("b45640"),5,true)
		return
	var rotation_steps := int(turns[digit - 1])
	draw_set_transform(center, rotation_steps * PI / 2)
	# Keep the outer frame inside the same socket after a quarter turn.
	var extent := TILE_SIZE if rotation_steps % 2 == 0 else Vector2(TILE_SIZE.y, TILE_SIZE.x)
	paint_face(self, digit, extent)

static func paint_face(surface: CanvasItem, digit: int, extent: Vector2) -> void:
	var r := Rect2(-extent / 2, extent)
	surface.draw_rect(r, Color("351e21"))
	surface.draw_rect(r.grow(-6), Color("743d30"))
	surface.draw_rect(r.grow(-14), Color("d19856"), false, 4)
	surface.draw_circle(Vector2(0, -extent.y/2+30), 7, Color("ffc779"))
	surface.draw_string(ThemeDB.fallback_font, Vector2(-extent.x/2, 45), str(digit), HORIZONTAL_ALIGNMENT_CENTER, extent.x, 122, Color("ffdd96"))

func _cell_at(point: Vector2) -> int:
	if not Rect2(Vector2.ZERO, size).has_point(point):
		return -1
	return floori(point.x / CELL.x) + 3 * floori(point.y / CELL.y)

func _gui_input(event: InputEvent) -> void:
	if not unlocked(): return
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
	if not unlocked() or pressed_cell < 0: return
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
	if is_solved():
		solved.emit()

func is_solved() -> bool:
	if not unlocked(): return false
	for i in range(9):
		if int(order[i]) != i + 1 or int(turns[i]) != 0:
			return false
	return true
