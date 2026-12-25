extends Button

@export var shader_param_name: String = "mix_amount"
@export var hover_duration: float = 0.25
@export var unhover_duration: float = 0.2
@export_range(0.1, 5.0, 0.1) var pulse_speed: float = 1.0
@export_range(0.0, 2.0, 0.05) var pulse_fade_duration: float = 0.2
@export_range(0.0, 1.0, 0.01) var pulse_opacity: float = 1.0

var _mat: ShaderMaterial
var _tween: Tween
var _pulse_mat: ShaderMaterial
var _pulse_tween: Tween

func _ready() -> void:
	var pulse_layer := get_node_or_null("TextureRect") as TextureRect
	if pulse_layer != null and pulse_layer.material is ShaderMaterial:
		pulse_layer.material = (pulse_layer.material as ShaderMaterial).duplicate()
		_pulse_mat = pulse_layer.material as ShaderMaterial
		_pulse_mat.set_shader_parameter("wave_progress", 1.0)
		_pulse_mat.set_shader_parameter("wave_rect_size", pulse_layer.size)
		_pulse_mat.set_shader_parameter("wave_opacity", 0.0)

	var frame := get_node_or_null("NinePatchRect") as NinePatchRect
	if frame != null:
		# Each button instance needs its own shader parameter state.
		if frame.material is ShaderMaterial:
			frame.material = (frame.material as ShaderMaterial).duplicate()
		_mat = frame.material as ShaderMaterial
	if _mat != null:
		_mat.set_shader_parameter(shader_param_name, 0.0)

	pressed.connect(_on_pressed)
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)

func _on_pressed() -> void:
	if _pulse_mat == null:
		return

	if _pulse_tween and _pulse_tween.is_valid():
		_pulse_tween.kill()

	var pulse_layer := get_node_or_null("TextureRect") as TextureRect
	if pulse_layer == null:
		return

	var local_mouse := pulse_layer.get_local_mouse_position()
	var layer_size := pulse_layer.size
	if layer_size.x <= 0.0 or layer_size.y <= 0.0:
		return

	_pulse_mat.set_shader_parameter("wave_rect_size", layer_size)
	_pulse_mat.set_shader_parameter("wave_origin", local_mouse / layer_size)
	_pulse_mat.set_shader_parameter("wave_progress", 0.0)
	_pulse_mat.set_shader_parameter("wave_opacity", pulse_opacity)
	_pulse_tween = create_tween()
	_pulse_tween.tween_method(
		func(value: float) -> void:
			_pulse_mat.set_shader_parameter("wave_progress", value),
		0.0,
		1.0,
		1.0 / maxf(pulse_speed, 0.1)
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_pulse_tween.tween_method(
		func(value: float) -> void:
			_pulse_mat.set_shader_parameter("wave_opacity", value),
		pulse_opacity,
		0.0,
		pulse_fade_duration
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)

func _on_mouse_entered() -> void:
	_animate_mix(1.0, hover_duration)

func _on_mouse_exited() -> void:
	_animate_mix(0.0, unhover_duration)

func _animate_mix(target_value: float, duration: float) -> void:
	if _mat == null:
		return

	if _tween and _tween.is_valid():
		_tween.kill()

	var current_value := float(_mat.get_shader_parameter(shader_param_name))
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_method(
		func(value: float) -> void:
			_mat.set_shader_parameter(shader_param_name, value),
		current_value,
		target_value,
		duration
	)
