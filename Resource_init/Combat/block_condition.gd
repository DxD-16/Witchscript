@tool
class_name BlockCondition
extends Resource
## Условие для усиления, выбора цели или триггера.

@export_enum("Цель или участник события", "Владелец блока") var subject := 0:
	set(value):
		subject = value
		emit_changed()
@export_enum("HP ниже %", "HP не ниже %", "Полное HP", "Есть статус", "Без защиты", "Позиция", "Своих карт меньше", "Предыдущая карта действовала", "Цикл от", "Стаков брони от", "Сила от", "Существо", "Есть ранения") var test := 0:
	set(value):
		test = value
		emit_changed()
		notify_property_list_changed()
@export var threshold := 50:
	set(value):
		threshold = value
		emit_changed()
## Пусто — любой статус. Иначе полный ID действия, например action.poison.
@export var status_id := "":
	set(value):
		status_id = value
		emit_changed()
@export var invert := false:
	set(value):
		invert = value
		emit_changed()


func _validate_property(property: Dictionary) -> void:
	if property.name == &"threshold" and test not in [0,1,5,8,9,10]: property.usage = PROPERTY_USAGE_STORAGE
	if property.name == &"status_id" and test != 3: property.usage = PROPERTY_USAGE_STORAGE


func matches(battle, owner, target) -> bool:
	var actor = owner if subject == 1 else target
	if actor == null: return false
	var creature: bool = "master" in actor
	match test:
		11: return creature
		4: return creature or actor.armor <= 0 or actor.armor_broken()
		5: return actor.pos + 1 == threshold
		6: return battle.living(actor.side).size() < battle.living(1-actor.side).size()
		7:
			for pos in range(actor.pos-1, -1, -1):
				var previous = battle.at_column(actor.side, pos)
				if previous: return previous.acted == battle.cycle
			return false
		8: return battle.cycle >= threshold
	if creature: return false
	match test:
		0: return actor.hp * 100 < actor.max_hp * threshold
		1: return actor.hp * 100 >= actor.max_hp * threshold
		2: return actor.hp == actor.max_hp
		3: return not actor.statuses.is_empty() if status_id.is_empty() else actor.statuses.has(status_id)
		9: return actor.armor >= threshold and not actor.armor_broken()
		10: return actor.power() >= threshold
		12: return actor.hp < actor.max_hp
	return false


func describe() -> String:
	var check: String = [
		"HP ниже %d%%" % threshold, "HP не ниже %d%%" % threshold, "полное HP",
		"есть статус " + status_id, "нет рабочей брони", "позиция №%d" % threshold,
		"на стороне меньше карт", "предыдущая карта уже действовала", "цикл от %d" % threshold,
		"стаков брони от %d" % threshold, "сила от %d" % threshold, "существо", "есть ранения"
	][test]
	return ("у владельца — " if subject else "у цели — ") + ("исключить " if invert else "") + check.strip_edges()
