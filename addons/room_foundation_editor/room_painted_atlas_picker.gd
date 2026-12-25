@tool
extends Control

const CELL_SIZE := 36

signal tile_selected(atlas_coords: Vector2i)

var atlas_source: TileSetAtlasSource
var selected_coords := Vector2i(-1, -1)


func set_atlas_source(value: TileSetAtlasSource) -> void:
	atlas_source = value
	selected_coords = Vector2i(-1, -1)
	if atlas_source == null:
		custom_minimum_size = Vector2.ZERO
	else:
		var grid_size := atlas_source.get_atlas_grid_size()
		custom_minimum_size = Vector2(
			grid_size.x * CELL_SIZE,
			grid_size.y * CELL_SIZE
		)
	queue_redraw()


func set_selected_coords(coords: Vector2i) -> void:
	selected_coords = coords
	queue_redraw()


func _draw() -> void:
	if atlas_source == null:
		return

	var grid_size := atlas_source.get_atlas_grid_size()
	var texture := atlas_source.get_texture()
	for y in range(grid_size.y):
		for x in range(grid_size.x):
			var coords := Vector2i(x, y)
			var tile_rect := Rect2(
				Vector2(x * CELL_SIZE, y * CELL_SIZE),
				Vector2(CELL_SIZE, CELL_SIZE)
			)
			draw_rect(tile_rect, Color(0.13, 0.14, 0.17), true)
			if atlas_source.has_tile(coords):
				var texture_region := atlas_source.get_tile_texture_region(coords)
				var tile_size := atlas_source.get_tile_size_in_atlas(coords)
				var destination := Rect2(
					tile_rect.position,
					Vector2(tile_size.x * CELL_SIZE, tile_size.y * CELL_SIZE)
				)
				if (
					texture != null
					and texture_region.size.x > 0
					and texture_region.size.y > 0
				):
					draw_texture_rect_region(texture, destination, texture_region)
				else:
					draw_rect(destination, Color(0.4, 0.43, 0.48), true)
			draw_rect(tile_rect, Color(0.28, 0.3, 0.34), false, 1.0)

	if selected_coords.x >= 0 and selected_coords.y >= 0:
		var selected_rect := Rect2(
			Vector2(
				selected_coords.x * CELL_SIZE,
				selected_coords.y * CELL_SIZE
			),
			Vector2(CELL_SIZE, CELL_SIZE)
		)
		draw_rect(selected_rect, Color(1.0, 0.82, 0.28), false, 3.0)


func _gui_input(event: InputEvent) -> void:
	if event is not InputEventMouseButton:
		return
	if event.button_index != MOUSE_BUTTON_LEFT or not event.pressed:
		return
	if atlas_source == null or event.position.x < 0 or event.position.y < 0:
		return

	var coords := Vector2i(
		floori(event.position.x / CELL_SIZE),
		floori(event.position.y / CELL_SIZE)
	)
	if (
		coords.x >= atlas_source.get_atlas_grid_size().x
		or coords.y >= atlas_source.get_atlas_grid_size().y
		or not atlas_source.has_tile(coords)
	):
		return
	selected_coords = coords
	queue_redraw()
	tile_selected.emit(coords)
