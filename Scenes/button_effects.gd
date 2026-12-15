extends Button

@export var shader_param_name: String = "mix_amount"
@export var hover_duration: float = 0.25
@export var unhover_duration: float = 0.2

var _mat: ShaderMaterial
var _tween: Tween

func _ready() -> void:
	var frame := get_node_or_null("NinePatchRect") as NinePatchRect
	if frame != null:
		# Each button instance needs its own shader parameter state.
		if frame.material is ShaderMaterial:
			frame.material = (frame.material as ShaderMaterial).duplicate()
		_mat = frame.material as ShaderMaterial
	if _mat != null:
		_mat.set_shader_parameter(shader_param_name, 0.0)

	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)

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
