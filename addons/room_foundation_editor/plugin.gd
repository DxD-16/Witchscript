@tool
extends EditorPlugin

const DockScript = preload("res://addons/room_foundation_editor/room_foundation_dock.gd")
const PaintedDockScript = preload(
	"res://addons/room_foundation_editor/room_painted_dock.gd"
)

var dock: Control
var painted_dock: Control


func _enter_tree() -> void:
	dock = DockScript.new()
	dock.name = "RoomFoundationEditor"
	dock.undo_redo = get_undo_redo()
	add_control_to_dock(DOCK_SLOT_RIGHT_UL, dock)
	painted_dock = PaintedDockScript.new()
	painted_dock.name = "RoomPaintedEditor"
	add_control_to_dock(DOCK_SLOT_RIGHT_UL, painted_dock)


func _exit_tree() -> void:
	if dock == null:
		if painted_dock != null:
			remove_control_from_docks(painted_dock)
			painted_dock.queue_free()
		return
	remove_control_from_docks(dock)
	dock.queue_free()
	if painted_dock != null:
		remove_control_from_docks(painted_dock)
		painted_dock.queue_free()
