extends SceneTree
const Sim = preload("res://Scripts/Combat/battle_simulation.gd")
const Gallery = preload("res://Scenes/Combat/block_gallery.tscn")
const Card = preload("res://Scenes/Combat/card_view.tscn")
const Block = preload("res://Resource_init/Combat/block_definition.gd")
const Condition = preload("res://Resource_init/Combat/block_condition.gd")
var Catalog := preload("res://Resources/Combat/block_catalog.tres")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var original := Catalog.blocks.duplicate()
	assert(Catalog.errors.is_empty() and Catalog.icons.size() >= 41)
	var gallery := Gallery.instantiate()
	root.add_child(gallery)
	var author := Block.new()
	author.key = "probe"
	author.title = "Проверка"
	author.icon = Catalog.icons["action.heal"]
	author.behavior = Block.MODES.keys().find("action.summon")
	assert(author.mechanic == "action.summon" and author.ranks == Vector3i(3,5,10))
	author.ranks = Vector3i(7,8,9)
	var path := "res://.godot/catalog_probe.tres"
	assert(ResourceSaver.save(author,path) == OK)
	author = ResourceLoader.load(path,"",ResourceLoader.CACHE_MODE_IGNORE)
	assert(author.mechanic == "action.summon" and author.ranks == Vector3i(7,8,9))
	var ids := ["target.two_wounded","action.bleed","trigger.enemy_healed","boost.hunt","cost.tithe","side.flurry"]
	var blocks := original.filter(func(item): return item.id() not in ids)
	var base_count := blocks.size()
	blocks.append(author)
	for id in ids:
		blocks.append(load("res://Resources/Combat/BlockExamples/" + id + ".tres"))
	Catalog.blocks = blocks
	assert(Catalog.errors.is_empty() and Catalog.icons.size() == base_count+7)
	for id in Catalog.entries:
		for i in [1,2,3]: assert(Catalog.tooltip(id,i).contains(id))
	gallery.search.text = "bleed"
	gallery._refresh()
	assert(gallery.summary.text.contains("1 / "))
	var view := Card.instantiate()
	root.add_child(view)
	view.card_type = 1
	view.rarity = 5
	view.manual_stats = true
	view.power = 10
	view.max_hp = 100
	view.hp = 100
	for id in ids:
		var key: String = id.get_slice(".",0)
		assert(id in view.available_blocks(key))
		assert(view.set_block(key,id,1))
	assert("Кровотечение" in view.get_tooltip() and "75%" in view.get_tooltip())
	var deck := DeckDefinition.new()
	var body: CardDefinition = view.to_definition()
	deck.cards.append(body)
	deck.spare_blocks["action.bleed"] = Vector3i(0,1,0)
	var foe := CardDefinition.new()
	foe.manual_stats = true
	foe.max_hp = 100
	foe.block_ids = {"action":"action.attack","target":"target.opposite"}
	var enemies := DeckDefinition.new()
	enemies.cards.assign([foe,foe,foe])
	var sim := Sim.new()
	sim.setup([deck,enemies],[200,200],false,12,false,0.1,true)
	var u = sim.hand[0]
	assert(sim.equip(u,"action","action.bleed",2))
	assert(sim.equip(u,"action","action.bleed",1))
	assert(sim.place(u,0))
	var row = sim.rows[1]
	row[0].hp = 80
	row[1].hp = 70
	row[2].hp = 60
	sim._heal(u,1)
	assert(sim.pending.is_empty())
	sim._heal(row[0],1)
	assert(sim.pending.size()==1 and sim.pending[0][0]==u)
	sim._activate(u)
	assert(u.count==3 and u.hp==90 and row[0].statuses.is_empty())
	for i in [1,2]:
		var state = row[i].statuses["action.bleed"]
		assert(state.stacks==15 and state.tick==4)
	sim._tick_statuses(row[1])
	assert(row[1].hp==66)
	sim._remove_statuses(row[2],1,true)
	assert(row[2].hp==0)
	var cond := Condition.new()
	cond.test = 3
	cond.status_id = "action.bleed"
	Catalog.entries["target.two_wounded"].conditions.assign([cond])
	Catalog.rebuild()
	assert(sim._targets(u,0,"action.attack")==[row[1]])
	cond.invert = true
	assert(sim._targets(u,0,"action.attack")==[row[0]])
	assert(view.set_block("action","action.probe",2))
	assert("summon_action" in view.active_slots() and not view.set_block("summon_action","action.probe"))
	assert(view.set_block("summon_action","action.attack"))
	u.card = view.to_definition()
	assert(sim._summon(u).stacks==8)
	author.key = "attack"
	assert(not Catalog.errors.is_empty() and Catalog.op("action.attack")=="action.attack")
	author.key = "probe"
	author.ranks = Vector3i.ZERO
	assert(not Catalog.errors.is_empty() and not Catalog.icons.has("action.probe"))
	Catalog.blocks = original
	assert(Catalog.errors.is_empty())
	gallery.free()
	view.free()
	print("Catalog tests passed")
	quit()
