extends SceneTree

const Battle = preload("res://Scenes/Combat/battle.tscn")
const Avatar = preload("res://Resource_init/Combat/avatar_definition.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	for manual in [true,false]:
		var game := Battle.instantiate()
		game.manual_setup = manual
		game.shell_save_slot = ""
		game.player_avatar = Avatar.new()
		game.enemy_avatar = Avatar.new()
		game.enemy_avatar.positions = 3
		game.enemy_avatar.power_bonus = 2
		game.player_hp = 1000
		game.enemy_hp = 1000
		var card := CardDefinition.new()
		card.manual_stats = true
		card.rarity = 2
		card.max_hp = 200
		card.power = 4
		card.armor_stacks = 2
		card.block_ids = {"action":"action.attack","target":"target.opposite"}
		game.player_deck = DeckDefinition.new()
		game.enemy_deck = DeckDefinition.new()
		game.player_deck.cards.assign([card])
		game.enemy_deck.cards.assign([card,card,card,card])
		game.enemy_deck.reserve_shells.assign([card,card])
		root.add_child(game)
		var sim = game.sim
		if manual: assert(sim.place(sim.hand[0],0))
		assert(sim.enemy_hand.size()==3 and sim.living(1).size()==3)
		var first = sim.enemy_hand[0]
		var second = sim.enemy_hand[1]
		var survivor = sim.at_column(1,1)
		assert(first.armor==0 and first.card.power==4)
		sim._damage(sim.at_column(1,0),200,true)
		sim._damage(sim.at_column(1,2),200,true)
		assert(sim.living(1)==[survivor] and sim.enemy_hand.size()==3)
		game._cycle()
		assert(sim.living(1)==[first,survivor,second] and sim.enemy_hand.size()==1)
		assert(first.card.power==6 and first.armor==2 and first.deployed)
		assert(game.views.has(first) and game.headers[1].title.text.contains("Рука 1"))
		game._cycle()
		assert(first.count==0 and not first.deployed and survivor.count==2)
		game._cycle()
		assert(first.count==1)
		if not manual:
			sim._damage(first,first.hp,true)
			sim._damage(survivor,survivor.hp,true)
			game._cycle()
			assert(sim.enemy_hand.is_empty() and sim.at_column(1,1)==null)
			assert(sim.at_column(1,2)==second and game.views[second].visible)
		for u in sim.living(1): sim._damage(u,u.hp,true)
		assert(sim.result.begins_with("Победа") and sim.enemy_hand.size()==int(manual))
		game.free()
	print("Enemy hand tests passed")
	quit()
