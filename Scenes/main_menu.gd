extends Node2D

@export var transition_duration: float = 0.45

@onready var menu_buttons: Control = $Main_Menu/menu_background/menu_btns
@onready var quit_dialog: Control = $Main_Menu/menu_background/quit_dialog
@onready var menu_quit_button: Button = $Main_Menu/menu_background/menu_btns/quit_btn
@onready var cancel_button: Button = $Main_Menu/menu_background/quit_dialog/VBoxContainer/HBoxContainer/cancel_btn
@onready var dialog_quit_button: Button = $Main_Menu/menu_background/quit_dialog/VBoxContainer/HBoxContainer/quit_btn

var _buttons_home_y: float
var _dialog_home_y: float
var _transition: Tween

func _ready() -> void:
	_buttons_home_y = menu_buttons.position.y
	_dialog_home_y = quit_dialog.position.y
	menu_quit_button.pressed.connect(_show_quit_dialog)
	cancel_button.pressed.connect(_hide_quit_dialog)
	dialog_quit_button.pressed.connect(_quit_game)

func _show_quit_dialog() -> void:
	_animate_positions(_buttons_home_y + 400.0, _dialog_home_y - 400.0)

func _hide_quit_dialog() -> void:
	_animate_positions(_buttons_home_y, _dialog_home_y)

func _animate_positions(buttons_y: float, dialog_y: float) -> void:
	if _transition and _transition.is_valid():
		_transition.kill()
	_transition = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_transition.set_parallel(true)
	_transition.tween_property(menu_buttons, "position:y", buttons_y, transition_duration)
	_transition.tween_property(quit_dialog, "position:y", dialog_y, transition_duration)

func _quit_game() -> void:
	get_tree().quit()
