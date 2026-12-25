extends RefCounted
## Deterministic battle sandbox. Each queue entry resolves one turn or reaction.
const DATA = preload("res://Resources/Combat/ability_preview.tres")
const CATALOG = preload("res://Resources/Combat/block_catalog.tres")
const SIDES := ["Игрок", "Враг"]
const LIMIT := 20
const Avatar = preload("res://Resource_init/Combat/avatar_definition.gd")
const ShellRun = preload("res://Scripts/Combat/shell_run.gd")

class Unit:
	var card: CardDefinition
	var side: int
	var pos: int
	var hp: int
	var max_hp: int
	var base_power: int
	var late := false
	var preparation := 0
	var queued := false
	var deployed := false
	var armor: int
	# Insertion order is the cleansing order. Refreshing an effect moves it last.
	var statuses: Dictionary[String, Dictionary] = {}
	var weak_turn := 0

	func power() -> float:
		return DATA.effective_power(card.power, maxi(weak_turn, DATA.weakness(statuses)))

	func armor_broken() -> bool:
		return not CATALOG.status_key(statuses, "action.break_armor").is_empty()
	var acted := 0
	var count := 0
	var skip := false
	var spent := false
	var pause := 0
	var title: String

	func _init(definition: CardDefinition, team: int, column: int):
		card = definition
		side = team
		pos = column
		hp = maxi(1, card.max_hp)
		max_hp = hp
		base_power = card.power
		armor = maxi(0, card.armor_stacks) if card.rarity > 1 else 0
		title = definition.resource_name if definition.resource_name else definition.resource_path.get_file().get_basename()
		if title.is_empty():
			title = "Карта"

	func tag() -> String:
		if card.card_type >= 2:
			return ("И" if side == 0 else "В") + (" · смертник" if card.card_type == 2 else " · ловушка") + " №" + str(preparation)
		return ("И" if side == 0 else "В") + str(pos + 1)

	func when_text() -> String:
		if card.card_type == 2: return "В конце" if late else "В начале"
		return CATALOG.titles.get(block("trigger"),"Нет триггера")

	func block(slot: String) -> String:
		if slot == "trigger":
			if card.card_type == 0: return "trigger.turn"
			if card.card_type == 2: return "trigger.on_play"
		if slot not in card.active_slots(): return ""
		return card.block_ids.get(slot, "")

	func rank(slot: String) -> int:
		return clampi(card.block_ranks.get(slot, 1), 1, 3)

	func ready() -> bool:
		return card.assembly_error(CATALOG).is_empty()


class Creature:
	var master: Unit
	var side: int
	var pos: int
	var stacks: int
	var action: String
	var rank: int
	var dormant := false
	var paid_power := 0.0

	func _init(source: Unit):
		master = source
		side = source.side
		stacks = CATALOG.entries[source.block("action")].value(source.rank("action"))
		bind_action()

	func bind_action() -> void:
		action = master.block("summon_action")
		rank = master.rank("summon_action")

	func tag() -> String:
		return ("И" if side == 0 else "В") + str(pos + 1) + " · существо"


var rows := [[], []]
var hand: Array[Unit] = []
var enemy_hand: Array[Unit] = []
var inventory: Dictionary[String, Vector3i] = {}
var manual := false
var planning := false
var creatures := [[], []]
var active_creature: Creature
var specials := [[], []]
var sleeping := [[], []]
var preparation_count := [0,0]
var avatars := [0, 0]
var profiles: Array[Avatar] = []
var max_health: Array[int] = []
var support_team := -1
var next_support := [0, 0]
var fatigue_threshold := 15
var cycle := 1
var first := 0
var result := ""
var history: Array[String] = []
var active: Unit
var rng := RandomNumberGenerator.new()
var queue: Array = []
var pending: Array = []
var depth := 0
var reactions := 0
var source_unit: Unit
var trace: Array = []
var end_shots := false
var defense := 0.1


func setup(decks: Array, health: Array, enemy_first: bool, battle_seed: int, late: bool, reduction: float,
		manual_mode := false, definitions := [], threshold := 15, shells: ShellRun = null) -> void:
	manual = manual_mode
	fatigue_threshold = maxi(0, threshold)
	for team in 2:
		var profile: Avatar = definitions[team] if team < definitions.size() else null
		if not profile:
			profile = Avatar.new()
			profile.title = SIDES[team]
		profiles.append(profile)
		max_health.append(health[team] if health[team] > 0 else profile.max_hp)
		avatars[team] = max_health[team]
		next_support[team] = maxi(1,profile.interval) if profile.effect != Avatar.Support.NONE else 0
	first = int(enemy_first)
	rng.seed = battle_seed
	if not shells: shells = ShellRun.new(battle_seed)
	end_shots = late
	defense = reduction
	for team in 2:
		var deck: DeckDefinition = decks[team]
		if deck:
			if team == 0:
				for id in deck.spare_blocks:
					if CATALOG.icons.has(id) and id != "trigger.turn":
						inventory[id] = deck.spare_blocks[id].max(Vector3i.ZERO)
			var cards := shells.deal(deck, team, false)
			if manual or team == 1: cards.append_array(shells.deal(deck, team, true))
			for card in cards:
				if not card: continue
				if manual and team == 0:
					var unit := Unit.new(card, team, -1)
					for slot in unit.card.block_ids.keys():
						if slot not in unit.card.active_slots(): _return_block(unit, slot)
					if not unit.ready(): history.append(unit.title + " · " + unit.card.assembly_error(CATALOG))
					unit.armor = 0
					hand.append(unit)
				elif card.card_type >= 2:
					var column: int = card.anchor_column - 1
					if column < 0: column = specials[team].size() % profiles[1-team].positions
					var shot := Unit.new(card, team, column)
					if shot.ready():
						_prepare(shot, default_late(shot))
					else:
						history.append(shot.title + " · " + shot.card.assembly_error(CATALOG))
				elif team == 1:
					var reserve := Unit.new(card, team, -1)
					reserve.armor = 0
					enemy_hand.append(reserve)
				elif rows[team].size() < profiles[team].positions:
					rows[team].append(Unit.new(card, team, rows[team].size()))
				else:
					history.append(SIDES[team] + " · резерв вне теста — " + card.resource_name)
		if team == 1: _fill_enemy_row()
		if rows[team].is_empty() and not (team == 0 and hand.any(func(u): return u.card.card_type < 2)):
			result = SIDES[team] + " · нужна хотя бы одна обычная карта"
			history.append(result)
			return
		for u in rows[team]:
			if team == 0: u.card.power = u.base_power + profiles[team].power_bonus
			if not u.ready(): history.append(u.tag() + " · " + u.card.assembly_error(CATALOG))
	planning = manual
	if not manual: _begin()


func stock(id: String, rank: int) -> int:
	if rank < 1 or rank > 3: return 0
	var counts: Vector3i = inventory.get(id, Vector3i.ZERO)
	return counts[rank - 1]


func inventory_size() -> int:
	var total := 0
	for counts in inventory.values():
		total += counts.x + counts.y + counts.z
	return total


func _return_block(u: Unit, slot: String) -> void:
	var id: String = u.card.block_ids.get(slot, "")
	if CATALOG.icons.has(id) and CardDefinition.fits(slot, id) and u.card.block_ranks.get(slot, 1) in [1,2,3]:
		var counts: Vector3i = inventory.get(id, Vector3i.ZERO)
		counts[u.rank(slot) - 1] += 1
		inventory[id] = counts
	u.card.block_ids.erase(slot)
	u.card.block_ranks.erase(slot)


func equip(u: Unit, slot: String, id := "", rank := 1) -> bool:
	if not planning or u not in hand or slot not in u.card.active_slots(): return false
	var old := u.block(slot)
	if id == old and (id.is_empty() or u.card.block_ranks.get(slot, 1) == rank): return false
	if not id.is_empty():
		if not CardDefinition.fits(slot, id) or stock(id, rank) < 1: return false
		var counts := inventory[id]
		counts[rank - 1] -= 1
		if counts == Vector3i.ZERO: inventory.erase(id)
		else: inventory[id] = counts
	if slot == "action" and id != old:
		if CATALOG.op(old) == "action.summon":
			_return_block(u, "summon_action")
		elif CATALOG.op(id) == "action.summon":
			# Hidden gallery choices are not inventory items.
			u.card.block_ids.erase("summon_action")
			u.card.block_ranks.erase("summon_action")
	_return_block(u, slot)
	if not id.is_empty():
		u.card.block_ids[slot] = id
		u.card.block_ranks[slot] = rank
	return true


func at_column(team: int, column: int) -> Unit:
	for u in rows[team]:
		if u.pos == column and u.hp > 0: return u
	return null


func default_late(u: Unit) -> bool:
	return end_shots if u.card.shot_timing == 0 else u.card.shot_timing == 2


func _prepare(u: Unit, late: bool) -> void:
	preparation_count[u.side] += 1
	u.preparation = preparation_count[u.side]
	u.late = u.card.card_type == 2 and late
	specials[u.side].append(u)


func can_place(u: Unit, column: int) -> bool:
	if not planning or not u or u.hp <= 0 or column < 0: return false
	if u.card.card_type >= 2 and not u.ready(): return false
	if column >= 6 and (u.card.card_type < 2 or not creatures[1].any(func(c): return c.pos == column)): return false
	if u.card.card_type < 2 and column >= profiles[0].positions: return false
	if u in hand: return u.card.card_type >= 2 or not at_column(0, column)
	if u in specials[0]: return u.pos != column
	return u in rows[0] and u.pos != column


func _deploy(u: Unit, column: int) -> void:
	u.pos = column
	u.card.power = u.base_power + profiles[u.side].power_bonus
	u.armor = maxi(0, u.card.armor_stacks) if u.card.rarity > 1 else 0
	u.deployed = cycle > 1
	rows[u.side].append(u)


func _fill_enemy_row() -> void:
	if enemy_hand.is_empty(): return
	# Swap fallen units only between cycles, after all death reactions.
	rows[1] = living(1)
	for column in profiles[1].positions:
		if enemy_hand.is_empty(): break
		if at_column(1, column): continue
		var u: Unit = enemy_hand.pop_front()
		_deploy(u, column)
		if cycle > 1:
			history.append("%s · подкрепление — %s" % [u.tag(), u.title])
			if not u.ready(): history.append(u.tag() + " · " + u.card.assembly_error(CATALOG))
	rows[1].sort_custom(func(a,b): return a.pos < b.pos)
	_align_creatures(1)


func place(u: Unit, column: int, late := false) -> bool:
	if not can_place(u, column): return false
	if u in hand:
		hand.erase(u)
		if u.card.card_type >= 2:
			_prepare(u, late)
		else:
			_deploy(u, column)
	elif u not in specials[0]:
		var other := at_column(0, column)
		if other: other.pos = u.pos
	u.pos = column
	rows[0].sort_custom(func(a,b): return a.pos < b.pos)
	_align_creatures(0)
	var note := " · " + u.when_text() if u.card.card_type >= 2 else ""
	history.append("%s · %s%s" % [u.tag(), u.title, note])
	return true


func recall(u: Unit) -> bool:
	if not planning or not u or u.hp <= 0 or u.spent: return false
	if u in specials[0]:
		specials[0].erase(u)
	elif u in rows[0]:
		if cycle > 1:
			u.max_hp = u.hp
			u.statuses.clear()
			var c := companion(u)
			if c:
				c.dormant = true
				c.stacks = 1
				history.append(c.tag() + " · без хозяина, остался 1 стак")
		rows[0].erase(u)
	else:
		return false
	history.append("%s · %s в руке" % [u.tag(), u.title])
	u.pos = -1
	u.card.power = u.base_power
	u.armor = 0
	hand.append(u)
	if cycle > 1: _check()
	return true


func commit() -> bool:
	if not planning or living(0).is_empty(): return false
	planning = false
	_begin()
	return true


func shield() -> int:
	return maxi(0, fatigue_threshold + 1 - cycle)


func fatigue_damage() -> int:
	return maxi(0, cycle - fatigue_threshold)


func _support(team: int) -> void:
	var profile := profiles[team]
	next_support[team] = cycle + maxi(1, profile.interval)
	var healing := profile.effect == Avatar.Support.HEAL
	var candidates := living(team).filter(func(u):
		return u.hp < u.max_hp if healing else u.card.rarity > 1 and not u.armor_broken() and u.armor < u.card.armor_stacks)
	match profile.priority:
		Avatar.Priority.LOWEST_HP:
			candidates.sort_custom(func(a,b): return a.hp < b.hp if a.hp != b.hp else a.pos < b.pos)
		Avatar.Priority.MOST_MISSING:
			candidates.sort_custom(func(a,b):
				var x: int = a.max_hp - a.hp if healing else a.card.armor_stacks - a.armor
				var y: int = b.max_hp - b.hp if healing else b.card.armor_stacks - b.armor
				return x > y if x != y else a.pos < b.pos)
	var message := profile.title + (" · лечение" if healing else " · восстановление брони")
	history.append(message + (" · нет целей" if candidates.is_empty() else ""))
	for i in mini(profile.targets, candidates.size()):
		var index := rng.randi_range(0,candidates.size()-1) if profile.priority == Avatar.Priority.RANDOM else 0
		var target: Unit = candidates.pop_at(index)
		if healing:
			_heal(target, profile.amount)
		else:
			var gain := mini(profile.amount, target.card.armor_stacks - target.armor)
			target.armor += gain
			history.append("%s · броня +%d" % [target.tag(),gain])


func living(team: int) -> Array:
	return rows[team].filter(func(u): return u.hp > 0)


func _check() -> bool:
	if result.is_empty():
		for team in 2:
			if avatars[team] <= 0 or living(team).is_empty():
				result = ("Поражение" if team == 0 else "Победа") + " · " + (
					"аватар пал" if avatars[team] <= 0 else "поле пусто")
				queue.clear()
				pending.clear()
				planning = false
				history.append(result)
				break
	return not result.is_empty()


func _listeners(event: String, level: int, team_hit := -1, affected = null) -> Array:
	var entries := []
	for team in [first, 1 - first]:
		var units: Array = living(team) + specials[team]
		units.sort_custom(func(a,b): return a.pos < b.pos if a.pos != b.pos else a.preparation < b.preparation)
		for u in units:
			if u == source_unit: continue
			if u.spent or u.queued or not u.ready(): continue
			var id: String = u.block("trigger")
			if CATALOG.op(id) != event: continue
			var rule := CATALOG.entries[id]
			if team_hit >= 0:
				if rule.scope == 0 and team_hit != team: continue
				if rule.scope == 1 and team_hit == team: continue
				if rule.scope == 3 and affected != u: continue
			if rule.accepts(self, u, affected if affected else u):
				entries.append([u, event, level])
	return entries


func _begin() -> void:
	history.append("Цикл %d  ·  начинает %s" % [cycle, SIDES[first]])
	reactions = 0
	var shots := []
	var late_shots := []
	for team in [first, 1 - first]:
		for u in specials[team]:
			if not u.spent and u.card.card_type == 2:
				var group := late_shots if u.late else shots
				group.append([u, "trigger.on_play", 0])
	queue.append_array(shots)
	for team in [first, 1 - first]:
		if next_support[team] == cycle: queue.append([null,"support",0,team])
	queue.append([null, "trigger.cycle_start", 0])
	for column in 6:
		for team in [first, 1 - first]:
			var u := at_column(team, column)
			if u: queue.append([u, "trigger.turn", 0])
	for team in [first, 1 - first]:
		for c in creatures[team]:
			if c.master.spent: queue.append([c.master, "independent", 0, c])
	queue.append([null, "trigger.cycle_end", 0])
	queue.append_array(late_shots)
	queue.append([null, "end", 0])


func _event(event: String, team_hit := -1, affected = null) -> void:
	if not result.is_empty(): return
	var listeners := _listeners(event, depth + 1, team_hit, affected)
	if listeners.is_empty(): return
	var path := trace.duplicate()
	var origin := "Аватар / статус"
	if source_unit:
		origin = source_unit.tag() + " " + str(source_unit.card.block_ids.values())
	path.append(origin + " → " + event)
	if depth >= LIMIT - 1:
		history.append("Лимит глубины %d · %s" % [LIMIT, " / ".join(path)])
		return
	for entry in listeners:
		if entry[0].card.card_type == 3:
			entry[0].queued = true
		elif reactions < 256:
			reactions += 1
		else:
			history.append("Лимит 256 реакций · " + " / ".join(path))
			break
		entry.append(path)
		pending.append(entry)


func step() -> void:
	if planning or not result.is_empty(): return
	active = null
	active_creature = null
	support_team = -1
	pending.clear()
	while not queue.is_empty():
		var entry: Array = queue.pop_front()
		var u: Unit = entry[0]
		var event: String = entry[1]
		depth = entry[2]
		trace = entry[3] if depth > 0 else []
		# Evaluate conditions at the event boundary, after preceding actions.
		if not u and event in ["trigger.cycle_start", "trigger.cycle_end"]:
			queue = _listeners(event, 0) + queue
			continue
		if event == "independent":
			if entry[3].stacks <= 0: continue
			active = u
			_activate(u)
			break
		if event == "support":
			support_team = entry[3]
			_support(support_team)
			break
		if event == "end":
			var fatigue := fatigue_damage()
			if fatigue > 0:
				history.append("Усталость · обоим −%d HP" % fatigue)
				for i in 2: avatars[i] = maxi(0, avatars[i] - fatigue)
			if not _check():
				for team in rows:
					for unit in team: unit.deployed = false
				cycle += 1
				first = 1 - first
				_fill_enemy_row()
				planning = manual
				if not manual: _begin()
			return
		if u.hp <= 0 or u.spent: continue
		var frozen := CATALOG.status_key(u.statuses, "action.freeze")
		if event == "trigger.turn":
			var weakened := DATA.weakness(u.statuses)
			var had_status := not u.statuses.is_empty()
			_tick_statuses(u)
			if not result.is_empty(): return
			if u.hp <= 0: break
			if u.card.card_type == 1:
				if had_status: break
				continue
			u.weak_turn = weakened
		elif frozen:
			_decay(u, frozen)
		active = u
		if u.card.card_type >= 2:
			# Unsubscribe before the action can emit another matching event.
			u.spent = true
			u.queued = false
			specials[u.side].erase(u)
			sleeping[u.side].append(u)
			history.append("%s · %s" % [u.tag(),u.when_text()])
		if not u.ready():
			history.append(u.tag() + " · неполная сборка")
		elif frozen or u.deployed or u.pause >= cycle or u.skip:
			var reasons := PackedStringArray()
			if frozen: reasons.append("заморозка")
			if u.deployed: reasons.append("после выхода")
			if u.pause >= cycle: reasons.append("гибель существа")
			if u.skip: reasons.append("перегрузка")
			history.append(u.tag() + " · пропуск · " + ", ".join(reasons))
			u.skip = false
			if u.card.card_type != 1: u.deployed = false
		else:
			_activate(u)
		u.weak_turn = 0
		break
	if result.is_empty(): queue = pending + queue


func _targets(u: Unit, column: int, action: String) -> Array:
	var rule := CATALOG.entries[u.block("target")]
	var team := 1 - u.side if rule.team == 0 else u.side
	var options: Array = [u] if rule.team == 2 and u.card.card_type < 2 else living(team)
	if rule.team == 2 and u.card.card_type >= 2: return []
	if rule.team != 2 and rule.allow_creatures and rule.order in [0,1,2,8] and (
			CATALOG.op(action) == "action.attack" or CATALOG.is_status(action)):
		options.append_array(creatures[team])
	var result_set := []
	for t in options:
		if rule.order == 1 and t.pos != column: continue
		if rule.exclude_owner and t == u: continue
		if rule.accepts(self, u, t): result_set.append(t)
	var size := mini(rule.count, result_set.size()) if rule.count else result_set.size()
	if rule.order == 2:
		var picked := []
		for i in size: picked.append(result_set.pop_at(rng.randi_range(0,result_set.size()-1)))
		return picked
	if rule.order in [3,4,5,6,7,8]:
		result_set.sort_custom(func(a,b):
			var x := _priority(a,rule.order)
			var y := _priority(b,rule.order)
			return x < y if x != y else a.pos < b.pos)
	return result_set.slice(0, size)


func _priority(t, order: int) -> float:
	match order:
		3: return t.hp
		4: return -t.hp
		5: return t.power()
		6: return -t.power()
		7: return t.hp - t.max_hp
		8: return -t.pos
	return t.pos


func _avatar(team: int, value: float) -> int:
	var loss := mini(avatars[team], maxi(1, roundi(value * (1 - defense * living(team).size()) - shield())))
	avatars[team] -= loss
	history.append("%s −%d HP · защита %d%% и %d" % [
		profiles[team].title, loss, roundi(100 * defense * living(team).size()), shield()])
	_check()
	return loss


func _damage(t: Unit, value: float, pierce: bool, cause := "") -> int:
	var dot := not cause.is_empty()
	if t.armor > 0 and not pierce and not t.armor_broken():
		value -= t.card.armor
		t.armor -= 1
	var excess := value - t.hp
	var loss := mini(t.hp, maxi(1, roundi(value)))
	t.hp -= loss
	history.append("%s −%d HP%s" % [t.tag(), loss, " · " + cause if dot else ""])
	if t.hp == 0:
		var c := companion(t)
		if c:
			c.stacks = 0
			creatures[t.side].erase(c)
			history.append(c.tag() + " · исчезновение")
		history.append(t.tag() + " · карта погибла")
		if t.side == 0 and manual:
			var before := inventory_size()
			for slot in t.card.active_slots(): _return_block(t, slot)
			history.append("В инвентарь · +%d" % (inventory_size() - before))
		if _check(): return loss
		if not dot and excess > 0: loss += _avatar(t.side, excess)
	if not dot: _event("trigger.damaged", t.side, t)
	if t.hp == 0: _event("trigger.death", t.side, t)
	return loss


func _heal(t: Unit, amount: int) -> void:
	var gain := mini(t.max_hp - t.hp, amount)
	if gain <= 0 or t.hp <= 0: return
	t.hp += gain
	history.append("%s +%d HP" % [t.tag(), gain])
	_event("trigger.healed", t.side, t)


func _boost(u: Unit, t: Unit) -> bool:
	var id := u.block("boost")
	return CATALOG.entries.has(id) and CATALOG.entries[id].accepts(self, u, t)


func _pay(u: Unit) -> float:
	var id := u.block("cost")
	var level := u.rank("cost")
	var units := DATA.price_units(id, level, u.hp, u.max_hp, u.armor, u.statuses)
	if units <= 0: return 0.0
	match CATALOG.op(id):
		"cost.blood":
			u.hp -= units
			_event("trigger.damaged", u.side, u)
		"cost.armor": u.armor -= units
		"cost.cleanse":
			u.statuses.clear()
			u.weak_turn = 0
		"cost.overload": u.skip = true
	var gain := DATA.power_gain(id, level, units, u.power(), u.card.armor)
	history.append("%s · %s ×%d · сила +%s" % [u.tag(), CATALOG.titles[id], units, snappedf(gain, 0.01)])
	return gain


func companion(u: Unit) -> Creature:
	for c in creatures[u.side]:
		if c.master == u: return c
	return null


func _align_creatures(team: int) -> void:
	# Keep existing columns when cards leave. Push right on collisions in summon order.
	var line := living(team)
	var next: int = 0 if line.is_empty() else line.back().pos + 1
	for c in creatures[team]:
		c.pos = maxi(next, c.pos)
		next = c.pos + 1


func _summon(u: Unit) -> Creature:
	var c := companion(u)
	if not c:
		c = Creature.new(u)
		creatures[u.side].append(c)
		_align_creatures(u.side)
		history.append("%s · призыв → %s ×%d" % [u.tag(),c.tag(),c.stacks])
	else:
		c.dormant = false
		c.bind_action()
	return c


func _spend_stack(c: Creature, reason: String, damage := false) -> void:
	if c.stacks <= 0: return
	c.stacks -= 1
	history.append("%s · %s · осталось %d" % [c.tag(),reason,c.stacks])
	if damage: _event("trigger.damaged", c.side, c)
	if c.stacks == 0:
		creatures[c.side].erase(c)
		c.master.pause = cycle + 1
		history.append(c.tag() + " · гибель")
		_event("trigger.death", c.side, c)


func _neighbors(t: Unit) -> Array:
	var line := living(t.side)
	var index := line.find(t)
	var nearby := []
	if index > 0: nearby.append(line[index - 1])
	if index >= 0 and index + 1 < line.size(): nearby.append(line[index + 1])
	return nearby


func _applicable(t, action: String) -> bool:
	if t == null: return CATALOG.op(action) == "action.attack"
	if t is Creature: return t.stacks > 0
	if t.hp <= 0: return false
	match CATALOG.op(action):
		"action.heal": return t.hp < t.max_hp
		"action.break_armor": return t.card.rarity > 1
		"action.restore_armor": return t.card.rarity > 1 and not t.armor_broken() and t.armor < t.card.armor_stacks
		"action.remove_status": return not t.statuses.is_empty()
	return true


func _activate(u: Unit) -> void:
	if not result.is_empty() or u.hp <= 0 or not u.ready(): return
	source_unit = u
	_resolve(u)
	source_unit = null


func _resolve(u: Unit) -> void:
	var summoning := CATALOG.op(u.block("action")) == "action.summon"
	var created := summoning and companion(u) == null
	var caster: Creature = _summon(u) if summoning else null
	active_creature = caster
	var slot := "summon_action" if caster else "action"
	var action := u.block(slot)
	var rank := u.rank(slot)
	var side := CATALOG.op(u.block("side"))
	var modifier = CATALOG.entries.get(u.block("side"))
	var index := u.rank("side") - 1
	var scaled := CATALOG.entries[action].scaled()
	var gain := caster.paid_power if caster else 0.0
	var total := 0
	var damaged := {}
	var actor := caster.tag() if caster else u.tag() + " · " + u.title
	history.append("%s · %s" % [actor, CATALOG.titles[action]])
	var repetitions: int = modifier.ranks[index] if side == "side.double_turn" else 1
	for repeat in repetitions:
		var column := caster.pos if caster else u.pos
		var targets := _targets(u, column, action)
		if targets.is_empty() and CATALOG.op(action) == "action.attack" and CATALOG.opposite(u.block("target")):
			if not at_column(1-u.side, column) and not creatures[1-u.side].any(func(c): return c.pos == column):
				targets.append(null)
		# Freeze neighbors and all conditions before the first hit of this execution.
		var waves := {}
		var applicable := false
		for target in targets:
			if _applicable(target, action): applicable = true
			if scaled and side == "side.wave" and target is Unit:
				waves[target] = _neighbors(target)
				for neighbor in waves[target]:
					if _applicable(neighbor, action): applicable = true
		if not applicable:
			history.append("Нет подходящей цели · без оплаты")
			break
		if scaled and repeat == 0 and (not caster or created):
			gain = _pay(u)
			if caster: caster.paid_power = gain
		u.acted = cycle
		u.count += 1
		var strength := u.power() + gain
		var base := float(rank)
		if scaled:
			base = strength * CATALOG.entries[action].value(rank) / 100.0 * DATA.type_multiplier(u.card.card_type)
			if side == "side.crit" and u.count % modifier.ranks[index] == 0: base *= modifier.limits[index] / 100.0
		var values := {}
		for t in targets:
			if t is Creature: continue
			var bonus := _boost_bonus(u, t)
			if side == "side.growth":
				bonus += mini(modifier.limits[index], (cycle - 1) * modifier.ranks[index]) / 100.0
			values[t] = base * (1.0 + bonus)
		for t in targets:
			if t is Creature:
				if t.stacks <= 0: continue
				if CATALOG.op(action) == "action.attack":
					_hit_creature(t, damaged)
				else:
					_spend_stack(t, CATALOG.status_name(action))
				continue
			if t != null and t.hp <= 0: continue
			var value: float = values[t]
			if t == null:
				total += _avatar(1 - u.side, value)
			else:
				total += _effect(u, t, action, value, rank, strength)
				if not result.is_empty() or u.hp <= 0: return
				if side == "side.ricochet" and CATALOG.op(action) == "action.attack" and t.hp <= 0:
					_ricochet(u, base, index, damaged)
				if not result.is_empty(): return
				for neighbor in waves.get(t, []):
					if neighbor.hp <= 0: continue
					_effect(u, neighbor, action, value * modifier.ranks[index] / 100.0, rank, strength)
					if not result.is_empty() or u.hp <= 0: return
			if not result.is_empty() or u.hp <= 0: return
	if total > 0 and side == "side.vampirism" and u.card.card_type < 2:
		_heal(u, maxi(1, roundi(total * modifier.ranks[index] / 100.0)))
	if caster: _spend_stack(caster, "ход")


func _boost_bonus(u: Unit, t: Unit) -> float:
	return CATALOG.entries[u.block("boost")].value(u.rank("boost")) / 100.0 if _boost(u, t) else 0.0


func _hit_creature(c: Creature, damaged: Dictionary) -> void:
	if not damaged.has(c):
		damaged[c] = true
		_spend_stack(c, "урон", true)


func _ricochet(u: Unit, base: float, index: int, damaged: Dictionary) -> void:
	while result.is_empty() and u.hp > 0:
		var foes: Array = living(1 - u.side) + creatures[1 - u.side]
		if foes.is_empty(): return
		var t = foes[rng.randi_range(0, foes.size() - 1)]
		base *= CATALOG.entries[u.block("side")].ranks[index] / 100.0
		if t is Creature:
			_hit_creature(t, damaged)
			if t.stacks > 0: return
		else:
			_damage(t, base * (1.0 + _boost_bonus(u, t)), false)
			if t.hp > 0: return


func _effect(u: Unit, t: Unit, action: String, value: float, rank: int, strength := -1.0) -> int:
	if not _applicable(t, action): return 0
	var amount := maxi(1, roundi(value))
	if CATALOG.is_status(action):
		_apply_status(u, t, action, amount, strength)
		return 0
	match CATALOG.op(action):
		"action.attack":
			var pierce := CATALOG.op(u.block("side")) == "side.pierce"
			if pierce and not t.armor_broken():
				value *= 1.0 + t.armor * CATALOG.entries[u.block("side")].value(u.rank("side")) / 100.0
			return _damage(t, value, pierce)
		"action.heal": _heal(t, amount)
		"action.restore_armor":
			t.armor = mini(t.card.armor_stacks, t.armor + CATALOG.entries[action].value(rank))
			history.append("%s · броня ×%d" % [t.tag(), t.armor])
		"action.remove_status": _remove_statuses(t, CATALOG.entries[action].value(rank), t.side != u.side)
	return 0


func _apply_status(source: Unit, t: Unit, id: String, amount: int, strength := -1.0) -> void:
	if strength < 0: strength = source.power()
	if CATALOG.op(id) == "action.break_armor" and t.card.rarity == 1: return
	if t.statuses.has(id):
		amount += t.statuses[id].stacks
		t.statuses.erase(id)
	t.statuses[id] = {"stacks": amount, "tick": DATA.tick_value(id, strength),
		"source": source.get_instance_id()}
	history.append("%s · %s ×%d" % [t.tag(),CATALOG.status_name(id),amount])


func _status_damage(t: Unit, id: String, value: float, detonate: bool) -> void:
	var targets := [t]
	if CATALOG.entries[id].spread: targets.append_array(_neighbors(t))
	var cause := ("Детонация · " if detonate else "") + CATALOG.status_name(id)
	for target in targets:
		_damage(target,value,true,cause)
		if not result.is_empty(): return


func _decay(t: Unit, id: String) -> void:
	t.statuses[id].stacks -= 1
	if t.statuses[id].stacks == 0: t.statuses.erase(id)


func _tick_statuses(t: Unit) -> void:
	var frozen := CATALOG.status_key(t.statuses, "action.freeze")
	for id in t.statuses.keys():
		var state := t.statuses[id]
		if CATALOG.op(id) == "action.freeze" and (t.card.card_type == 1 or id != frozen): continue
		_decay(t, id)
		if CATALOG.op(id) == "action.dot":
			_status_damage(t,id,state.tick,false)
			if t.hp <= 0 or not result.is_empty(): return


func _remove_statuses(t: Unit, count: int, enemy: bool) -> void:
	var keys := t.statuses.keys()
	keys.reverse()
	for id in keys.slice(0, keys.size() if count == 0 else count):
		var state := t.statuses[id]
		t.statuses.erase(id)
		history.append("%s · снят статус «%s»" % [t.tag(),CATALOG.status_name(id)])
		if enemy and CATALOG.op(id) == "action.dot":
			_status_damage(t,id,state.tick * state.stacks,true)
			if t.hp <= 0 or not result.is_empty(): return

