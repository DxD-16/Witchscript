extends HBoxContainer
## Authoring in Godot writes directly into the project. Exports use writable storage.
signal card_loaded

const DIRECTORY := "res://Resources/Combat/Cards"
var folder := DIRECTORY if OS.has_feature("editor") else "user://Cards"
var current: CardView
var names := {}
var templates := {}
var title := LineEdit.new()
var menu := MenuButton.new()
var status := Label.new()
var confirm := ConfirmationDialog.new()


func _ready() -> void:
	title.placeholder_text = "Название карты"
	title.max_length = 80
	title.custom_minimum_size.x = 212
	title.text_changed.connect(func(value): names[current] = value)
	title.text_submitted.connect(func(_value): _save())
	add_child(title)
	var save := Button.new()
	save.text = "Сохранить"
	save.pressed.connect(_save)
	add_child(save)
	menu.text = "Загрузить ▾"
	menu.flat = false
	menu.about_to_popup.connect(_list_cards)
	menu.get_popup().id_pressed.connect(_load_card)
	add_child(menu)
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.clip_text = true
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(status)
	confirm.title = "Замена карты"
	confirm.ok_button_text = "Заменить"
	confirm.cancel_button_text = "Отмена"
	confirm.confirmed.connect(_write)
	add_child(confirm)


func select(card: CardView, reset := false) -> void:
	current = card
	if reset:
		names.erase(card)
		templates.erase(card)
	title.text = names.get(card, "")
	_message("Выбери слот на карте или в списке, затем блок и ранг.")


func _message(value: String, error := false) -> void:
	status.text = value
	status.tooltip_text = value
	status.modulate = Color("ff9999") if error else Color("dac7dc")


func _list_cards() -> void:
	var popup := menu.get_popup()
	popup.clear()
	if DirAccess.dir_exists_absolute(folder):
		for file in DirAccess.get_files_at(folder):
			if file.get_extension() == "tres":
				popup.add_item(file.get_basename(), popup.item_count)
	if not popup.item_count:
		popup.add_item("Пока нет сохранённых карт")
		popup.set_item_disabled(0, true)


func _load_card(index: int) -> void:
	var key := menu.get_popup().get_item_text(index)
	var card := _read(folder.path_join(key + ".tres"))
	if not card:
		_message("Не удалось прочитать карту «%s»." % key, true)
		return
	current.apply_definition(card, true)
	templates[current] = card.is_template()
	names[current] = key
	title.text = key
	card_loaded.emit()
	_message("Загружено из %s" % folder.path_join(key + ".tres"))


func _read(path: String) -> CardDefinition:
	return ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as CardDefinition


func _save() -> void:
	var key := title.text.strip_edges()
	if key.is_empty() or not key.is_valid_filename() or key.begins_with(".") or key.ends_with("."):
		_message("Введи допустимое имя файла без расширения.", true)
		return
	title.text = key
	names[current] = key
	var path := folder.path_join(key + ".tres")
	if FileAccess.file_exists(path):
		if not _read(path):
			_message("Этот файл не является картой. Выбери другое имя.", true)
			return
		confirm.dialog_text = "Заменить «%s» во всех колодах с этой картой?" % key
		confirm.popup_centered()
	else:
		_write()


func _card_uid(path: String) -> int:
	# The running game lacks the editor's UID cache. Read the text resource header.
	if FileAccess.file_exists(path):
		var file := FileAccess.open(path, FileAccess.READ)
		if file:
			var header := file.get_line()
			if header.contains(' uid="uid://'):
				var uid := ResourceUID.text_to_id(header.get_slice(' uid="', 1).get_slice('"', 0))
				if uid != ResourceUID.INVALID_ID:
					return uid
	return ResourceUID.create_id()


func export_card() -> CardDefinition:
	var card := current.to_definition()
	card.resource_name = title.text
	if templates.get(current, false) and not card.manual_stats:
		card.roll = {}
		card.rarity = current.rarity
		card.third_slot = 0
	return card


func _write() -> void:
	var path := folder.path_join(title.text + ".tres")
	var card := export_card()
	var err := DirAccess.make_dir_recursive_absolute(folder)
	var temp := folder.path_join(".saving-%s.tres" % Time.get_ticks_usec())
	if err == OK:
		err = ResourceSaver.save(card, temp)
	if err == OK and folder == DIRECTORY:
		err = ResourceSaver.set_uid(temp, _card_uid(path))
	if err == OK:
		err = DirAccess.rename_absolute(temp, path)
	if err != OK:
		if FileAccess.file_exists(temp):
			DirAccess.remove_absolute(temp)
		_message("Ошибка сохранения — " + error_string(err), true)
		return
	_message("Сохранено в " + path)
