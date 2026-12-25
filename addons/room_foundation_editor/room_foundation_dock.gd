@tool
extends VBoxContainer

const FoundationScript = preload("res://Scripts/Dungeon/room_foundation.gd")
const GridScript = preload("res://addons/room_foundation_editor/room_foundation_grid.gd")
const ROOM_TYPES: Array[Dictionary] = [
	{"id": FoundationScript.RoomType.START, "label": "Start"},
	{"id": FoundationScript.RoomType.CHEST, "label": "Сундук"},
	{"id": FoundationScript.RoomType.CAMP, "label": "Лагерь"},
	{"id": FoundationScript.RoomType.WORKSHOP, "label": "Мастерская"},
	{"id": FoundationScript.RoomType.MERCHANT, "label": "Торговец"},
	{"id": FoundationScript.RoomType.EVENT, "label": "Событие"},
	{"id": FoundationScript.RoomType.ROOM, "label": "Комната"},
]
const BRUSHES: Array[Dictionary] = [
	{"key": FoundationScript.FLOOR, "label": "Пол"},
	{"key": FoundationScript.WALL, "label": "Стена"},
	{"key": FoundationScript.DECORATION, "label": "Декор"},
	{"key": FoundationScript.DOOR_NORTH, "label": "Дверь С"},
	{"key": FoundationScript.DOOR_EAST, "label": "Дверь В"},
	{"key": FoundationScript.DOOR_SOUTH, "label": "Дверь Ю"},
	{"key": FoundationScript.DOOR_WEST, "label": "Дверь З"},
	{"key": FoundationScript.CHEST_MARKER, "label": "Сундук-маркер"},
	{"key": FoundationScript.EVENT_MARKER, "label": "Событие-маркер"},
	{"key": &"", "label": "Ластик"},
]

var undo_redo: EditorUndoRedoManager

var _foundation: FoundationScript
var _current_path := ""
var _dirty := false
var _selected_brush: StringName = FoundationScript.FLOOR
var _stroke_before: Dictionary = {}
var _stroke_after: Dictionary = {}
var _pending_action: Callable

var _id_edit: LineEdit
var _room_type_option: OptionButton
var _width_spin: SpinBox
var _height_spin: SpinBox
var _palette: GridContainer
var _grid: Control
var _resource_label: Label
var _status_label: Label
var _validation_label: Label
var _file_dialog: FileDialog
var _confirmation_dialog: ConfirmationDialog


func _ready() -> void:
	custom_minimum_size = Vector2(360, 0)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_build_ui()
	_create_new_foundation()


func _build_ui() -> void:
	var title := Label.new()
	title.text = "RoomFoundation"
	title.add_theme_font_size_override("font_size", 18)
	add_child(title)

	var file_buttons := HBoxContainer.new()
	add_child(file_buttons)
	_add_button(file_buttons, "Новая", _on_new_pressed)
	_add_button(file_buttons, "Открыть", _on_open_pressed)
	_add_button(file_buttons, "Сохранить", _on_save_pressed)
	_add_button(file_buttons, "Сохранить как", _on_save_as_pressed)

	var history_buttons := HBoxContainer.new()
	add_child(history_buttons)
	_add_button(history_buttons, "Отменить", _on_undo_pressed)
	_add_button(history_buttons, "Повторить", _on_redo_pressed)

	_resource_label = Label.new()
	_resource_label.text = "Новый ресурс"
	_resource_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(_resource_label)

	var properties := GridContainer.new()
	properties.columns = 2
	add_child(properties)
	_add_property_label(properties, "ID")
	_id_edit = LineEdit.new()
	_id_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_id_edit.text_submitted.connect(_on_id_submitted)
	_id_edit.focus_exited.connect(_on_id_focus_exited)
	properties.add_child(_id_edit)

	_add_property_label(properties, "Тип комнаты")
	_room_type_option = OptionButton.new()
	for room_type in ROOM_TYPES:
		_room_type_option.add_item(room_type["label"], room_type["id"])
	_room_type_option.item_selected.connect(_on_room_type_selected)
	properties.add_child(_room_type_option)

	_add_property_label(properties, "Ширина")
	_width_spin = _make_size_spin()
	_width_spin.value_changed.connect(_on_width_changed)
	properties.add_child(_width_spin)

	_add_property_label(properties, "Высота")
	_height_spin = _make_size_spin()
	_height_spin.value_changed.connect(_on_height_changed)
	properties.add_child(_height_spin)

	var palette_title := Label.new()
	palette_title.text = "Палитра клеток"
	add_child(palette_title)

	_palette = GridContainer.new()
	_palette.columns = 3
	add_child(_palette)
	for brush in BRUSHES:
		var button := Button.new()
		button.text = brush["label"]
		button.toggle_mode = true
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_select_brush.bind(brush["key"]))
		_palette.add_child(button)

	var grid_actions := HBoxContainer.new()
	add_child(grid_actions)
	_add_button(grid_actions, "Базовая рамка", _on_basic_room_pressed)
	_add_button(grid_actions, "Проверить", _refresh_validation)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	add_child(scroll)
	_grid = GridScript.new()
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_grid.cell_painted.connect(_on_cell_painted)
	_grid.stroke_started.connect(_on_stroke_started)
	_grid.stroke_ended.connect(_on_stroke_ended)
	scroll.add_child(_grid)

	_status_label = Label.new()
	_status_label.text = "Изменений нет"
	add_child(_status_label)
	_validation_label = Label.new()
	_validation_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_validation_label)

	_file_dialog = FileDialog.new()
	_file_dialog.access = FileDialog.ACCESS_RESOURCES
	_file_dialog.add_filter("*.tres", "RoomFoundation resources")
	_file_dialog.file_selected.connect(_on_file_selected)
	add_child(_file_dialog)

	_confirmation_dialog = ConfirmationDialog.new()
	_confirmation_dialog.confirmed.connect(_on_confirmation_accepted)
	_confirmation_dialog.canceled.connect(_on_confirmation_canceled)
	add_child(_confirmation_dialog)


func _add_button(parent: Container, text: String, callback: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.pressed.connect(callback)
	parent.add_child(button)


func _add_property_label(parent: GridContainer, text: String) -> void:
	var label := Label.new()
	label.text = text
	parent.add_child(label)


func _make_size_spin() -> SpinBox:
	var spin := SpinBox.new()
	spin.min_value = 3
	spin.max_value = 31
	spin.step = 1
	spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return spin


func _create_new_foundation() -> void:
	_foundation = FoundationScript.new()
	_foundation.foundation_id = &"new_foundation"
	_foundation.resize_grid(9, 9)
	_current_path = ""
	_dirty = false
	_sync_ui()


func _sync_ui() -> void:
	if _foundation == null:
		return
	_id_edit.text = String(_foundation.foundation_id)
	_width_spin.set_value_no_signal(_foundation.width)
	_height_spin.set_value_no_signal(_foundation.height)
	for index in range(_room_type_option.item_count):
		if _room_type_option.get_item_id(index) == _foundation.room_type:
			_room_type_option.select(index)
			break
	_grid.set_foundation(_foundation)
	_grid.set_brush(_selected_brush)
	_resource_label.text = _current_path if not _current_path.is_empty() else "Новый ресурс"
	_refresh_status()
	_refresh_validation()
	_refresh_palette()


func _refresh_status() -> void:
	_status_label.text = "Есть несохранённые изменения" if _dirty else "Изменений нет"
	_status_label.remove_theme_color_override("font_color")


func _refresh_validation() -> void:
	var error := _foundation.get_validation_error()
	if not error.is_empty():
		_validation_label.text = "Ошибка: " + error
		_validation_label.add_theme_color_override(
			"font_color",
			Color(1.0, 0.42, 0.38)
		)
		return

	var doors := {
		FoundationScript.DOOR_NORTH: 0,
		FoundationScript.DOOR_EAST: 0,
		FoundationScript.DOOR_SOUTH: 0,
		FoundationScript.DOOR_WEST: 0,
	}
	for y in range(_foundation.height):
		for x in range(_foundation.width):
			var key := _foundation.get_key(x, y)
			if doors.has(key):
				doors[key] += 1
	_validation_label.text = "Проверка пройдена. Двери: С %d · В %d · Ю %d · З %d" % [
		doors[FoundationScript.DOOR_NORTH],
		doors[FoundationScript.DOOR_EAST],
		doors[FoundationScript.DOOR_SOUTH],
		doors[FoundationScript.DOOR_WEST],
	]
	_validation_label.remove_theme_color_override("font_color")


func _refresh_palette() -> void:
	for index in range(_palette.get_child_count()):
		var button := _palette.get_child(index) as Button
		button.button_pressed = BRUSHES[index]["key"] == _selected_brush
	_grid.set_brush(_selected_brush)


func _select_brush(key: StringName) -> void:
	_selected_brush = key
	_refresh_palette()


func _on_stroke_started() -> void:
	_stroke_before.clear()
	_stroke_after.clear()


func _on_cell_painted(cell: Vector2i) -> void:
	if _foundation == null:
		return
	if not _stroke_before.has(cell):
		_stroke_before[cell] = _foundation.get_key(cell.x, cell.y)
	_stroke_after[cell] = _selected_brush
	_foundation.set_key(cell.x, cell.y, _selected_brush)
	_dirty = true
	_grid.queue_redraw()
	_refresh_status()


func _on_stroke_ended() -> void:
	if _foundation == null or undo_redo == null:
		_stroke_before.clear()
		_stroke_after.clear()
		return

	var cells: Array[Vector2i] = []
	for cell in _stroke_after:
		if _stroke_before[cell] != _stroke_after[cell]:
			cells.append(cell)
	if not cells.is_empty():
		undo_redo.create_action("Paint Room Foundation")
		for cell in cells:
			undo_redo.add_do_method(
				self,
				"_set_resource_cell",
				_foundation,
				cell,
				_stroke_after[cell]
			)
			undo_redo.add_undo_method(
				self,
				"_set_resource_cell",
				_foundation,
				cell,
				_stroke_before[cell]
			)
		undo_redo.commit_action()
	_refresh_validation()
	_stroke_before.clear()
	_stroke_after.clear()


func _set_resource_cell(
	target: FoundationScript,
	cell: Vector2i,
	key: StringName
) -> void:
	target.set_key(cell.x, cell.y, key)
	if target == _foundation:
		_dirty = true
		_grid.queue_redraw()
		_refresh_status()
		_refresh_validation()


func _record_property_change(
	property_name: StringName,
	new_value: Variant,
	action_name: String
) -> void:
	var old_value: Variant = _foundation.get(property_name)
	if old_value == new_value:
		return
	undo_redo.create_action(action_name)
	undo_redo.add_do_property(_foundation, property_name, new_value)
	undo_redo.add_undo_property(_foundation, property_name, old_value)
	undo_redo.commit_action()
	_dirty = true
	_refresh_status()
	_refresh_validation()


func _on_id_submitted(_text: String) -> void:
	_commit_id()


func _on_id_focus_exited() -> void:
	_commit_id()


func _commit_id() -> void:
	if _foundation == null:
		return
	var new_id := StringName(_id_edit.text.strip_edges())
	_record_property_change(&"foundation_id", new_id, "Change Room Foundation ID")


func _on_room_type_selected(index: int) -> void:
	if _foundation == null:
		return
	var room_type := _room_type_option.get_item_id(index)
	_record_property_change(&"room_type", room_type, "Change Room Foundation Type")


func _on_width_changed(value: float) -> void:
	_request_resize(int(value), _foundation.height)


func _on_height_changed(value: float) -> void:
	_request_resize(_foundation.width, int(value))


func _request_resize(new_width: int, new_height: int) -> void:
	if _foundation == null:
		return
	if new_width == _foundation.width and new_height == _foundation.height:
		return
	if _has_removed_cells(new_width, new_height):
		_request_confirmation(
			"Уменьшение размера удалит клетки за новой границей. Продолжить?",
			Callable(self, "_resize_grid").bind(new_width, new_height)
		)
		return
	_resize_grid(new_width, new_height)


func _has_removed_cells(new_width: int, new_height: int) -> bool:
	for y in range(_foundation.height):
		for x in range(_foundation.width):
			if x >= new_width or y >= new_height:
				if not _foundation.get_key(x, y).is_empty():
					return true
	return false


func _resize_grid(new_width: int, new_height: int) -> void:
	var old_rows := _copy_rows(_foundation.rows)
	var new_rows: Array[PackedStringArray] = []
	for y in range(new_height):
		var row := PackedStringArray()
		row.resize(new_width)
		for x in range(new_width):
			row[x] = String(_foundation.get_key(x, y))
		new_rows.append(row)

	undo_redo.create_action("Resize Room Foundation")
	undo_redo.add_do_method(
		self,
		"_apply_grid_state",
		_foundation,
		new_width,
		new_height,
		new_rows
	)
	undo_redo.add_undo_method(
		self,
		"_apply_grid_state",
		_foundation,
		_foundation.width,
		_foundation.height,
		old_rows
	)
	undo_redo.commit_action()


func _on_basic_room_pressed() -> void:
	var new_rows := FoundationScript.make_basic_frame_rows(
		_foundation.width,
		_foundation.height
	)

	undo_redo.create_action("Create Two-Layer Room Foundation Frame")
	undo_redo.add_do_method(
		self,
		"_apply_grid_state",
		_foundation,
		_foundation.width,
		_foundation.height,
		new_rows
	)
	undo_redo.add_undo_method(
		self,
		"_apply_grid_state",
		_foundation,
		_foundation.width,
		_foundation.height,
		_copy_rows(_foundation.rows)
	)
	undo_redo.commit_action()


func _apply_grid_state(
	target: FoundationScript,
	new_width: int,
	new_height: int,
	new_rows: Array[PackedStringArray]
) -> void:
	target.width = new_width
	target.height = new_height
	target.rows = _copy_rows(new_rows)
	if target == _foundation:
		_dirty = true
		_sync_ui()


func _copy_rows(rows: Array[PackedStringArray]) -> Array[PackedStringArray]:
	var copied_rows: Array[PackedStringArray] = []
	for row in rows:
		copied_rows.append(row.duplicate())
	return copied_rows


func _on_new_pressed() -> void:
	_request_discard(_create_new_foundation)


func _on_open_pressed() -> void:
	_request_discard(_show_open_dialog)


func _on_save_pressed() -> void:
	if _current_path.is_empty():
		_on_save_as_pressed()
		return
	_save_to_path(_current_path)


func _on_save_as_pressed() -> void:
	_file_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	_file_dialog.current_dir = "res://RoomTemplates/Foundations"
	_file_dialog.current_file = String(_foundation.foundation_id).to_snake_case() + ".tres"
	_file_dialog.popup_centered_ratio()


func _show_open_dialog() -> void:
	_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_file_dialog.current_dir = "res://RoomTemplates/Foundations"
	_file_dialog.current_file = ""
	_file_dialog.popup_centered_ratio()


func _on_file_selected(path: String) -> void:
	if _file_dialog.file_mode == FileDialog.FILE_MODE_OPEN_FILE:
		_load_from_path(path)
	else:
		_save_to_path(path)


func _load_from_path(path: String) -> void:
	var loaded := ResourceLoader.load(path)
	if loaded == null:
		push_error("Could not load RoomFoundation resource: " + path)
		_set_error_status("Не удалось загрузить ресурс: " + path)
		return
	if not loaded is FoundationScript:
		push_error("Selected resource is not a RoomFoundation: " + path)
		_set_error_status("Выбранный файл не является RoomFoundation.")
		return
	_foundation = loaded
	_current_path = path
	_dirty = false
	_sync_ui()


func _save_to_path(path: String) -> void:
	var error := ResourceSaver.save(_foundation, path)
	if error != OK:
		push_error("Could not save RoomFoundation resource '%s': %s" % [
			path,
			error_string(error),
		])
		_set_error_status("Ошибка сохранения: " + error_string(error))
		return
	_current_path = path
	_dirty = false
	_sync_ui()
	EditorInterface.get_resource_filesystem().scan()


func _set_error_status(message: String) -> void:
	_status_label.text = message
	_status_label.add_theme_color_override("font_color", Color(1.0, 0.42, 0.38))


func _request_discard(action: Callable) -> void:
	if not _dirty:
		action.call()
		return
	_request_confirmation(
		"Есть несохранённые изменения. Продолжить без сохранения?",
		action
	)


func _request_confirmation(message: String, action: Callable) -> void:
	_pending_action = action
	_confirmation_dialog.dialog_text = message
	_confirmation_dialog.popup_centered()


func _on_confirmation_accepted() -> void:
	var action := _pending_action
	_pending_action = Callable()
	if action.is_valid():
		action.call()


func _on_confirmation_canceled() -> void:
	_pending_action = Callable()
	_sync_ui()


func _on_undo_pressed() -> void:
	if undo_redo != null and undo_redo.has_undo():
		undo_redo.undo()


func _on_redo_pressed() -> void:
	if undo_redo != null and undo_redo.has_redo():
		undo_redo.redo()
