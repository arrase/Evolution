class_name EvoWorldAtmosphere3D
extends Node3D

const SUN_ROT_DEG := Vector3(-50.0, -34.0, 0.0)

const CLIMATE_PRESETS: Dictionary = {
	"normal_wet_warm": {
		"sun_color": Color("#fff3df"),
		"sun_energy": 1.22,
		"fill_color": Color("#8fb4db"),
		"fill_energy": 0.28,
		"sky_top": Color("#173f69"),
		"sky_horizon": Color("#7fa8c4"),
		"ground_horizon": Color("#537b96"),
		"ground_bottom": Color("#0b2033"),
		"fog_color": Color("#6b91ad"),
		"fog_density": 0.0046,
		"wind_strength": 0.35
	},
	"normal_dry_cold": {
		"sun_color": Color("#f2f6ff"),
		"sun_energy": 1.18,
		"fill_color": Color("#8bb0d8"),
		"fill_energy": 0.26,
		"sky_top": Color("#193e66"),
		"sky_horizon": Color("#82a4bf"),
		"ground_horizon": Color("#517691"),
		"ground_bottom": Color("#0b1f31"),
		"fog_color": Color("#6c8fa8"),
		"fog_density": 0.0052,
		"wind_strength": 0.40
	},
	"wet_bloom": {
		"sun_color": Color("#e6f0fc"),
		"sun_energy": 1.12,
		"fill_color": Color("#87add6"),
		"fill_energy": 0.30,
		"sky_top": Color("#1a3f63"),
		"sky_horizon": Color("#759bb8"),
		"ground_horizon": Color("#4b708a"),
		"ground_bottom": Color("#0a1d2e"),
		"fog_color": Color("#668ba6"),
		"fog_density": 0.0072,
		"wind_strength": 0.65
	},
	"drought": {
		"sun_color": Color("#ffe7bd"),
		"sun_energy": 1.36,
		"fill_color": Color("#9cb8d4"),
		"fill_energy": 0.24,
		"sky_top": Color("#1a436e"),
		"sky_horizon": Color("#8db1ca"),
		"ground_horizon": Color("#567d99"),
		"ground_bottom": Color("#0c2236"),
		"fog_color": Color("#7095b3"),
		"fog_density": 0.0058,
		"wind_strength": 0.45
	},
	"frost": {
		"sun_color": Color("#ebf3ff"),
		"sun_energy": 1.16,
		"fill_color": Color("#8eb2da"),
		"fill_energy": 0.32,
		"sky_top": Color("#1e456b"),
		"sky_horizon": Color("#90b0c9"),
		"ground_horizon": Color("#5c809c"),
		"ground_bottom": Color("#0f253a"),
		"fog_color": Color("#7c9cb8"),
		"fog_density": 0.0104,
		"wind_strength": 0.55
	}
}

var sun_light := DirectionalLight3D.new()
var fill_light := DirectionalLight3D.new()
var rim_light := DirectionalLight3D.new()
var world_env := WorldEnvironment.new()
var environment := Environment.new()
var sky_material := ProceduralSkyMaterial.new()

var wind_strength: float = 0.35
var active_season: String = "wet_warm"
var active_weather_phase: String = "normal"

var _weather_particles: GPUParticles3D = null
var _weather_proc_mat: ParticleProcessMaterial = null
var _weather_mesh_mat: StandardMaterial3D = null
var _rain_mesh: CylinderMesh = null
var _mote_mesh: SphereMesh = null
var _climate_key: String = ""
var _climate_tween: Tween = null


func _init() -> void:
	_setup_lights()
	_setup_environment()
	_setup_weather_particles()
	apply_climate("wet_warm", "normal", true)


func _setup_lights() -> void:
	sun_light.name = "KeySunLight"
	sun_light.light_color = Color("#fff3df")
	sun_light.light_energy = 1.22
	sun_light.shadow_enabled = true
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun_light.directional_shadow_blend_splits = true
	sun_light.light_angular_distance = 1.2
	sun_light.shadow_bias = 0.025
	sun_light.shadow_normal_bias = 1.2
	sun_light.shadow_blur = 1.0
	sun_light.directional_shadow_max_distance = 55.0
	sun_light.rotation_degrees = SUN_ROT_DEG
	add_child(sun_light)

	fill_light.name = "SkyFillLight"
	fill_light.light_color = Color("#8fb4db")
	fill_light.light_energy = 0.28
	fill_light.shadow_enabled = false
	fill_light.rotation_degrees = Vector3(-28.0, 142.0, 0.0)
	add_child(fill_light)

	rim_light.name = "HorizonRimLight"
	rim_light.light_color = Color("#ffe5c2")
	rim_light.light_energy = 0.16
	rim_light.shadow_enabled = false
	rim_light.rotation_degrees = Vector3(-16.0, 52.0, 0.0)
	add_child(rim_light)


func _setup_environment() -> void:
	var sky := Sky.new()
	sky_material.sky_top_color = Color("#173f69")
	sky_material.sky_horizon_color = Color("#7fa8c4")
	sky_material.sky_curve = 0.14
	sky_material.ground_horizon_color = Color("#537b96")
	sky_material.ground_bottom_color = Color("#0b2033")
	sky_material.sun_angle_max = 26.0
	sky_material.sun_curve = 0.10
	sky.sky_material = sky_material

	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.36
	environment.ambient_light_sky_contribution = 0.85

	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	environment.tonemap_exposure = 1.12
	environment.tonemap_agx_contrast = 1.5
	environment.adjustment_enabled = true
	environment.adjustment_saturation = 1.12

	environment.ssao_enabled = true
	environment.ssao_radius = 0.78
	environment.ssao_intensity = 1.65
	environment.ssao_power = 1.55

	environment.ssil_enabled = true
	environment.ssil_radius = 1.6
	environment.ssil_intensity = 0.65
	environment.ssil_sharpness = 0.98

	environment.glow_enabled = true
	environment.glow_hdr_threshold = 1.65
	environment.glow_intensity = 0.22
	environment.glow_bloom = 0.04
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	environment.fog_light_color = Color("#6b91ad")
	environment.fog_density = 0.0046
	environment.fog_aerial_perspective = 0.22
	environment.fog_sky_affect = 0.28

	world_env.name = "WorldEnvironment3D"
	world_env.environment = environment
	add_child(world_env)


func _setup_weather_particles() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_weather_particles = GPUParticles3D.new()
	_weather_particles.name = "WeatherParticles3D"
	_weather_particles.position = Vector3(0.0, 7.5, 0.0)
	_weather_particles.amount = 140
	_weather_particles.lifetime = 3.2
	_weather_particles.preprocess = 1.2
	_weather_particles.visibility_aabb = AABB(Vector3(-18.0, -10.0, -18.0), Vector3(36.0, 14.0, 36.0))
	_weather_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_weather_proc_mat = ParticleProcessMaterial.new()
	_weather_proc_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	_weather_proc_mat.emission_box_extents = Vector3(11.0, 1.5, 11.0)
	_weather_proc_mat.scale_min = 0.72
	_weather_proc_mat.scale_max = 1.22
	var fade_grad := Gradient.new()
	fade_grad.offsets = PackedFloat32Array([0.0, 0.18, 0.80, 1.0])
	fade_grad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 0.0),
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 1.0, 1.0, 0.0)
	])
	var fade_tex := GradientTexture1D.new()
	fade_tex.gradient = fade_grad
	_weather_proc_mat.color_ramp = fade_tex
	_weather_particles.process_material = _weather_proc_mat

	_weather_mesh_mat = StandardMaterial3D.new()
	_weather_mesh_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_weather_mesh_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_weather_mesh_mat.vertex_color_use_as_albedo = true
	_weather_mesh_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_weather_mesh_mat.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	_weather_mesh_mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	_weather_mesh_mat.distance_fade_min_distance = 2.0
	_weather_mesh_mat.distance_fade_max_distance = 5.5

	_rain_mesh = CylinderMesh.new()
	_rain_mesh.top_radius = 0.004
	_rain_mesh.bottom_radius = 0.006
	_rain_mesh.height = 0.28
	_rain_mesh.radial_segments = 4
	_rain_mesh.rings = 1
	_rain_mesh.material = _weather_mesh_mat

	_mote_mesh = SphereMesh.new()
	_mote_mesh.radius = 0.018
	_mote_mesh.height = 0.036
	_mote_mesh.radial_segments = 6
	_mote_mesh.rings = 3
	_mote_mesh.material = _weather_mesh_mat

	_weather_particles.draw_pass_1 = _mote_mesh
	add_child(_weather_particles)


func follow_camera_target(target_xz: Vector3) -> void:
	if _weather_particles != null:
		_weather_particles.position = Vector3(target_xz.x, 7.5, target_xz.z)


func _resolve_preset_key(season: String, weather_phase: String) -> String:
	if CLIMATE_PRESETS.has(weather_phase):
		return weather_phase
	return "normal_dry_cold" if season == "dry_cold" else "normal_wet_warm"


func _configure_weather_particles(_season: String, weather_phase: String) -> void:
	if _weather_particles == null:
		return
	match weather_phase:
		"wet_bloom":
			_weather_particles.draw_pass_1 = _rain_mesh
			_weather_particles.amount = 220
			_weather_particles.lifetime = 1.35
			_weather_proc_mat.direction = Vector3(0.16, -1.0, 0.10).normalized()
			_weather_proc_mat.spread = 3.5
			_weather_proc_mat.initial_velocity_min = 6.8
			_weather_proc_mat.initial_velocity_max = 8.8
			_weather_proc_mat.gravity = Vector3(0.0, -4.0, 0.0)
			_weather_proc_mat.color = Color(0.76, 0.89, 1.0, 0.34)
			_weather_mesh_mat.albedo_color = Color(0.82, 0.92, 1.0, 0.38)
			_weather_particles.visible = true
			_weather_particles.emitting = true
		"drought":
			_mote_mesh.radius = 0.015
			_mote_mesh.height = 0.020
			_weather_particles.draw_pass_1 = _mote_mesh
			_weather_particles.amount = 90
			_weather_particles.lifetime = 4.2
			_weather_proc_mat.direction = Vector3(1.0, -0.08, 0.32).normalized()
			_weather_proc_mat.spread = 20.0
			_weather_proc_mat.initial_velocity_min = 0.65
			_weather_proc_mat.initial_velocity_max = 1.40
			_weather_proc_mat.gravity = Vector3(0.0, -0.10, 0.0)
			_weather_proc_mat.color = Color(1.0, 0.86, 0.56, 0.24)
			_weather_mesh_mat.albedo_color = Color(1.0, 0.88, 0.60, 0.26)
			_weather_particles.visible = true
			_weather_particles.emitting = true
		"frost":
			_mote_mesh.radius = 0.018
			_mote_mesh.height = 0.036
			_weather_particles.draw_pass_1 = _mote_mesh
			_weather_particles.amount = 180
			_weather_particles.lifetime = 4.6
			_weather_proc_mat.direction = Vector3(0.22, -1.0, 0.14).normalized()
			_weather_proc_mat.spread = 18.0
			_weather_proc_mat.initial_velocity_min = 1.0
			_weather_proc_mat.initial_velocity_max = 1.8
			_weather_proc_mat.gravity = Vector3(0.0, -0.22, 0.0)
			_weather_proc_mat.color = Color(0.95, 0.98, 1.0, 0.56)
			_weather_mesh_mat.albedo_color = Color(0.95, 0.98, 1.0, 0.60)
			_weather_particles.visible = true
			_weather_particles.emitting = true
		_:
			_weather_particles.emitting = false
			_weather_particles.visible = false


func apply_climate(season: String, weather_phase: String, immediate: bool = false) -> void:
	active_season = season
	active_weather_phase = weather_phase
	var key := "%s|%s" % [season, weather_phase]
	if key == _climate_key and not immediate:
		return
	_climate_key = key

	var preset: Dictionary = CLIMATE_PRESETS[_resolve_preset_key(season, weather_phase)]
	_configure_weather_particles(season, weather_phase)

	if _climate_tween != null and _climate_tween.is_valid():
		_climate_tween.kill()
		_climate_tween = null

	if immediate or not is_inside_tree():
		sun_light.light_color = preset["sun_color"]
		sun_light.light_energy = float(preset["sun_energy"])
		fill_light.light_color = preset["fill_color"]
		fill_light.light_energy = float(preset["fill_energy"])
		sky_material.sky_top_color = preset["sky_top"]
		sky_material.sky_horizon_color = preset["sky_horizon"]
		sky_material.ground_horizon_color = preset["ground_horizon"]
		sky_material.ground_bottom_color = preset["ground_bottom"]
		environment.fog_light_color = preset["fog_color"]
		environment.fog_density = float(preset["fog_density"])
		wind_strength = float(preset["wind_strength"])
		return

	var dur := 0.75
	_climate_tween = create_tween()
	_climate_tween.set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_climate_tween.tween_property(sun_light, "light_color", preset["sun_color"], dur)
	_climate_tween.tween_property(sun_light, "light_energy", float(preset["sun_energy"]), dur)
	_climate_tween.tween_property(fill_light, "light_color", preset["fill_color"], dur)
	_climate_tween.tween_property(fill_light, "light_energy", float(preset["fill_energy"]), dur)
	_climate_tween.tween_property(sky_material, "sky_top_color", preset["sky_top"], dur)
	_climate_tween.tween_property(sky_material, "sky_horizon_color", preset["sky_horizon"], dur)
	_climate_tween.tween_property(sky_material, "ground_horizon_color", preset["ground_horizon"], dur)
	_climate_tween.tween_property(sky_material, "ground_bottom_color", preset["ground_bottom"], dur)
	_climate_tween.tween_property(environment, "fog_light_color", preset["fog_color"], dur)
	_climate_tween.tween_property(environment, "fog_density", float(preset["fog_density"]), dur)
	_climate_tween.tween_property(self, "wind_strength", float(preset["wind_strength"]), dur)
