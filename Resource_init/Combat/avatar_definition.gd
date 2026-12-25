@tool
class_name AvatarDefinition
extends Resource
## Shared avatar settings. Current health and support timing belong to the battle.
enum Support { NONE, HEAL, ARMOR }
enum Priority { LOWEST_HP, MOST_MISSING, FRONT, RANDOM }

@export var title := "Аватар"
@export var portrait: Texture2D
@export_range(1, 99999) var max_hp := 60
@export_range(3, 6) var positions := 6
@export_group("Aura")
## Flat power bonus for allied cards on the field.
@export_range(0, 999) var power_bonus := 0
@export_group("Support")
@export_enum("Нет", "Лечение", "Броня") var effect: int = Support.NONE
@export_range(1, 99) var interval := 2
@export_range(1, 999) var amount := 3
@export_range(1, 6) var targets := 1
@export_enum("Меньше HP", "Больше потерь", "По позиции", "Случайно") var priority: int = Priority.LOWEST_HP


func description() -> String:
	var lines := PackedStringArray([title + " · позиций %d" % positions])
	if power_bonus: lines.append("Аура · +%d к силе союзных карт на поле" % power_bonus)
	if effect != Support.NONE:
		lines.append("Интервал в циклах · %d. Целей · %d" % [interval,targets])
		lines.append(("Лечение · +%d HP" if effect == Support.HEAL else "Броня · +%d ст.") % amount)
		lines.append(["Сначала меньше HP", "Сначала больше потерь", "Слева направо", "Случайные цели"][priority])
	return "\n".join(lines)
