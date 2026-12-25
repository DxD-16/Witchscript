extends Control

const Simulation = preload("res://Scripts/Combat/battle_simulation.gd")
const CATALOG = preload("res://Resources/Combat/block_catalog.tres")
const GOLD := Color("ffcf89")
var creature: Simulation.Creature
var accent: Color
var highlighted := false
var hit := false
var previous := 0
var icon := TextureRect.new()
var title := Label.new()
var counter := Label.new()
var caption := Label.new()


func _ready() -> void:
	size = Vector2(96,152)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_put(icon,Rect2(32,36,32,32))
	_put(title,Rect2(0,0,96,22),12)
	_put(counter,Rect2(0,86,96,27),19)
	_put(caption,Rect2(0,111,96,40),11)


func _put(node: Control, rect: Rect2, pixels := 0) -> void:
	add_child(node)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.position = rect.position
	node.size = rect.size
	if node is Label:
		node.add_theme_font_size_override("font_size",pixels)
		node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		node.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


func refresh(c: Simulation.Creature, current: bool, color: Color, can_place: bool) -> void:
	creature = c
	hit = previous > c.stacks and not current
	previous = c.stacks
	highlighted = current
	accent = GOLD if current else color
	var owner := c.master
	var location := ("И" if c.side == 0 else "В") + str(c.pos+1)
	var origin := owner.tag() if owner.pos >= 0 and not owner.spent else "вне поля"
	title.text = location + " · Дух"
	title.modulate = accent
	icon.texture = CATALOG.icons[c.action]
	icon.modulate.a = 0.55 if c.dormant else 1.0
	counter.text = "%d ст." % c.stacks
	counter.modulate = Color("ff9684") if hit else GOLD
	caption.text = CATALOG.titles[c.action] + "\n" + ("Бездействует" if c.dormant else "От " + origin)
	if can_place: caption.text = "Разместить +\nСдвинуть духа"
	caption.modulate = accent
	tooltip_text = "%s\n%s %s · сила %s\nЦель — %s\nПризыватель — %s (%s)\nОсталось стаков — %d" % [
		c.tag(),CATALOG.titles[c.action],"I".repeat(c.rank),str(snappedf(owner.power() + c.paid_power,0.01)),
		CATALOG.titles.get(owner.block("target"),"—"),owner.title,origin,c.stacks]
	if c.dormant: tooltip_text += "\nНе действует, но может получать урон."
	elif owner.spent:
		caption.text = CATALOG.titles[c.action] + "\nСамостоятельно"
		tooltip_text += "\nСо следующего цикла ходит после обычных карт."
	else: tooltip_text += "\nХодит вместо призывателя."
	if can_place: tooltip_text += "\nМожно занять эту позицию. Дух сдвинется вправо."
	queue_redraw()


func _draw() -> void:
	if not creature: return
	var center := Vector2(48,53)
	draw_rect(Rect2(3,0,90,150),Color("171221"))
	draw_rect(Rect2(3,0,90,150),accent if highlighted else accent.darkened(0.6),false,2)
	draw_circle(center,30,accent.darkened(0.78))
	draw_arc(center,31,0,TAU,36,accent,2)
	for direction in [-1,1]:
		var x: int = 48 + direction * 33
		draw_colored_polygon(PackedVector2Array([Vector2(x,45),Vector2(x+direction*7,53),Vector2(x,61)]),accent)
	for i in creature.rank:
		draw_rect(Rect2(48 - 3*creature.rank + 6*i,72,4,2),GOLD)
