extends SceneTree

const Battle = preload("res://Scripts/Combat/battle_simulation.gd")
const Scene = preload("res://Scenes/Combat/battle.tscn")
const Gallery = preload("res://Scenes/Combat/card_gallery.tscn")


func _initialize() -> void:
	call_deferred("_check")


func stats(c: CardDefinition) -> Array:
	return [c.max_hp, c.power, c.armor, c.armor_stacks, c.third_slot, c.roll.duplicate()]


func _check() -> void:
	var gallery := Gallery.instantiate()
	root.add_child(gallery)
	gallery._select_card(gallery.cards[1])
	gallery.rarity_picker.item_selected.emit(2)
	var ready: CardDefinition = gallery.card_library.export_card()
	gallery.template_toggle.button_pressed = true
	var template: CardDefinition = gallery.card_library.export_card()
	assert(template.is_template() and not ready.is_template())
	gallery.manual_toggle.button_pressed = true
	# Godot omits values matching script defaults when writing .tres files.
	gallery.stat_inputs.power.value = 8
	gallery.stat_inputs.max_hp.value = 14
	gallery.stat_inputs.armor.value = 0
	gallery.stat_inputs.armor_stacks.value = 7
	var unique: CardDefinition = gallery.card_library.export_card()
	assert(unique.manual_stats and unique.power == 8 and unique.armor_stacks == 7)
	gallery.free()
	var deck := DeckDefinition.new()
	deck.cards.assign([template,template,ready,ready,unique,unique])
	deck.reserve_shells.assign([template])
	var path := "res://.godot/run-%d" % Time.get_ticks_usec()
	assert(ResourceSaver.save(deck, path + ".tres") == OK)
	var original := Battle.ShellRun.new(97)
	var first := Battle.new()
	var disk: DeckDefinition = ResourceLoader.load(path + ".tres","",ResourceLoader.CACHE_MODE_IGNORE)
	first.setup([disk,disk],[100,100],false,1,false,0.1,true,[],15,original)
	var ids := {}
	var values := []
	for u in first.hand:
		assert(u.card.shell_id != "" and not ids.has(u.card.shell_id))
		ids[u.card.shell_id] = true
		values.append(stats(u.card))
	assert(values[0] != values[1] and values[2] == values[3] and values[4] == values[5])
	assert(values[4] == stats(unique) and values[2] == stats(disk.cards[2]))
	assert(disk.cards[0].is_template())
	var unit = first.hand[0]
	assert(first.place(unit,0))
	unit.hp = 4
	first.cycle = 2
	assert(first.recall(unit) and unit.max_hp == 4)
	unit.card.power += 7
	unit.card.roll.clear()
	assert(original.save(path)==OK)
	var next_id := original.acquire(template)
	var next_values := stats(original.instantiate_card(next_id,template))
	var resumed := Battle.ShellRun.new(999)
	assert(resumed.restore(path)==OK)
	assert(resumed.acquire(template)==next_id and stats(resumed.instantiate_card(next_id,template))==next_values)
	assert(resumed.save(path)==OK)
	var second := Battle.new()
	disk = ResourceLoader.load(path + ".tres","",ResourceLoader.CACHE_MODE_IGNORE)
	second.setup([disk,disk],[100,100],false,234,false,0.1,true,[],15,resumed)
	for i in second.hand.size():
		var copy = second.hand[i].card
		copy.generate_shell(RandomNumberGenerator.new(),true)
		assert(stats(copy)==values[i] and ids.has(copy.shell_id))
		assert(copy.hp==copy.max_hp)
	assert(not resumed.dirty)
	var scene := Scene.instantiate()
	scene.shell_save_slot = ""
	root.add_child(scene)
	scene.shell_path = path + ".scene"
	scene._new_run()
	var id: String = scene.sim.hand[0].card.shell_id
	var fixed := stats(scene.sim.hand[0].card)
	scene._reset()
	assert(scene.sim.hand[0].card.shell_id == id and stats(scene.sim.hand[0].card)==fixed)
	scene.free()
	scene = Scene.instantiate()
	scene.shell_save_slot = ""
	root.add_child(scene)
	assert(scene.shells.restore(path + ".scene")==OK)
	scene._reset()
	assert(scene.sim.hand[0].card.shell_id == id and stats(scene.sim.hand[0].card)==fixed)
	scene._new_run()
	assert(scene.sim.hand[0].card.shell_id != id)
	scene.free()
	for suffix in ["",".tres",".scene"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	print("Shell persistence tests passed")
	quit()
