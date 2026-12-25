@tool
class_name CardSkin
extends Resource
## Shared artwork only. Card stats and equipped actions belong to the individual view.

## Frame at index 0 is used for 1 star. Atlas regions and individual textures both work.
@export var frames: Array[Texture2D] = []:
	set(value):
		frames = value
		emit_changed()

@export var armor_icon: Texture2D:
	set(value):
		armor_icon = value
		emit_changed()

@export_group("HP")
@export var hp_under: Texture2D:
	set(value):
		hp_under = value
		emit_changed()

@export var hp_fill: Texture2D:
	set(value):
		hp_fill = value
		emit_changed()

@export var hp_over: Texture2D:
	set(value):
		hp_over = value
		emit_changed()
