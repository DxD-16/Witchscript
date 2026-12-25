@tool
class_name BlockView
extends Control
## Only block_id and rank describe the selected block. No combat logic here.

const CATALOG = preload("res://Resources/Combat/block_catalog.tres")
const COLORS := {
	"trigger": Color("ffc467"), "action": Color("89e6cb"),
	"target": Color("8ec3ff"), "boost": Color("ffdc87"),
	"cost": Color("ff8790"), "side": Color("cd9eff"),
}

@export_storage var block_id: String = "action.attack":
	set(value):
		block_id = value
		_refresh()

## The dropdown is an editor proxy. Never serialize a catalog index.
@export var block: int:
	get:
		return CATALOG.icons.keys().find(block_id)
	set(index):
		if index >= 0 and index < CATALOG.icons.size():
			block_id = CATALOG.icons.keys()[index]

@export_enum("I:1", "II:2", "III:3") var rank: int = 1:
	set(value):
		rank = clampi(value, 1, 3)
		_refresh()

@export var caption_width := 106:
	set(value):
		caption_width = value
		_refresh()

@export var show_name := false:
	set(value):
		show_name = value
		_refresh()


func _validate_property(property: Dictionary) -> void:
	if property.name == &"block":
		var choices := PackedStringArray()
		for id in CATALOG.icons:
			choices.append(CATALOG.display_name(id).replace(",", " ").replace(":", " "))
		property.hint = PROPERTY_HINT_ENUM
		property.hint_string = ",".join(choices)
		property.usage = PROPERTY_USAGE_EDITOR


func _ready() -> void:
	if Engine.is_editor_hint() and not CATALOG.changed.is_connected(_catalog_changed):
		CATALOG.changed.connect(_catalog_changed)
	_refresh()


func _catalog_changed() -> void:
	notify_property_list_changed()
	_refresh()


func _refresh() -> void:
	if not is_node_ready():
		return
	custom_minimum_size = Vector2(caption_width, 80) if show_name else Vector2(44, 48)
	if not get_parent() is Container:
		size = custom_minimum_size
	$Icon.texture = CATALOG.icons.get(block_id)
	var entry = CATALOG.entries.get(block_id)
	$Caption.text = entry.caption if entry and entry.caption else CATALOG.titles.get(block_id, block_id)
	$Caption.add_theme_constant_override("line_spacing", -2)
	$Caption.offset_left = -caption_width / 2.0
	$Caption.offset_right = caption_width / 2.0
	$Caption.max_lines_visible = 2
	$Caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	$Caption.visible = show_name
	tooltip_text = CATALOG.tooltip(block_id, rank)
	queue_redraw()


func _draw() -> void:
	var accent: Color = COLORS.get(block_id.get_slice(".", 0), Color.WHITE)
	var x := floori((size.x - 44) / 2.0)
	draw_rect(Rect2(x + 2, 0, 40, 48), Color("0c0912"))
	draw_rect(Rect2(x, 2, 44, 44), Color("0c0912"))
	draw_rect(Rect2(x + 2, 2, 40, 44), accent.darkened(0.65), false, 2)
	draw_rect(Rect2(x + 4, 4, 36, 34), accent.darkened(0.86))
	for edge in [x + 2, x + 36]:
		for y in [1, 45]:
			draw_rect(Rect2(edge, y, 6, 2), accent)
	for i in rank:
		var center := x + 22 + (2 * i - rank + 1) * 5
		draw_rect(Rect2(center - 1, 39, 2, 6), accent)
		draw_rect(Rect2(center - 3, 41, 6, 2), accent)
		draw_rect(Rect2(center - 1, 41, 2, 2), Color("fff3c5"))
