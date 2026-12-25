extends Control
## A side's armed cards, independent of the six positions used by combatants.
signal chosen(unit, cancel)
const Simulation = preload("res://Scripts/Combat/battle_simulation.gd")
const CATALOG = preload("res://Resources/Combat/block_catalog.tres")
const COLORS := [Color("ffce89"), Color("caa4ff"), Color("86d8ee")]
const EVENTS := {
	"trigger.damaged":"Ловушка · урон", "trigger.healed":"Ловушка · лечение",
	"trigger.death":"Ловушка · гибель", "trigger.cycle_start":"Ловушка · начало", "trigger.cycle_end":"Ловушка · конец"
}
var scroll := ScrollContainer.new()
var line := HBoxContainer.new()
var summary := Label.new()
var empty := Label.new()
var buttons := {}
var preview: CardView = preload("res://Scenes/Combat/card_view.tscn").instantiate()


func _ready() -> void:
	add_child(preview)
	preview.hide()
	add_child(summary)
	summary.position = Vector2(0,1)
	summary.add_theme_font_size_override("font_size",11)
	add_child(empty)
	empty.text = "Нет подготовленных карт"
	empty.position = Vector2(88,9)
	empty.add_theme_font_size_override("font_size",12)
	empty.modulate = Color("aa9cb6")
	add_child(scroll)
	scroll.position = Vector2(78,0)
	scroll.size = Vector2(548,46)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.get_h_scroll_bar().custom_minimum_size.y = 6
	line.add_theme_constant_override("separation",4)
	scroll.add_child(line)


func _group(u: Simulation.Unit) -> int:
	if u.card.card_type == 3: return 1
	return 2 if u.late else 0


func _ordered(a: Simulation.Unit, b: Simulation.Unit) -> bool:
	if _group(a) != _group(b): return _group(a) < _group(b)
	if a.card.card_type == 3 and a.pos != b.pos: return a.pos < b.pos
	return a.preparation < b.preparation


func _button(u: Simulation.Unit) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(134,34)
	button.clip_text = true
	button.focus_mode = Control.FOCUS_NONE
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_size_override("font_size",11)
	button.icon = CATALOG.icons.get(u.block("action"))
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	button.pressed.connect(func(): chosen.emit(u,false))
	button.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			chosen.emit(u,true))
	line.add_child(button)
	buttons[u] = button
	return button


func _style(tint: Color, lit: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = tint.darkened(0.56 if lit else 0.81)
	style.border_color = tint if lit else tint.darkened(0.45)
	style.set_border_width_all(1)
	style.border_width_left = 3
	style.set_corner_radius_all(3)
	style.content_margin_left = 6
	style.content_margin_top = 0
	style.content_margin_bottom = 0
	return style


func refresh(sim: Simulation, team: int, selected: Simulation.Unit, tint: Color) -> void:
	var cards: Array = sim.specials[team].duplicate()
	cards.sort_custom(_ordered)
	var sleeping: int = sim.sleeping[team].size()
	summary.text = "Готовы  %d\nСпят  %d" % [cards.size(),sleeping]
	summary.modulate = tint
	var names := PackedStringArray()
	for u in sim.sleeping[team]: names.append(u.title)
	summary.tooltip_text = "Спят до конца боя\n" + "\n".join(names) if sleeping else "Карты вне обычных позиций"
	summary.mouse_filter = Control.MOUSE_FILTER_STOP
	var active := sim.active
	if active and active.side == team and active.spent: cards.push_front(active)
	empty.visible = cards.is_empty()
	for u in buttons.keys():
		if u not in cards:
			line.remove_child(buttons[u])
			buttons[u].queue_free()
			buttons.erase(u)
	var counts := [0,0,0]
	for i in cards.size():
		var u: Simulation.Unit = cards[i]
		var b: Button = buttons[u] if buttons.has(u) else _button(u)
		if b.get_index() != i: line.move_child(b,i)
		var group := _group(u)
		if not u.spent: counts[group] += 1
		var accent: Color = COLORS[group]
		var current := u == active or u == selected or u.queued
		var timing: String = EVENTS.get(u.block("trigger"),u.when_text())
		var target: String = CATALOG.titles.get(u.block("target"),"")
		var column := ""
		if CATALOG.opposite(u.block("target")):
			column = " → " + ("В" if team == 0 else "И") + str(u.pos + 1)
			target += column
		var order := str(counts[group]) + ". " if group != 1 else ""
		if u.spent: timing = "Сработала" if group == 1 else "Сработал"
		elif u.queued: timing = "В очереди"
		var prefix := ("" if u.spent else order)
		var name_limit := 11 if column else 16
		var display := u.title if u.title.length() <= name_limit else u.title.left(name_limit-1) + "…"
		b.text = "%s%s%s\n%s" % [prefix,display,column,timing]
		b.add_theme_stylebox_override("normal",_style(accent,current))
		b.add_theme_stylebox_override("hover",_style(accent,true))
		b.add_theme_color_override("font_color",Color.WHITE if current else accent)
		var kind := "Ловушка" if group == 1 else "Смертник"
		if not b.has_meta("ability"):
			preview.apply_definition(u.card)
			b.set_meta("ability",preview.get_tooltip())
		b.tooltip_text = "%s · %s\n%s · %s\n%s" % [kind,u.title,u.when_text(),target,b.get_meta("ability")]
		if team == 0 and sim.planning:
			b.tooltip_text += "\nЛКМ — выбрать, ПКМ — вернуть в руку."
		if u == active or selected == u: _reveal.call_deferred(u)


func _reveal(u: Simulation.Unit) -> void:
	if buttons.has(u): scroll.ensure_control_visible(buttons[u])
