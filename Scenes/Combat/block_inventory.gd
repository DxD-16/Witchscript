extends ColorRect

signal finished

const Simulation = preload("res://Scripts/Combat/battle_simulation.gd")
const CATALOG = preload("res://Resources/Combat/block_catalog.tres")
const SLOT_NAMES := {
	"trigger": "Триггер", "action": "Действие", "summon_action": "Существо",
	"target": "Цель", "boost": "Усиление", "cost": "Цена", "side": "Побочка"
}
const GOLD := Color("ffcf89")
const MINT := Color("87dfd1")
var sim: Simulation
var unit: Simulation.Unit
var slot := "action"
var picker := OptionButton.new()
var slots := VBoxContainer.new()
var items := VBoxContainer.new()
var preview: CardView = preload("res://Scenes/Combat/card_view.tscn").instantiate()
var details := RichTextLabel.new()
var search := LineEdit.new()
var only_fitting := CheckBox.new()
var stock_label: Label
var hint: Label
var remove := Button.new()
var list := ScrollContainer.new()


func _ready() -> void:
	color = Color("110e19")
	size = Vector2(960,540)
	_label("Сборка в руке", Rect2(20,8,210,40), GOLD, 22)
	_place(picker, Rect2(232,10,330,36))
	picker.item_selected.connect(_select_card)
	var done := Button.new()
	done.text = "Готово"
	done.pressed.connect(finished.emit)
	_place(done, Rect2(824,10,116,36))
	for rect in [Rect2(12,60,310,422),Rect2(332,60,312,422),Rect2(654,60,294,422)]:
		var panel := ColorRect.new()
		panel.color = Color("211a2c")
		_place(panel,rect)
	_label("Слоты карты", Rect2(24,67,280,32), GOLD, 17)
	_place(slots, Rect2(22,109,290,310))
	slots.add_theme_constant_override("separation",5)
	remove.text = "Снять в инвентарь"
	remove.pressed.connect(_equip.bind("",1))
	_place(remove, Rect2(22,432,290,38))
	stock_label = _label("", Rect2(344,67,290,32), GOLD, 17)
	search.placeholder_text = "Найти блок"
	search.clear_button_enabled = true
	search.text_changed.connect(func(_value): _populate())
	_place(search,Rect2(344,104,288,32))
	only_fitting.text = "Только для выбранного слота"
	only_fitting.toggled.connect(func(_value): _populate())
	_place(only_fitting,Rect2(344,141,290,30))
	_place(list,Rect2(344,178,290,292))
	list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	items.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_child(items)
	_place(preview,Rect2(753,74,96,128))
	preview.gui_input.connect(_preview_input)
	_place(details, Rect2(667,214,270,256))
	details.add_theme_font_size_override("normal_font_size",13)
	hint = _label("", Rect2(20,486,920,48), MINT, 14)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _place(node: Control, rect: Rect2) -> void:
	add_child(node)
	node.set_anchors_preset(Control.PRESET_TOP_LEFT)
	node.position = rect.position
	node.size = rect.size


func _label(value: String, rect: Rect2, tint: Color, pixels: int) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_color_override("font_color", tint)
	label.add_theme_font_size_override("font_size",pixels)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(label,rect)
	return label


func open(battle: Simulation, selected: Simulation.Unit) -> void:
	sim = battle
	picker.clear()
	for i in sim.hand.size():
		picker.add_item("%d · %s  %d★" % [i+1, sim.hand[i].title, sim.hand[i].card.rarity])
	picker.disabled = sim.hand.is_empty()
	only_fitting.disabled = picker.disabled
	only_fitting.set_pressed_no_signal(not picker.disabled)
	if picker.disabled: picker.add_item("Рука пуста")
	_select_card(maxi(0,sim.hand.find(selected)))
	show()


func _select_card(index: int) -> void:
	picker.select(index)
	unit = null if sim.hand.is_empty() else sim.hand[index]
	_select_slot("action")


func _select_slot(key: String) -> void:
	slot = key
	search.clear()
	list.scroll_vertical = 0
	_refresh()


func _preview_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var key := preview.slot_at(event.position)
		if key in unit.card.active_slots(): _select_slot(key)


func _clear(container: Container) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()


func _row(value: String, id: String, enabled: bool, active: bool) -> Button:
	var b := Button.new()
	b.text = value
	b.icon = CATALOG.icons.get(id)
	b.disabled = not enabled
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size.y = 39
	b.add_theme_font_size_override("font_size",13)
	b.add_theme_constant_override("h_separation",7)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if enabled else Control.CURSOR_ARROW
	var style := StyleBoxFlat.new()
	style.bg_color = Color("533748" if active else "352941")
	style.set_content_margin_all(7)
	style.set_corner_radius_all(3)
	if active:
		style.border_color = GOLD
		style.set_border_width_all(1)
		b.add_theme_color_override("font_color",GOLD)
	b.add_theme_stylebox_override("normal",style)
	return b


func _refresh() -> void:
	_clear(slots)
	preview.visible = unit != null
	remove.disabled = not unit or unit.block(slot).is_empty()
	if unit:
		preview.apply_definition(unit.card)
		preview.battle_cycle = sim.cycle
		preview.action_count = unit.count
		preview.max_hp = unit.max_hp
		preview.hp = unit.hp
		preview.display_armor(unit.armor, true)
		details.text = preview.get_tooltip()
		for key in preview.displayed_slots():
			var id := unit.block(key)
			var editable := key in unit.card.active_slots()
			var title: String = CATALOG.titles.get(id, "Пусто")
			if not editable: title = preview.get("fixed_trigger") + " · встроен"
			elif id: title += "  " + "I".repeat(unit.rank(key))
			var b := _row(SLOT_NAMES[key] + "  ·  " + title, id, editable, slot == key)
			b.pressed.connect(_select_slot.bind(key))
			b.set_drag_forwarding(Callable(), _accepts.bind(key), _drop.bind(key))
			slots.add_child(b)
		hint.text = "Выбери слот и нажми на блок или перетащи его в слот. Изменения применяются сразу."
		if slot == "action" and CATALOG.op(unit.block(slot)) == "action.summon":
			hint.text = "При снятии или замене Призыва действие существа тоже вернётся в инвентарь."
	else:
		details.text = "Для пересборки сначала верни карту в руку."
		hint.text = "На поле и в подготовке блоки закреплены за картами."
	_populate()


func _populate() -> void:
	_clear(items)
	stock_label.text = "Свободные блоки · %d" % sim.inventory_size()
	var ids := sim.inventory.keys()
	var query := search.text.strip_edges()
	ids.sort_custom(func(a,b): return CATALOG.display_name(a) < CATALOG.display_name(b))
	for id in ids:
		var fits := unit != null and CardDefinition.fits(slot, id)
		if only_fitting.button_pressed and not fits: continue
		if query and not CATALOG.display_name(id).containsn(query): continue
		for level in range(1,4):
			var count := sim.stock(id,level)
			if not count: continue
			var same: bool = fits and unit.block(slot) == id and unit.rank(slot) == level
			var text := "%s %s    × %d" % [CATALOG.titles[id],"I".repeat(level),count]
			var b := _row(text, id, unit != null, false)
			b.tooltip_text = CATALOG.tooltip(id, level)
			if not fits or same: b.modulate = Color("b9aaca")
			b.pressed.connect(_equip.bind(id,level))
			b.set_drag_forwarding(_drag.bind(b,id,level),Callable(),Callable())
			items.add_child(b)
	if not items.get_child_count():
		var empty := Label.new()
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.text = "Нет подходящих блоков. Сними блок с другой карты в руке или измени фильтр."
		items.add_child(empty)


func _drag(_pos: Vector2, b: Button, id: String, level: int) -> Variant:
	var icon := TextureRect.new()
	icon.texture = CATALOG.icons[id]
	icon.custom_minimum_size = Vector2(32,32)
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	b.set_drag_preview(icon)
	return [id,level]


func _accepts(_pos: Vector2, data: Variant, key: String) -> bool:
	return data is Array and data.size() == 2 and key in unit.card.active_slots() and CardDefinition.fits(key, data[0])


func _drop(_pos: Vector2, data: Variant, key: String) -> void:
	slot = key
	_equip(data[0],data[1])


func _equip(id: String, level: int) -> void:
	if not sim.equip(unit,slot,id,level):
		hint.text = "Этот блок уже установлен в таком ранге или не подходит для выбранного слота."
		return
	if CATALOG.op(id) == "action.summon" and unit.block("summon_action").is_empty():
		_select_slot("summon_action")
	else:
		_refresh()

