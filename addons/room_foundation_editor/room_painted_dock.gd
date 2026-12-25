@tool
extends VBoxContainer

const FoundationScript = preload("res://Scripts/Dungeon/room_foundation.gd")
const PaintedScript = preload("res://Scripts/Dungeon/room_painted.gd")
const TileGroupScript = preload("res://Scripts/Dungeon/room_tile_group.gd")
const TileVariantScript = preload("res://Scripts/Dungeon/room_tile_variant.gd")
const AtlasPickerScript = preload(
	"res://addons/room_foundation_editor/room_painted_atlas_picker.gd"
)
const RENDERED_KEYS: Array[StringName] = [
	FoundationScript.FLOOR,
	FoundationScript.WALL,
	FoundationScript.DECORATION,
	FoundationScript.DOOR_NORTH,
	FoundationScript.DOOR_EAST,
	FoundationScript.DOOR_SOUTH,
	FoundationScript.DOOR_WEST,
]
const WALL_SIDE_LABELS: Array[String] = [
	"Любая",
	"Север",
	"Восток",
	"Юг",
	"Запад",
]

var undo_redo: EditorUndoRedoManager

var _painted: PaintedScript
var _current_path := ""
var _dirty := false
var _selected_group_key: StringName
var _selected_source_id := -1
var _selected_atlas_coords := Vector2i(-1, -1)
var _file_dialog_purpose := ""
var _pending_action: Callable

var _id_edit: LineEdit
var _biome_edit: LineEdit
var _foundation_label: Label
var _tile_set_label: Label
var _group_option: OptionButton
var _terrain_set_spin: SpinBox
var _terrain_spin: SpinBox
var _variant_list: VBoxContainer
var _source_option: OptionButton
var _atlas_picker: Control
var _alternative_option: OptionButton
var _weight_spin: SpinBox
var _atlas_selection_label: Label
var _validation_label: Label
var _door_validation_label: Label
var _status_label: Label
var _content: VBoxContainer
var _preview_viewport: SubViewport
var _preview_root: Node2D
var _preview_layer: TileMapLayer
var _preview_label: Label
var _preview_seed_spin: SpinBox
var _door_checks: Dictionary = {}
var _file_dialog: FileDialog
var _confirmation_dialog: ConfirmationDialog


func _ready() -> void:
	custom_minimum_size = Vector2(390, 0)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_build_ui()
	_create_new_resource()


func _build_ui() -> void:
	var title := Label.new()
	title.text = "RoomPainted"
	title.add_theme_font_size_override("font_size", 18)
	add_child(title)

	var file_buttons := HBoxContainer.new()
	add_child(file_buttons)
	_add_button(file_buttons, "Новая", _on_new_pressed)
	_add_button(file_buttons, "Открыть", _on_open_pressed)
	_add_button(file_buttons, "Сохранить", _on_save_pressed)
	_add_button(file_buttons, "Сохранить как", _on_save_as_pressed)

	_status_label = Label.new()
	_status_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(_status_label)

	var preview_heading := Label.new()
	preview_heading.text = "Предпросмотр"
	add_child(preview_heading)
	var preview_controls := HBoxContainer.new()
	add_child(preview_controls)
	_add_property_label(preview_controls, "Seed")
	_preview_seed_spin = _make_spin(0, 2147483647, 1)
	_preview_seed_spin.value = 1
	_preview_seed_spin.value_changed.connect(_on_preview_seed_changed)
	preview_controls.add_child(_preview_seed_spin)
	_add_button(preview_controls, "Новый seed", _on_randomize_seed_pressed)

	var preview_container := SubViewportContainer.new()
	preview_container.custom_minimum_size = Vector2(0, 180)
	preview_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_container.stretch = true
	add_child(preview_container)
	_preview_viewport = SubViewport.new()
	_preview_viewport.size = Vector2i(380, 180)
	_preview_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	preview_container.add_child(_preview_viewport)
	_preview_root = Node2D.new()
	_preview_viewport.add_child(_preview_root)
	_preview_layer = TileMapLayer.new()
	_preview_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_preview_root.add_child(_preview_layer)
	_preview_label = Label.new()
	_preview_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_preview_label)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(scroll)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_content)

	var properties := GridContainer.new()
	properties.columns = 2
	_content.add_child(properties)
	_add_property_label(properties, "ID")
	_id_edit = LineEdit.new()
	_id_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_id_edit.text_submitted.connect(_on_id_submitted)
	_id_edit.focus_exited.connect(_on_id_focus_exited)
	properties.add_child(_id_edit)

	_add_property_label(properties, "Биом")
	_biome_edit = LineEdit.new()
	_biome_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_biome_edit.text_submitted.connect(_on_biome_submitted)
	_biome_edit.focus_exited.connect(_on_biome_focus_exited)
	properties.add_child(_biome_edit)

	_add_property_label(properties, "Основа")
	var foundation_row := HBoxContainer.new()
	_foundation_label = Label.new()
	_foundation_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_foundation_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	foundation_row.add_child(_foundation_label)
	_add_button(foundation_row, "Выбрать…", _on_select_foundation_pressed)
	properties.add_child(foundation_row)

	_add_property_label(properties, "TileSet")
	var tile_set_row := HBoxContainer.new()
	_tile_set_label = Label.new()
	_tile_set_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tile_set_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tile_set_row.add_child(_tile_set_label)
	_add_button(tile_set_row, "Выбрать…", _on_select_tile_set_pressed)
	properties.add_child(tile_set_row)

	var group_heading := Label.new()
	group_heading.text = "Группа семантических тайлов"
	_content.add_child(group_heading)
	_group_option = OptionButton.new()
	_group_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_group_option.item_selected.connect(_on_group_selected)
	_content.add_child(_group_option)

	var terrain_grid := GridContainer.new()
	terrain_grid.columns = 2
	terrain_grid.name = "WallTerrainSettings"
	_content.add_child(terrain_grid)
	_add_property_label(terrain_grid, "Terrain Set ID")
	_terrain_set_spin = _make_spin(-1, 31, 1)
	_terrain_set_spin.value_changed.connect(_on_terrain_set_changed)
	terrain_grid.add_child(_terrain_set_spin)
	_add_property_label(terrain_grid, "Terrain ID")
	_terrain_spin = _make_spin(-1, 63, 1)
	_terrain_spin.value_changed.connect(_on_terrain_changed)
	terrain_grid.add_child(_terrain_spin)

	var atlas_heading := Label.new()
	atlas_heading.text = "Выбор тайла из атласа"
	_content.add_child(atlas_heading)
	_source_option = OptionButton.new()
	_source_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_source_option.item_selected.connect(_on_source_selected)
	_content.add_child(_source_option)

	var atlas_scroll := ScrollContainer.new()
	atlas_scroll.custom_minimum_size = Vector2(0, 180)
	atlas_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	atlas_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	atlas_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_content.add_child(atlas_scroll)
	_atlas_picker = AtlasPickerScript.new()
	_atlas_picker.tile_selected.connect(_on_atlas_tile_selected)
	atlas_scroll.add_child(_atlas_picker)

	_atlas_selection_label = Label.new()
	_atlas_selection_label.text = "Тайл не выбран"
	_content.add_child(_atlas_selection_label)
	var variant_controls := HBoxContainer.new()
	_content.add_child(variant_controls)
	_add_property_label(variant_controls, "Альтернатива")
	_alternative_option = OptionButton.new()
	_alternative_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_alternative_option.tooltip_text = (
		"Основной тайл используется без альтернативы. Другие ID доступны, "
		+ "если они созданы для выбранного тайла в TileSet."
	)
	variant_controls.add_child(_alternative_option)
	_add_property_label(variant_controls, "Вес")
	_weight_spin = _make_spin(0, 1000, 0.1)
	_weight_spin.value = 1.0
	variant_controls.add_child(_weight_spin)
	_add_button(_content, "Добавить вариант", _on_add_variant_pressed)

	var variants_heading := Label.new()
	variants_heading.text = "Варианты группы"
	_content.add_child(variants_heading)
	_variant_list = VBoxContainer.new()
	_content.add_child(_variant_list)

	var decoration_heading := Label.new()
	decoration_heading.text = "Правило декорации настраивается у каждого варианта"
	decoration_heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content.add_child(decoration_heading)

	var door_heading := Label.new()
	door_heading.text = "Соседние комнаты для проверки дверей"
	_content.add_child(door_heading)
	var door_row := HBoxContainer.new()
	_content.add_child(door_row)
	for direction in ["north", "east", "south", "west"]:
		var check := CheckBox.new()
		check.text = _door_label(direction)
		check.toggled.connect(_on_door_connection_toggled)
		door_row.add_child(check)
		_door_checks[direction] = check
	var door_button_row := HBoxContainer.new()
	_content.add_child(door_button_row)
	_add_button(door_button_row, "Проверить двери", _check_doors)
	_door_validation_label = Label.new()
	_door_validation_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content.add_child(_door_validation_label)

	_validation_label = Label.new()
	_validation_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content.add_child(_validation_label)

	_file_dialog = FileDialog.new()
	_file_dialog.access = FileDialog.ACCESS_RESOURCES
	_file_dialog.add_filter("*.tres", "Godot resources")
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


func _add_property_label(parent: Container, text: String) -> void:
	var label := Label.new()
	label.text = text
	parent.add_child(label)


func _make_spin(minimum: float, maximum: float, step: float) -> SpinBox:
	var spin := SpinBox.new()
	spin.min_value = minimum
	spin.max_value = maximum
	spin.step = step
	spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return spin


func _create_new_resource() -> void:
	_painted = PaintedScript.new()
	_painted.painted_id = &"new_painted_room"
	_painted.biome = &"default"
	_current_path = ""
	_dirty = false
	_selected_group_key = &""
	_sync_ui()


func _sync_ui() -> void:
	if _painted == null:
		return
	_id_edit.text = String(_painted.painted_id)
	_biome_edit.text = String(_painted.biome)
	_foundation_label.text = (
		_painted.foundation.resource_path.get_file()
		if _painted.foundation != null and not _painted.foundation.resource_path.is_empty()
		else ("Назначена" if _painted.foundation != null else "Не выбрана")
	)
	_tile_set_label.text = (
		_painted.tile_set.resource_path.get_file()
		if _painted.tile_set != null and not _painted.tile_set.resource_path.is_empty()
		else ("Назначен" if _painted.tile_set != null else "Не выбран")
	)
	_refresh_group_options()
	_refresh_atlas_sources()
	_refresh_group_editor()
	_refresh_status()
	_refresh_validation()
	_refresh_preview()
	_check_doors()


func _refresh_status() -> void:
	_status_label.text = (
		"Несохранённые изменения — " + _current_path
		if _dirty
		else (_current_path if not _current_path.is_empty() else "Новый ресурс")
	)
	_status_label.remove_theme_color_override("font_color")


func _mark_changed() -> void:
	_dirty = true
	_refresh_status()
	_refresh_validation()
	_refresh_preview()
	_check_doors()


func _refresh_group_options() -> void:
	_group_option.clear()
	if _painted == null:
		return

	var keys := _get_required_keys()
	for group in _painted.tile_groups:
		if group != null and not keys.has(group.key):
			keys.append(group.key)
	for key in keys:
		var index := _group_option.item_count
		var group := _painted.get_group_for_key(key)
		var label := _key_label(key)
		if group == null or group.variants.is_empty():
			label += "  [пусто]"
		_group_option.add_item(label)
		_group_option.set_item_metadata(index, key)
	if keys.is_empty():
		_selected_group_key = &""
		return
	var selected_index := 0
	for index in range(_group_option.item_count):
		if _group_option.get_item_metadata(index) == _selected_group_key:
			selected_index = index
			break
	_selected_group_key = _group_option.get_item_metadata(selected_index)
	_group_option.select(selected_index)


func _get_required_keys() -> Array[StringName]:
	var keys: Array[StringName] = []
	if _painted.foundation == null:
		return keys
	for y in range(_painted.foundation.height):
		for x in range(_painted.foundation.width):
			var key := _painted.foundation.get_key(x, y)
			if RENDERED_KEYS.has(key) and not keys.has(key):
				keys.append(key)
	return keys


func _ensure_required_groups() -> void:
	if _painted.foundation == null:
		return
	var changed := false
	for key in _get_required_keys():
		if _painted.get_group_for_key(key) != null:
			continue
		var group := TileGroupScript.new()
		group.key = key
		_painted.tile_groups.append(group)
		changed = true
	if changed:
		_dirty = true


func _refresh_group_editor() -> void:
	var group := _painted.get_group_for_key(_selected_group_key)
	var is_wall_group := _selected_group_key == FoundationScript.WALL
	_terrain_set_spin.get_parent().visible = is_wall_group
	_terrain_set_spin.set_value_no_signal(
		group.terrain_set_id if group != null else -1
	)
	_terrain_spin.set_value_no_signal(group.terrain_id if group != null else -1)
	_clear_children(_variant_list)

	if group == null:
		_add_property_label(_variant_list, "Для этой основы группа ещё не создана.")
		return
	if group.variants.is_empty():
		_add_property_label(_variant_list, "В группе пока нет вариантов.")
	for variant in group.variants:
		if variant == null:
			continue
		_add_variant_row(group, variant)


func _add_variant_row(
	group: TileGroupScript,
	variant: TileVariantScript
) -> void:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	_variant_list.add_child(row)
	var details := HBoxContainer.new()
	row.add_child(details)
	var tile_label := Label.new()
	tile_label.text = "src %d · %s · alt %d" % [
		variant.source_id,
		variant.atlas_coords,
		variant.alternative_id,
	]
	tile_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_child(tile_label)
	var weight := _make_spin(0, 1000, 0.1)
	weight.custom_minimum_size = Vector2(80, 0)
	weight.set_value_no_signal(variant.weight)
	weight.value_changed.connect(_on_variant_weight_changed.bind(variant))
	details.add_child(weight)
	var remove_button := Button.new()
	remove_button.text = "Удалить"
	remove_button.pressed.connect(_on_remove_variant_pressed.bind(group, variant))
	details.add_child(remove_button)

	var alternative_row := HBoxContainer.new()
	row.add_child(alternative_row)
	_add_property_label(alternative_row, "Альтернатива (необязательно)")
	var alternative_option := OptionButton.new()
	alternative_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_populate_alternative_option(
		alternative_option,
		variant.source_id,
		variant.atlas_coords,
		variant.alternative_id
	)
	alternative_option.item_selected.connect(
		_on_variant_alternative_selected.bind(alternative_option, variant)
	)
	alternative_row.add_child(alternative_option)

	if group.key != FoundationScript.DECORATION:
		return
	var rule_row := HBoxContainer.new()
	row.add_child(rule_row)
	var rule_option := OptionButton.new()
	rule_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rule_option.add_item("Любое место", TileVariantScript.DecorationRule.ANY)
	rule_option.add_item("У стены", TileVariantScript.DecorationRule.WALL_MOUNTED)
	rule_option.add_item("Над полом", TileVariantScript.DecorationRule.FLOOR_SUPPORTED)
	rule_option.select(variant.decoration_rule)
	rule_option.item_selected.connect(
		_on_decoration_rule_selected.bind(variant)
	)
	rule_row.add_child(rule_option)
	if variant.decoration_rule != TileVariantScript.DecorationRule.WALL_MOUNTED:
		return
	var side_option := OptionButton.new()
	side_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for index in range(WALL_SIDE_LABELS.size()):
		side_option.add_item(WALL_SIDE_LABELS[index], index)
	side_option.select(variant.wall_side)
	side_option.item_selected.connect(_on_wall_side_selected.bind(variant))
	rule_row.add_child(side_option)


func _clear_children(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


func _refresh_atlas_sources() -> void:
	_source_option.clear()
	_selected_source_id = -1
	_atlas_picker.set_atlas_source(null)
	if _painted.tile_set == null:
		_source_option.add_item("Сначала выберите TileSet")
		_source_option.disabled = true
		_refresh_alternatives(false)
		_atlas_selection_label.text = "Тайл не выбран"
		return

	_source_option.disabled = false
	for source_index in range(_painted.tile_set.get_source_count()):
		var source_id := _painted.tile_set.get_source_id(source_index)
		var source = _painted.tile_set.get_source(source_id)
		if not source is TileSetAtlasSource:
			continue
		var texture: Texture2D = source.get_texture()
		var source_name := "Atlas %d" % source_id
		if texture != null and not texture.resource_path.is_empty():
			source_name = texture.resource_path.get_file() + " (%d)" % source_id
		_source_option.add_item(source_name, source_id)
	if _source_option.item_count == 0:
		_source_option.add_item("TileSet не содержит atlas source")
		_source_option.disabled = true
		_refresh_alternatives(false)
		_atlas_selection_label.text = "Нет atlas source в TileSet"
		return
	_source_option.select(0)
	_on_source_selected(0)


func _on_source_selected(index: int) -> void:
	if _painted.tile_set == null or index < 0:
		return
	_selected_source_id = _source_option.get_item_id(index)
	var source := _painted.tile_set.get_source(_selected_source_id)
	if not source is TileSetAtlasSource:
		_atlas_picker.set_atlas_source(null)
		return
	_atlas_picker.set_atlas_source(source)
	_selected_atlas_coords = Vector2i(-1, -1)
	_refresh_alternatives(false)
	_atlas_selection_label.text = "Тайл не выбран"


func _on_atlas_tile_selected(coords: Vector2i) -> void:
	_selected_atlas_coords = coords
	_refresh_alternatives(true)
	_atlas_picker.set_selected_coords(coords)
	_atlas_selection_label.text = "Atlas %d · %s" % [
		_selected_source_id,
		coords,
	]


func _refresh_alternatives(has_selected_tile: bool) -> void:
	_alternative_option.disabled = not has_selected_tile
	_populate_alternative_option(
		_alternative_option,
		_selected_source_id,
		_selected_atlas_coords,
		0
	)


func _populate_alternative_option(
	option: OptionButton,
	source_id: int,
	atlas_coords: Vector2i,
	selected_id: int
) -> void:
	option.clear()
	option.add_item("Основной (без альтернативы)", 0)
	var has_selected_id := selected_id == 0
	if _painted.tile_set != null and source_id >= 0:
		var source: TileSetSource = _painted.tile_set.get_source(source_id)
		if source is TileSetAtlasSource and source.has_tile(atlas_coords):
			for alternative_id in source.get_alternative_tiles(atlas_coords):
				if alternative_id == 0:
					continue
				option.add_item("Альтернатива %d" % alternative_id, alternative_id)
				if alternative_id == selected_id:
					has_selected_id = true
	if not has_selected_id:
		option.add_item("Отсутствует: %d" % selected_id, selected_id)
	for index in range(option.item_count):
		if option.get_item_id(index) == selected_id:
			option.select(index)
			return
	option.select(0)


func _on_add_variant_pressed() -> void:
	var group := _painted.get_group_for_key(_selected_group_key)
	if group == null:
		_set_status_error("Выбранная группа не найдена.")
		return
	if (
		_painted.tile_set == null
		or _selected_source_id < 0
		or _selected_atlas_coords.x < 0
	):
		_set_status_error("Выберите тайл в атласе перед добавлением варианта.")
		return
	var variant := TileVariantScript.new()
	variant.source_id = _selected_source_id
	variant.atlas_coords = _selected_atlas_coords
	var selected_alternative_index := _alternative_option.selected
	variant.alternative_id = (
		_alternative_option.get_item_id(selected_alternative_index)
		if selected_alternative_index >= 0
		else 0
	)
	variant.weight = _weight_spin.value
	group.variants.append(variant)
	_mark_changed()
	_refresh_group_options()
	_refresh_group_editor()


func _on_variant_weight_changed(value: float, variant: TileVariantScript) -> void:
	variant.weight = value
	_mark_changed()
	_refresh_group_options()


func _on_variant_alternative_selected(
	index: int,
	option: OptionButton,
	variant: TileVariantScript
) -> void:
	variant.alternative_id = option.get_item_id(index)
	_mark_changed()
	_refresh_group_options()


func _on_remove_variant_pressed(
	group: TileGroupScript,
	variant: TileVariantScript
) -> void:
	group.variants.erase(variant)
	_mark_changed()
	_refresh_group_options()
	_refresh_group_editor()


func _on_decoration_rule_selected(
	index: int,
	variant: TileVariantScript
) -> void:
	variant.decoration_rule = index
	_mark_changed()
	_refresh_group_editor()


func _on_wall_side_selected(index: int, variant: TileVariantScript) -> void:
	variant.wall_side = index
	_mark_changed()


func _on_terrain_set_changed(value: float) -> void:
	var group := _painted.get_group_for_key(FoundationScript.WALL)
	if group == null:
		return
	group.terrain_set_id = int(value)
	_mark_changed()


func _on_terrain_changed(value: float) -> void:
	var group := _painted.get_group_for_key(FoundationScript.WALL)
	if group == null:
		return
	group.terrain_id = int(value)
	_mark_changed()


func _on_group_selected(index: int) -> void:
	if index < 0:
		return
	_selected_group_key = _group_option.get_item_metadata(index)
	_refresh_group_editor()
	_refresh_validation()
	_refresh_preview()


func _on_id_submitted(_text: String) -> void:
	_commit_text_fields()


func _on_id_focus_exited() -> void:
	_commit_text_fields()


func _on_biome_submitted(_text: String) -> void:
	_commit_text_fields()


func _on_biome_focus_exited() -> void:
	_commit_text_fields()


func _commit_text_fields() -> void:
	if _painted == null:
		return
	var new_id := StringName(_id_edit.text.strip_edges())
	var new_biome := StringName(_biome_edit.text.strip_edges())
	if _painted.painted_id == new_id and _painted.biome == new_biome:
		return
	_painted.painted_id = new_id
	_painted.biome = new_biome
	_mark_changed()


func _on_select_foundation_pressed() -> void:
	_file_dialog_purpose = "foundation"
	_show_resource_dialog("res://RoomTemplates/Foundations")


func _on_select_tile_set_pressed() -> void:
	_file_dialog_purpose = "tile_set"
	_show_resource_dialog("res://Sprites")


func _on_new_pressed() -> void:
	_request_discard(_create_new_resource)


func _on_open_pressed() -> void:
	_request_discard(_show_open_dialog)


func _on_save_pressed() -> void:
	_commit_text_fields()
	if _current_path.is_empty():
		_on_save_as_pressed()
		return
	_save_to_path(_current_path)


func _on_save_as_pressed() -> void:
	_commit_text_fields()
	_file_dialog_purpose = "save"
	_file_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	_file_dialog.current_dir = "res://RoomTemplates/PaintedRooms"
	_file_dialog.current_file = String(_painted.painted_id).to_snake_case() + ".tres"
	_file_dialog.popup_centered_ratio()


func _show_open_dialog() -> void:
	_file_dialog_purpose = "open"
	_show_resource_dialog("res://RoomTemplates/PaintedRooms")


func _show_resource_dialog(directory: String) -> void:
	_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_file_dialog.current_dir = directory
	_file_dialog.current_file = ""
	_file_dialog.popup_centered_ratio()


func _on_file_selected(path: String) -> void:
	match _file_dialog_purpose:
		"open":
			_load_painted_resource(path)
		"foundation":
			_load_foundation(path)
		"tile_set":
			_load_tile_set(path)
		"save":
			_save_to_path(path)


func _load_painted_resource(path: String) -> void:
	var loaded := ResourceLoader.load(path)
	if loaded == null:
		push_error("Could not load RoomPainted resource: " + path)
		_set_status_error("Не удалось загрузить ресурс: " + path)
		return
	if not loaded is PaintedScript:
		push_error("Selected resource is not a RoomPainted: " + path)
		_set_status_error("Выбранный файл не является RoomPainted.")
		return
	_painted = loaded
	_current_path = path
	_dirty = false
	_ensure_required_groups()
	_sync_ui()


func _load_foundation(path: String) -> void:
	var loaded := ResourceLoader.load(path)
	if loaded == null:
		push_error("Could not load RoomFoundation resource: " + path)
		_set_status_error("Не удалось загрузить основу: " + path)
		return
	if not loaded is FoundationScript:
		push_error("Selected resource is not a RoomFoundation: " + path)
		_set_status_error("Выбранный файл не является RoomFoundation.")
		return
	_painted.foundation = loaded
	_ensure_required_groups()
	_mark_changed()
	_sync_ui()


func _load_tile_set(path: String) -> void:
	var loaded := ResourceLoader.load(path)
	if loaded == null:
		push_error("Could not load TileSet resource: " + path)
		_set_status_error("Не удалось загрузить TileSet: " + path)
		return
	if not loaded is TileSet:
		push_error("Selected resource is not a TileSet: " + path)
		_set_status_error("Выбранный ресурс не является TileSet.")
		return
	_painted.tile_set = loaded
	_mark_changed()
	_sync_ui()


func _save_to_path(path: String) -> void:
	var error := ResourceSaver.save(_painted, path)
	if error != OK:
		push_error("Could not save RoomPainted resource '%s': %s" % [
			path,
			error_string(error),
		])
		_set_status_error("Ошибка сохранения: " + error_string(error))
		return
	_current_path = path
	_dirty = false
	_refresh_status()
	EditorInterface.get_resource_filesystem().scan()


func _refresh_validation() -> void:
	var error := _painted.get_validation_error()
	if not error.is_empty():
		_validation_label.text = "Проверка: " + error
		_validation_label.add_theme_color_override(
			"font_color",
			Color(1.0, 0.42, 0.38)
		)
	else:
		_validation_label.text = "Проверка пройдена."
		_validation_label.remove_theme_color_override("font_color")


func _refresh_preview() -> void:
	if _painted == null:
		return
	if _painted.foundation == null or _painted.tile_set == null:
		_preview_layer.clear()
		_preview_label.text = "Для предпросмотра выберите основу и TileSet."
		return
	var random := RandomNumberGenerator.new()
	random.seed = int(_preview_seed_spin.value)
	var error := _painted.paint_foundation(_preview_layer, random)
	if not error.is_empty():
		_preview_layer.clear()
		_preview_label.text = "Предпросмотр недоступен: " + error
		return

	var map_size := Vector2(
		_painted.foundation.width * _painted.tile_set.tile_size.x,
		_painted.foundation.height * _painted.tile_set.tile_size.y
	)
	if map_size.x <= 0 or map_size.y <= 0:
		_preview_label.text = "Размер тайла в TileSet должен быть больше нуля."
		return
	var viewport_size := Vector2(_preview_viewport.size)
	var available_size := viewport_size - Vector2(16, 16)
	var scale_factor := minf(
		available_size.x / map_size.x,
		available_size.y / map_size.y
	)
	scale_factor = maxf(scale_factor, 0.1)
	_preview_root.scale = Vector2.ONE * scale_factor
	_preview_root.position = (
		(viewport_size - map_size * scale_factor) * 0.5 / scale_factor
	)
	_preview_label.text = "Seed: %d" % int(_preview_seed_spin.value)


func _on_preview_seed_changed(_value: float) -> void:
	_refresh_preview()


func _on_randomize_seed_pressed() -> void:
	var random := RandomNumberGenerator.new()
	random.randomize()
	_preview_seed_spin.value = random.randi_range(0, 2147483647)


func _on_door_connection_toggled(_pressed: bool) -> void:
	_check_doors()


func _check_doors() -> void:
	if _painted == null:
		return
	var open_sides: Dictionary = {}
	for direction in _door_checks:
		var check: CheckBox = _door_checks[direction]
		open_sides[direction] = check.button_pressed
	var error := _painted.get_door_validation_error(open_sides)
	if error.is_empty():
		_door_validation_label.text = "Двери соответствуют выбранным соседям."
		_door_validation_label.remove_theme_color_override("font_color")
	else:
		_door_validation_label.text = "Проверка дверей: " + error
		_door_validation_label.add_theme_color_override(
			"font_color",
			Color(1.0, 0.68, 0.32)
		)


func _door_label(direction: String) -> String:
	match direction:
		"north":
			return "С"
		"east":
			return "В"
		"south":
			return "Ю"
		_:
			return "З"


func _key_label(key: StringName) -> String:
	match key:
		FoundationScript.FLOOR:
			return "Пол"
		FoundationScript.WALL:
			return "Стена"
		FoundationScript.DECORATION:
			return "Декорация"
		FoundationScript.DOOR_NORTH:
			return "Дверь: север"
		FoundationScript.DOOR_EAST:
			return "Дверь: восток"
		FoundationScript.DOOR_SOUTH:
			return "Дверь: юг"
		FoundationScript.DOOR_WEST:
			return "Дверь: запад"
		_:
			return String(key)


func _request_discard(action: Callable) -> void:
	if not _dirty:
		action.call()
		return
	_pending_action = action
	_confirmation_dialog.dialog_text = (
		"Есть несохранённые изменения. Продолжить без сохранения?"
	)
	_confirmation_dialog.popup_centered()


func _on_confirmation_accepted() -> void:
	var action := _pending_action
	_pending_action = Callable()
	if action.is_valid():
		action.call()


func _on_confirmation_canceled() -> void:
	_pending_action = Callable()
	_refresh_status()


func _set_status_error(message: String) -> void:
	_status_label.text = message
	_status_label.add_theme_color_override("font_color", Color(1.0, 0.42, 0.38))
