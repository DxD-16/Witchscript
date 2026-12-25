@tool
extends ColorRect

## In exploration, place this scene under a CanvasLayer behind the world.
@export var follow_camera := true
## Maximum pointer displacement in virtual pixels. Set to zero for camera only.
@export_range(0, 100, 1) var mouse_travel := 0.0

@export_group("Shooting Stars")
@export var shooting_stars_enabled := true
@export_range(0.0, 60.0, 0.1) var first_meteor_delay := 2.0
## Seconds of quiet between flights.
@export_range(0.1, 180.0, 0.1) var min_interval := 20.0
@export_range(0.1, 180.0, 0.1) var max_interval := 60.0
## Speed and length use the sky's 960 × 540 pixel grid.
@export_range(20.0, 1000.0, 1.0) var meteor_speed := 320.0
@export_range(2.0, 288.0, 1.0) var trail_length := 96.0
@export_range(0.2, 4.0, 0.1) var trail_falloff := 1.5
@export var meteor_color := Color("#ffee83")

@export_group("Star Awakening")
@export var hover_enabled := true
@export_range(2, 28, 1) var hover_radius := 9.0
@export_range(0.05, 2, 0.05) var rise_time := 0.25
@export_range(0.05, 3, 0.05) var fade_time := 0.65
@export_range(0, 1, 0.01) var glow_strength := 0.9
@export_range(0, 32, 1) var ray_length := 9.0
@export_range(-180, 180, 1) var ray_rotation_speed := 24.0

@export_group("Star Particles")
@export_range(0, 32, 1) var particle_count := 7
@export_range(0.1, 3, 0.05) var particle_lifetime := 0.9
@export_range(1, 90, 1) var particle_speed := 21.0
@export_range(1, 4, 1) var particle_size := 1.0
@export var particle_tint := Color.WHITE

var _awake: Dictionary = {}

var _pointer := Vector2.ZERO
var _wait := 0.0
var _distance := 0.0
var _origin := Vector2.ZERO
var _direction := Vector2.ZERO

const GRID := Vector2(960, 540)
const SPACING := [32, 64, 112, 32]
const RADII := [0, 1, 2, 1]
const CHANCE := [0.33, 0.25, 0.25]
const DEPTH := [0.025, 0.07, 0.15, 0.012]
const FLASH := 0.42
const RETURN_DELAY := 15.0
const LIMIT := 64
var _effects: Node2D
var _selected: Dictionary = {}
var _view := Vector2.ZERO


func _ready() -> void:
	_wait = first_meteor_delay
	if not Engine.is_editor_hint():
		_effects = Node2D.new()
		add_child(_effects)
		_effects.draw.connect(_draw_selected)
		clip_contents = true


# Match star_random in star_sky.gdshader without floating-point hash drift.
func _star_random(key: int) -> float:
	var h := key & 65535
	h = ((h ^ (h >> 7)) * 25173) & 65535
	h = ((h ^ (h >> 9)) * 13849) & 65535
	return float(h ^ (h >> 8)) / 65536.0


func _shift(layer: int) -> Vector2:
	return (_view * float(DEPTH[layer]) + Vector2.ONE * 0.5).floor()


func _gui_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or not (event is InputEventMouseButton):
		return
	if event.button_index != MOUSE_BUTTON_LEFT or not event.pressed or _selected.size() >= LIMIT:
		return
	var pixel: Vector2 = (event.position * GRID / size).floor()
	var hit := _pick_star(pixel, hover_radius if hover_enabled else 6.0)
	if hit.is_empty():
		return
	var previous: Dictionary = _awake.get(hit.id, {})
	hit.start_angle = float(previous.get("age", 0.0)) * deg_to_rad(ray_rotation_speed)
	hit.start_length = ray_length * smoothstep(0.0, 1.0, float(previous.get("power", 0.0)))
	_awake.erase(hit.id)
	var side := 1.0 if pixel.x < GRID.x * 0.5 else -1.0
	hit.direction = Vector2(side, randf_range(0.32, 0.72)).normalized()
	_selected[hit.id] = hit
	accept_event()


# Match nebula_coords in the shader. Each transform maps sky pixels to cloud space.
func _cloud_transforms(sky: ShaderMaterial, seed_value: int) -> Array[Transform2D]:
	var clouds: Array[Transform2D] = []
	var base := seed_value * 101 + 173
	var min_scale := float(sky.get_shader_parameter("nebula_min_scale"))
	var max_scale := float(sky.get_shader_parameter("nebula_max_scale"))
	var round_chance := float(sky.get_shader_parameter("nebula_round_chance"))
	for i in range(int(sky.get_shader_parameter("nebula_count"))):
		var key := base + i * 7919
		var center: Vector2 = sky.get_shader_parameter("nebula_center")
		if i > 0 or sky.get_shader_parameter("nebula_random_position"):
			var slot := (int(_star_random(base + 81) * 8.0) + i * 5) % 8
			var rng := Vector2(_star_random(key), _star_random(key + 1))
			center = Vector2(slot % 4, slot >> 2) * Vector2(240, 270)
			center += Vector2(56, 55) + (rng * Vector2(128, 160)).floor()
		var angle := _star_random(key + 2) * 6.283185
		var extent := Vector2(360, 155 + 115 * _star_random(key + 4))
		if _star_random(key + 10) < round_chance:
			extent = Vector2(290, 255 + 35 * _star_random(key + 4))
		extent *= lerpf(minf(min_scale, max_scale), maxf(min_scale, max_scale), _star_random(key + 3))
		clouds.append(Transform2D(angle, extent, 0.0, center).affine_inverse())
	return clouds


func _pick_star(pixel: Vector2, radius: float) -> Dictionary:
	var sky := material as ShaderMaterial
	var seed_value := int(sky.get_shader_parameter("sky_seed"))
	var density := float(sky.get_shader_parameter("density"))
	var best := radius + 0.01
	var target := Vector3i.ZERO
	var center := Vector2.ZERO
	var hue := 0.0
	var cluster_chance := float(sky.get_shader_parameter("nebula_star_chance"))
	var clouds := _cloud_transforms(sky, seed_value)
	if sky.get_shader_parameter("nebula_density") <= 0.0 or sky.get_shader_parameter("nebula_opacity") <= 0.0:
		cluster_chance = 0.0
	for layer: int in [2, 1, 3, 0]:
		var star_radius := int(RADII[layer])
		var spacing := int(SPACING[layer])
		var point := pixel + _shift(layer)
		var base := Vector2i((point / spacing).floor())
		for x in range(base.x - 1, base.x + 2):
			for y in range(base.y - 1, base.y + 2):
				var id := Vector3i(x, y, layer)
				var key := x * 1973 + y * 9277 + seed_value * 101 + layer * 3163
				if _selected.has(id):
					continue
				var rng := Vector2(_star_random(key), _star_random(key + 1))
				var pos := Vector2(x, y) * spacing + Vector2.ONE * star_radius + (rng * (spacing - 2 * star_radius)).floor()
				var probability: float
				if layer == 3:
					var nearest := 1.2
					for cloud in clouds:
						nearest = minf(nearest, (cloud * pos).length())
					probability = cluster_chance * (1.0 - smoothstep(0.12, 1.2, nearest))
				else:
					probability = CHANCE[layer] * density
				if _star_random(key + 2) >= probability:
					continue
				var distance := point.distance_to(pos)
				if distance < best:
					best = distance
					target = id
					center = pos
					hue = _star_random(key + 3)
	if best > radius:
		return {}
	var spectrum := sky.get_shader_parameter("star_gradient") as GradientTexture1D
	var tint := spectrum.gradient.sample(hue) if spectrum and spectrum.gradient else Color.WHITE
	return {"id": target, "age": 0.0, "center": center, "tint": tint, "power": 0.0}


func _update_hover(delta: float) -> void:
	var hit := {}
	if hover_enabled and get_viewport().gui_get_hovered_control() == self:
		hit = _pick_star((get_local_mouse_position() * GRID / size).floor(), hover_radius)
		if not hit.is_empty() and not _awake.has(hit.id):
			_awake[hit.id] = hit
	for id: Vector3i in _awake.keys():
		var star: Dictionary = _awake[id]
		star.age += delta
		if not hit.is_empty() and hit.id == id:
			star.power = move_toward(star.power, 1.0, delta / rise_time)
		else:
			star.power = move_toward(star.power, 0.0, delta / fade_time)
			if star.power <= 0.0 and (particle_count == 0 or star.age >= particle_lifetime):
				_awake.erase(id)


func _draw_star_rays(origin: Vector2, tint: Color, angle: float, reach: float, alpha: float) -> void:
	var center := origin.floor()
	var axis := Vector2.RIGHT.rotated(angle)
	# Step along the dominant axis so each pixel is painted only once.
	var step_vector := axis / maxf(absf(axis.x), absf(axis.y))
	for j in range(1, ceili(reach / step_vector.length()) + 1):
		var offset := (step_vector * j).round()
		var strength := alpha * maxf(0.0, 1.0 - offset.length() / (reach + 1.0))
		for i in 4:
			_effects.draw_rect(Rect2(center + offset, Vector2.ONE), Color(tint, strength))
			offset = Vector2(-offset.y, offset.x)


func _draw_hover() -> void:
	for id: Vector3i in _awake:
		var star: Dictionary = _awake[id]
		var origin: Vector2 = star.center - _shift(id.z) + Vector2.ONE * 0.5
		var tint: Color = star.tint
		var age: float = star.age
		var power := smoothstep(0.0, 1.0, star.power)
		var alpha := power * glow_strength
		_draw_star_rays(origin, tint, age * deg_to_rad(ray_rotation_speed), ray_length * power, alpha)
		_effects.draw_circle(origin, 1.0 + power * 2.0, Color(tint, alpha * 0.38))
		_effects.draw_circle(origin, 0.7 + power, Color(Color.WHITE, alpha))
		if age >= particle_lifetime:
			continue
		# One burst on entry. Stable particle paths follow the star's parallax.
		var life := age / particle_lifetime
		for i in particle_count:
			var noise := _star_random(id.x * 113 + id.y * 71 + i)
			var angle := TAU * (i + noise) / particle_count
			var travel := particle_speed * age * (0.6 + noise) * (1.0 - life * 0.4)
			var pos := origin + Vector2.RIGHT.rotated(angle) * travel
			var color := tint * particle_tint
			color.a *= (1.0 - life) * smoothstep(0.0, 0.12, life)
			_effects.draw_rect(Rect2(pos.floor(), Vector2.ONE * particle_size), color)


func _update_selected(delta: float) -> void:
	if _selected.is_empty():
		return
	var hidden := PackedVector4Array()
	hidden.resize(LIMIT)
	var count := 0
	for id: Vector3i in _selected.keys():
		var star: Dictionary = _selected[id]
		star.age += delta
		var fade := smoothstep(RETURN_DELAY, RETURN_DELAY + 1.5, star.age)
		if fade >= 1.0:
			_selected.erase(id)
			continue
		hidden[count] = Vector4(id.x, id.y, id.z, fade)
		count += 1
	var sky := material as ShaderMaterial
	sky.set_shader_parameter("hidden_stars", hidden)
	sky.set_shader_parameter("hidden_count", count)


func _refresh_effects() -> void:
	var sky := material as ShaderMaterial
	_effects.scale = size / GRID
	var brightness: float = sky.get_shader_parameter("sky_brightness")
	_effects.modulate = Color(brightness, brightness, brightness)
	_effects.queue_redraw()


func _draw_selected() -> void:
	_draw_hover()
	for id: Vector3i in _selected:
		var star: Dictionary = _selected[id]
		var origin: Vector2 = star.center - _shift(id.z) + Vector2.ONE * 0.5
		var tint: Color = star.tint
		var age: float = star.age
		if age < FLASH:
			var t := age / FLASH
			var pulse := sin(PI * t)
			var reach := lerpf(star.start_length, 3.0, t) + 18.0 * pulse
			_draw_star_rays(origin, tint.lightened(0.35 * pulse), star.start_angle + t * PI, reach, 1.0)
			_effects.draw_circle(origin, 3.0 + 2.0 * pulse, Color(tint, 0.45))
			_effects.draw_circle(origin, 1.7 + pulse, Color.WHITE)
			continue
		var travel := (age - FLASH) * meteor_speed
		if travel >= 384.0 + trail_length:
			continue
		var direction: Vector2 = star.direction
		for j in range(int(minf(travel, trail_length)) + 1):
			var along := travel - j
			var alpha := (1.0 - smoothstep(320.0, 384.0, along)) * pow(1.0 - j / trail_length, trail_falloff)
			var pos := (origin + direction * along).floor()
			_effects.draw_rect(Rect2(pos, Vector2(2, 2)), Color(tint, alpha))
		if travel < 384.0:
			_effects.draw_circle(origin + direction * travel, 2.0, Color(Color.WHITE, 1.0 - smoothstep(320.0, 384.0, travel)))


func _meteor_param(key: StringName, value: Variant) -> void:
	# Preview without serializing transient animation values into the scene.
	if Engine.is_editor_hint():
		RenderingServer.material_set_param(material.get_rid(), key, value)
	else:
		(material as ShaderMaterial).set_shader_parameter(key, value)


func _schedule_meteor() -> void:
	_wait = randf_range(minf(min_interval, max_interval), maxf(min_interval, max_interval))
	if Engine.is_editor_hint():
		_wait = minf(_wait, 3.0)
	_direction = Vector2.ZERO
	_meteor_param("meteor_opacity", 0.0)


func _update_meteor(delta: float) -> void:
	if not shooting_stars_enabled:
		if _direction != Vector2.ZERO:
			_schedule_meteor()
		return
	if _direction == Vector2.ZERO:
		_wait -= delta
		if _wait > 0.0:
			return
		var side := -1.0 if randf() < 0.5 else 1.0
		_direction = Vector2(side, randf_range(0.3, 0.8)).normalized()
		_origin = Vector2(randf_range(258.0, 702.0) - side * 192.0, randf_range(15.0, 162.0))
		_distance = 0.0

	# Let the tail finish travelling after the head burns out.
	const FLIGHT := 384.0
	_distance += delta * meteor_speed
	if _distance >= FLIGHT + trail_length:
		_schedule_meteor()
		return
	_meteor_param("meteor_origin", _origin)
	_meteor_param("meteor_direction", _direction)
	_meteor_param("meteor_path", Vector4(_distance, FLIGHT, trail_length, trail_falloff))
	_meteor_param("meteor_tint", meteor_color)
	_meteor_param("meteor_opacity", meteor_color.a)


func _sync_planets() -> void:
	var sky := material as ShaderMaterial
	var brightness: float = sky.get_shader_parameter("sky_brightness")
	for child in get_children():
		if not child.is_in_group("sky_planets") or not (child is ColorRect):
			continue
		var planet := child as ColorRect
		# Preview the fade without writing temporary values into the saved scene.
		RenderingServer.canvas_item_set_self_modulate(planet.get_canvas_item(), Color(brightness, brightness, brightness))
		if not Engine.is_editor_hint() and planet.material is ShaderMaterial:
			(planet.material as ShaderMaterial).set_shader_parameter("view_offset", _view)


func _process(delta: float) -> void:
	if not (material is ShaderMaterial):
		return
	_update_meteor(delta)
	if Engine.is_editor_hint():
		_sync_planets()
		return
	var offset := Vector2.ZERO
	if follow_camera and get_viewport().get_camera_2d():
		offset = -get_viewport().canvas_transform.origin * Vector2(960, 540) / size
	var target := (get_local_mouse_position() / size * 2.0 - Vector2.ONE).clamp(
		-Vector2.ONE, Vector2.ONE
	) * mouse_travel
	_pointer = _pointer.lerp(target, 1.0 - exp(-4.0 * delta))
	(material as ShaderMaterial).set_shader_parameter("view_offset", offset + _pointer)
	_view = (offset + _pointer) * float((material as ShaderMaterial).get_shader_parameter("parallax"))
	_sync_planets()
	var had_effects := not _awake.is_empty() or not _selected.is_empty()
	_update_hover(delta)
	_update_selected(delta)
	if had_effects or not _awake.is_empty():
		_refresh_effects()
