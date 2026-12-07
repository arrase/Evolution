class_name EvoCameraController
extends Node3D

const DEFAULT_FOV: float = 34.0
const NEAR_CLIP: float = 0.2
const FAR_CLIP: float = 160.0
const MIN_PITCH_DEG: float = 26.0
const MAX_PITCH_DEG: float = 74.0
const DEFAULT_PITCH_DEG: float = 55.0
const DEFAULT_YAW: float = 0.0
const MIN_DISTANCE: float = 6.0
const MAX_DISTANCE: float = 34.0
const DEFAULT_DISTANCE: float = 15.5
const MAX_PAN_RADIUS: float = 14.0
const DRAG_THRESHOLD_PX: float = 6.0
const TILT_SHIFT_BLUR: float = 0.03

var active_tool: String = "inspect"
var target_pos: Vector3 = Vector3(0.0, 0.35, 0.0)
var yaw: float = DEFAULT_YAW
var pitch_deg: float = DEFAULT_PITCH_DEG
var distance: float = DEFAULT_DISTANCE
var is_input_blocked: Callable = Callable()

var _camera := Camera3D.new()
var _camera_attributes := CameraAttributesPractical.new()
var _desired_target: Vector3 = Vector3(0.0, 0.35, 0.0)
var _desired_yaw: float = DEFAULT_YAW
var _desired_pitch_deg: float = DEFAULT_PITCH_DEG
var _desired_distance: float = DEFAULT_DISTANCE
var _last_bounds_min: Vector3 = Vector3(-9.0, 0.0, -8.0)
var _last_bounds_max: Vector3 = Vector3(9.0, 0.0, 8.0)
var _last_right_inset_px: float = 340.0

var _is_panning: bool = false
var _is_orbiting: bool = false
var _drag_moved: bool = false
var _press_pos: Vector2 = Vector2.ZERO
var _drag_last_pos: Vector2 = Vector2.ZERO


static func get_scenario_default_yaw(preset_id: String) -> float:
	match preset_id:
		"preset-rift-savanna":
			return 0.5235987756
		"preset-four-realms":
			return 0.18
	return 0.0


func _init() -> void:
	_camera.name = "DioramaCamera3D"
	_camera.fov = DEFAULT_FOV
	_camera.near = NEAR_CLIP
	_camera.far = FAR_CLIP
	_camera_attributes.dof_blur_near_enabled = true
	_camera_attributes.dof_blur_far_enabled = true
	_camera_attributes.dof_blur_amount = TILT_SHIFT_BLUR
	_camera.attributes = _camera_attributes
	add_child(_camera)
	_apply_camera_transform()


func _ready() -> void:
	_camera.make_current()
	_apply_camera_transform()
	set_process(true)
	set_process_unhandled_input(true)


func get_camera() -> Camera3D:
	return _camera


func is_dragging() -> bool:
	return (_is_panning or _is_orbiting) and _drag_moved


func get_yaw() -> float:
	return yaw


func set_yaw(rad: float, immediate: bool = false) -> void:
	_desired_yaw = rad
	if immediate:
		yaw = rad
		_apply_camera_transform()


func get_pitch_deg() -> float:
	return pitch_deg


func get_distance() -> float:
	return distance


func get_target_pos() -> Vector3:
	return target_pos


func fit_world(
	state: EvoTypes.WorldState,
	right_inset_px: float = 340.0,
	immediate: bool = false
) -> void:
	if state == null:
		reset_camera(immediate)
		return
	var bounds := EvoWorldCoords.map_bounds_xz(state)
	fit_map_bounds(bounds[0], bounds[1], right_inset_px, immediate)


func _right_xz() -> Vector3:
	return Vector3(cos(yaw), 0.0, -sin(yaw))


func _south_xz() -> Vector3:
	return Vector3(sin(yaw), 0.0, cos(yaw))


func _viewport_size() -> Vector2:
	if is_inside_tree() and get_viewport() != null:
		var sz := get_viewport().get_visible_rect().size
		if sz.x > 0.0 and sz.y > 0.0:
			return sz
	return Vector2(1600.0, 960.0)


func _is_text_input_or_modal_active() -> bool:
	if is_inside_tree() and get_viewport() != null:
		var focus_owner := get_viewport().gui_get_focus_owner()
		if focus_owner is LineEdit or focus_owner is TextEdit:
			return true
	return is_input_blocked.is_valid() and bool(is_input_blocked.call())


func _process(delta: float) -> void:
	var moved := false
	if not _is_text_input_or_modal_active():
		var pan_speed := distance * 0.72 * delta
		var right := _right_xz()
		var south := _south_xz()
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			_desired_target -= south * pan_speed
			moved = true
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			_desired_target += south * pan_speed
			moved = true
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			_desired_target -= right * pan_speed
			moved = true
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			_desired_target += right * pan_speed
			moved = true
		if Input.is_key_pressed(KEY_Q):
			_desired_yaw -= 1.45 * delta
			moved = true
		if Input.is_key_pressed(KEY_E):
			_desired_yaw += 1.45 * delta
			moved = true

	if not moved and target_pos == _desired_target and yaw == _desired_yaw and pitch_deg == _desired_pitch_deg and distance == _desired_distance:
		return

	_clamp_targets()

	var t := 1.0 - exp(-12.0 * delta)
	target_pos = target_pos.lerp(_desired_target, t)
	if target_pos.distance_squared_to(_desired_target) < 1e-6:
		target_pos = _desired_target
	yaw = lerpf(yaw, _desired_yaw, t)
	if absf(yaw - _desired_yaw) < 0.0005:
		yaw = _desired_yaw
	pitch_deg = lerpf(pitch_deg, _desired_pitch_deg, t)
	if absf(pitch_deg - _desired_pitch_deg) < 0.02:
		pitch_deg = _desired_pitch_deg
	distance = lerpf(distance, _desired_distance, t)
	if absf(distance - _desired_distance) < 0.005:
		distance = _desired_distance

	_apply_camera_transform()


func _unhandled_input(event: InputEvent) -> void:
	if _is_text_input_or_modal_active():
		_is_panning = false
		_is_orbiting = false
		_drag_moved = false
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			zoom_by(-0.14, mb.position)
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			zoom_by(0.14, mb.position)
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			_is_orbiting = mb.pressed
			_drag_moved = false
			_press_pos = mb.position
			_drag_last_pos = mb.position
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			_is_panning = mb.pressed
			_drag_moved = false
			_press_pos = mb.position
			_drag_last_pos = mb.position
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_press_pos = mb.position
				_drag_last_pos = mb.position
				_drag_moved = false
				if Input.is_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_ALT):
					_is_orbiting = true
				elif active_tool == "inspect":
					_is_panning = true
			else:
				_is_panning = false
				_is_orbiting = false
				_drag_moved = false

	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if not (_is_panning or _is_orbiting):
			return
		var delta_pos := mm.position - _drag_last_pos
		_drag_last_pos = mm.position
		if not _drag_moved and mm.position.distance_to(_press_pos) >= DRAG_THRESHOLD_PX:
			_drag_moved = true
		if _is_orbiting:
			_desired_yaw -= delta_pos.x * 0.0065
			_desired_pitch_deg = clampf(_desired_pitch_deg + delta_pos.y * 0.24, MIN_PITCH_DEG, MAX_PITCH_DEG)
		elif _is_panning and _drag_moved:
			var vp := _viewport_size()
			var world_h := 2.0 * distance * tan(deg_to_rad(DEFAULT_FOV * 0.5))
			var units_per_px := world_h / vp.y
			var pitch_sin := maxf(0.35, sin(deg_to_rad(pitch_deg)))
			_desired_target -= _right_xz() * (delta_pos.x * units_per_px)
			_desired_target -= _south_xz() * (delta_pos.y * units_per_px / pitch_sin)
			_clamp_targets()

	elif event is InputEventKey:
		var ke := event as InputEventKey
		if not ke.pressed or ke.echo:
			return
		match ke.keycode:
			KEY_R, KEY_HOME:
				reset_camera()
			KEY_F:
				apply_preset("fit")
			KEY_PLUS, KEY_EQUAL, KEY_KP_ADD:
				zoom_by(-0.18)
			KEY_MINUS, KEY_KP_SUBTRACT:
				zoom_by(0.18)


func _clamp_targets() -> void:
	_desired_pitch_deg = clampf(_desired_pitch_deg, MIN_PITCH_DEG, MAX_PITCH_DEG)
	_desired_distance = clampf(_desired_distance, MIN_DISTANCE, MAX_DISTANCE)
	var xz := Vector2(_desired_target.x, _desired_target.z)
	if xz.length() > MAX_PAN_RADIUS:
		xz = xz.normalized() * MAX_PAN_RADIUS
		_desired_target.x = xz.x
		_desired_target.z = xz.y


func _apply_camera_transform() -> void:
	var pitch_rad := deg_to_rad(pitch_deg)
	var horiz := cos(pitch_rad) * distance
	var vert := sin(pitch_rad) * distance
	var offset := Vector3(sin(yaw) * horiz, vert, cos(yaw) * horiz)
	var cam_pos := target_pos + offset
	var forward := (target_pos - cam_pos).normalized()
	_camera.transform = Transform3D(Basis.looking_at(forward, Vector3.UP), cam_pos)
	# Miniature tilt-shift: keep the orbit target in focus and soften what lies in front of / beyond it.
	_camera_attributes.dof_blur_near_distance = distance * 0.88
	_camera_attributes.dof_blur_near_transition = distance * 0.25
	_camera_attributes.dof_blur_far_distance = distance * 1.25
	_camera_attributes.dof_blur_far_transition = distance * 0.6


func project_ray(screen_pos: Vector2) -> Dictionary:
	if not is_inside_tree() or not _camera.is_inside_tree():
		return {"origin": _camera.transform.origin, "dir": -_camera.transform.basis.z}
	return {
		"origin": _camera.project_ray_origin(screen_pos),
		"dir": _camera.project_ray_normal(screen_pos)
	}


func screen_to_ground_xz(screen_pos: Vector2, plane_y: float = 0.0) -> Vector3:
	var ray := project_ray(screen_pos)
	var origin: Vector3 = ray["origin"]
	var dir: Vector3 = ray["dir"]
	if absf(dir.y) < 1e-5:
		return Vector3(target_pos.x, plane_y, target_pos.z)
	var t := (plane_y - origin.y) / dir.y
	if t <= 0.0:
		return Vector3(target_pos.x, plane_y, target_pos.z)
	return origin + dir * t


func zoom_by(factor_delta: float, screen_pivot: Vector2 = Vector2(-1.0, -1.0)) -> void:
	var old_dist := _desired_distance
	var next_dist := clampf(old_dist * (1.0 + factor_delta), MIN_DISTANCE, MAX_DISTANCE)
	if absf(next_dist - old_dist) < 0.001:
		return
	if screen_pivot.x >= 0.0 and is_inside_tree() and _camera.is_inside_tree():
		var hit := screen_to_ground_xz(screen_pivot, _desired_target.y)
		hit.x = clampf(hit.x, _last_bounds_min.x, _last_bounds_max.x)
		hit.z = clampf(hit.z, _last_bounds_min.z, _last_bounds_max.z)
		var ratio := next_dist / old_dist
		_desired_target.x = hit.x + (_desired_target.x - hit.x) * ratio
		_desired_target.z = hit.z + (_desired_target.z - hit.z) * ratio
	_desired_distance = next_dist
	_clamp_targets()


func reset_camera(immediate: bool = false) -> void:
	var center := (_last_bounds_min + _last_bounds_max) * 0.5
	_desired_target = Vector3(center.x, 0.35, center.z)
	_desired_yaw = DEFAULT_YAW
	_desired_pitch_deg = DEFAULT_PITCH_DEG
	_desired_distance = DEFAULT_DISTANCE
	if immediate:
		target_pos = _desired_target
		yaw = _desired_yaw
		pitch_deg = _desired_pitch_deg
		distance = _desired_distance
		_apply_camera_transform()


func set_pitch_preset(target_deg: float, immediate: bool = false) -> void:
	_desired_pitch_deg = clampf(target_deg, MIN_PITCH_DEG, MAX_PITCH_DEG)
	if immediate:
		pitch_deg = _desired_pitch_deg
		_apply_camera_transform()


func apply_preset(preset_id: String, immediate: bool = false) -> void:
	match preset_id:
		"fit", "map", "full":
			fit_map_bounds(_last_bounds_min, _last_bounds_max, _last_right_inset_px, immediate)
		"1", "low":
			set_pitch_preset(30.0, immediate)
		"2", "mid", "iso":
			set_pitch_preset(55.0, immediate)
		"3", "tactical":
			set_pitch_preset(58.0, immediate)
		"4", "high", "top":
			set_pitch_preset(72.0, immediate)
		"reset_orbit":
			set_yaw(DEFAULT_YAW, immediate)
		"reset", "default":
			reset_camera(immediate)


func fit_map_bounds(
	min_xz: Vector3,
	max_xz: Vector3,
	right_inset_px: float = 340.0,
	immediate: bool = false
) -> void:
	_last_bounds_min = min_xz
	_last_bounds_max = max_xz
	_last_right_inset_px = right_inset_px
	var center := (min_xz + max_xz) * 0.5
	var right_dir := Vector3(cos(_desired_yaw), 0.0, -sin(_desired_yaw))
	var south_dir := Vector3(sin(_desired_yaw), 0.0, cos(_desired_yaw))

	var corners: Array[Vector3] = [
		Vector3(min_xz.x, 0.0, min_xz.z),
		Vector3(max_xz.x, 0.0, min_xz.z),
		Vector3(min_xz.x, 0.0, max_xz.z),
		Vector3(max_xz.x, 0.0, max_xz.z)
	]
	var min_r := INF
	var max_r := -INF
	var min_s := INF
	var max_s := -INF
	for c: Vector3 in corners:
		var r_proj := c.dot(right_dir)
		var s_proj := c.dot(south_dir)
		min_r = minf(min_r, r_proj)
		max_r = maxf(max_r, r_proj)
		min_s = minf(min_s, s_proj)
		max_s = maxf(max_s, s_proj)
	var span_x := maxf(4.0, max_r - min_r)
	var span_z := maxf(4.0, max_s - min_s)

	var vp := _viewport_size()
	var open_w := maxf(320.0, vp.x - right_inset_px - 40.0)
	var open_h := maxf(240.0, vp.y - 128.0)
	var v_tan := tan(deg_to_rad(DEFAULT_FOV * 0.5))
	var aspect := vp.x / vp.y
	var h_tan := v_tan * aspect
	var pitch_sin := maxf(0.45, sin(deg_to_rad(_desired_pitch_deg)))

	var needed_h := (span_z * pitch_sin * 0.56) / (v_tan * (open_h / vp.y))
	var needed_w := (span_x * 0.56) / (h_tan * (open_w / vp.x))
	var fit_dist := clampf(maxf(needed_h, needed_w), MIN_DISTANCE, MAX_DISTANCE)

	# Shift target slightly toward camera-right so map centers in open viewport left of right inspector
	var units_per_px := (2.0 * fit_dist * v_tan) / vp.y
	var right_shift := (right_inset_px * 0.5) * units_per_px

	_desired_distance = fit_dist
	_desired_target = Vector3(center.x, 0.35, center.z) + right_dir * right_shift
	_clamp_targets()
	if immediate:
		target_pos = _desired_target
		distance = _desired_distance
		_apply_camera_transform()


func focus_on_hex(q: int, r: int, alt: float = 0.0, target_dist: float = -1.0) -> void:
	var xz := EvoWorldCoords.hex_to_xz(q, r)
	var y_val := maxf(0.35, alt)
	var dist := target_dist if target_dist > 0.0 else minf(_desired_distance, 12.5)
	focus_world_pos(Vector3(xz.x, y_val, xz.z), dist)


func focus_world_pos(pos: Vector3, target_dist: float = 11.0, immediate: bool = false) -> void:
	_desired_target = Vector3(pos.x, maxf(0.25, pos.y), pos.z)
	_desired_distance = clampf(target_dist, MIN_DISTANCE, MAX_DISTANCE)
	_clamp_targets()
	if immediate:
		target_pos = _desired_target
		distance = _desired_distance
		_apply_camera_transform()


func focus_world_pair(
	pos_a: Vector3,
	pos_b: Vector3,
	min_dist: float = 9.0,
	max_dist: float = 24.0
) -> void:
	var mid := (pos_a + pos_b) * 0.5
	var span := pos_a.distance_to(pos_b) + 3.2
	var v_tan := tan(deg_to_rad(DEFAULT_FOV * 0.5))
	var vp := _viewport_size()
	var open_w_ratio := maxf(0.35, (vp.x - 360.0) / vp.x)
	var h_tan := v_tan * (vp.x / vp.y) * open_w_ratio
	var dist := clampf((span * 0.58) / maxf(0.2, minf(v_tan, h_tan)), maxf(MIN_DISTANCE, min_dist), minf(MAX_DISTANCE, max_dist))
	_desired_target = Vector3(mid.x, maxf(0.35, mid.y), mid.z)
	_desired_distance = dist
	_clamp_targets()
