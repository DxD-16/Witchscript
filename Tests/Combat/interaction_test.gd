extends SceneTree
const Battle = preload("res://Scripts/Combat/battle_simulation.gd")
const View = preload("res://Scenes/Combat/card_view.tscn")

var sim: Battle
var a: Battle.Unit
var t: Battle.Unit


func deck(size: int) -> DeckDefinition:
	var d := DeckDefinition.new()
	var card := CardDefinition.new()
	card.manual_stats = true
	card.rarity = 5
	card.max_hp = 100
	card.power = 20
	card.armor_stacks = 0
	card.armor = 2
	card.block_ids = {"action":"action.attack", "target":"target.opposite"}
	for i in size: d.cards.append(card)
	return d


func reset(left := 1, right := 1) -> void:
	sim = Battle.new()
	sim.setup([deck(left), deck(right)], [500,500], false, 12, false, 0.1)
	a = sim.rows[0][0]
	t = sim.rows[1][0]


func react(u: Battle.Unit, event: String) -> void:
	u.card.card_type = 1
	u.card.block_ids.trigger = "trigger." + event


func _initialize() -> void:
	test_prices()
	test_ranks()
	test_groups()
	test_reactions()
	test_summon()
	test_validation()
	print("Modifier and interaction tests passed")
	quit()


func test_prices() -> void:
	for i in 3:
		reset(2)
		var ally = sim.rows[0][1]
		react(ally,"damaged")
		a.card.block_ids.cost = "cost.blood"
		a.card.block_ranks.cost = i+1
		a.card.block_ids.side = "side.double_turn"
		a.card.block_ranks.side = i+1
		t.hp = 500
		sim._activate(a)
		var fee := 15 + 5*i
		assert(a.hp == 100-fee and t.hp == 500-(20+fee)*(i+2))
		assert(sim.pending.size()==1 and sim.pending[0][0]==ally)
		reset()
		a.card.block_ids.cost = "cost.armor"
		a.card.block_ranks.cost = i+1
		a.armor = 2
		a.card.armor = 7
		sim._activate(a)
		assert(a.armor==maxi(0,1-i) and t.hp==80-7*mini(2,i+1))
		reset()
		a.card.block_ids.cost = "cost.cleanse"
		a.card.block_ranks.cost = i+1
		sim._apply_status(t,a,"action.poison",4)
		sim._apply_status(t,a,"action.weakness",3)
		sim._activate(a)
		assert(a.statuses.is_empty() and t.hp==72-4*i)
		reset()
		a.card.block_ids.cost = "cost.overload"
		a.card.block_ranks.cost = i+1
		sim.step()
		assert(a.skip and t.hp==66-6*i)
		sim._apply_status(t,a,"action.freeze",1)
		a.deployed = true
		sim.queue.push_front([a,"trigger.turn",0])
		sim.step()
		assert(not a.skip and not a.deployed and a.statuses.is_empty() and a.count==1)
	reset()
	a.card.block_ids.cost = "cost.blood"
	a.hp = 15
	sim._activate(a)
	assert(a.hp==15 and t.hp==80)
	a.hp = 55
	a.card.block_ids.boost = "boost.desperation"
	sim._activate(a)
	assert(a.hp==40 and t.hp==34)
	reset(2)
	a.card.block_ids.cost = "cost.blood"
	a.card.block_ids.action = "action.heal"
	a.card.block_ids.target = "target.all_allies"
	sim._activate(a)
	assert(a.hp==100 and a.count==0)
	sim.rows[0][1].hp = 20
	sim._activate(a)
	assert(sim.rows[0][1].hp==45 and a.count==1)
	a.card.block_ids.action = "action.break_armor"
	a.card.block_ids.target = "target.opposite"
	t.card.rarity = 1
	sim._activate(a)
	assert(t.statuses.is_empty() and a.hp==100 and a.count==1)
	a.card.block_ids.action = "action.attack"
	a.card.block_ids.cost = "cost.armor"
	a.armor = 3
	sim._apply_status(t,a,"action.break_armor",1)
	sim._activate(a)
	assert(t.hp==80 and a.armor==3)
	reset()
	a.card.block_ids.cost = "cost.blood"
	a.card.block_ids.action = "action.poison"
	t.pos = 1
	sim._activate(a)
	assert(a.count==0 and a.hp==100)
	t.pos = 0
	sim._apply_status(t,a,"action.weakness",3)
	sim._activate(a)
	assert(t.statuses["action.poison"].tick==14.5 and a.hp==85)


func test_ranks() -> void:
	for i in 3:
		reset()
		a.card.block_ids.side = "side.pierce"
		a.card.block_ranks.side = i+1
		a.card.block_ids.boost = "boost.unarmored"
		a.card.block_ranks.boost = 3
		t.armor = 2
		t.card.armor = 15
		sim._activate(a)
		assert(t.hp==80-4*i and t.armor==2)
		sim._apply_status(a,t,"action.break_armor",2)
		sim._activate(a)
		assert(t.hp==40-4*i and t.armor==2)
		reset(1,2)
		a.card.block_ids.side = "side.ricochet"
		a.card.block_ranks.side = i+1
		a.card.block_ids.boost = "boost.unarmored"
		t.hp = 20
		var next = sim.rows[1][1]
		next.armor = 1
		sim._activate(a)
		assert(next.hp==74-6*i and next.armor==0)
		reset()
		a.card.block_ids.side = "side.growth"
		a.card.block_ranks.side = i+1
		sim.cycle = 20
		sim._activate(a)
		assert(t.hp==75-5*i)
		reset()
		a.card.block_ids.side = "side.crit"
		a.card.block_ranks.side = i+1
		a.count = 3-i
		sim._activate(a)
		assert(t.hp==60)
		reset(1,5)
		a.hp = 10
		a.card.block_ids.target = "target.all_enemies"
		a.card.block_ids.side = "side.vampirism"
		a.card.block_ranks.side = i+1
		sim._activate(a)
		assert(a.hp==[30,40,55][i])
	reset(1,2)
	sim.cycle = 16
	t.hp = 10
	a.hp = 10
	a.card.block_ids.side = "side.vampirism"
	a.card.block_ranks.side = 2
	sim._activate(a)
	assert(a.hp==16 and sim.avatars[1]==491)


func test_groups() -> void:
	reset(2,3)
	a.card.block_ids.target = "target.all_enemies"
	a.card.block_ids.boost = "boost.outnumbered"
	t.hp = 1
	sim._activate(a)
	assert(sim.rows[1][1].hp==74 and sim.rows[1][2].hp==74)
	reset(1,5)
	a.card.block_ids.target = "target.all_enemies"
	a.card.block_ids.side = "side.wave"
	a.card.block_ranks.side = 2
	sim._activate(a)
	for i in 5: assert(sim.rows[1][i].hp==[70,60,60,60,70][i])
	a.card.block_ids.action = "action.poison"
	a.card.block_ids.target = "target.opposite"
	sim._activate(a)
	var poison = sim.rows[1][1].statuses["action.poison"]
	assert(poison.stacks==3 and poison.tick==10)
	a.card.block_ids.action = "action.heal"
	sim._activate(a)
	assert(t.hp==84 and sim.rows[1][1].hp==67)
	reset(2,2)
	var b = sim.rows[0][1]
	b.pos = 3
	a.acted = 1
	b.card.block_ids.boost = "boost.chain"
	assert(sim._boost(b,t))
	b.card.block_ids.boost = "boost.vanguard"
	assert(not sim._boost(b,t))
	b.card.block_ids.boost = "boost.mark"
	assert(not sim._boost(b,t))
	sim._apply_status(a,t,"action.poison",1)
	assert(sim._boost(b,t))
	b.card.block_ids.boost = "boost.first_strike"
	assert(sim._boost(b,t))
	b.card.block_ids.boost = "boost.finish"
	t.hp = 50
	assert(not sim._boost(b,t))
	t.hp = 49
	assert(sim._boost(b,t))
	a.card.block_ids.target = "target.highest_enemy"
	a.card.block_ids.side = "side.double_turn"
	sim.rows[1][1].hp = 50
	sim._activate(a)
	assert(t.hp==29 and sim.rows[1][1].hp==30)
	reset(2)
	a.card.block_ids.target = "target.all_allies"
	sim.rows[0][1].hp = 5
	sim.cycle = 16
	sim._activate(a)
	assert(a.hp==80 and sim.avatars[0]==486)


func test_reactions() -> void:
	reset(3,2)
	react(a,"damaged")
	var enemy = sim.rows[1][1]
	react(enemy,"damaged")
	t.card.block_ids.target = "target.all_enemies"
	sim._activate(t)
	assert(sim.pending.size()==3)
	for entry in sim.pending: assert(entry[0]==a)
	sim._apply_status(t,a,"action.freeze",1)
	sim.queue = sim.pending.duplicate()
	sim.step()
	assert(a.count==0 and a.statuses.is_empty())
	sim.step()
	assert(a.count==1)
	reset(2)
	react(a,"healed")
	react(sim.rows[0][1],"healed")
	a.card.block_ids.action = "action.heal"
	a.card.block_ids.target = "target.all_allies"
	a.hp = 40
	sim._activate(a)
	assert(sim.pending.size()==1 and sim.pending[0][0]!=a)
	reset()
	react(a,"damaged")
	react(t,"damaged")
	a.card.power = 1
	t.card.power = 1
	sim.queue = [[a,"trigger.damaged",0]]
	for i in 20: sim.step()
	assert(a.count==10 and t.count==10 and sim.queue.is_empty())
	assert("Лимит глубины 20" in sim.history.back() and "action.attack" in sim.history.back())
	reset()
	react(a,"damaged")
	a.deployed = true
	sim.queue = [[a,"trigger.damaged",0],[a,"trigger.damaged",0],[null,"end",0]]
	for i in 3: sim.step()
	assert(a.count==0 and not a.deployed)
	sim.queue.push_front([a,"trigger.damaged",0])
	sim.step()
	assert(a.count==1)


func test_summon() -> void:
	reset(1,2)
	a.card.block_ids.action = "action.summon"
	a.card.block_ids.summon_action = "action.attack"
	a.card.block_ids.cost = "cost.blood"
	a.card.block_ids.side = "side.double_turn"
	var victim = sim.rows[1][1]
	victim.hp = 300
	sim._activate(a)
	var c := sim.companion(a)
	assert(c.stacks==2 and victim.hp==230 and a.hp==85)
	sim._activate(a)
	assert(c.stacks==1 and victim.hp==160 and a.hp==85)
	for kind in [2,3]:
		var d := deck(2)
		var shot: CardDefinition = d.cards[1].duplicate()
		d.cards[1] = shot
		shot.card_type = kind
		shot.block_ids.action = "action.summon"
		shot.block_ids.summon_action = "action.attack"
		if kind==3: shot.block_ids.trigger = "trigger.cycle_start"
		shot.block_ids.cost = "cost.blood"
		assert(not shot.active_slots().has("cost"))
		sim = Battle.new()
		sim.setup([d,deck(1)], [500,500], false, 1, false, 0.1)
		for n in [1,2,3]:
			while sim.cycle==n and sim.result.is_empty(): sim.step()
			assert(sim.sleeping[0].size()==1 and sim.sleeping[0][0].count==n)
		assert(sim.creatures[0].is_empty())


func test_validation() -> void:
	reset()
	a.card.block_ids.action = "target.opposite"
	assert(not a.ready())
	a.card.block_ids.action = "action.unknown"
	assert(not a.ready())
	a.card.block_ids.action = "action.attack"
	a.card.block_ranks.action = 4
	assert(not a.ready())
	a.card.block_ranks.action = 1
	var view := View.instantiate()
	for slot in ["side","cost","boost","action","target"]:
		for id in Battle.CATALOG.icons:
			if CardDefinition.fits(slot,id):
				for level in [1,2,3]:
					a.card.block_ids[slot] = id
					a.card.block_ranks[slot] = level
					if id=="action.summon": a.card.block_ids.summon_action = "action.attack"
					view.apply_definition(a.card)
					assert("{" not in view.get_tooltip())
		a.card.block_ids.erase(slot)
		if slot=="action": a.card.block_ids.action = "action.attack"
	view.free()
