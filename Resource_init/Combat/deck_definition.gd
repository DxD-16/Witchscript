@tool
class_name DeckDefinition
extends Resource
## Ordered templates for either side. Repeating a reference adds another copy.
@export var cards: Array[CardDefinition] = []
## Дополнительные карты после Cards. У врага пополняют ряд, у игрока доступны в ручном режиме.
@export var reserve_shells: Array[CardDefinition] = []

const CATALOG = preload("res://Resources/Combat/block_catalog.tres")


func _init() -> void:
	if Engine.is_editor_hint():
		CATALOG.changed.connect(notify_property_list_changed)
## Counts per rank I, II and III. Store stable IDs independently of catalogue order.
@export_storage var spare_blocks: Dictionary[String, Vector3i] = {}:
	set(value):
		spare_blocks = value
		if spare_blocks.has("action.apply_status"):
			spare_blocks["action.poison"] = spare_blocks.get("action.poison",Vector3i.ZERO) + spare_blocks["action.apply_status"]
			spare_blocks.erase("action.apply_status")


func _get_property_list() -> Array[Dictionary]:
	var props: Array[Dictionary] = [{
		"name": "Запас блоков", "type": TYPE_NIL, "usage": PROPERTY_USAGE_GROUP
	}]
	for rank in 3:
		props.append({"name": "Ранг " + "I".repeat(rank + 1), "type": TYPE_NIL,
			"usage": PROPERTY_USAGE_SUBGROUP, "hint_string": "stock_%d_" % rank})
		for id in CATALOG.icons:
			if id == "trigger.turn": continue
			props.append({"name": "stock_%d_" % rank + _stock_label(id),
				"type": TYPE_INT, "hint": PROPERTY_HINT_RANGE, "hint_string": "0,9999,1,or_greater",
				"usage": PROPERTY_USAGE_EDITOR})
	return props


func _stock_label(id: String) -> String:
	return CATALOG.display_name(id).replace("/", " ") + " [" + id + "]"


func _stock_id(key: String) -> String:
	if not key.begins_with("stock_") or key.substr(6,2) not in ["0_", "1_", "2_"]: return ""
	for id in CATALOG.icons:
		if id != "trigger.turn" and _stock_label(id) == key.substr(8): return id
	return ""


func _get(property: StringName) -> Variant:
	var id := _stock_id(property)
	if id.is_empty(): return null
	var counts: Vector3i = spare_blocks.get(id, Vector3i.ZERO)
	return counts[int(String(property)[6])]


func _set(property: StringName, value: Variant) -> bool:
	var id := _stock_id(property)
	if id.is_empty(): return false
	var counts: Vector3i = spare_blocks.get(id, Vector3i.ZERO)
	counts[int(String(property)[6])] = maxi(0, value)
	if counts == Vector3i.ZERO:
		spare_blocks.erase(id)
	else:
		spare_blocks[id] = counts
	emit_changed()
	return true
