@tool
class_name CardView
extends Control
## Presentation only. The battle model supplies the final numbers.

const SkinResource = preload("res://Resource_init/Combat/card_skin.gd")
const CATALOG = preload("res://Resources/Combat/block_catalog.tres")
const BLOCK_COLORS = preload("res://Scenes/Combat/block_view.gd").COLORS
const PREVIEW = preload("res://Resources/Combat/ability_preview.tres")
const SLOTS := ["trigger", "action", "summon_action", "target", "boost", "cost", "side"]
const CARD_FIELDS := ["card_type", "rarity", "manual_stats", "roll", "third_slot", "power", "max_hp", "hp",
	"armor", "armor_stacks", "show_armor", "portrait", "skin", "shot_timing", "anchor_column"]
enum CardType { ATTACKER, SPECIAL, SUICIDE, TRAP }

@export_enum("Из настроек боя", "В начале", "В конце") var shot_timing := 0
@export_range(0,6) var anchor_column := 0

@export var skin: SkinResource:
	set(value):
		if skin and skin.changed.is_connected(_refresh):
			skin.changed.disconnect(_refresh)
		skin = value
		if skin:
			skin.changed.connect(_refresh)
		_refresh()

@export_enum("Атакующая", "Специальная", "Смертник", "Ловушка") var card_type: int = CardType.ATTACKER:
	set(value):
		card_type = value
		if not manual_stats: armor_stacks = CardDefinition.base_stacks(card_type, rarity)
		_layout_changed()

@export_range(1, 5) var rarity: int = 1:
	set(value):
		rarity = clampi(value, 1, 5)
		if not manual_stats: armor_stacks = CardDefinition.base_stacks(card_type, rarity)
		if not manual_stats and roll.is_empty():
			max_hp = CardDefinition.HP_RANGES[rarity - 1].x
			hp = max_hp
			power = CardDefinition.BASE_POWER[rarity - 1]
			armor = CardDefinition.BASE_ARMOR[rarity - 1]
		_layout_changed()

## Сохранить точные характеристики и выбрать дополнительный слот 3★ вручную.
@export var manual_stats := false:
	set(value):
		manual_stats = value
		if value: roll = {}
		else: armor_stacks = CardDefinition.base_stacks(card_type, rarity)
		_layout_changed()
@export_storage var roll: Dictionary = {}

@export_enum("Усиление", "Цена") var third_slot: int = 0:
	set(value):
		third_slot = value
		_layout_changed()

@export var portrait: Texture2D:
	set(value):
		portrait = value
		_refresh()

## Store IDs, never Inspector indices. Inactive choices are kept for reversible edits.
@export_storage var block_ids: Dictionary[String, String] = {
	"action": "action.attack", "target": "target.opposite"
}:
	set(value):
		block_ids = value.duplicate()
		for key in block_ids:
			if block_ids[key] == "action.apply_status": block_ids[key] = "action.poison"
		_layout_changed()

@export_storage var block_ranks: Dictionary[String, int] = {}:
	set(value):
		block_ranks = value.duplicate()
		_refresh()

@export_group("Stats")
@export_range(1, 9999) var max_hp: int = CardDefinition.HP_RANGES[0].x:
	set(value):
		max_hp = maxi(value, 1)
		_refresh()

@export_range(0, 9999) var hp: int = CardDefinition.HP_RANGES[0].x:
	set(value):
		hp = maxi(value, 0)
		_refresh()

@export_range(0, 999) var power: int = CardDefinition.BASE_POWER[0]:
	set(value):
		power = maxi(value, 0)
		_refresh()

## Show the shield on cards that can use armor.
@export var show_armor: bool = true:
	set(value):
		show_armor = value
		_refresh()

@export_range(0, 99) var armor: int = CardDefinition.BASE_ARMOR[0]:
	set(value):
		armor = maxi(value, 0)
		_refresh()

@export_range(0, 99) var armor_stacks: int = 0:
	set(value):
		armor_stacks = maxi(value, 0)
		_refresh()


func _ready() -> void:
	if not CATALOG.changed.is_connected(_layout_changed):
		CATALOG.changed.connect(_layout_changed)
	_refresh()


func _layout_changed() -> void:
	if Engine.is_editor_hint():
		notify_property_list_changed()
	_refresh()


func to_definition(include_hidden := false) -> CardDefinition:
	var card := CardDefinition.new()
	for field in CARD_FIELDS:
		card.set(field, get(field))
	if include_hidden:
		card.block_ids = block_ids.duplicate()
		card.block_ranks = block_ranks.duplicate()
	else:
		for slot in active_slots():
			var id := get_block_id(slot)
			if not id.is_empty():
				card.block_ids[slot] = id
				card.block_ranks[slot] = get_block_rank(slot)
	return card


func apply_definition(card: CardDefinition, preview := false) -> void:
	in_hand = false
	for field in CARD_FIELDS:
		set(field, card.get(field))
	block_ids = card.block_ids
	block_ranks = card.block_ranks
	if not preview:
		hp = max_hp
		show_armor = true


## In hand show the protection the shell will receive when deployed.
func display_armor(available: int, held: bool) -> void:
	in_hand = held
	show_armor = card_type < 2
	if not held: armor_stacks = available


func displayed_slots() -> Array[String]:
	var slots := active_slots()
	if not slots.has("trigger"):
		slots.push_front("trigger")
	return slots


func available_blocks(slot: String) -> Array[String]:
	if slot not in active_slots():
		return []
	var choices := _choices(slot)
	choices.erase("")
	return choices


func _validate_property(property: Dictionary) -> void:
	if property.name in [&"armor", &"armor_stacks"] and (rarity == 1 or card_type >= 2):
		property.usage = PROPERTY_USAGE_STORAGE
	if property.name in [&"armor_stacks", &"armor", &"max_hp", &"power"] and not manual_stats:
		property.usage |= PROPERTY_USAGE_READ_ONLY
	if property.name == &"shot_timing" and card_type != CardType.SUICIDE:
		property.usage = PROPERTY_USAGE_STORAGE
	if property.name == &"anchor_column" and card_type < CardType.SUICIDE:
		property.usage = PROPERTY_USAGE_STORAGE
	if property.name == &"third_slot" and (rarity != 3 or not manual_stats or card_type >= 2):
		property.usage = PROPERTY_USAGE_STORAGE


func active_slots() -> Array[String]:
	return CardDefinition.slots_for(card_type, rarity, third_slot, block_ids)


func _choices(slot: String) -> Array[String]:
	var ids: Array[String] = [""]
	for id in CATALOG.icons:
		if CardDefinition.fits(slot, id): ids.append(id)
	return ids


func get_block_id(slot: String) -> String:
	if slot == "trigger":
		if card_type == CardType.ATTACKER:
			return "trigger.turn"
		if card_type == CardType.SUICIDE:
			return "trigger.on_play"
	return block_ids.get(slot, "") if slot in active_slots() else ""


func get_block_rank(slot: String) -> int:
	if slot not in active_slots() or get_block_id(slot).is_empty():
		return 0
	return clampi(block_ranks.get(slot, 1), 1, 3)


func set_block(slot: String, id: String, rank: int = 1) -> bool:
	if slot not in active_slots() or id not in _choices(slot) or rank < 1 or rank > 3:
		return false
	block_ids[slot] = id
	block_ranks[slot] = rank
	_layout_changed()
	return true


func _get_property_list() -> Array[Dictionary]:
	var properties: Array[Dictionary] = [
		{"name": "Блоки", "type": TYPE_NIL, "usage": PROPERTY_USAGE_GROUP}
	]
	var slots := active_slots()
	if "trigger" not in slots:
		properties.append({"name": "fixed_trigger", "type": TYPE_STRING,
			"usage": PROPERTY_USAGE_EDITOR | PROPERTY_USAGE_READ_ONLY})
	for slot in slots:
		var options := PackedStringArray(["Пусто"])
		for id in _choices(slot):
			if not id.is_empty():
				var title: String = CATALOG.titles.get(id, id)
				options.append(title.replace(",", " ").replace(":", " "))
		properties.append({"name": slot, "type": TYPE_INT, "hint": PROPERTY_HINT_ENUM,
			"hint_string": ",".join(options), "usage": PROPERTY_USAGE_EDITOR})
		if not get_block_id(slot).is_empty():
			properties.append({"name": slot + "_rank", "type": TYPE_INT,
				"hint": PROPERTY_HINT_ENUM, "hint_string": "I:1,II:2,III:3",
				"usage": PROPERTY_USAGE_EDITOR})
	return properties


func _get(property: StringName) -> Variant:
	var key := String(property)
	if key == "fixed_trigger":
		return "Мой ход" if card_type == CardType.ATTACKER else "При розыгрыше"
	if key in SLOTS:
		return maxi(0, _choices(key).find(block_ids.get(key, "")))
	if key.ends_with("_rank") and key.trim_suffix("_rank") in SLOTS:
		return block_ranks.get(key.trim_suffix("_rank"), 1)
	return null


func _set(property: StringName, value: Variant) -> bool:
	var key := String(property)
	var slot := key.trim_suffix("_rank")
	if slot not in SLOTS:
		return false
	if key != slot:
		block_ranks[slot] = clampi(value, 1, 3)
		_refresh()
		return true
	var ids := _choices(slot)
	if value < 0 or value >= ids.size():
		return false
	return set_block(slot, ids[value], block_ranks.get(slot, 1))


static var stack_font: SystemFont
var battle_cycle := 1
var in_hand := false
var action_count := 0
var summon_gain := -1.0
var statuses: Dictionary = {}:
	set(value):
		statuses = value
		_refresh()


func _get_tooltip(_at_position: Vector2) -> String:
	var description := PREVIEW.describe(self)
	if in_hand and card_type < 2:
		var protection := "Без брони"
		if rarity > 1 and armor_stacks > 0:
			protection = "Броня при выходе — %d × %d ст." % [armor, armor_stacks]
		description = "HP %d/%d · Сила %d\n%s\n\n%s" % [hp, max_hp, power, protection, description]
	for id in statuses:
		var state: Dictionary = statuses[id]
		description += "\n%s ×%d" % [CATALOG.status_name(id),state.stacks]
		if CATALOG.op(id) == "action.dot":
			description += " · урон за тик %d" % maxi(1,roundi(state.tick))
		elif CATALOG.op(id) == "action.weakness":
			description += " · сила −%d%%" % CATALOG.entries[id].weakness_percent
		elif CATALOG.op(id) == "action.freeze":
			description += " · пропуск одной активации за стак"
		elif CATALOG.op(id) == "action.break_armor":
			description += " · защита и восстановление отключены"
	return description


func _make_custom_tooltip(for_text: String) -> Object:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("191322")
	style.border_color = Color("bd8e53")
	style.set_border_width_all(1)
	style.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	panel.add_child(column)
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Segoe UI", "Arial", "DejaVu Sans"])
	for line in for_text.split("\n"):
		var label := Label.new()
		var header := column.get_child_count() == 0
		label.add_theme_font_override("font", font)
		label.add_theme_font_size_override("font_size", 16 if header else 13)
		label.add_theme_color_override("font_color", Color("ffd48a") if header else Color("f1e9da"))
		label.custom_minimum_size.x = 300
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.text = line
		column.add_child(label)
	return panel


func _refresh() -> void:
	if not is_node_ready():
		return

	var has_frame: bool = skin != null and skin.frames.size() >= rarity
	$Frame.texture = skin.frames[rarity - 1] if has_frame else null
	$Portrait.texture = portrait
	if not $Blocks.draw.is_connected(_draw_blocks):
		$Blocks.draw.connect(_draw_blocks)
	$Blocks.queue_redraw()
	$Power.text = str(roundi(PREVIEW.effective_power(power,PREVIEW.weakness(statuses))))
	$Power.modulate = Color("db86ff") if PREVIEW.weakness(statuses) > 0 else Color.WHITE

	$Armor.visible = show_armor and rarity > 1 and card_type < 2
	$Armor/Icon.texture = skin.armor_icon if skin else null
	$Armor/Value.text = "%d×%d" % [armor, armor_stacks]
	var label: Label = $Armor/Value
	var font := label.get_theme_font("font")
	var pixels := 15
	while pixels > 8 and font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x > label.size.x:
		pixels -= 1
	if label.get_theme_font_size("font_size") != pixels:
		label.add_theme_font_size_override("font_size", pixels)
	$Armor.modulate = Color("ff6666") if CATALOG.status_key(statuses,"action.break_armor") else Color.WHITE
	$Armor.modulate.a = 1.0 if armor_stacks > 0 else 0.5

	var bar: TextureProgressBar = $Health
	bar.texture_under = skin.hp_under if skin else null
	bar.texture_progress = skin.hp_fill if skin else null
	bar.texture_over = skin.hp_over if skin else null
	bar.max_value = max_hp
	bar.value = mini(hp, max_hp)
	$HealthText.text = "%d/%d" % [mini(hp, max_hp), max_hp]


## The preparation lanes need a shorter field card. Keep stats at native resolution.
func use_short_layout() -> void:
	custom_minimum_size.y = 92
	size.y = 92
	for child in [$Backing,$Frame,$Portrait]:
		child.size.y -= 36
	for child in [$StatsBackground,$PowerSymbol,$Power,$Armor,$Health,$HealthText]:
		child.position.y -= 36
	$Blocks.size.y = 92
	$Blocks.queue_redraw()


func _block_positions() -> Dictionary[String, Vector2]:
	# Four core positions on the left, three modifier positions on the right.
	var positions: Dictionary[String, Vector2] = {}
	var left := 0
	var right := 0
	for slot in displayed_slots():
		var modifier := slot in ["boost", "cost", "side"]
		positions[slot] = Vector2(69 if modifier else 11, 12 + 19 * (right if modifier else left))
		if modifier:
			right += 1
		else:
			left += 1
	return positions


func slot_at(point: Vector2) -> String:
	var positions := _block_positions()
	for slot in positions:
		if Rect2(positions[slot] - Vector2.ONE, Vector2(18, 19)).has_point(point):
			return slot
	return ""


func _draw_blocks() -> void:
	var layer: Control = $Blocks
	var positions := _block_positions()
	var compact := layer.size.y < 128
	for slot in positions:
		var pos := positions[slot]
		if compact:
			var right := pos.x > 48
			var factor := 0.55 if not right and "summon_action" in positions else 0.72
			var dest := Vector2(74 if right else 10, 7 + (pos.y - 12) * factor)
			layer.draw_set_transform(dest.round(),0,Vector2.ONE * factor)
			pos = Vector2.ZERO
		var id := get_block_id(slot)
		var rank := get_block_rank(slot)
		var color: Color = BLOCK_COLORS["action" if slot == "summon_action" else slot]
		layer.draw_rect(Rect2(pos - Vector2.ONE, Vector2(18, 19)), Color("100c19ef"))
		var icon: Texture2D = CATALOG.icons.get(id)
		if icon:
			layer.draw_texture(icon, pos)
		elif id == "trigger.on_play":
			# Built-in play trigger has no collectible icon.
			for i in 8:
				layer.draw_rect(Rect2(pos + Vector2(4 + i, 1 + i), Vector2(1, 15 - 2 * i)), color)
		else:
			layer.draw_rect(Rect2(pos + Vector2(4, 7), Vector2(8, 2)), color.darkened(0.4))
			layer.draw_rect(Rect2(pos + Vector2(7, 4), Vector2(2, 8)), color.darkened(0.4))
		for i in rank:
			layer.draw_rect(Rect2(pos + Vector2(6 - 2 * (rank - 1) + i * 4, 16), Vector2(3, 1)), color)
	layer.draw_set_transform(Vector2.ZERO)
	if statuses.is_empty(): return
	if not stack_font:
		stack_font = SystemFont.new()
		stack_font.font_names = PackedStringArray(["Segoe UI","Arial","DejaVu Sans"])
		stack_font.font_weight = 800
	var index := 0
	for id in statuses:
		var x := 38 if index == statuses.size()-1 and index % 2 == 0 else 29 + 19 * (index % 2)
		var pos := Vector2(x, 60 - 24 * floori(index / 2.0))
		if compact:
			var width := mini(3,statuses.size() - 3 * floori(index / 3.0))
			var origin_x := 48 - width * 8 + (index % 3) * 16
			layer.draw_set_transform(Vector2(origin_x,28 - 21 * floori(index / 3.0)),0,Vector2(0.83,0.83))
			pos = Vector2.ZERO
		layer.draw_rect(Rect2(pos,Vector2(19,24)), Color("100c19f5"))
		layer.draw_texture(CATALOG.icons[id],pos + Vector2(1,0))
		var count := str(statuses[id].stacks)
		var pixels := 12 if count.length() <= 2 else 9
		var origin := pos + Vector2(0,23)
		layer.draw_string_outline(stack_font,origin,count,HORIZONTAL_ALIGNMENT_CENTER,19,pixels,3,Color("100c19"))
		layer.draw_string(stack_font,origin,count,HORIZONTAL_ALIGNMENT_CENTER,19,pixels)
		index += 1
