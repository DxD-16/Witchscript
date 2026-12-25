@tool
class_name CardDefinition
extends Resource
const CATALOG = preload("res://Resources/Combat/block_catalog.tres")
## Reusable card template. Keep combat state on individual instances.

const HP_RANGES := [
	Vector2i(14, 18), Vector2i(19, 25), Vector2i(26, 32),
	Vector2i(33, 40), Vector2i(41, 50)
]
const BASE_POWER := [8, 10, 12, 15, 18]
const BASE_ARMOR := [0, 4, 7, 10, 13]
const ARMOR_STACKS := [0, 2, 2, 3, 3]
const MULTIPLIERS := [
	Vector2(0.7, 1.0), Vector2(1.1, 1.7), Vector2(1.8, 2.6),
	Vector2(2.7, 3.9), Vector2(4.0, 6.0)
]

@export_enum("Атакующая", "Специальная", "Смертник", "Ловушка") var card_type := 0:
	set(value):
		card_type = value
		notify_property_list_changed()
@export_range(1, 5) var rarity := 1:
	set(value):
		rarity = clampi(value, 1, 5)
		notify_property_list_changed()
## Вручную задаются итоговые характеристики и слот 3★. Автоматическая генерация берёт базу по редкости.
@export var manual_stats := false:
	set(value):
		manual_stats = value
		if value: roll = {}
		notify_property_list_changed()
@export_storage var roll: Dictionary = {}
## Only assigned to an owned copy. Never serialize ownership into a template.
var shell_id := ""


func is_template() -> bool:
	return not manual_stats and roll.is_empty() and shell_id.is_empty()

@export_enum("Усиление", "Цена") var third_slot := 0
@export var block_ids: Dictionary[String, String] = {}:
	set(value):
		block_ids = value
		for key in block_ids:
			if block_ids[key] == "action.apply_status": block_ids[key] = "action.poison"
@export var block_ranks: Dictionary[String, int] = {}
## Preview unrolled templates without writing into stats during deserialization.
@export var power: int = BASE_POWER[0]:
	get: return BASE_POWER[rarity - 1] if is_template() else power
@export var max_hp: int = HP_RANGES[0].x:
	get: return HP_RANGES[rarity - 1].x if is_template() else max_hp
@export var armor: int = BASE_ARMOR[0]:
	get: return BASE_ARMOR[rarity - 1] if is_template() else armor
## В ручном режиме можно задать свой запас стаков.
@export var armor_stacks := -1:
	get:
		if card_type >= 2 or rarity == 1: return 0
		if (manual_stats or not shell_id.is_empty()) and armor_stacks >= 0: return armor_stacks
		return base_stacks(card_type, rarity)
@export var portrait: Texture2D
@export var skin: CardSkin
@export_enum("Из настроек боя", "В начале", "В конце") var shot_timing := 0
## Column for automatic preparation, 0 assigns the next column.
@export_range(0,6) var anchor_column := 0

@export_group("Gallery preview")
@export var hp: int = HP_RANGES[0].x:
	get: return max_hp if is_template() else hp
@export var show_armor := true


static func base_stacks(kind: int, stars: int) -> int:
	return 0 if kind >= 2 else ARMOR_STACKS[stars - 1]


func _validate_property(property: Dictionary) -> void:
	if property.name in [&"armor", &"armor_stacks"] and (rarity == 1 or card_type >= 2):
		property.usage = PROPERTY_USAGE_STORAGE
	if property.name in [&"armor_stacks", &"armor", &"max_hp", &"power"] and not manual_stats:
		property.usage |= PROPERTY_USAGE_READ_ONLY
	if property.name == &"third_slot" and (rarity != 3 or not manual_stats or card_type >= 2):
		property.usage = PROPERTY_USAGE_STORAGE


## Keep saved rolls intact. Each new roll starts from the rarity table.
func generate_shell(rng: RandomNumberGenerator, reroll := false) -> void:
	if manual_stats or not shell_id.is_empty(): return
	var power_only := card_type >= 2
	if not roll.is_empty():
		var same_pool: bool = roll.get("power_only", false) == power_only
		if not reroll and roll.rarity == rarity and same_pool: return
	var index := rarity - 1
	var hp_range: Vector2i = HP_RANGES[index]
	var initial_hp := rng.randi_range(hp_range.x, hp_range.y)
	max_hp = initial_hp
	power = BASE_POWER[index]
	armor = BASE_ARMOR[index]
	var stats := ["power"] if power_only else ["max_hp"]
	if not power_only:
		if power > 0: stats.append("power")
		if armor > 0 and armor_stacks > 0: stats.append("armor")
	var stat: String = stats[rng.randi_range(0, stats.size() - 1)]
	var limits: Vector2 = MULTIPLIERS[index]
	var multiplier := rng.randf_range(limits.x, limits.y)
	var base: int = initial_hp if stat == "max_hp" else get(stat)
	roll = {"rarity": rarity, "stat": stat, "base": base, "base_hp": initial_hp,
		"multiplier": multiplier, "power_only": power_only}
	set(stat, maxi(1, roundi(base * multiplier)))
	hp = max_hp
	if rarity == 3: third_slot = rng.randi_range(0, 1) if card_type < 2 else 0


static func slots_for(kind: int, stars: int, third: int, ids: Dictionary) -> Array[String]:
	var slots: Array[String] = []
	if kind in [1, 3]: slots.append("trigger")
	slots.append("action")
	if CATALOG.op(ids.get("action", "")) == "action.summon": slots.append("summon_action")
	slots.append("target")
	if kind >= 2 and stars >= 3:
		slots.append("boost")
	elif stars == 3:
		slots.append("boost" if third == 0 else "cost")
	elif stars >= 4:
		slots.append_array(["boost", "cost"])
	if stars == 5: slots.append("side")
	return slots


static func fits(slot: String, id: String) -> bool:
	var category := "action" if slot == "summon_action" else slot
	return id.get_slice(".", 0) == category and id not in ["trigger.turn", "trigger.on_play"] and not (
		slot == "summon_action" and CATALOG.op(id) == "action.summon")


func active_slots() -> Array[String]:
	return slots_for(card_type, rarity, third_slot, block_ids)


func assembly_error(catalog: Resource) -> String:
	if card_type not in [0, 1, 2, 3] or (rarity == 3 and card_type < 2 and third_slot not in [0, 1]):
		return "Неизвестный тип карты или слот 3★"
	for slot in active_slots():
		var id: String = block_ids.get(slot, "")
		if id.is_empty():
			if slot in ["trigger", "action", "target", "summon_action"]: return "Не заполнен слот " + slot
			continue
		if not catalog.icons.has(id) or not fits(slot, id): return "Недопустимый блок " + id + " в " + slot
		if block_ranks.get(slot, 1) not in [1, 2, 3]: return "Недопустимый ранг " + id
	return ""
