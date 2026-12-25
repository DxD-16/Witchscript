@tool
class_name AbilityPreview
extends Resource
## The three components correspond to ranks I, II and III.
@export var phrases: Dictionary[String, String]
@export_range(0.1,10.0,0.1) var suicide_multiplier := 2.0
@export_range(0.1,10.0,0.1) var trap_multiplier := 2.0


func type_multiplier(kind: int) -> float:
	if kind == 2: return suicide_multiplier
	if kind == 3: return trap_multiplier
	return 1.0


func price_units(id: String, rank: int, hp: int, maximum: int, stacks: int, statuses: Dictionary) -> int:
	match CATALOG.op(id):
		"cost.blood":
			var loss := maxi(1, roundi(maximum * CATALOG.entries[id].value(rank) / 100.0))
			return loss if hp > loss else 0
		"cost.armor": return 0 if CATALOG.status_key(statuses, "action.break_armor") != "" else mini(CATALOG.entries[id].value(rank), stacks)
		"cost.cleanse": return statuses.size()
		"cost.overload": return 1
	return 0


func power_gain(id: String, rank: int, units: int, power: float, armor: int) -> float:
	if units <= 0: return 0.0
	match CATALOG.op(id):
		"cost.blood": return float(units)
		"cost.armor": return float(armor * units)
		"cost.cleanse": return power * units * CATALOG.entries[id].value(rank) / 100.0
		"cost.overload": return power * (CATALOG.entries[id].value(rank) / 100.0 - 1.0)
	return 0.0

const CATALOG = preload("res://Resources/Combat/block_catalog.tres")
const MISSING := {
	"trigger": "Триггер", "action": "Действие",
	"target": "Цель", "summon_action": "Действие существа"
}


func _title(card, slot: String) -> String:
	var id: String = card.get_block_id(slot)
	var rank: int = card.get_block_rank(slot)
	return "%s %s" % [CATALOG.titles.get(id, id), "I".repeat(rank)]


func _phrase(id: String, value: Variant = "") -> String:
	if id == "trigger.on_play": return "При розыгрыше"
	var b := CATALOG.entries[id]
	var text := b.phrase
	if not text:
		text = phrases.get(b.mechanic, b.title)
		if b.is_status():
			text = CATALOG.status_name(id) + " · " + text
			if b.mechanic == "action.dot" and b.spread: text += " Затрагивает обоих соседей."
		if b.mechanic in ["trigger.damaged","trigger.healed","trigger.death"]:
			text += " · " + ["союзники","враги","обе стороны","сама карта"][b.scope]
		if b.category() == "boost": text = "если " + b.describe_conditions() if b.conditions else "без условий"
		elif b.conditions and b.category() in ["trigger","target"]: text += " · " + b.describe_conditions()
	return text.replace("{value}", str(value))


func _amount(base: float, bonus: int = 0, critical_percent: int = 100) -> int:
	return maxi(1, roundi(base * (100 + bonus) / 100.0 * critical_percent / 100.0))


func _modifier(card, slot: String, effect: String) -> String:
	return _title(card, slot) + " — " + effect.left(1).to_lower() + effect.substr(1)


func weakness(statuses: Dictionary) -> int:
	var loss := 0
	for id in statuses:
		if CATALOG.op(id) == "action.weakness":
			loss = maxi(loss, CATALOG.entries[id].weakness_percent)
	return loss


func effective_power(power: int, loss: int) -> float:
	return power * (1.0 - loss / 100.0)


func tick_value(action: String, power: float) -> float:
	return power * CATALOG.entries[action].tick_factor if CATALOG.op(action) == "action.dot" else 0.0


func describe(card) -> String:
	var missing := PackedStringArray()
	for slot in card.active_slots():
		var id: String = card.get_block_id(slot)
		if id and (not CATALOG.icons.has(id) or not CardDefinition.fits(slot, id)):
			return "Ошибка сборки · неподходящий блок %s (%s)" % [id, slot]
		if id and card.block_ranks.get(slot, 1) not in [1,2,3]:
			return "Ошибка сборки · недопустимый ранг " + id
		if MISSING.has(slot) and not CATALOG.icons.has(card.get_block_id(slot)):
			missing.append(MISSING[slot])
	if not missing.is_empty():
		return "Способность не собрана\nЗаполни слоты — " + ", ".join(missing) + "."

	var trigger: String = card.get_block_id("trigger")
	var timing := _phrase(trigger)
	if card.card_type in [card.CardType.SUICIDE, card.CardType.TRAP]:
		timing += " · один раз за бой"
	var power := effective_power(card.power, weakness(card.statuses))
	if card.summon_gain >= 0: power += card.summon_gain
	var power_text := str(card.power)
	if power != card.power: power_text += " → " + str(snappedf(power,0.01))
	var lines := PackedStringArray([
		"%s   ·   Сила %s" % [_title(card, "action"), power_text],
		timing + "\nЦель — " + _phrase(card.get_block_id("target"))
	])
	var slot := "action"
	if CATALOG.op(card.get_block_id(slot)) == "action.summon":
		var stacks: int = CATALOG.entries[card.get_block_id(slot)].value(card.get_block_rank(slot))
		lines.append(_phrase(card.get_block_id(slot), stacks))
		lines.append("Сразу действует после последней карты. Теряет стак за ход, попадание или негативный статус.")
		if card.card_type >= 2:
			lines.append("Со следующего цикла действует самостоятельно после обычных карт.")
		else:
			lines.append("После гибели призыватель пропускает следующий цикл.")
		slot = "summon_action"
		lines.append("Существо · " + _title(card, slot))

	var action: String = card.get_block_id(slot)
	var rank: int = card.get_block_rank(slot)
	var rule := CATALOG.entries[action]
	var scaled := rule.scaled()
	var allies: bool = CATALOG.entries[card.get_block_id("target")].team != 0
	if allies and (rule.mechanic == "action.attack" or rule.is_status()):
		lines.append("Внимание! Действие навредит союзникам.")
	elif not allies and rule.mechanic in ["action.heal", "action.restore_armor"]:
		lines.append("Внимание! Действие поможет противнику.")
	if rule.mechanic == "action.break_armor": lines.append("На 1★ не действует.")
	var base := 0.0
	if scaled:
		var multiplier := type_multiplier(card.card_type)
		base = power * rule.value(rank) / 100.0 * multiplier
		if multiplier != 1.0: lines.append("Множитель типа ×%s" % str(multiplier))
		var phrase := _phrase(action, _amount(base))
		lines.append(phrase.replace("{tick}", str(_amount(tick_value(action,power)))).replace("{loss}",str(rule.weakness_percent)))
		if rule.mechanic == "action.attack" and CATALOG.opposite(card.get_block_id("target")):
			lines.append("Если позиция пуста, удар получает аватар.")
	elif rule.mechanic == "action.remove_status":
		lines.append(_phrase(action, "все статусы" if not rule.value(rank) else "видов статусов — %d" % rule.value(rank)))
		if allies:
			lines.append("Очищает союзников без детонации.")
		else:
			lines.append("На враге яд и огонь детонируют.")
	else:
		lines.append(_phrase(action, rule.value(rank)))

	var bonus := 0
	var boost: String = card.get_block_id("boost")
	if not boost.is_empty():
		var effect := "Не влияет на это действие."
		if scaled:
			bonus = CATALOG.entries[boost].value(card.get_block_rank("boost"))
			var condition := _phrase(boost)
			var joiner := ", " if condition.begins_with("если ") else " "
			effect = "+%d%%" % bonus + joiner + condition + "."
		lines.append(_modifier(card, "boost", effect))

	var cost: String = card.get_block_id("cost")
	if not cost.is_empty():
		var effect := "Цена не списывается."
		var level: int = card.get_block_rank("cost")
		var units := price_units(cost, level, card.hp, card.max_hp, card.armor_stacks, card.statuses)
		if scaled:
			var price := CATALOG.entries[cost]
			var payment: Variant = price.value(level)
			if price.mechanic == "cost.blood": payment = _amount(card.max_hp * payment / 100.0)
			if price.mechanic == "cost.overload": payment /= 100.0
			effect = _phrase(cost, payment)
			if slot == "summon_action": effect += " Только при создании. Бонус до гибели существа."
			if card.summon_gain >= 0:
				effect = "Существо уже призвано. Учтено +%s к силе, повторной платы нет." % snappedf(card.summon_gain, 0.01)
			elif units > 0:
				var strength: float = card.power if price.mechanic == "cost.cleanse" else power
				strength += power_gain(cost, level, units, strength, card.armor)
				base = strength * rule.value(rank) / 100.0 * type_multiplier(card.card_type)
				effect += " При оплате сила %s, величина %d." % [snappedf(strength, 0.01), _amount(base)]
				if rule.mechanic == "action.dot":
					effect += " Тик %d." % _amount(tick_value(action, strength))
			else: effect += " Сейчас оплатить нельзя."
		lines.append(_modifier(card, "cost", effect))

	var side_id: String = card.get_block_id("side")
	var side := CATALOG.op(side_id)
	var critical := 0
	if not side.is_empty():
		var index: int = card.get_block_rank("side") - 1
		var mod_rule := CATALOG.entries[side_id]
		var effect := _phrase(side_id)
		if (not scaled and side in ["side.crit", "side.growth", "side.wave"]) or (
			rule.mechanic != "action.attack" and side in ["side.pierce", "side.vampirism", "side.ricochet"]):
			effect = "Не влияет на это действие."
		elif side == "side.wave": effect = _phrase(side_id, mod_rule.ranks[index])
		elif side == "side.growth":
			effect = _phrase(side_id, mod_rule.ranks[index]).replace("{cap}", str(mod_rule.limits[index]))
			var growth := mini(mod_rule.limits[index], (card.battle_cycle - 1) * mod_rule.ranks[index])
			bonus += growth
			effect += " Сейчас +%d%%." % growth
		elif side == "side.ricochet": effect = _phrase(side_id, mod_rule.ranks[index] / 100.0)
		elif side == "side.pierce": effect = _phrase(side_id, mod_rule.ranks[index])
		elif side == "side.double_turn": effect = _phrase(side_id, mod_rule.ranks[index])
		elif side == "side.vampirism" and card.card_type >= 2: effect = "У разовой карты нет HP для лечения."
		elif side == "side.crit":
			critical = mod_rule.limits[index]
			effect = _phrase(side_id, mod_rule.ranks[index]).replace("{crit}",str(critical / 100.0))
			effect += " До крита действий — %d." % (mod_rule.ranks[index] - card.action_count % mod_rule.ranks[index])
		elif side == "side.vampirism":
			effect = _phrase(side_id, mod_rule.ranks[index])
		lines.append(_modifier(card, "side", effect))

	if bonus > 0 or critical:
		var result := "С усилением — %d" % _amount(base, bonus) if bonus > 0 else ""
		if critical:
			result += ("   ·   " if bonus > 0 else "") + "Крит — %d" % _amount(base, bonus, critical)
		lines.append(result)
	return "\n".join(lines)
