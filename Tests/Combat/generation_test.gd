extends SceneTree

const Battle = preload("res://Scripts/Combat/battle_simulation.gd")
const Gallery = preload("res://Scenes/Combat/card_gallery.tscn")


func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 900
	var hp_ranges := [[14,18], [19,25], [26,32], [33,40], [41,50]]
	var powers := [8,10,12,15,18]
	var defenses := [0,4,7,10,13]
	var limits := [[0.7, 1.0], [1.1, 1.7], [1.8, 2.6], [2.7, 3.9], [4.0, 6.0]]
	var card := CardDefinition.new()
	var slots := {}
	for stars in range(1, 6):
		card.rarity = stars
		var seen := {}
		var hp_seen := {}
		for i in 120:
			card.generate_shell(rng, true)
			var roll := card.roll
			assert(roll.multiplier >= limits[stars-1][0] and roll.multiplier <= limits[stars-1][1])
			var bounds: Array = hp_ranges[stars-1]
			assert(roll.base_hp >= bounds[0] and roll.base_hp <= bounds[1])
			hp_seen[roll.base_hp] = true
			var bases := {"max_hp":roll.base_hp, "power":powers[stars-1], "armor":defenses[stars-1]}
			assert(roll.base == bases[roll.stat])
			for field in bases:
				var expected: int = bases[field]
				if field == roll.stat: expected = roundi(expected * roll.multiplier)
				assert(card.get(field) == expected)
			assert(card.armor_stacks == [0,2,2,3,3][stars-1] and card.hp == card.max_hp)
			seen[roll.stat] = true
			if stars == 3:
				slots[card.third_slot] = true
				assert(card.active_slots().has("cost") == (card.third_slot == 1))
			var state := rng.state
			card.generate_shell(rng)
			assert(state == rng.state)
		assert(seen.size() == (2 if stars == 1 else 3))
		assert(hp_seen.size() == hp_ranges[stars-1][1] - hp_ranges[stars-1][0] + 1)
		if stars == 1: assert(not seen.has("armor"))
	assert(slots.size() == 2)
	for kind in [2, 3]:
		card.card_type = kind
		for stars in range(1, 6):
			card.rarity = stars
			for i in 50:
				card.generate_shell(rng, true)
				assert(card.roll.stat == "power" and card.power == roundi(powers[stars-1] * card.roll.multiplier))
				assert(card.max_hp >= hp_ranges[stars-1][0] and card.max_hp <= hp_ranges[stars-1][1])
				assert(card.armor == defenses[stars-1] and card.armor_stacks == 0)
	card.card_type = 1
	card.generate_shell(rng)
	assert(not card.roll.power_only and card.armor_stacks == 3)
	card.manual_stats = true
	card.armor_stacks = 7
	assert(card.duplicate().armor_stacks == 7)
	var deck := DeckDefinition.new()
	var template := CardDefinition.new()
	template.rarity = 3
	template.block_ids = {"boost":"boost.first_strike", "cost":"cost.blood"}
	template.block_ranks = {"boost":2,"cost":2}
	deck.cards.assign([template, template])
	var sim := Battle.new()
	sim.setup([deck, deck], [100,100], false, 12, false, 0.1, true)
	assert(template.roll.is_empty() and sim.hand[0].card.roll != sim.hand[1].card.roll)
	assert(not sim.rows[1][0].card.roll.is_empty())
	assert(sim.inventory_size() == 2 and template.block_ids.size() == 2)
	var replay := Battle.new()
	replay.setup([deck, deck], [100,100], false, 12, false, 0.1, true)
	for i in 2:
		var instance: CardDefinition = sim.hand[i].card
		assert(instance.roll == replay.hand[i].card.roll)
		assert(instance.third_slot == replay.hand[i].card.third_slot)
		assert(instance.block_ids.size() == 1)
		assert(instance.block_ids.has("cost") == (instance.third_slot == 1))
		var inactive := "boost.first_strike" if instance.third_slot == 1 else "cost.blood"
		assert(sim.inventory[inactive].y > 0)
	var gallery := Gallery.instantiate()
	root.add_child.call_deferred(gallery)
	await process_frame
	await process_frame
	gallery._select_card(gallery.cards[2])
	var view: CardView = gallery.current
	assert(view.roll.stat == "power" and not view.get_node("Armor").visible)
	gallery.type_picker.item_selected.emit(0)
	assert(view.armor_stacks == 2 and view.get_node("Armor").visible)
	gallery.type_picker.item_selected.emit(3)
	assert(view.roll.stat == "power" and view.armor_stacks == 0)
	gallery._reroll()
	var saved := view.to_definition()
	var path := "res://.godot/test_generation_%s.tres" % Time.get_ticks_usec()
	assert(ResourceSaver.save(saved, path) == OK)
	var loaded: CardDefinition = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	loaded.generate_shell(rng)
	assert(loaded.roll.stat == saved.roll.stat and loaded.third_slot == saved.third_slot)
	assert(is_equal_approx(loaded.roll.multiplier, saved.roll.multiplier))
	assert(loaded.roll.base == saved.roll.base and loaded.roll.rarity == saved.roll.rarity)
	assert(loaded.roll.base_hp == saved.roll.base_hp)
	assert(loaded.max_hp == saved.max_hp and loaded.power == saved.power and loaded.armor == saved.armor)
	gallery.manual_toggle.button_pressed = true
	assert(not gallery.third_picker.visible and not view.active_slots().has("cost"))
	gallery.type_picker.item_selected.emit(0)
	await process_frame
	assert(gallery.stat_inputs.power.get_parent().is_visible_in_tree())
	assert(gallery.third_picker.visible and not gallery.reroll_button.visible)
	gallery.stat_inputs.power.value = 77
	gallery.third_picker.item_selected.emit(1)
	var unique := view.to_definition()
	unique.generate_shell(rng)
	assert(unique.manual_stats and unique.roll.is_empty() and unique.power == 77 and unique.third_slot == 1)
	gallery.manual_toggle.button_pressed = false
	assert(not view.roll.is_empty())
	gallery.rarity_picker.item_selected.emit(4)
	assert(view.roll.rarity == 5 and view.roll.multiplier >= 4.0)
	gallery._restore()
	assert(view.rarity == 3 and view.roll == gallery.initial[view].roll)
	print("Generation tests passed")
	quit()
