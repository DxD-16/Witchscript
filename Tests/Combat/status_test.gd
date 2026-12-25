extends SceneTree
## godot --headless --script res://Tests/Combat/status_test.gd
const Simulation = preload("res://Scripts/Combat/battle_simulation.gd")


func _initialize() -> void:
	var deck := DeckDefinition.new()
	var card := CardDefinition.new()
	card.manual_stats = true
	card.block_ids = {"action":"action.apply_status","target":"target.opposite"}
	assert(card.block_ids.action == "action.poison")
	card.block_ids.action = "action.attack"
	card.rarity = 5
	card.armor_stacks = 3
	card.armor = 2
	card.power = 24
	card.max_hp = 200
	deck.cards.assign([card,card,card])
	var sim := Simulation.new()
	sim.setup([deck,deck],[60,60],false,42,false,0.1)
	var a = sim.rows[0][0]
	var b = sim.rows[0][1]
	var left = sim.rows[1][0]
	var t = sim.rows[1][1]
	var right = sim.rows[1][2]
	t.pos = 2
	right.pos = 4
	sim._apply_status(a,t,"action.fire",3)
	sim._tick_statuses(t)
	assert(t.hp==194 and left.hp==194 and right.hp==194 and t.armor==3)
	sim._remove_statuses(t,1,true)
	assert(t.hp==182 and left.hp==182 and right.hp==182 and t.armor==3)
	sim._apply_status(a,t,"action.poison",2)
	sim._apply_status(a,t,"action.fire",1)
	b.card.power = 10
	sim._apply_status(b,t,"action.poison",3)
	b.hp = 0
	sim._remove_statuses(t,1,true)
	assert(t.hp==157 and t.statuses.has("action.fire") and not t.statuses.has("action.poison"))
	sim._apply_status(a,t,"action.weakness",2)
	sim._apply_status(a,t,"action.freeze",1)
	sim._remove_statuses(t,2,false)
	assert(t.statuses.size()==1 and t.statuses.has("action.fire"))
	sim._remove_statuses(t,0,false)
	assert(t.statuses.is_empty() and t.hp==157)
	sim._apply_status(a,t,"action.break_armor",2)
	t.armor = 2
	sim._damage(t,10,false)
	assert(t.hp==147 and t.armor==2)
	sim._effect(a,t,"action.restore_armor",1,1)
	sim.profiles[1].effect = 2
	sim._support(1)
	assert(t.armor==2)
	t.card.block_ids.cost = "cost.armor"
	assert(sim._pay(t)==0 and t.armor==2)
	sim._tick_statuses(t)
	sim._tick_statuses(t)
	sim._damage(t,10,false)
	assert(t.hp==139 and t.armor==1)
	t.card.block_ids.cost = "cost.cleanse"
	sim._apply_status(a,t,"action.fire",3)
	sim._apply_status(a,t,"action.weakness",1)
	assert(sim._pay(t)>0 and t.statuses.is_empty() and t.hp==139)
	sim._apply_status(t,a,"action.freeze",1)
	sim.step()
	assert(a.acted==0 and a.statuses.is_empty())
	sim._apply_status(a,left,"action.weakness",1)
	sim.step()
	assert(a.hp==185 and left.statuses.is_empty())
	t.card.card_type = 1
	t.card.block_ids.trigger = "trigger.damaged"
	sim._apply_status(a,t,"action.freeze",1)
	assert(sim._listeners("trigger.damaged",1).size()==1)
	sim._tick_statuses(t)
	assert(t.statuses.has("action.freeze"))
	sim.queue.push_front([t, "trigger.damaged", 0])
	sim.step()
	assert(not t.statuses.has("action.freeze") and t.count==0)
	sim.pending.clear()
	sim._apply_status(a,t,"action.poison",1)
	sim._tick_statuses(t)
	assert(sim.pending.is_empty())
	t.card.block_ids.action = "action.summon"
	t.card.block_ids.summon_action = "action.attack"
	var creature = sim._summon(t)
	a.card.block_ids.action = "action.freeze"
	a.card.block_ids.target = "target.all_enemies"
	sim._activate(a)
	assert(creature.stacks==2 and right.statuses.has("action.freeze"))
	print("Status tests passed")
	quit()
