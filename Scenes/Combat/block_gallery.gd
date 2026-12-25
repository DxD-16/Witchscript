@tool
extends ColorRect
## Generated from the same catalog as the deck, inventory and simulation.
const CATALOG = preload("res://Resources/Combat/block_catalog.tres")
const VIEW = preload("res://Scenes/Combat/block_view.tscn")
const COLORS = preload("res://Scenes/Combat/block_view.gd").COLORS
var list: VBoxContainer
var summary: Label
var search: LineEdit
var level: OptionButton


func _ready() -> void:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Segoe UI", "Arial", "DejaVu Sans"])
	theme = Theme.new()
	theme.default_font = font
	theme.default_font_size = 14
	var body := VBoxContainer.new()
	add_child(body)
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	var bar := HBoxContainer.new()
	body.add_child(bar)
	summary = Label.new()
	summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	summary.add_theme_color_override("font_color",Color("ffcf89"))
	summary.add_theme_font_size_override("font_size",18)
	bar.add_child(summary)
	search = LineEdit.new()
	search.placeholder_text = "Название или ID"
	search.clear_button_enabled = true
	search.custom_minimum_size.x = 250
	bar.add_child(search)
	level = OptionButton.new()
	for i in 3: level.add_item("Ранг " + "I".repeat(i+1))
	level.custom_minimum_size.x = 110
	bar.add_child(level)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation",0)
	scroll.add_child(list)
	search.text_changed.connect(func(_x): _refresh())
	level.item_selected.connect(func(_x): _refresh())
	CATALOG.changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	if not is_instance_valid(list): return
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	var count := 0
	for category in CATALOG.categories:
		var ids := []
		for id in CATALOG.icons:
			if id.get_slice(".",0) != category: continue
			var query := search.text.strip_edges()
			if query and not (id + " " + CATALOG.display_name(id)).containsn(query): continue
			ids.append(id)
		if ids.is_empty(): continue
		count += ids.size()
		var row := HBoxContainer.new()
		list.add_child(row)
		var label := Label.new()
		label.text = CATALOG.categories[category] + "\n" + str(ids.size())
		label.add_theme_color_override("font_color",COLORS[category])
		label.custom_minimum_size.x = 90
		row.add_child(label)
		var grid := HFlowContainer.new()
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation",0)
		row.add_child(grid)
		for id in ids:
			var item := VIEW.instantiate()
			item.block_id = id
			item.rank = level.selected + 1
			item.show_name = true
			item.caption_width = 82
			grid.add_child(item)
	summary.text = "Каталог блоков   %d / %d" % [count, CATALOG.icons.size()]
	summary.tooltip_text = "\n".join(CATALOG.errors)
	if CATALOG.errors: summary.text += "    Ошибок — %d" % CATALOG.errors.size()
