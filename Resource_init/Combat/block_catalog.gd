@tool
class_name BlockCatalog
extends Resource

const Block = preload("res://Resource_init/Combat/block_definition.gd")
var icons: Dictionary[String, Texture2D] = {}
var titles: Dictionary[String, String] = {}
var entries: Dictionary[String, Block] = {}
var errors := PackedStringArray()
var _watched: Array[Resource] = []

## Добавьте сюда сохранённые ресурсы BlockDefinition. Порядок задаёт порядок в интерфейсе.
@export var blocks: Array[Block] = []:
	set(value):
		blocks = value
		rebuild()
@export_tool_button("Проверить каталог") var check := validate_catalog
@export var categories: Dictionary[String, String] = {}


func validate_catalog() -> void:
	rebuild()
	if errors.is_empty(): print("Каталог проверен. Блоков — ", entries.size())
	for message in errors: push_warning(message)


func _watch(item: Resource) -> void:
	if item and not item.changed.is_connected(rebuild):
		item.changed.connect(rebuild)
		_watched.append(item)


func rebuild() -> void:
	for item in _watched: item.changed.disconnect(rebuild)
	_watched.clear()
	entries.clear()
	icons.clear()
	titles.clear()
	errors.clear()
	for i in blocks.size():
		var b := blocks[i]
		if b == null:
			errors.append("Пустая запись №%d" % (i+1))
			continue
		_watch(b)
		for cond in b.conditions: _watch(cond)
		var id := b.id()
		var problem := b.issue()
		if entries.has(id): problem = "дублирующийся ID"
		if problem:
			errors.append("№%d · %s · %s" % [i+1,id,problem])
			continue
		entries[id] = b
		icons[id] = b.icon
		titles[id] = b.title
	for b in entries.values():
		if b.category() not in ["target","boost","trigger"]: continue
		for cond in b.conditions:
			if cond and cond.test == 3 and cond.status_id and not is_status(cond.status_id):
				errors.append("%s · неизвестный статус %s" % [b.id(), cond.status_id])
	emit_changed()


func op(id: String) -> String:
	return entries[id].mechanic if entries.has(id) else ""


func is_status(id: String) -> bool:
	return entries.has(id) and entries[id].is_status()


func status_name(id: String) -> String:
	var b: Block = entries[id]
	return b.status_title if b.status_title else b.title


func status_key(statuses: Dictionary, mode: String) -> String:
	for id in statuses:
		if op(id) == mode: return id
	return ""


func opposite(id: String) -> bool:
	return entries.has(id) and entries[id].order == 1 and entries[id].team == 0


func tooltip(id: String, rank: int) -> String:
	if not entries.has(id): return id
	return "%s %s\n%s\n%s" % [titles[id], "I".repeat(rank),entries[id].details(rank),id]


func display_name(id: String) -> String:
	var kind := id.get_slice(".", 0)
	return "%s · %s" % [categories.get(kind, kind), titles.get(id, id)]
