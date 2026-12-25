extends ColorRect
## Free assembly sandbox. The gallery owns the controls, CardView owns the slot rules.

const CATALOG = preload("res://Resources/Combat/block_catalog.tres")
const SLOT_NAMES := {
	"trigger": "Триггер", "action": "Действие", "summon_action": "Существо",
	"target": "Цель", "boost": "Усиление", "cost": "Цена", "side": "Побочка"
}
const GOLD := Color("ffcf89")
const MUTED := Color("baa8bd")
const CARD_TYPES := ["Атакующая", "Специальная", "Смертник", "Ловушка"]

@onready var cards := $Center/Cards.get_children()
var current: CardView
var selected := "action"
var rank := 1
var initial := {}
var ui := Control.new()
var highlight := Panel.new()
var type_picker := OptionButton.new()
var rarity_picker := OptionButton.new()
var third_picker := OptionButton.new()
var manual_toggle := CheckBox.new()
var template_toggle := CheckBox.new()
var base_label: Label
var saved_label: Label
var reroll_button: Button
var stat_inputs := {}
var shell_rng := RandomNumberGenerator.new()
var slots := VBoxContainer.new()
var choices := GridContainer.new()
var heading: Label
var details := Label.new()
var ranks: Array[Button] = []
var remove_button: Button
var card_library := preload("res://Scenes/Combat/card_library.gd").new()


func _ready() -> void:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Segoe UI", "Arial", "DejaVu Sans"])
	ui.theme = Theme.new()
	ui.theme.default_font = font
	ui.theme.default_font_size = 13
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ui)
	ui.set_anchors_preset(Control.PRESET_CENTER_TOP)
	ui.position = Vector2(size.x / 2 - 480, 0)
	ui.size = Vector2(960, 540)
	highlight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	highlight.add_theme_stylebox_override("panel", _style("00000000", "edb66b", 2))
	add_child(highlight)
	highlight.size = Vector2(106, 138)
	$Center/Cards.sort_children.connect(_move_highlight)
	for card in cards:
		_generate(card)
		initial[card] = card.to_definition(true)
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card.gui_input.connect(_card_input.bind(card))

	manual_toggle.text = "Вручную"
	_place(manual_toggle, Rect2(12, 6, 116, 30))
	manual_toggle.toggled.connect(_toggle_manual)
	template_toggle.text = "Шаблон"
	template_toggle.tooltip_text = "При сохранении записать сборку без броска. Каждая полученная копия получит свои характеристики."
	_place(template_toggle, Rect2(112, 6, 94, 30))
	template_toggle.toggled.connect(func(value):
		card_library.templates[current] = value
		_redraw_editor())
	base_label = _label("", Rect2(14, 45, 184, 130), MUTED, 14)
	saved_label = _label("", Rect2(775, 45, 174, 130), GOLD, 13)
	saved_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	reroll_button = _button("Перебросить", _reroll)
	_place(reroll_button, Rect2(460, 6, 134, 30))
	var names := {"max_hp": "Макс. HP", "power": "Сила", "armor": "Броня", "armor_stacks": "Стаки"}
	for field in names:
		var row := HBoxContainer.new()
		_place(row, Rect2(12, 46 + stat_inputs.size() * 32, 170, 30))
		var label := Label.new()
		label.text = names[field]
		label.custom_minimum_size.x = 66
		row.add_child(label)
		var input := SpinBox.new()
		input.min_value = 1 if field == "max_hp" else 0
		input.max_value = 99999
		input.custom_minimum_size.x = 96
		row.add_child(input)
		input.value_changed.connect(_edit_stat.bind(field))
		stat_inputs[field] = input
	_picker(type_picker, CARD_TYPES, Rect2(208, 6, 154, 30))
	_picker(rarity_picker, ["1 ★", "2 ★", "3 ★", "4 ★", "5 ★"], Rect2(370, 6, 82, 30))
	_picker(third_picker, ["Усиление", "Цена"], Rect2(460, 6, 134, 30))
	type_picker.item_selected.connect(func(i): current.card_type = i; _generate(current); _select_slot("action"))
	rarity_picker.item_selected.connect(func(i): current.rarity = i + 1; _generate(current); _select_slot("action"))
	third_picker.item_selected.connect(func(i): current.third_slot = i; _select_slot("boost" if i == 0 else "cost"))
	_place(_button("Очистить", _clear), Rect2(686, 6, 110, 30))
	_place(_button("Вернуть пример", _restore), Rect2(804, 6, 138, 30))
	_place(card_library, Rect2(12, 180, 936, 26))
	card_library.card_loaded.connect(func(): _generate(current); _select_slot("action"))

	for rect in [Rect2(12, 210, 326, 320), Rect2(346, 210, 288, 320), Rect2(642, 210, 306, 320)]:
		var panel := Panel.new()
		panel.add_theme_stylebox_override("panel", _style("1e1829", "423049"))
		_place(panel, rect)
	_label("Слоты карты", Rect2(24, 214, 290, 30), GOLD, 16)
	_place(slots, Rect2(22, 248, 306, 270))
	heading = _label("", Rect2(358, 214, 266, 30), GOLD, 16)
	_label("Ранг", Rect2(358, 248, 46, 30), MUTED)
	for i in 3:
		var b := _button("I".repeat(i + 1), _set_rank.bind(i + 1))
		ranks.append(b)
		_place(b, Rect2(408 + 45 * i, 248, 40, 30))
	remove_button = _button("Снять", _remove)
	_place(remove_button, Rect2(547, 248, 76, 30))
	var library := ScrollContainer.new()
	_place(library, Rect2(357, 288, 268, 232))
	choices.columns = 2
	library.add_child(choices)
	_label("Способность", Rect2(654, 214, 278, 30), GOLD, 16)
	var scroll := ScrollContainer.new()
	_place(scroll, Rect2(654, 248, 282, 270))
	details.custom_minimum_size.x = 264
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.add_theme_color_override("font_color", Color("f5e9dd"))
	scroll.add_child(details)
	_select_card(cards.back())


func _generate(view: CardView, reroll := false) -> void:
	var card := view.to_definition(true)
	card.generate_shell(shell_rng, reroll)
	view.apply_definition(card, true)


func _toggle_manual(enabled: bool) -> void:
	if enabled: card_library.templates.erase(current)
	if enabled and not current.roll.is_empty():
		current.set(current.roll.stat, current.roll.base)
		current.hp = current.max_hp
	current.manual_stats = enabled
	_generate(current)
	_select_slot("action")


func _reroll() -> void:
	_generate(current, true)
	_select_slot("action")


func _edit_stat(value: float, field: String) -> void:
	current.set(field, int(value))
	if field == "max_hp": current.hp = current.max_hp
	_redraw_editor()


func _place(node: Control, rect: Rect2) -> void:
	ui.add_child(node)
	node.position = rect.position
	node.size = rect.size


func _label(text: String, rect: Rect2, color: Color, font_size := 13) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", font_size)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(label, rect)
	return label


func _style(fill: String, border: String, width := 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(fill)
	style.border_color = Color(border)
	style.set_border_width_all(width)
	style.set_corner_radius_all(3)
	style.content_margin_left = 6
	style.content_margin_right = 6
	return style


func _mark(button: Button, active: bool) -> void:
	var style := _style("493044", "e5ad68") if active else _style("2a2236", "50405a")
	button.add_theme_stylebox_override("normal", style)
	button.add_theme_stylebox_override("hover", _style("45324b", "b99270"))
	button.add_theme_color_override("font_color", GOLD if active else Color("efe4ee"))


func _button(text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(callback)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_mark(button, false)
	return button


func _picker(picker: OptionButton, options: Array, rect: Rect2) -> void:
	for option in options:
		picker.add_item(option)
	_mark(picker, false)
	_place(picker, rect)


func _card_input(event: InputEvent, card: CardView) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_select_card(card, card.slot_at(event.position))


func _select_card(card: CardView, slot := "") -> void:
	current = card
	card_library.select(card)
	_move_highlight()
	_select_slot(slot if slot in current.active_slots() else "action")


func _move_highlight() -> void:
	if current:
		highlight.global_position = current.global_position - Vector2(5, 5)


func _select_slot(slot: String) -> void:
	selected = slot
	rank = maxi(1, current.get_block_rank(slot))
	_redraw_editor()


func _set_rank(value: int) -> void:
	rank = value
	var id := current.get_block_id(selected)
	if not id.is_empty():
		current.set_block(selected, id, value)
	_redraw_editor()


func _equip(slot: String, id: String, level: int) -> void:
	if current.set_block(slot, id, level):
		_select_slot(slot)


func _pick(id: String) -> void:
	_equip(selected, id, rank)


func _remove() -> void:
	_equip(selected, "", 1)


func _clear() -> void:
	current.block_ids = {}
	current.block_ranks = {}
	_select_slot("action")


func _restore() -> void:
	current.apply_definition(initial[current], true)
	card_library.select(current, true)
	_select_slot("action")


func _drag(_pos: Vector2, id: String, source: Button) -> Variant:
	var preview := TextureRect.new()
	preview.texture = CATALOG.icons[id]
	preview.custom_minimum_size = Vector2(32, 32)
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	source.set_drag_preview(preview)
	return id


func _accepts(_pos: Vector2, data: Variant, slot: String) -> bool:
	return data is String and data in current.available_blocks(slot)


func _drop(_pos: Vector2, data: Variant, slot: String) -> void:
	_equip(slot, data, rank)


func _empty(container: Container) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()


func _redraw_editor() -> void:
	type_picker.select(current.card_type)
	rarity_picker.select(current.rarity - 1)
	manual_toggle.set_pressed_no_signal(current.manual_stats)
	template_toggle.disabled = current.manual_stats
	template_toggle.set_pressed_no_signal(card_library.templates.get(current, false))
	base_label.visible = not current.manual_stats
	var index := current.rarity - 1
	var hp_range: Vector2i = CardDefinition.HP_RANGES[index]
	var limits: Vector2 = CardDefinition.MULTIPLIERS[index]
	var armor_line := "Без брони"
	if current.card_type < 2 and current.rarity > 1:
		armor_line = "Броня  %d × %d" % [CardDefinition.BASE_ARMOR[index], CardDefinition.ARMOR_STACKS[index]]
	base_label.text = "База %d★\nHP  %d–%d\nСила  %d\n%s\nМножитель  ×%.1f–%.1f" % [
		current.rarity, hp_range.x, hp_range.y, CardDefinition.BASE_POWER[index], armor_line, limits.x, limits.y]
	saved_label.text = "Готовая карта\n\nВсе копии сохранят этот результат."
	if current.manual_stats:
		saved_label.text = "Ручная карта\n\nКопии получат заданные значения."
	elif template_toggle.button_pressed:
		saved_label.text = "Шаблон\n\nПоказан пример. У каждой копии свой бросок."
		if current.rarity == 3 and current.card_type < 2:
			saved_label.text += "\nСлот 3★ тоже случаен."
	reroll_button.visible = not current.manual_stats
	third_picker.visible = current.rarity == 3 and current.manual_stats and current.card_type < 2
	for field in stat_inputs:
		var input: SpinBox = stat_inputs[field]
		var has_armor := current.rarity > 1 and current.card_type < 2
		input.get_parent().visible = current.manual_stats and (has_armor or not field.begins_with("armor"))
		input.set_value_no_signal(current.get(field))
	third_picker.select(current.third_slot)
	heading.text = SLOT_NAMES[selected] + "  ·  выбор блока"
	details.text = current.get_tooltip()
	if not current.roll.is_empty():
		var names := {"max_hp": "Макс. HP", "power": "Сила", "armor": "Броня"}
		var roll := current.roll
		details.text = "Базовое HP  %d\n" % roll.get("base_hp", roll.base if roll.stat == "max_hp" else current.max_hp) + "%s ×%.3f  ·  %d → %d\n\n" % [
			names[roll.stat], roll.multiplier, roll.base, current.get(roll.stat)] + details.text
	_empty(slots)
	_empty(choices)
	for slot in current.displayed_slots():
		var id := current.get_block_id(slot)
		var title: String = CATALOG.titles.get(id, "Пусто")
		var fixed := slot not in current.active_slots()
		if fixed:
			title = current.get("fixed_trigger") + "  ·  встроен"
		elif not id.is_empty():
			title += "  " + "I".repeat(current.get_block_rank(slot))
		var b := _button(SLOT_NAMES[slot] + "   ·   " + title, _select_slot.bind(slot))
		b.custom_minimum_size = Vector2(306, 35)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.icon = CATALOG.icons.get(id)
		b.disabled = fixed
		b.add_theme_color_override("font_disabled_color", MUTED)
		b.add_theme_stylebox_override("disabled", _style("181320", "352a42"))
		_mark(b, slot == selected)
		b.set_drag_forwarding(Callable(), _accepts.bind(slot), _drop.bind(slot))
		slots.add_child(b)

	for i in ranks.size():
		_mark(ranks[i], i + 1 == rank)
	remove_button.disabled = current.get_block_id(selected).is_empty()
	for id in current.available_blocks(selected):
		var b := _button(CATALOG.titles.get(id, id), _pick.bind(id))
		b.custom_minimum_size = Vector2(126, 52)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.add_theme_font_size_override("font_size", 12)
		b.icon = CATALOG.icons[id]
		_mark(b, id == current.get_block_id(selected))
		b.set_drag_forwarding(_drag.bind(id, b), Callable(), Callable())
		choices.add_child(b)
