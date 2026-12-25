extends SceneTree
## godot --headless --script res://Tests/Combat/creature_test.gd
const Battle = preload("res://Scripts/Combat/battle_simulation.gd")


func _deck(count: int, action := "action.attack") -> DeckDefinition:
	var card := CardDefinition.new()
	card.manual_stats = true
	card.power = 10
	card.max_hp = 300
	card.rarity = 5
	card.armor_stacks = 0
	card.block_ids = {"action":action,"target":"target.opposite"}
	if action == "action.summon": card.block_ids["summon_action"] = "action.attack"
	var deck := DeckDefinition.new()
	for i in count: deck.cards.append(card)
	return deck


func _finish_cycle(sim: Battle) -> void:
	var n := sim.cycle
	while sim.cycle == n and not sim.result: sim.step()


func _initialize() -> void:
	var sim := Battle.new()
	sim.setup([_deck(1,"action.summon"),_deck(2)],[100,100],false,1,false,0.1)
	var owner = sim.rows[0][0]
	var archer = sim.rows[1][1]
	sim.step()
	var c := sim.companion(owner)
	assert(c.pos==1 and c.stacks==2 and archer.hp==290)
	assert(sim.living(0).size()==1 and sim.at_column(0,1)==null)
	_finish_cycle(sim)
	assert(c.stacks==1 and sim.avatars[0]==100)
	_finish_cycle(sim)
	assert(sim.creatures[0].is_empty() and owner.pause==3)
	_finish_cycle(sim)
	assert(sim.companion(owner)==null and owner.acted==2)
	_finish_cycle(sim)
	assert(sim.companion(owner)!=null and owner.acted==4)

	sim = Battle.new()
	sim.setup([_deck(3,"action.summon"),_deck(3)],[100,100],false,1,false,0.1,true)
	owner = sim.hand[0]
	owner.card.block_ranks["action"] = 3
	owner.card.block_ranks["summon_action"] = 2
	var ally = sim.hand[1]
	assert(sim.place(owner,0) and sim.place(ally,1))
	assert(sim.commit())
	sim.step()
	c = sim.companion(owner)
	assert(c.stacks==9 and c.pos==2 and sim.rows[1][2].hp==287)
	archer = sim.rows[1][2]
	archer.card.block_ids.side = "side.double_turn"
	sim._activate(archer)
	assert(c.stacks==8 and sim.avatars[0]==100)
	archer.card.block_ids.target = "target.all_enemies"
	sim._activate(archer)
	assert(c.stacks==7)
	archer.card.block_ids.side = "side.wave"
	archer.card.block_ids.target = "target.highest_enemy"
	assert(sim._targets(archer,2,"action.attack").size()==1)
	sim._activate(archer)
	assert(c.stacks==7)
	archer.card.block_ids.target = "target.opposite"
	archer.card.block_ids.action = "action.freeze"
	sim._activate(archer)
	assert(c.stacks==6)
	assert(sim._targets(archer,2,"action.heal").is_empty())
	assert(sim._targets(archer,2,"action.restore_armor").is_empty())
	archer.card.block_ids.action = "action.attack"
	_finish_cycle(sim)
	assert(sim.recall(owner) and c.dormant and c.stacks==1)
	assert(sim.equip(owner,"action") and c.action=="action.attack")
	assert(sim.companion(owner)==c)
	sim._activate(archer)
	assert(sim.companion(owner)==null and owner.pause==3)

	sim = Battle.new()
	var deck := _deck(2,"action.summon")
	sim.setup([deck,_deck(3)],[100,100],false,1,false,0.1,true)
	owner = sim.hand[0]
	ally = sim.hand[1]
	assert(sim.place(owner,0))
	c = sim._summon(owner)
	assert(sim.place(ally,1) and c.pos==2)
	var second := sim._summon(ally)
	assert(second.pos==3 and sim._summon(owner)==c)
	owner.card.card_type = 1
	owner.card.block_ids.trigger = "trigger.damaged"
	ally.card.card_type = 1
	ally.card.block_ids.trigger = "trigger.death"
	archer = sim.rows[1][2]
	c.stacks = 1
	sim._activate(archer)
	assert(sim.pending.size()==2 and sim.pending[0][0]==owner and sim.pending[1][0]==ally)
	sim._damage(ally,999,true,"Яд")
	assert(sim.creatures[0].is_empty() and sim.result.is_empty())
	sim._damage(owner,999,true,"Яд")
	assert(sim.result.begins_with("Поражение"))

	sim = Battle.new()
	deck = load("res://Resources/Combat/Decks/demo_summoners.tres").duplicate_deep()
	for card in deck.cards:
		var defense := card.armor
		card.manual_stats = true
		card.armor = defense
	sim.setup([deck,_deck(3)],[100,100],false,1,false,0.1)
	_finish_cycle(sim)
	assert(sim.creatures[0].size()==2)
	var healer = sim.creatures[0][1]
	assert(healer.stacks==2 and healer.action=="action.heal" and healer.master.count==1)
	# Armor absorbs 7 of 10. The heal restores the missing 3 HP.
	assert(healer.master.card.armor==7 and healer.master.armor==1)
	assert(healer.pos==3 and healer.master.hp==healer.master.max_hp)
	print("Creature tests passed")
	quit()
