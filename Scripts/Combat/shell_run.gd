extends RefCounted
## Persistent shell snapshots. Never retain mutable combat objects in a run.

const VERSION := 1
var _rng := RandomNumberGenerator.new()
var _run_id := Crypto.new().generate_random_bytes(16).hex_encode()
var _owned := {}
var _bindings := {}
var dirty := false


func _init(seed_value: int) -> void:
	_rng.seed = hash(["shells", seed_value])


## Each acquisition gets its own ID, including identical copies of a fixed card.
func acquire(template: CardDefinition) -> String:
	var card: CardDefinition = template.duplicate()
	if card.is_template(): card.generate_shell(_rng)
	var id := "%s-%d" % [_run_id, _owned.size() + 1]
	_owned[id] = {
		"rarity": card.rarity, "card_type": card.card_type, "manual": card.manual_stats,
		"max_hp": card.max_hp, "power": card.power, "armor": card.armor,
		"stacks": card.armor_stacks, "third": card.third_slot, "roll": card.roll.duplicate(true)
	}
	dirty = true
	return id


## Return a fresh working copy. Auras, recall and block edits cannot change the snapshot.
func instantiate_card(id: String, template: CardDefinition) -> CardDefinition:
	var saved: Dictionary = _owned[id]
	var card: CardDefinition = template.duplicate()
	card.shell_id = id
	card.card_type = saved.card_type
	card.rarity = saved.rarity
	card.manual_stats = saved.manual
	card.roll = saved.roll.duplicate(true)
	card.max_hp = saved.max_hp
	card.hp = saved.max_hp
	card.power = saved.power
	card.armor = saved.armor
	card.armor_stacks = saved.stacks
	card.third_slot = saved.third
	card.block_ids = template.block_ids.duplicate()
	card.block_ranks = template.block_ranks.duplicate()
	return card


## Bind a deck entry by source and occurrence, never by current hand/field position.
func deal(deck: DeckDefinition, team: int, reserve: bool) -> Array[CardDefinition]:
	var copies: Array[CardDefinition] = []
	var counts := {}
	var source := deck.reserve_shells if reserve else deck.cards
	for template in source:
		if not template: continue
		var path := template.resource_path
		if path.is_empty(): path = str(template.get_instance_id())
		var key := str([team, deck.resource_path, reserve, path, template.card_type,
			template.rarity, template.manual_stats, template.is_template()])
		counts[key] = counts.get(key, 0) + 1
		var entry := key + "#" + str(counts[key])
		if not _bindings.has(entry): _bindings[entry] = acquire(template)
		copies.append(instantiate_card(_bindings[entry], template))
	return copies


func save(path: String) -> Error:
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if not file: return FileAccess.get_open_error()
	file.store_var([VERSION, _run_id, _rng.state, _owned, _bindings])
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK: return error
	error = DirAccess.rename_absolute(ProjectSettings.globalize_path(temp), ProjectSettings.globalize_path(path))
	if error == OK: dirty = false
	return error


func restore(path: String) -> Error:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file: return FileAccess.get_open_error()
	var data = file.get_var(false)
	if not data is Array or data.size() != 5 or data[0] != VERSION or not data[1] is String \
			or not data[2] is int or not data[3] is Dictionary or not data[4] is Dictionary:
		return ERR_FILE_CORRUPT
	for id in data[4].values():
		if not data[3].has(id): return ERR_FILE_CORRUPT
	for item in data[3].values():
		if not item is Dictionary or not item.has_all(["card_type","rarity","manual","max_hp","power","armor","stacks","third","roll"]):
			return ERR_FILE_CORRUPT
	_run_id = data[1]
	_rng.state = data[2]
	_owned = data[3]
	_bindings = data[4]
	dirty = false
	return OK
