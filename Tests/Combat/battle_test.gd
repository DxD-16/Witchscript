extends SceneTree
## Run with godot --headless --path . --script res://Tests/Combat/battle_test.gd
const BATTLE = preload("res://Scenes/Combat/battle.tscn")


func _initialize() -> void:
	call_deferred("_run")


func _card(hp: int, power: int, armored := false) -> CardDefinition:
	var c := CardDefinition.new()
	c.manual_stats = true
	c.max_hp = hp
	c.power = power
	c.rarity = 2 if armored else 1
	c.armor = 2
	c.armor_stacks = 1
	c.block_ids = {"action":"action.attack", "target":"target.opposite"}
	return c


func _run() -> void:
	var g := BATTLE.instantiate()
	g.shell_save_slot = ""
	g.manual_setup = false
	g.player_avatar = null
	g.enemy_avatar = null
	root.add_child(g)
	g.player_deck = DeckDefinition.new()
	g.enemy_deck = DeckDefinition.new()
	g._reset()
	assert(g.step_button.disabled)
	g.player_hp = 20
	g.enemy_hp = 19
	g.player_deck.cards.assign([_card(12,36)])
	g.enemy_deck.cards.assign([_card(10,2,true), _card(12,24)])
	g._reset()
	g.cycle_button.pressed.emit()
	assert(g.sim.avatars == [13,12] and g.sim.first == 1 and g.sim.shield() == 14)
	g._step()
	assert(g.sim.avatars == [13,0] and g.sim.result.begins_with("Победа"))
	g._reset()
	assert(g.sim.rows[1][0].armor == 1 and g.sim.rows[1][0].hp == 10)
	var a := _card(10,7,true)
	a.rarity = 5
	a.block_ids.side = "side.pierce"
	g.player_deck.cards.assign([a,a])
	g.enemy_deck.cards.assign([a,a])
	g._reset()
	g._step()
	assert(g.sim.rows[1][0].hp == 3 and g.sim.rows[1][0].armor == 1)
	assert(g.sim.rows[1][1].hp == 10 and a.max_hp == 10)
	a.block_ids.clear()
	g._reset()
	for i in 15: g._cycle()
	assert(g.sim.avatars == [20,19])
	g._cycle()
	assert(g.sim.avatars == [19,18])
	a.block_ids = {"action":"action.summon","summon_action":"action.attack","target":"target.opposite"}
	g.enemy_starts = true
	g._reset()
	g._step()
	assert(g.sim.creatures[1][0].stacks == 2 and g.sim.avatars[0] == 19)
	g._toggle()
	g._process(1)
	assert(g.sim.avatars[1] == 19 and g.sim.creatures[1][0].stacks == 1)
	g._toggle()
	g.manual_setup = true
	g.enemy_starts = false
	var source := _card(20,2,true)
	source.armor_stacks = 3
	var shot := _card(20,1)
	shot.card_type = 2
	g.player_deck.cards.assign([source,source,source,source,source,source,source,shot])
	g.enemy_deck.cards.assign([_card(200,3)])
	g.player_hp = 100
	g.enemy_hp = 100
	g._reset()
	var sim = g.sim
	assert(sim.planning and sim.hand.size()==8 and not sim.commit())
	var one = sim.hand[0]
	var two = sim.hand[1]
	var early = sim.hand[7]
	assert(sim.place(early,3,true))
	assert(sim.recall(early) and sim.place(early,0))
	assert(sim.place(one,5) and sim.recall(one) and sim.result.is_empty())
	assert(sim.place(one,5) and not sim.place(two,5))
	assert(sim.place(two,0) and sim.place(one,0))
	assert(sim.at_column(0,5)==two and sim.at_column(0,0)==one)
	assert(sim.commit() and not sim.recall(one) and not sim.place(two,4))
	sim.step()
	assert(sim.active == early and early.spent)
	while not sim.planning: sim.step()
	assert(one.hp==19 and one.armor==2)
	one.hp = 5
	sim._apply_status(two,one,"action.poison",3)
	assert(sim.place(one,4) and one.statuses["action.poison"].stacks==3 and one.armor==2 and not one.deployed)
	assert(sim.recall(one) and one.max_hp==5 and one.armor==0 and one.statuses.is_empty())
	assert(source.max_hp==20 and two.max_hp==20)
	assert(sim.place(one,4) and one.armor==3 and one.deployed)
	assert(sim.commit())
	while not sim.planning: sim.step()
	assert(not one.deployed and one.acted==1 and two.acted==2)
	assert(sim.recall(one) and sim.result.is_empty())
	assert(sim.recall(two) and sim.result.begins_with("Поражение"))
	assert(not sim.commit() and not sim.place(one,0))
	# Identical deck references must have independent loadouts.
	g.player_deck.spare_blocks.assign({"action.summon": Vector3i(1,0,0),
		"action.heal": Vector3i(0,1,0), "action.attack": Vector3i(0,0,1)})
	g.player_deck.cards.assign([source,source,source,shot])
	g.enemy_deck.cards.assign([_card(200,30)])
	g._reset()
	sim = g.sim
	one = sim.hand[0]
	two = sim.hand[1]
	var reserve = sim.hand[2]
	var prepared = sim.hand[3]
	assert(sim.inventory_size()==3)
	assert(not sim.equip(one,"trigger") and not sim.equip(one,"boost","action.heal",2))
	assert(not sim.equip(one,"action","action.heal",1))
	assert(sim.equip(one,"action","action.summon",1))
	assert(not sim.equip(one,"summon_action","action.summon"))
	assert(sim.equip(one,"summon_action","action.heal",2))
	assert(not sim.equip(two,"action","action.heal",2))
	assert(two.block("action")=="action.attack" and source.block_ids.action=="action.attack")
	assert(sim.equip(one,"action","action.attack",3))
	assert(sim.stock("action.summon",1)==1 and sim.stock("action.heal",2)==1)
	assert(not one.card.block_ids.has("summon_action"))
	assert(sim.place(one,0) and sim.place(two,1) and sim.place(prepared,0))
	assert(not sim.equip(one,"action") and not sim.equip(prepared,"action"))
	assert(sim.commit() and not sim.equip(reserve,"action"))
	while not sim.planning: sim.step()
	assert(one.hp==0 and sim.inventory_size()==5)
	assert(sim.stock("action.attack",3)==1 and sim.stock("target.opposite",1)==1)
	assert(sim.equip(reserve,"action","action.attack",3))
	assert(sim.equip(two,"action")==false)
	assert(sim.recall(two) and sim.result.begins_with("Поражение"))
	g._reset()
	assert(g.sim.inventory_size()==3 and g.sim.hand[0].rank("action")==1)
	assert(g.player_deck.spare_blocks["action.attack"].z==1)
	# Avatar support, reserve shells and aura lifetime.
	var demo := BATTLE.instantiate()
	demo.shell_save_slot = ""
	demo.battle_seed = 42
	root.add_child(demo)
	sim = demo.sim
	assert(sim.living(1).size()==6 and sim.enemy_hand.size()==6)
	assert(demo.headers[1].title.text.contains("Рука 6"))
	assert(sim.hand.size()==6 and sim.shield()==15 and sim.fatigue_damage()==0)
	var shells = sim.hand.slice(3)
	for u in shells: assert(not u.ready() and u.card.block_ids.is_empty())
	var held: CardView = demo.hand_grid.get_child(4).get_child(0)
	var expected := "%d×%d" % [shells[1].card.armor, shells[1].card.armor_stacks]
	assert(held.get_node("Armor").visible and held.get_node("Armor/Value").text == expected)
	demo.inventory.open(sim, shells[1])
	var preview: CardView = demo.inventory.preview
	assert(preview.get_node("Armor").visible and preview.get_node("Armor/Value").text == expected)
	assert("Броня при выходе" in preview.get_tooltip() and shells[1].armor == 0)
	demo.inventory.hide()
	assert(sim.equip(shells[1],"trigger","trigger.healed",1))
	assert(sim.equip(shells[1],"action","action.attack",2))
	assert(sim.equip(shells[1],"target","target.opposite",1))
	assert(shells[1].ready() and demo.player_deck.reserve_shells[1].block_ids.is_empty())
	var guard = sim.hand[0]
	var power = guard.card.power
	assert(sim.place(guard,0) and guard.card.power==power+1)
	assert(sim.recall(guard) and guard.card.power==power)
	assert(sim.place(guard,0) and guard.card.power==power+1)
	assert(sim.place(shells[1],1))
	assert(sim.place(shells[0],2))
	demo._cycle()
	assert(sim.cycle==2 and sim.next_support==[2,2])
	guard.hp = 1
	shells[1].hp = 29
	shells[0].hp = 2
	sim.rows[1][0].armor = 0
	sim.rows[1][1].armor = 0
	assert(sim.commit())
	sim.step()
	assert(sim.support_team==1 and sim.rows[1][0].armor==1 and sim.rows[1][1].armor==0)
	sim.step()
	assert(sim.support_team==0 and guard.hp==5 and shells[0].hp==6 and shells[1].hp==29)
	assert(sim.next_support==[4,4] and sim.queue[0][1]=="trigger.healed")
	sim.step()
	assert(sim.active==shells[1])
	demo._reset()
	assert(demo.sim.hand.size()==6 and demo.sim.hand[4].card.block_ids.is_empty())
	# Identical fatigue losses bypass all defenses, ties go to the enemy.
	g.player_hp = 1
	g.enemy_hp = 1
	g.manual_setup = false
	g.fatigue_threshold = 2
	var blank := CardDefinition.new()
	g.player_deck.cards.assign([blank])
	g.enemy_deck.cards.assign([blank])
	g._reset()
	assert(g.sim.shield()==2)
	g._cycle()
	assert(g.sim.shield()==1 and g.sim.fatigue_damage()==0)
	g._cycle()
	assert(g.sim.shield()==0 and g.sim.fatigue_damage()==1)
	g._cycle()
	assert(g.sim.avatars==[0,0] and g.sim.result.begins_with("Поражение"))
	print("Battle tests passed")
	quit()

