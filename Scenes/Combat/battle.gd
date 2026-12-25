extends ColorRect

const Simulation = preload("res://Scripts/Combat/battle_simulation.gd")
const CARD = preload("res://Scenes/Combat/card_view.tscn")
const GOLD := Color("ffcf89")
const TEAM := [Color("87dfd1"), Color("f39992")]

@export var player_deck: DeckDefinition
@export var enemy_deck: DeckDefinition
@export var player_avatar: Simulation.Avatar
@export var enemy_avatar: Simulation.Avatar
@export var manual_setup := true
@export_group("Battle")
## 0 uses the selected avatar's maximum HP.
@export_range(0, 99999) var player_hp := 0
## 0 uses the selected avatar's maximum HP.
@export_range(0, 99999) var enemy_hp := 0
@export_range(0, 99) var fatigue_threshold := 15
@export var enemy_starts := false
## 0 — случайный старт нового забега. Повтор боя не меняет оболочки.
@export var battle_seed := 0
## Пустая строка отключает сохранение между запусками сцены.
@export var shell_save_slot := "sandbox"
var shells: Simulation.ShellRun
var shell_path := ""
var shell_error := ""
var new_run_dialog := ConfirmationDialog.new()
@export var suicide_at_end := false
@export_range(0.0, 0.15, 0.01) var reduction_per_card := 0.1
@export_range(0.05, 3, 0.05) var step_seconds := 0.75

var sim: Simulation
var playing := false
var elapsed := 0.0
var ui := Control.new()
var interface_theme := Theme.new()
var marker := ColorRect.new()
var field := Control.new()
var views := {}
var spirits := {}
var first_column := 0
var previous_page := Button.new()
var next_page := Button.new()
var captions := {}
var headers := [null, null]
var strips := [null,null]
var show_strips := false
var journal := RichTextLabel.new()
var heading: Label
var info: Label
var step_button: Button
var auto_button: Button
var cycle_button: Button
var printed := 0

var selected: Simulation.Unit
var hand_scroll := ScrollContainer.new()
var hand_grid := GridContainer.new()
var empty_hand: Label
var hand_tab := Button.new()
var log_tab := Button.new()
var recall_button := Button.new()
var timing := CheckButton.new()
var confirm := ConfirmationDialog.new()
var slots: Array[Button] = []
var show_log := false
var blocks_button := Button.new()
var inventory := preload("res://Scenes/Combat/block_inventory.gd").new()


func _ready() -> void:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Segoe UI", "Arial", "DejaVu Sans"])
	interface_theme.default_font = font
	interface_theme.default_font_size = 14
	add_child(ui)
	ui.set_anchors_preset(Control.PRESET_CENTER)
	ui.position = size / 2 - Vector2(480, 270)
	ui.size = Vector2(960, 540)
	heading = _label("Проверка колод", Rect2(18, 5, 625, 40), GOLD, 21)
	for team in 2:
		var y := 259 if team == 0 else 48
		_panel(Rect2(12, y, 642, 207), "1b202b" if team == 0 else "271b29")
		headers[team] = preload("res://Scenes/Combat/avatar_view.gd").new()
		_place(headers[team],Rect2(21,y,628,49))
		strips[team] = preload("res://Scenes/Combat/prepared_strip.gd").new()
		_place(strips[team],Rect2(21,y+49,628,46))
		strips[team].chosen.connect(_select_prepared)
	_panel(Rect2(664,52,284,412), "211a2c")
	_build_hand()
	journal.scroll_following = true
	journal.selection_enabled = true
	journal.add_theme_font_size_override("normal_font_size", 13)
	journal.add_theme_constant_override("line_separation", 4)
	_place(journal, Rect2(677,64,264,388))
	field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marker.color = GOLD
	marker.size = Vector2(100,132)
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(marker, Rect2(0,0,100,132))
	_place(field, Rect2(0,0,660,465))
	step_button = _button("Шаг", 12, _step, 61)
	cycle_button = _button("До конца цикла", 79, _cycle)
	auto_button = _button("Автобой", 210, _toggle, 93)
	_button("Заново", 309, _reset, 90).tooltip_text = "Повторить бой с теми же оболочками"
	_button("Новый забег", 405, _ask_new_run, 134)
	new_run_dialog.title = "Новый забег"
	new_run_dialog.dialog_text = "Заменить сохранённые оболочки этого забега?\nШаблоны будут разыграны заново. Готовые карты сохранят свои значения."
	new_run_dialog.ok_button_text = "Начать"
	new_run_dialog.cancel_button_text = "Отмена"
	new_run_dialog.confirmed.connect(_new_run)
	ui.add_child(new_run_dialog)
	info = _label("", Rect2(550,472,398,52), GOLD, 14)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_place(blocks_button,Rect2(465,9,189,35))
	blocks_button.pressed.connect(_open_inventory)
	inventory.theme = interface_theme
	add_child(inventory)
	inventory.set_anchors_preset(Control.PRESET_CENTER)
	inventory.position = ui.position
	inventory.hide()
	inventory.finished.connect(_close_inventory)
	previous_page.text = "◀"
	next_page.text = "▶"
	previous_page.pressed.connect(_page.bind(-1))
	next_page.pressed.connect(_page.bind(1))
	_place(previous_page,Rect2(378,9,38,35))
	_place(next_page,Rect2(420,9,38,35))
	if not shell_save_slot.is_empty():
		shell_path = "user://shells_%s_%d.save" % [shell_save_slot.validate_filename(), battle_seed]
	shells = Simulation.ShellRun.new(_seed_value())
	if not shell_path.is_empty() and FileAccess.file_exists(shell_path):
		var error := shells.restore(shell_path)
		if error != OK:
			shell_error = "Ошибка чтения оболочек. Сохранение не изменено. " + error_string(error)
	_reset()


func _place(node: Control, rect: Rect2) -> void:
	if node != field: node.theme = interface_theme
	ui.add_child(node)
	node.position = rect.position
	node.size = rect.size


func _panel(rect: Rect2, fill: String) -> void:
	var panel := ColorRect.new()
	panel.color = Color(fill)
	_place(panel, rect)


func _label(value: String, rect: Rect2, color: Color, pixels: int) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size",pixels)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(label, rect)
	return label


func _button(value: String, x: int, callback: Callable, width := 125) -> Button:
	var button := Button.new()
	button.text = value
	button.pressed.connect(callback)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_color_override("font_color", GOLD)
	_place(button, Rect2(x,479,width,40))
	return button


func _seed_value() -> int:
	return battle_seed if battle_seed != 0 else randi()


func _ask_new_run() -> void:
	playing = false
	new_run_dialog.popup_centered()


func _new_run() -> void:
	shells = Simulation.ShellRun.new(_seed_value())
	shell_error = ""
	_reset()


func _reset() -> void:
	first_column = 0
	playing = false
	selected = null
	show_log = false
	journal.clear()
	printed = 0
	sim = Simulation.new()
	sim.setup([player_deck, enemy_deck], [player_hp, enemy_hp], enemy_starts,
		_seed_value(), suicide_at_end, reduction_per_card, manual_setup,
		[player_avatar, enemy_avatar], fatigue_threshold, shells)
	if shells.dirty and not shell_path.is_empty() and shell_error.is_empty():
		var error := shells.save(shell_path)
		if error != OK: shell_error = "Не удалось сохранить оболочки. " + error_string(error)
	if not shell_error.is_empty():
		sim.history.append(shell_error)
		push_warning(shell_error)
	show_strips = not sim.specials[0].is_empty() or not sim.specials[1].is_empty() or sim.hand.any(func(u): return u.card.card_type >= 2)
	_rebuild()
	_refresh()
	if not shell_error.is_empty(): info.text = shell_error


func _refresh() -> void:
	var done := not sim.result.is_empty()
	if done or sim.planning: playing = false
	heading.text = "Цикл %d   ·   %s" % [sim.cycle, sim.result if done else "первым ходит " + sim.SIDES[sim.first].to_lower()]
	for team in 2:
		headers[team].update_avatar(sim,team,TEAM[team])
		strips[team].visible = show_strips
		if show_strips: strips[team].refresh(sim,team,selected,TEAM[team])
	var marked := selected if sim.planning else sim.active
	marker.visible = views.has(marked) and marked.hp > 0
	_layout_field(marked)
	for u in views:
		var card: CardView = views[u]
		card.hp = u.hp
		card.armor_stacks = u.armor
		var label: Label = captions[u]
		label.text = u.tag() + "  " + (u.title if u.hp > 0 else "выбыла")
		var effects := PackedStringArray()
		if not u.ready(): effects.append("Нет ядра")
		card.statuses = u.statuses
		var spirit := sim.companion(u)
		card.battle_cycle = sim.cycle
		card.action_count = u.count
		card.summon_gain = spirit.paid_power if spirit and Simulation.CATALOG.op(u.block("action")) == "action.summon" else -1.0
		if spirit: effects.append("Дух → %d" % (spirit.pos+1))
		if u.deployed or u.skip or u.pause >= sim.cycle: effects.append("Пауза")
		if effects and u.hp > 0:
			if show_strips: label.text = u.tag() + " · " + " · ".join(effects)
			else: label.text += "\n" + " · ".join(effects)
		label.modulate = GOLD if sim.active == u else TEAM[u.side]
		card.modulate = Color(1.3,1.22,1) if sim.active == u else Color.WHITE
	while printed < sim.history.size():
		var line: String = sim.history[printed]
		journal.push_color(GOLD if line.begins_with("Цикл") or line == sim.result else Color("eee1ef"))
		journal.add_text(line + "\n")
		journal.pop()
		printed += 1
	var blocked := done or (sim.planning and sim.living(0).is_empty())
	auto_button.text = "Начать цикл" if sim.planning else ("Пауза" if playing else "Автобой")
	auto_button.disabled = blocked
	step_button.disabled = blocked or playing
	cycle_button.disabled = blocked or playing
	info.text = sim.result if done else ("Последнее действие · " + sim.active.tag() + "  " + sim.active.title if sim.active else "Наведи на карту для описания способности")
	if sim.active_creature and not done: info.text = "Последнее действие · " + sim.active_creature.tag()
	_planning_ui()


func _start() -> bool:
	if sim.result: return false
	if sim.planning:
		if not sim.commit(): return false
		selected = null
		show_log = false
	return true


func _step() -> void:
	if not _start(): return
	var start := sim.cycle
	sim.step()
	if sim.cycle != start: _rebuild()
	_refresh()


func _cycle() -> void:
	if not _start(): return
	var start := sim.cycle
	while sim.cycle == start and sim.result.is_empty():
		sim.step()
	if sim.cycle != start: _rebuild()
	_refresh()


func _toggle() -> void:
	if not _start(): return
	playing = not playing
	elapsed = step_seconds
	_refresh()


func _process(delta: float) -> void:
	if playing:
		elapsed += delta
		if elapsed >= step_seconds:
			elapsed = 0
			_step()


func _build_hand() -> void:
	_place(hand_tab, Rect2(664,9,140,35))
	_place(log_tab, Rect2(808,9,140,35))
	log_tab.text = "Журнал"
	hand_tab.pressed.connect(_switch_tab.bind(false))
	log_tab.pressed.connect(_switch_tab.bind(true))
	_place(hand_scroll, Rect2(675,61,268,352))
	hand_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	hand_grid.columns = 2
	hand_grid.add_theme_constant_override("h_separation", 8)
	hand_grid.add_theme_constant_override("v_separation", 7)
	hand_scroll.add_child(hand_grid)
	empty_hand = _label("Рука пуста\n\nПеретащи сюда карту\nдля отзыва", Rect2(674,166,264,100), TEAM[0], 14)
	empty_hand.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty_hand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hand_scroll.set_drag_forwarding(Callable(), _can_return, _return_drop)
	hand_grid.set_drag_forwarding(Callable(), _can_return, _return_drop)
	recall_button.text = "Отозвать"
	recall_button.pressed.connect(_request_recall)
	recall_button.set_drag_forwarding(Callable(), _can_return, _return_drop)
	_place(recall_button, Rect2(676,420,260,34))
	timing.text = "В конце"
	timing.toggled.connect(_timing_changed)
	_place(timing, Rect2(676,420,126,34))
	confirm.title = "Отзыв карты"
	confirm.ok_button_text = "Отозвать"
	confirm.cancel_button_text = "Отмена"
	confirm.confirmed.connect(_recall)
	ui.add_child(confirm)
	confirm.theme = interface_theme
	for col in 6:
		var slot := Button.new()
		slot.text = "+\n" + str(col + 1)
		slot.add_theme_font_size_override("font_size", 18)
		slot.pressed.connect(_put.bind(col))
		slot.set_drag_forwarding(Callable(), _can_drop.bind(col), _drop.bind(col))
		slots.append(slot)
		_place(slot, Rect2(25 + col * 104,309,96,128))


func _switch_tab(log_open: bool) -> void:
	show_log = log_open
	_refresh()


func _timing_changed(late: bool) -> void:
	if sim.planning and selected in sim.specials[0] and selected.card.card_type == 2:
		selected.late = late
	_refresh()


func _select_prepared(u: Simulation.Unit, cancel: bool) -> void:
	if not sim.planning or u not in sim.specials[0]: return
	selected = u
	show_log = false
	timing.set_pressed_no_signal(u.late)
	if cancel: _recall()
	else: _refresh()


func _open_inventory() -> void:
	if not sim.planning: return
	ui.hide()
	inventory.open(sim,selected)


func _close_inventory() -> void:
	inventory.hide()
	ui.show()
	selected = inventory.unit
	if selected and selected.card.card_type == 2: timing.set_pressed_no_signal(sim.default_late(selected))
	show_log = false
	_rebuild()
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if sim and sim.planning and event.is_action_pressed("ui_cancel"):
		if inventory.visible:
			_close_inventory()
			return
		selected = null
		_switch_tab(false)


func _card_control(u: Simulation.Unit, parent: Control) -> CardView:
	var card: CardView = CARD.instantiate()
	parent.add_child(card)
	card.set_anchors_preset(Control.PRESET_TOP_LEFT)
	card.apply_definition(u.card)
	card.battle_cycle = sim.cycle
	card.action_count = u.count
	card.max_hp = u.max_hp
	card.hp = u.hp
	card.display_armor(u.armor, u in sim.hand)
	card.gui_input.connect(_input_card.bind(u))
	if parent == field:
		card.set_drag_forwarding(_drag.bind(u,card), _can_drop.bind(u.pos,u.side), _drop.bind(u.pos))
	else:
		card.set_drag_forwarding(_drag.bind(u,card), _can_return, _return_drop)
	return card


func _input_card(event: InputEvent, u: Simulation.Unit) -> void:
	if not sim.planning or not event is InputEventMouseButton or not event.pressed: return
	if event.button_index == MOUSE_BUTTON_RIGHT and u in sim.hand:
		selected = u
		_open_inventory()
	elif event.button_index == MOUSE_BUTTON_RIGHT and u in sim.rows[0]:
		selected = u
		_refresh()
		_request_recall()
	elif event.button_index == MOUSE_BUTTON_LEFT:
		if u.side == 1:
			if selected and selected.card.card_type >= 2: _put(u.pos)
			return
		if u in sim.rows[0] and selected and sim.can_place(selected, u.pos):
			_put(u.pos)
			return
		if selected != u and u.card.card_type == 2: timing.set_pressed_no_signal(sim.default_late(u))
		selected = u
		show_log = false
		_refresh()


func _drag(_point: Vector2, u: Simulation.Unit, source: CardView) -> Variant:
	if not sim.planning or u.side != 0 or u in sim.specials[0]: return null
	var preview: CardView = CARD.instantiate()
	preview.apply_definition(u.card)
	preview.max_hp = u.max_hp
	preview.hp = u.hp
	preview.display_armor(u.armor, u in sim.hand)
	preview.position = Vector2(-48,-64)
	preview.modulate.a = 0.82
	source.set_drag_preview(preview)
	return u


func _can_return(_point: Vector2, data: Variant) -> bool:
	return sim.planning and data is Simulation.Unit and data in sim.rows[0]


func _return_drop(_point: Vector2, data: Variant) -> void:
	selected = data
	_request_recall()


func _can_drop(_point: Vector2, data: Variant, col: int, team := 0) -> bool:
	return data is Simulation.Unit and (team == 0 or data.card.card_type >= 2) and sim.can_place(data, col)


func _drop(_point: Vector2, data: Variant, col: int) -> void:
	if data is Simulation.Unit:
		selected = data
		_put(col)


func _put(col: int) -> void:
	if sim.place(selected, col, timing.button_pressed):
		_changed()


func _request_recall() -> void:
	if not selected or not sim.planning: return
	if selected in sim.specials[0] or sim.cycle == 1:
		_recall()
		return
	confirm.dialog_text = "%s · максимум HP после отзыва %d → %d.\nСтатусы исчезнут. При выходе карта пропустит действие." % [
		selected.title, selected.max_hp, selected.hp]
	if sim.companion(selected):
		confirm.dialog_text += "\nСущество останется на поле с одним стаком и перестанет действовать."
	if sim.living(0).size() == 1:
		confirm.dialog_text += "\n\nПоследняя карта на поле! Отзыв приведёт к поражению."
	confirm.popup_centered()


func _recall() -> void:
	if sim.recall(selected): _changed()


func _changed() -> void:
	selected = null
	_rebuild()
	_refresh()


func _page(delta: int) -> void:
	first_column += delta
	_refresh()


func _spirit_click(event: InputEvent, c: Simulation.Creature) -> void:
	if not sim.planning or not selected: return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if c.side == 0 or selected.card.card_type >= 2: _put(c.pos)


func _layout_field(marked: Simulation.Unit) -> void:
	var all_creatures: Array = sim.creatures[0] + sim.creatures[1]
	for c in spirits.keys():
		if c not in all_creatures:
			spirits[c].hide()
			spirits[c].queue_free()
			spirits.erase(c)
	var width := 6 if sim.manual else 1
	for u in views: width = maxi(width, u.pos + 1)
	for c in all_creatures: width = maxi(width,c.pos+1)
	var visible_count := mini(8,width)
	first_column = clampi(first_column,0,width-visible_count)
	previous_page.visible = width > visible_count
	next_page.visible = previous_page.visible
	previous_page.disabled = first_column == 0
	next_page.disabled = first_column == width-visible_count
	heading.size.x = 355 if previous_page.visible else 625
	heading.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var pitch := minf(104, 624.0 / maxi(visible_count,1))
	var factor := pitch / 104.0
	var gap := (pitch - 96 * factor) * 0.5
	var left := 333.0 - visible_count * pitch * 0.5 + gap
	var inset := 45.0 if show_strips else 64 * (1-factor)
	for col in 6:
		slots[col].size.y = 92 if show_strips else 128
		slots[col].position = Vector2(left + (col-first_column)*pitch,309+inset)
		slots[col].scale = Vector2.ONE * factor
	for u in views:
		var card: CardView = views[u]
		card.visible = u.hp > 0 and u.pos >= first_column and u.pos < first_column + visible_count
		card.scale = Vector2.ONE * factor
		card.position = Vector2(left + (u.pos-first_column)*pitch, (309 if u.side == 0 else 98)+inset)
		var label: Label = captions[u]
		label.visible = card.visible
		label.size.x = pitch
		label.position = card.position + Vector2(-gap,(card.size.y-1)*factor)
		label.size.y = 21 if show_strips else 30
		label.add_theme_font_size_override("font_size",10 if show_strips else 11)
	if marker.visible:
		marker.visible = views[marked].visible
		marker.position = views[marked].position - Vector2(2,2)
		marker.size = views[marked].size*factor + Vector2(4,4)
	for c in all_creatures:
		if not spirits.has(c):
			var node := preload("res://Scenes/Combat/creature_view.gd").new()
			node.theme = interface_theme
			field.add_child(node)
			node.gui_input.connect(_spirit_click.bind(c))
			spirits[c] = node
		var view: Control = spirits[c]
		view.visible = c.pos >= first_column and c.pos < first_column + visible_count
		var spirit_scale := minf(0.72,factor) if show_strips else factor
		view.scale = Vector2.ONE * spirit_scale
		view.position = Vector2(left+(c.pos-first_column)*pitch + 48*(factor-spirit_scale),(309 if c.side == 0 else 98)+inset)
		view.set_drag_forwarding(Callable(),_can_drop.bind(c.pos,c.side),_drop.bind(c.pos))
		var placeable: bool = c.side == 0 and sim.can_place(selected,c.pos)
		view.refresh(c,sim.active_creature == c,TEAM[c.side],placeable)


func _rebuild() -> void:
	views.clear()
	spirits.clear()
	captions.clear()
	for container in [field, hand_grid]:
		for child in container.get_children():
			child.hide()
			child.queue_free()
	for team in 2:
		for u in sim.living(team):
			var card := _card_control(u, field)
			if show_strips: card.use_short_layout()
			views[u] = card
			var label := Label.new()
			label.theme = interface_theme
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.add_theme_font_size_override("font_size", 11)
			label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			field.add_child(label)
			label.add_theme_constant_override("line_spacing", 0)
			label.size = Vector2(104,30)
			captions[u] = label
	if not sim.manual: return
	for u in sim.hand:
		var box := ColorRect.new()
		box.custom_minimum_size = Vector2(120,164)
		box.set_meta("unit",u)
		box.set_drag_forwarding(Callable(), _can_return, _return_drop)
		hand_grid.add_child(box)
		var card := _card_control(u, box)
		card.position = Vector2(12,5)
		var text := Label.new()
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		text.add_theme_font_size_override("font_size",11)
		text.add_theme_constant_override("line_spacing",0)
		text.text = u.title
		if not u.ready(): text.text += "\n%d★ · не собрана" % u.card.rarity
		if u.card.card_type >= 2:
			text.text += "\n" + ("Ловушка" if u.card.card_type == 3 else "Смертник")
		text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(text)
		text.position = Vector2(0,132)
		text.size = Vector2(120,32)


func _planning_ui() -> void:
	blocks_button.visible = sim.planning
	blocks_button.text = "Блоки · %d" % sim.inventory_size()
	var log_open := show_log or not sim.planning
	journal.visible = log_open
	hand_tab.text = "Рука · %d" % sim.hand.size()
	hand_tab.visible = sim.manual
	hand_tab.disabled = not sim.planning or not log_open
	log_tab.disabled = log_open
	hand_scroll.visible = not log_open
	empty_hand.visible = not log_open and sim.hand.is_empty()
	timing.visible = not log_open and selected != null and selected.card.card_type == 2
	timing.text = "В конце" if timing.button_pressed else "В начале"
	recall_button.visible = not log_open and (selected in sim.rows[0] or selected in sim.specials[0])
	recall_button.disabled = not selected or selected in sim.hand
	recall_button.text = "Вернуть в руку" if selected in sim.specials[0] else "Отозвать"
	recall_button.position.x = 804 if timing.visible else 676
	recall_button.size.x = 132 if timing.visible else 260
	for box in hand_grid.get_children():
		var unit = box.get_meta("unit")
		box.color = Color("855d30") if unit == selected else Color("32263d")
	for i in 6:
		var b := slots[i]
		b.visible = sim.planning and i >= first_column and not sim.at_column(0,i) and not sim.creatures[0].any(func(c): return c.pos == i) and (i < sim.profiles[0].positions or (
			selected and selected.card.card_type >= 2 and i < sim.profiles[1].positions))
		b.disabled = not sim.can_place(selected,i)
		b.text = ("+  " if not b.disabled else "") + str(i+1)
	if not sim.planning: return
	heading.text = "Расстановка   ·   цикл %d" % sim.cycle
	info.text = "Выбери карту в руке и позицию на поле."
	if selected in sim.rows[0]:
		info.text = "Выбери другую позицию для обмена или нажми «Отозвать»."
	elif selected in sim.specials[0]:
		info.text = "Подготовлено · %s. Выбери другую колонку или верни карту в руку." % selected.when_text()
	elif selected:
		if selected.card.card_type >= 2 and not selected.ready():
			info.text = "Сначала заполни блоки карты в руке через ПКМ."
		elif selected.card.card_type >= 2:
			var when := timing.text if selected.card.card_type == 2 else selected.when_text()
			info.text = "%s · выбери колонку для подготовки." % when
		elif sim.living(0).size() >= sim.profiles[0].positions:
			info.text = "Все позиции заняты. Отзови карту правой кнопкой мыши."
		else:
			info.text = "Выбери позицию. ПКМ по карте в руке — сборка."
	elif not sim.living(0).is_empty():
		info.text = "Переставь карты или начни цикл. ПКМ — отзыв."
