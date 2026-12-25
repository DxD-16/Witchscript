@tool
class_name BlockDefinition
extends Resource
## Один предмет каталога. Копируйте ресурс, меняйте ключ и параметры.

const Condition = preload("res://Resource_init/Combat/block_condition.gd")
const MODES := {
	"trigger.turn": "Триггер · Мой ход",
	"trigger.damaged": "Триггер · Урон",
	"trigger.healed": "Триггер · Лечение",
	"trigger.death": "Триггер · Гибель",
	"trigger.cycle_start": "Триггер · Начало цикла",
	"trigger.cycle_end": "Триггер · Конец цикла",
	"action.attack": "Действие · Атака",
	"action.heal": "Действие · Лечение",
	"action.dot": "Действие · Периодический урон",
	"action.weakness": "Действие · Слабость",
	"action.freeze": "Действие · Заморозка",
	"action.break_armor": "Действие · Поломка брони",
	"action.summon": "Действие · Призыв",
	"action.restore_armor": "Действие · Вернуть броню",
	"action.remove_status": "Действие · Снять статусы",
	"target.select": "Цель · Выбор целей",
	"boost.bonus": "Усиление · Бонус по условию",
	"cost.blood": "Цена · Потеря HP",
	"cost.armor": "Цена · Потеря брони",
	"cost.cleanse": "Цена · Очистить себя",
	"cost.overload": "Цена · Пропуск активации",
	"side.vampirism": "Побочка · Вампиризм",
	"side.crit": "Побочка · Крит",
	"side.wave": "Побочка · Волна",
	"side.double_turn": "Побочка · Повторы",
	"side.ricochet": "Побочка · Рикошет",
	"side.growth": "Побочка · Рост",
	"side.pierce": "Побочка · Пробитие"
}

## Латиница, цифры и подчёркивание без префикса. После выпуска ключ не меняйте.
@export var key := "":
	set(value):
		key = value
		emit_changed()
@export var title := "":
	set(value):
		title = value
		emit_changed()
## Короткая подпись для галереи. Можно оставить пустой.
@export var caption := "":
	set(value):
		caption = value
		emit_changed()
@export var icon: Texture2D:
	set(value):
		icon = value
		emit_changed()
## Необязательная авторская подсказка. Пустое поле включает автоматическое описание.
@export_multiline var phrase := "":
	set(value):
		phrase = value
		emit_changed()
@export_storage var mechanic := "action.attack":
	set(value):
		mechanic = value
		emit_changed()
		notify_property_list_changed()
@export var behavior: int:
	get: return MODES.keys().find(mechanic)
	set(value):
		if value < 0 or value >= MODES.size() or value == behavior: return
		mechanic = MODES.keys()[value]
		# A new mechanic has its own units. Start with safe, editable defaults.
		match mechanic:
			"action.summon": ranks = Vector3i(3,5,10)
			"action.restore_armor", "cost.armor": ranks = Vector3i(1,2,3)
			"action.remove_status": ranks = Vector3i(1,2,0)
			"action.dot", "action.freeze", "action.weakness", "action.break_armor": ranks = Vector3i(10,13,17)
			"boost.bonus": ranks = Vector3i(30,60,100)
			"cost.blood": ranks = Vector3i(15,20,25)
			"cost.cleanse", "side.vampirism": ranks = Vector3i(20,30,40)
			"cost.overload", "side.ricochet": ranks = Vector3i(140,170,200)
			"side.crit":
				ranks = Vector3i(4,3,2)
				limits = Vector3i(200,200,200)
			"side.wave": ranks = Vector3i(30,50,75)
			"side.growth":
				ranks = Vector3i(5,10,15)
				limits = Vector3i(25,50,75)
			"side.pierce": ranks = Vector3i(0,10,20)
			"side.double_turn": ranks = Vector3i(2,3,4)
			_: ranks = Vector3i(100,130,170)

## X / Y / Z соответствуют I / II / III. Урон, лечение и статусы в % силы.
## У снятия статусов 0 означает все. Рикошет и перегрузка в % (170 = ×1,7).
@export var ranks := Vector3i(100, 130, 170):
	set(value):
		ranks = value
		emit_changed()
## Для Роста — предел в процентах, для Крита — множитель в процентах.
@export var limits := Vector3i(200, 200, 200):
	set(value):
		limits = value
		emit_changed()
@export_enum("Союзники", "Враги", "Обе стороны", "Сам владелец") var scope := 0:
	set(value):
		scope = value
		emit_changed()
		notify_property_list_changed()
@export_enum("Враги", "Союзники", "Сам владелец") var team := 0:
	set(value):
		team = value
		emit_changed()
@export_enum("По позиции", "Напротив", "Случайно", "Меньше HP", "Больше HP", "Меньше силы", "Больше силы", "Больше потеряно HP", "С конца ряда") var order := 0:
	set(value):
		order = value
		emit_changed()
		notify_property_list_changed()
## 0 выбирает все подходящие цели.
@export_range(0, 99) var count := 1:
	set(value):
		count = value
		emit_changed()
@export var allow_creatures := true:
	set(value):
		allow_creatures = value
		emit_changed()
@export var exclude_owner := false:
	set(value):
		exclude_owner = value
		emit_changed()
@export var status_title := "":
	set(value):
		status_title = value
		emit_changed()
## Доля силы за тик для каждого получателя. Пример — 0.25 для Огня.
@export_range(0.001, 10, 0.001) var tick_factor := 0.5:
	set(value):
		tick_factor = value
		emit_changed()
@export var spread := false:
	set(value):
		spread = value
		emit_changed()
@export_range(0, 100) var weakness_percent := 30:
	set(value):
		weakness_percent = value
		emit_changed()
@export_enum("Все условия", "Хотя бы одно") var match_mode := 0:
	set(value):
		match_mode = value
		emit_changed()
@export var conditions: Array[Condition] = []:
	set(value):
		conditions = value
		emit_changed()


func _validate_property(property: Dictionary) -> void:
	var show := true
	match property.name:
		&"behavior":
			property.hint = PROPERTY_HINT_ENUM
			property.hint_string = ",".join(MODES.values())
			property.usage = PROPERTY_USAGE_EDITOR
		&"ranks": show = category() not in ["target","trigger"]
		&"limits": show = mechanic in ["side.crit","side.growth"]
		&"scope": show = mechanic in ["trigger.damaged","trigger.healed","trigger.death"]
		&"team", &"order", &"count", &"exclude_owner": show = category() == "target"
		&"allow_creatures": show = category() == "target" and order in [0,1,2,8]
		&"status_title": show = is_status()
		&"tick_factor", &"spread": show = mechanic == "action.dot"
		&"weakness_percent": show = mechanic == "action.weakness"
		&"conditions", &"match_mode": show = category() in ["trigger","target","boost"] and mechanic != "trigger.turn"
	if not show: property.usage = PROPERTY_USAGE_STORAGE


func category() -> String:
	return mechanic.get_slice(".", 0)


func id() -> String:
	return category() + "." + key


func is_status() -> bool:
	return mechanic in ["action.dot","action.weakness","action.freeze","action.break_armor"]


func scaled() -> bool:
	return is_status() or mechanic in ["action.attack","action.heal"]


func value(rank: int) -> int:
	return ranks[clampi(rank,1,3)-1]


func accepts(battle, owner, target) -> bool:
	if conditions.is_empty(): return true
	for cond in conditions:
		var passed: bool = cond.matches(battle, owner, target) != cond.invert
		if passed == (match_mode == 1): return passed
	return match_mode == 0


func describe_conditions() -> String:
	var parts := PackedStringArray()
	for cond in conditions:
		if cond: parts.append(cond.describe())
	return (" и " if match_mode == 0 else " или ").join(parts)


func details(rank: int) -> String:
	var n := value(rank)
	var extra := ""
	match mechanic:
		"target.select":
			extra = ["Враги", "Союзники", "Владелец"][team]
			if team != 2:
				extra += " · " + ["по позиции","напротив","случайно","меньше HP","больше HP","меньше силы","больше силы","больше потеряно HP","с конца ряда"][order]
				extra += " · " + ("до %d" % count if count else "все")
				if exclude_owner: extra += " · кроме владельца"
				if not allow_creatures or order in [3,4,5,6,7]: extra += " · без существ"
		"trigger.damaged","trigger.healed","trigger.death":
			extra = ["Союзники","Враги","Обе стороны","Владелец"][scope]
		"action.summon","action.restore_armor","cost.armor": extra = "Стаков — %d" % n
		"action.remove_status": extra = "Видов — %d" % n if n else "Все виды"
		"side.double_turn": extra = "Исполнений — %d" % n
		"side.crit": extra = "Каждое %d-е действие ×%s" % [n,limits[rank-1]/100.0]
		"side.growth": extra = "+%d%% за цикл, предел %d%%" % [n,limits[rank-1]]
		"side.pierce": extra = "+%d%% за стак брони" % n
		"side.ricochet","cost.overload": extra = "×%s" % (n/100.0)
		"cost.blood": extra = "%d%% максимума HP" % n
		"cost.cleanse": extra = "+%d%% за вид статуса" % n
		"boost.bonus","side.wave","side.vampirism": extra = "%d%%" % n
		_:
			if scaled(): extra = "%d%% силы" % n
			if is_status(): extra += " → стаки"
			if mechanic == "action.dot":
				extra += " · тик ×%s" % tick_factor
				if spread: extra += " с соседями"
			if mechanic == "action.weakness": extra += " · −%d%% силы" % weakness_percent
	var lines := PackedStringArray([MODES[mechanic]])
	if extra: lines.append(extra)
	if conditions and category() in ["target","boost","trigger"]: lines.append(describe_conditions())
	return "\n".join(lines)


func issue() -> String:
	if not MODES.has(mechanic): return "неизвестная механика"
	if not key.is_valid_ascii_identifier() or key != key.to_lower(): return "нужен ключ вида frost_bite"
	if key in ["on_play","apply_status"] or (id() == "trigger.turn") != (mechanic == "trigger.turn"): return "зарезервированный ключ или триггер"
	if title.strip_edges().is_empty() or not icon: return "нужны название и иконка"
	if category() in ["action","cost","boost","side"]:
		var minimum := 0 if mechanic in ["action.remove_status","side.pierce"] else 1
		if ranks[ranks.min_axis_index()] < minimum: return "значения рангов слишком малы"
	if mechanic == "side.double_turn" and ranks[ranks.max_axis_index()] > 64: return "максимум 64 исполнения"
	if mechanic == "side.crit" and limits[limits.min_axis_index()] <= 0: return "нужен множитель крита"
	if mechanic == "action.dot" and tick_factor <= 0: return "нужен коэффициент тика"
	if team not in [0,1,2] or order < 0 or order > 8 or count < 0: return "недопустимые параметры цели"
	if scope < 0 or scope > 3 or match_mode not in [0,1]: return "неверная область события или режим проверки"
	if mechanic == "target.select" and team == 2 and exclude_owner: return "владелец исключён из собственных целей"
	if category() in ["boost","target","trigger"]:
		for cond in conditions:
			if not cond: return "пустое условие"
			if cond.test < 0 or cond.test > 12: return "неизвестная проверка"
			if cond.test in [0,1] and (cond.threshold < 0 or cond.threshold > 100): return "порог HP вне 0–100%"
			if cond.test == 5 and cond.threshold < 1: return "нумерация позиций с 1"
	return ""
