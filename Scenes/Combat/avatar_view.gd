extends Control

const Simulation = preload("res://Scripts/Combat/battle_simulation.gd")
const GOLD := Color("ffcf89")
const LIGHT := Color("ece0ef")
var portrait := TextureRect.new()
var title: Label
var health: Label
var bar := ColorRect.new()
var shield: Label
var fatigue: Label
var support: Label
var timer: Label
var protection: Label
var counts: Label


func _ready() -> void:
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_put(portrait,Rect2(0,4,42,42))
	title = _text(50,2,187,14)
	health = _text(50,20,181,12)
	var track := ColorRect.new()
	track.color = Color("100c18")
	_put(track,Rect2(50,40,166,4))
	_put(bar,Rect2(50,40,166,4))
	shield = _text(234,4,100,13)
	fatigue = _text(234,24,120,12)
	protection = _text(349,4,115,13)
	counts = _text(349,24,130,12)
	support = _text(478,4,153,13)
	timer = _text(478,24,153,12)


func _put(node: Control, rect: Rect2) -> void:
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(node)
	node.position = rect.position
	node.size = rect.size


func _text(x: int, y: int, width: int, pixels: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size",pixels)
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_put(label,Rect2(x,y,width,19))
	return label


func update_avatar(sim: Simulation, team: int, color: Color) -> void:
	var profile := sim.profiles[team]
	var hp: int = sim.avatars[team]
	var maximum := sim.max_health[team]
	var n := sim.living(team).size()
	var prepared: int = sim.specials[team].filter(func(u): return not u.spent).size()
	portrait.texture = profile.portrait
	title.text = sim.SIDES[team] + " · " + profile.title
	if team == 1: title.text += " · Рука %d" % sim.enemy_hand.size()
	title.modulate = color
	health.text = "%d / %d HP" % [hp,maximum]
	if profile.power_bonus: health.text += "    Сила +%d" % profile.power_bonus
	bar.color = color
	bar.size.x = 166.0 * hp / maximum
	shield.text = "Броня  %d" % sim.shield()
	shield.modulate = Color("b7ddff")
	fatigue.text = "Усталость  %d" % -sim.fatigue_damage()
	fatigue.modulate = Color("ff8b80") if sim.fatigue_damage() else LIGHT
	protection.text = "Защита  %d%%" % roundi(sim.defense * 100 * n)
	counts.text = "Поле %d/%d  ·  духи %d" % [n,profile.positions,sim.creatures[team].size()]
	support.modulate = GOLD if sim.support_team == team else color
	support.text = "Без поддержки"
	timer.text = ""
	if sim.next_support[team]:
		var effect := "+%d HP" if profile.effect == Simulation.Avatar.Support.HEAL else "+%d брони"
		support.text = (effect % profile.amount) + "  ×  %d" % profile.targets
		timer.text = "В этом цикле" if sim.next_support[team] == sim.cycle else "Цикл %d" % sim.next_support[team]
		if sim.support_team == team: timer.text = "Срабатывание"
		if sim.result: timer.text = "Бой окончен"
	tooltip_text = profile.description() + "\nУрон сначала снижается за карты на поле, затем вычитается броня.\nУсталость в конце цикла обходит защиту."
	tooltip_text += "\nПодготовлено ловушек и смертников — %d" % prepared
	if team == 1:
		tooltip_text += "\nВ руке врага — %d. Заполняет свободные позиции между циклами." % sim.enemy_hand.size()
