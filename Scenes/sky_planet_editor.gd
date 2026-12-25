@tool
extends ColorRect

const SKY_PATH := "res://Scenes/star_sky.tscn"

@export_tool_button("Сохранить и вернуться к небу", "Save") var save_planet := _save_and_return


func _save_and_return() -> void:
	if not Engine.is_editor_hint() or get_tree().edited_scene_root != self:
		push_warning("Откройте сцену планеты через значок рядом с её именем в StarSky.")
		return
	var editor := Engine.get_singleton("EditorInterface")
	var error := int(editor.call("save_scene"))
	if error != OK:
		push_error("Не удалось сохранить планету — " + error_string(error))
		return
	editor.call_deferred("open_scene_from_path", SKY_PATH)
