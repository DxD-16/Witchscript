extends Node2D

@export var transition_duration: float = 0.45
## Seconds to reach the sky material's configured brightness. Zero skips the fade.
@export_range(0.0, 30.0, 0.1) var sky_fade_duration := 3.0

@onready var star_sky: ColorRect = $Main_Menu/menu_background/StarSky

@onready var menu_buttons: Control = $Main_Menu/menu_background/menu_btns
@onready var quit_dialog: Control = $Main_Menu/menu_background/quit_dialog
@onready var menu_quit_button: Button = $Main_Menu/menu_background/menu_btns/quit_btn
@onready var cancel_button: Button = $Main_Menu/menu_background/quit_dialog/VBoxContainer/HBoxContainer/cancel_btn
@onready var dialog_quit_button: Button = $Main_Menu/menu_background/quit_dialog/VBoxContainer/HBoxContainer/quit_btn

var _buttons_home_y: float
var _dialog_home_y: float
var _transition: Tween

func _ready() -> void:
	_start_sky()
	_buttons_home_y = menu_buttons.position.y
	_dialog_home_y = quit_dialog.position.y
	menu_quit_button.pressed.connect(_show_quit_dialog)
	cancel_button.pressed.connect(_hide_quit_dialog)
	dialog_quit_button.pressed.connect(_quit_game)

func _start_sky() -> void:
	var sky := star_sky.material as ShaderMaterial
	sky.set_shader_parameter("sky_seed", float(randi_range(0, 999)))
	if sky_fade_duration <= 0.0:
		return
	var target: float = sky.get_shader_parameter("sky_brightness")
	sky.set_shader_parameter("sky_brightness", 0.0)
	var fade := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	fade.tween_property(sky, "shader_parameter/sky_brightness", target, sky_fade_duration)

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
