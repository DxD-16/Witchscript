extends SceneTree
## Exercise every action / target / price / side effect, rotating through boosts.
const Battle = preload("res://Scripts/Combat/battle_simulation.gd")


func ids_for(slot: String) -> Array[String]:
	var ids: Array[String] = []
	for id in Battle.CATALOG.icons:
		if CardDefinition.fits(slot,id): ids.append(id)
	return ids


func _initialize() -> void:
	var body := CardDefinition.new()
	body.manual_stats = true
	body.rarity = 5
	body.max_hp = 100
	body.armor_stacks = 3
	var deck := DeckDefinition.new()
	deck.cards.assign([body,body,body])
	var boosts := ids_for("boost")
	var actions := ids_for("action")
	var targets := ids_for("target")
	var prices := ids_for("cost")
	var sides := ids_for("side")
	var cases := 0
	for action in actions:
		for target in targets:
			for price in prices:
				for side in sides:
					for rank in range(1,4):
						body.block_ids = {"action":action, "target":target, "cost":price,
							"side":side, "boost":boosts[cases % boosts.size()]}
						body.block_ranks = {"action":rank,"side":rank,"cost":rank,"boost":rank}
						if action == "action.summon":
							body.block_ids.summon_action = "action.attack"
							body.block_ranks.summon_action = rank
						var sim := Battle.new()
						sim.setup([deck,deck],[500,500],false,cases,false,0.1)
						var source = sim.rows[0][0]
						assert(source.ready())
						for line in sim.rows:
							for unit in line:
								unit.hp = 60
								unit.armor = 1
								sim._apply_status(source,unit,"action.poison",2)
						sim._activate(source)
						assert(source.count > 0 and source.count <= 4)
						for line in sim.rows:
							for unit in line:
								assert(unit.hp >= 0 and unit.hp <= unit.max_hp)
								assert(unit.armor >= 0 and unit.armor <= 3)
						assert(body.max_hp==100 and body.armor_stacks==3)
						cases += 1
	assert(cases>=5040)
	print("Combination smoke tests passed · ",cases)
	quit()
