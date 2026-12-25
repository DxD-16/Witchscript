@tool
extends Control

const FoundationScript = preload("res://Scripts/Dungeon/room_foundation.gd")
const CELL_SIZE := 36

signal stroke_started
signal cell_painted(cell: Vector2i)
signal stroke_ended

var foundation: FoundationScript
var brush: StringName = FoundationScript.FLOOR
var _painting := false


func set_foundation(value: FoundationScript) -> void:
	foundation = value
	if foundation == null:
		custom_minimum_size = Vector2.ZERO
	else:
		custom_minimum_size = Vector2(
			foundation.width * CELL_SIZE,
			foundation.height * CELL_SIZE
		)
	queue_redraw()


func set_brush(value: StringName) -> void:
	brush = value


func _draw() -> void:
	if foundation == null:
		return

	for y in range(foundation.height):
		for x in range(foundation.width):
			var cell := Vector2i(x, y)
			var rect := Rect2(
				Vector2(x * CELL_SIZE, y * CELL_SIZE),
				Vector2(CELL_SIZE, CELL_SIZE)
			)
			var key := foundation.get_key(x, y)
			draw_rect(rect, _cell_color(key), true)
			draw_rect(rect, Color(0.2, 0.22, 0.26), false, 1.0)
			var label := _cell_label(key)
			if not label.is_empty():
				draw_string(
					ThemeDB.fallback_font,
					rect.position + Vector2(0, 22),
					label,
					HORIZONTAL_ALIGNMENT_CENTER,
					CELL_SIZE,
					14,
					Color.WHITE
				)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and not _painting:
			_painting = true
			stroke_started.emit()
			_emit_cell_at(event.position)
		elif not event.pressed and _painting:
			_end_stroke()
	elif event is InputEventMouseMotion and _painting:
		_emit_cell_at(event.position)


func _input(event: InputEvent) -> void:
	if (
		_painting
		and event is InputEventMouseButton
		and event.button_index == MOUSE_BUTTON_LEFT
		and not event.pressed
	):
		_end_stroke()


func _emit_cell_at(position: Vector2) -> void:
	if foundation == null or position.x < 0 or position.y < 0:
		return
	var cell := Vector2i(
		floori(position.x / CELL_SIZE),
		floori(position.y / CELL_SIZE)
	)
	if cell.x >= foundation.width or cell.y >= foundation.height:
		return
	cell_painted.emit(cell)


func _end_stroke() -> void:
	_painting = false
	stroke_ended.emit()


func _cell_color(key: StringName) -> Color:
	match key:
		FoundationScript.FLOOR:
			return Color(0.35, 0.39, 0.34)
		FoundationScript.WALL:
			return Color(0.28, 0.3, 0.35)
		FoundationScript.DECORATION:
			return Color(0.4, 0.34, 0.48)
		FoundationScript.DOOR_NORTH, FoundationScript.DOOR_EAST, FoundationScript.DOOR_SOUTH, FoundationScript.DOOR_WEST:
			return Color(0.55, 0.4, 0.2)
		FoundationScript.CHEST_MARKER:
			return Color(0.62, 0.48, 0.2)
		FoundationScript.EVENT_MARKER:
			return Color(0.24, 0.42, 0.56)
		FoundationScript.OBJECT:
			return Color(0.38, 0.35, 0.27)
		_:
			return Color(0.16, 0.17, 0.2)


func _cell_label(key: StringName) -> String:
	match key:
		FoundationScript.FLOOR:
			return "F"
		FoundationScript.WALL:
			return "W"
		FoundationScript.DECORATION:
			return "D"
		FoundationScript.DOOR_NORTH:
			return "N"
		FoundationScript.DOOR_EAST:
			return "E"
		FoundationScript.DOOR_SOUTH:
			return "S"
		FoundationScript.DOOR_WEST:
			return "W"
		FoundationScript.CHEST_MARKER:
			return "CH"
		FoundationScript.EVENT_MARKER:
			return "EV"
		FoundationScript.OBJECT:
			return "O"
		_:
			return ""
