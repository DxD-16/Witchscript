extends SceneTree
## godot --headless --script res://Tests/Combat/preparation_test.gd
const Battle = preload("res://Scripts/Combat/battle_simulation.gd")


func _card(kind: int, trigger := "", action := "action.attack") -> CardDefinition:
	var c := CardDefinition.new()
	c.manual_stats = true
	c.card_type = kind
	c.power = 3
	c.max_hp = 500
	c.block_ids = {"action":action,"target":"target.opposite"}
	if trigger: c.block_ids.trigger = trigger
	return c


func _finish(sim: Battle) -> void:
	var cycle := sim.cycle
	while sim.result.is_empty() and sim.cycle == cycle: sim.step()


func _initialize() -> void:
	var player := DeckDefinition.new()
	var enemy := DeckDefinition.new()
	var normal := _card(0)
	var shot := _card(2)
	var trap := _card(3,"trigger.damaged")
	var wait := _card(3,"trigger.healed")
	var start := _card(3,"trigger.cycle_start")
	var end := _card(3,"trigger.cycle_end")
	player.cards.assign([normal,shot,shot,shot,shot,trap,trap,wait,start,end])
	enemy.cards.assign([normal,normal])
	var s := Battle.new()
	s.setup([player,enemy],[300,300],false,100,false,0.1,true)
	var units := s.hand.duplicate()
	assert(not s.commit())
	assert(s.place(units[0],0))
	for idx in range(1,units.size()):
		assert(s.place(units[idx],1 if idx==1 else 0,idx in [3,4]))
	assert(s.living(0).size()==1 and s.specials[0].size()==9 and s.hand.is_empty())
	assert(not s.equip(units[1],"action") and not s.recall(s.rows[1][0]))
	assert(s.commit())
	s.step()
	assert(s.active==units[1] and s.rows[1][1].hp==494)
	assert(s.pending.is_empty() and not units[5].queued and not units[6].queued)
	assert(not s.recall(units[2]) and not s.equip(units[5],"action"))
	_finish(s)
	# The two damage traps do not recursively subscribe to each other's attacks.
	assert(s.sleeping[0]==[units[1],units[2],units[8],units[5],units[6],units[9],units[3],units[4]])
	assert(s.specials[0]==[units[7]] and s.inventory_size()==0)
	assert(not s.recall(units[1]) and not s.equip(units[1],"action"))
	assert(s.recall(units[7]) and s.place(units[7],1))
	# A real heal in the next cycle fires the surviving trap.
	assert(s.recall(units[7]))
	assert(s.equip(units[7],"target"))
	assert(s.equip(units[7],"target","target.opposite",1))
	assert(s.place(units[7],1))
	units[0].card.block_ids.action = "action.heal"
	units[0].card.block_ids.target = "target.lowest_ally"
	assert(s.commit())
	_finish(s)
	assert(units[7].spent and s.sleeping[0].size()==9)
	# Test early termination before support, later shots, turns and fatigue.
	player.cards.assign([normal,shot,shot])
	enemy.cards.assign([normal])
	s = Battle.new()
	s.setup([player,enemy],[100,1],false,1,false,0.1,true,[],0)
	for i in 3: assert(s.place(s.hand[0],i))
	assert(s.commit())
	s.step()
	assert(s.result.begins_with("Победа") and s.avatars[0]==100 and s.sleeping[0].size()==1)
	assert(s.specials[0].size()==1 and s.queue.is_empty())
	# Repeated copies, equal positions and both teams sharing one resource.
	player.cards.assign([normal])
	for i in 24: player.cards.append(trap)
	s = Battle.new()
	s.setup([player,player],[300,300],true,1,false,0.1)
	var listeners := s._listeners("trigger.damaged",1)
	assert(listeners.size()==48 and listeners[0][0].side==1 and listeners[24][0].side==0)
	assert(listeners[0][0].preparation==1 and listeners[1][0].preparation==7)
	_finish(s)
	assert(s.sleeping[0].size()==24 and s.sleeping[1].size()==24)
	assert(s.specials[0].is_empty() and s.specials[1].is_empty())
	player.cards.assign([normal])
	for i in 300: player.cards.append(trap)
	s = Battle.new()
	s.setup([player,enemy],[300,300],false,1,false,0.1)
	s.step()
	assert(s.pending.is_empty())
	s.step()
	assert(s.pending.size()==300)
	print("Preparation tests passed")
	quit()
