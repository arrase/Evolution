class_name EvoSettlements3D
extends Node3D

const FLAG_SHADER: Shader = preload("res://src/world/shaders/flag_wave_3d.gdshader")
const WALL_RADIUS: float = 0.82
const PLAZA_TOP_Y: float = 0.036
const MAX_HEARTH_LIGHTS: int = 8

static var _hex_halo_mesh: ArrayMesh = null
static var _circle_ring_mesh: ArrayMesh = null

var _wind_strength: float = 0.45
var _anim_time: float = 0.0

var _static_mat: StandardMaterial3D
var _plaza_mat: StandardMaterial3D
var _villager_mat: StandardMaterial3D
var _emissive_mat: StandardMaterial3D
var _ring_mat: StandardMaterial3D
var _smoke_mat: StandardMaterial3D
var _miasma_mat: StandardMaterial3D

var _static_batch: MeshInstance3D
var _plaza_mm: MultiMeshInstance3D
var _villager_mm: MultiMeshInstance3D
var _ember_mm: MultiMeshInstance3D
var _halo_mm: MultiMeshInstance3D
var _crisis_ring_mm: MultiMeshInstance3D
var _siege_smoke_mm: MultiMeshInstance3D
var _miasma_ring_mm: MultiMeshInstance3D
var _miasma_orb_mm: MultiMeshInstance3D

var _banners_root: Node3D
var _lights_root: Node3D

var _banner_mats: Array[ShaderMaterial] = []
var _anchors: Dictionary = {} # deme_id -> Vector3

# Animated runtime pools
# _villagers: {center, rx, rz, phase, speed, scale, color, patrol_to, is_line_patrol}
var _villagers: Array[Dictionary] = []
# _embers: {pos, scale, color, phase, flicker}
var _embers: Array[Dictionary] = []
# _hearth_lights: {light: OmniLight3D, base_energy: float, phase: float}
var _hearth_lights: Array[Dictionary] = []
# _halos: {pos, color, phase, scale}
var _halos: Array[Dictionary] = []
# _crisis_rings: {pos, color, phase, pulse_speed}
var _crisis_rings: Array[Dictionary] = []
# _siege_smoke: {base, phase, drift, height, radius, is_spark}
var _siege_smoke: Array[Dictionary] = []
# _miasma_rings: {center, phase, base_y, radius}
var _miasma_rings: Array[Dictionary] = []
# _miasma_orbs: {center, phase, orbit_r, base_y, radius}
var _miasma_orbs: Array[Dictionary] = []


func _init() -> void:
	_static_mat = EvoWorldMeshKit.make_vertex_color_material(0.80, 0.04, false)
	_plaza_mat = EvoWorldMeshKit.make_vertex_color_material(0.84, 0.0, false)
	_villager_mat = EvoWorldMeshKit.make_vertex_color_material(0.76, 0.0, false)

	_emissive_mat = StandardMaterial3D.new()
	_emissive_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_emissive_mat.vertex_color_use_as_albedo = true

	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.vertex_color_use_as_albedo = true
	_ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ring_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	_smoke_mat = StandardMaterial3D.new()
	_smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_smoke_mat.vertex_color_use_as_albedo = true
	_smoke_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	_miasma_mat = StandardMaterial3D.new()
	_miasma_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_miasma_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_miasma_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_miasma_mat.vertex_color_use_as_albedo = true
	_miasma_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_miasma_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	_setup_nodes()


func _ready() -> void:
	set_process(true)


func _setup_nodes() -> void:
	_static_batch = MeshInstance3D.new()
	_static_batch.name = "SettlementsStaticBatch"
	_static_batch.material_override = _static_mat
	_static_batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(_static_batch)

	_plaza_mm = _make_mm("SettlementPlazas", EvoWorldMeshKit.get_plaza_disk_mesh(), _plaza_mat, true, true)
	_villager_mm = _make_mm("SettlementVillagers", EvoWorldMeshKit.get_villager_mesh(), _villager_mat, true, true)
	_ember_mm = _make_mm("SettlementEmbers", EvoWorldMeshKit.get_orb_mesh(), _emissive_mat, true, false)
	_halo_mm = _make_mm("SettlementSelectionHalos", _get_hex_halo_mesh(), _ring_mat, true, false)
	_crisis_ring_mm = _make_mm("SettlementCrisisRings", _get_circle_ring_mesh(), _ring_mat, true, false)
	_siege_smoke_mm = _make_mm("SettlementSiegeSmoke", EvoWorldMeshKit.get_orb_mesh(), _smoke_mat, true, false)
	_miasma_ring_mm = _make_mm("SettlementMiasmaRings", _get_circle_ring_mesh(), _miasma_mat, true, false)
	_miasma_orb_mm = _make_mm("SettlementMiasmaOrbs", EvoWorldMeshKit.get_orb_mesh(), _miasma_mat, true, false)

	_banners_root = Node3D.new()
	_banners_root.name = "SettlementBanners"
	add_child(_banners_root)

	_lights_root = Node3D.new()
	_lights_root.name = "SettlementHearthLights"
	add_child(_lights_root)


func _make_mm(
	node_name: String,
	mesh: ArrayMesh,
	mat: Material,
	use_colors: bool,
	casts_shadow: bool
) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = use_colors
	mm.mesh = mesh
	mm.instance_count = 0

	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if casts_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visible = false
	add_child(mmi)
	return mmi


func set_wind_strength(w: float) -> void:
	_wind_strength = clampf(w, 0.0, 1.5)
	for mat: ShaderMaterial in _banner_mats:
		mat.set_shader_parameter("wind_strength", _wind_strength)


func get_settlement_anchor_3d(deme_id: String) -> Vector3:
	if _anchors.has(deme_id):
		return _anchors[deme_id] as Vector3
	return Vector3.ZERO


func rebuild(
	state: EvoTypes.WorldState,
	selected_deme_id: String = "",
	highlighted_lineage_id: String = ""
) -> void:
	_clear_dynamic_children()
	_anchors.clear()
	_villagers.clear()
	_embers.clear()
	_hearth_lights.clear()
	_halos.clear()
	_crisis_rings.clear()
	_siege_smoke.clear()
	_miasma_rings.clear()
	_miasma_orbs.clear()

	var static_st := SurfaceTool.new()
	static_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_static_geo := false

	var plaza_xforms: Array[Transform3D] = []
	var plaza_colors: Array[Color] = []
	var light_candidates: Array[Dictionary] = []
	var rural_by_owner := _collect_rural_hexes_by_owner(state)

	for deme: EvoTypes.Deme in state.demes.values():
		if deme.population <= 0:
			continue

		var urban_hexes := _resolve_urban_hexes(state, deme)
		if urban_hexes.is_empty():
			continue

		var tier := deme.get_village_tier()
		var style := resolve_cultural_style(deme)
		var faction_col := Color.from_string(deme.color, Color("#E07A5F"))
		var is_merged := deme.merged_count > 0 or urban_hexes.size() > 1 or deme.secondary_color != ""
		var secondary_col := Color.from_string(deme.secondary_color, EvoUiStyle.ACCENT_GOLD_BRIGHT) if deme.secondary_color != "" else EvoUiStyle.ACCENT_GOLD_BRIGHT
		var is_starving := _is_deme_starving(deme)
		var is_selected := deme.id == selected_deme_id
		var is_lineage_hl := highlighted_lineage_id != "" and deme.lineage_id == highlighted_lineage_id
		var capital_id := deme.hex_id if urban_hexes.has(deme.hex_id) else urban_hexes[0]

		for hid: String in urban_hexes:
			var cell: EvoTypes.HexCell = state.cells[hid]
			var center := EvoWorldCoords.cell_world_pos(cell, state.sea_level)
			var is_capital := hid == capital_id
			var rng := RandomNumberGenerator.new()
			rng.seed = absi((cell.q * 73856093) ^ (cell.r * 19349663) ^ deme.id.hash())

			if is_capital:
				var anchor_h := 0.72 if tier == 1 else (0.78 if tier == 2 else (0.94 if tier == 3 else 1.12))
				_anchors[deme.id] = center + Vector3(0.0, anchor_h, 0.0)

			var effective_tier := tier if is_capital else clampi(tier - 1, 2, 3)
			has_static_geo = _build_urban_hex_architecture(
				center,
				effective_tier,
				style,
				faction_col,
				secondary_col,
				is_merged,
				is_starving,
				is_capital,
				is_selected,
				rng,
				static_st,
				plaza_xforms,
				plaza_colors,
				light_candidates
			) or has_static_geo

			_spawn_villagers_for_hex(state, deme, cell, center, effective_tier, faction_col, is_capital, rural_by_owner, rng)

			if is_selected:
				_halos.append({
					"pos": center + Vector3(0.0, 0.042, 0.0),
					"color": Color(2.15, 1.58, 0.42, 0.95),
					"phase": float(cell.q) * 0.4,
					"scale": 1.0
				})
			elif is_lineage_hl:
				_halos.append({
					"pos": center + Vector3(0.0, 0.038, 0.0),
					"color": Color(1.60, 1.16, 0.34, 0.78),
					"phase": float(cell.q) * 0.4,
					"scale": 0.99
				})

			if deme.under_siege_turns > 0:
				_add_siege_visuals(state, deme, cell, center, is_capital, rng, static_st)
				has_static_geo = true

			if deme.infection_turns > 0:
				_add_epidemic_visuals(center, rng)

			if is_starving and deme.under_siege_turns <= 0:
				_crisis_rings.append({
					"pos": center + Vector3(0.0, 0.026, 0.0),
					"color": Color(1.85, 1.12, 0.14, 0.85),
					"phase": rng.randf() * TAU,
					"pulse_speed": 2.4
				})

		has_static_geo = _build_deme_walls(state, deme, urban_hexes, static_st) or has_static_geo

	if has_static_geo:
		_static_batch.mesh = static_st.commit()
		_static_batch.visible = true
	else:
		_static_batch.mesh = null
		_static_batch.visible = false

	_apply_static_mm(_plaza_mm, plaza_xforms, plaza_colors)
	_allocate_dynamic_mm(_villager_mm, _villagers.size())
	_allocate_dynamic_mm(_ember_mm, _embers.size())
	_allocate_dynamic_mm(_halo_mm, _halos.size())
	_allocate_dynamic_mm(_crisis_ring_mm, _crisis_rings.size())
	_allocate_dynamic_mm(_siege_smoke_mm, _siege_smoke.size())
	_allocate_dynamic_mm(_miasma_ring_mm, _miasma_rings.size())
	_allocate_dynamic_mm(_miasma_orb_mm, _miasma_orbs.size())

	_spawn_capped_hearth_lights(light_candidates)
	_update_dynamic_effects()


func _process(delta: float) -> void:
	_anim_time += delta
	_update_dynamic_effects()


func _clear_dynamic_children() -> void:
	_banner_mats.clear()
	for child in _banners_root.get_children():
		_banners_root.remove_child(child)
		child.free()
	for child in _lights_root.get_children():
		_lights_root.remove_child(child)
		child.free()


func _build_urban_hex_architecture(
	center: Vector3,
	tier: int,
	style: String,
	faction_col: Color,
	secondary_col: Color,
	is_merged: bool,
	is_starving: bool,
	is_capital: bool,
	is_selected: bool,
	rng: RandomNumberGenerator,
	static_st: SurfaceTool,
	plaza_xforms: Array[Transform3D],
	plaza_colors: Array[Color],
	light_candidates: Array[Dictionary]
) -> bool:
	var plaza_y := center.y
	if tier >= 2:
		var plaza_scale := 0.86 if tier == 2 else (1.02 if tier == 3 else 1.14)
		plaza_xforms.append(Transform3D(Basis.from_scale(Vector3(plaza_scale, 1.0, plaza_scale)), center))
		var stone_tint := Color.WHITE.lerp(faction_col, 0.26)
		if is_merged:
			stone_tint = stone_tint.lerp(EvoUiStyle.ACCENT_GOLD_BRIGHT, 0.14)
		plaza_colors.append(stone_tint)
		plaza_y = center.y + PLAZA_TOP_Y

	var base := Vector3(center.x, plaza_y, center.z)
	var tent_mesh := EvoWorldMeshKit.get_tent_mesh()
	var cottage_mesh := EvoWorldMeshKit.get_cottage_mesh()
	var granary_mesh := EvoWorldMeshKit.get_granary_mesh()
	var campfire_mesh := EvoWorldMeshKit.get_campfire_mesh()
	var landmark_mesh := _get_style_landmark_mesh(style)

	match tier:
		1:
			# Tier I Camp: conical tents ringed around a glowing 3D campfire
			static_st.append_from(campfire_mesh, 0, _xform(base, rng.randf() * TAU, 1.15))
			_register_hearth(base + Vector3(0.0, 0.085, 0.0), is_starving, is_selected, 1, rng, light_candidates)
			var tent_count := 4
			var start_ang := rng.randf_range(0.15, 0.65)
			for i in range(tent_count):
				var ang := start_ang + TAU * float(i) / float(tent_count)
				var rad := rng.randf_range(0.32, 0.37)
				var t_pos := base + Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
				var face_center := atan2(-cos(ang), -sin(ang))
				static_st.append_from(tent_mesh, 0, _xform(t_pos, face_center, rng.randf_range(0.96, 1.08)))

		2:
			# Tier II Village: tinted stone plaza + cottages + granary + central campfire
			static_st.append_from(campfire_mesh, 0, _xform(base + Vector3(0.0, 0.0, 0.05), rng.randf() * TAU, 1.05))
			_register_hearth(base + Vector3(0.0, 0.08, 0.05), is_starving, is_selected, 2, rng, light_candidates)
			var slots := [
				Vector3(-0.34, 0.0, -0.14),
				Vector3(0.34, 0.0, -0.12),
				Vector3(-0.26, 0.0, 0.28)
			]
			for s_off: Vector3 in slots:
				var yaw := atan2(-s_off.x, -s_off.z) + rng.randf_range(-0.18, 0.18)
				static_st.append_from(cottage_mesh, 0, _xform(base + s_off, yaw, rng.randf_range(0.95, 1.06)))
			static_st.append_from(granary_mesh, 0, _xform(base + Vector3(0.28, 0.0, 0.24), rng.randf_range(-0.4, 0.4), 0.98))

		3:
			# Tier III Town: central cultural landmark + cottages + granary + style accent
			var lm_scale := 1.18 if (style == "trade" or style == "expansion") else 1.08
			var lm_yaw := 0.36 if style == "trade" else rng.randf_range(-0.16, 0.16)
			static_st.append_from(landmark_mesh, 0, _xform(base + Vector3(0.0, 0.0, -0.05), lm_yaw, lm_scale))
			var c_slots := [
				Vector3(-0.40, 0.0, -0.08),
				Vector3(0.40, 0.0, -0.06),
				Vector3(-0.30, 0.0, 0.34)
			]
			for s_off: Vector3 in c_slots:
				var yaw := atan2(-s_off.x, -s_off.z) + rng.randf_range(-0.14, 0.14)
				static_st.append_from(cottage_mesh, 0, _xform(base + s_off, yaw, rng.randf_range(0.94, 1.04)))
			static_st.append_from(granary_mesh, 0, _xform(base + Vector3(0.32, 0.0, 0.30), rng.randf_range(-0.3, 0.3), 1.02))
			_append_style_flanker(style, base + Vector3(0.0, 0.0, 0.40), static_st, is_starving, rng)
			if not is_starving and is_capital:
				light_candidates.append({
					"pos": base + Vector3(0.0, 0.36, 0.06),
					"priority": (10 if is_selected else 2),
					"energy": 0.95,
					"phase": rng.randf() * TAU
				})

		_:
			# Tier IV Metropolis: grand centerpiece + dense 6-building ring + warm emissive lanterns
			var grand_scale := 1.32 if (style == "trade" or style == "expansion") else 1.24
			static_st.append_from(landmark_mesh, 0, _xform(base + Vector3(0.0, 0.0, -0.04), rng.randf_range(-0.10, 0.10), grand_scale))
			var ring_buildings := [
				{"mesh": cottage_mesh, "off": Vector3(0.47, 0.0, 0.0), "sc": 0.98},
				{"mesh": granary_mesh, "off": Vector3(0.24, 0.0, 0.41), "sc": 0.98},
				{"mesh": _get_tier4_secondary_mesh(style), "off": Vector3(-0.24, 0.0, 0.41), "sc": 0.90},
				{"mesh": cottage_mesh, "off": Vector3(-0.47, 0.0, 0.0), "sc": 0.98},
				{"mesh": cottage_mesh, "off": Vector3(-0.24, 0.0, -0.41), "sc": 0.96},
				{"mesh": cottage_mesh, "off": Vector3(0.24, 0.0, -0.41), "sc": 0.96}
			]
			for item: Dictionary in ring_buildings:
				var off: Vector3 = item["off"]
				var yaw := atan2(-off.x, -off.z) + rng.randf_range(-0.12, 0.12)
				static_st.append_from(item["mesh"] as ArrayMesh, 0, _xform(base + off, yaw, float(item["sc"])))

			var lantern_mesh := EvoWorldMeshKit.get_road_lantern_mesh()
			var lantern_slots := [
				Vector3(-0.22, 0.0, 0.22),
				Vector3(0.22, 0.0, 0.22),
				Vector3(0.0, 0.0, 0.44)
			]
			for l_off: Vector3 in lantern_slots:
				var l_yaw := atan2(-l_off.x, -l_off.z)
				var l_xform := _xform(base + l_off, l_yaw, 1.0)
				static_st.append_from(lantern_mesh, 0, l_xform)
				var glow_pos := l_xform * Vector3(0.052, 0.168, 0.0)
				_embers.append({
					"pos": glow_pos,
					"scale": 0.36,
					"color": Color(0.55, 0.58, 0.65, 1.0) if is_starving else Color(2.35, 1.75, 0.55, 1.0),
					"phase": rng.randf() * TAU,
					"flicker": 0.0 if is_starving else 0.14
				})

			if not is_starving:
				light_candidates.append({
					"pos": base + Vector3(0.0, 0.42, 0.05),
					"priority": (12 if is_selected else 5),
					"energy": 1.30,
					"phase": rng.randf() * TAU
				})

	# Tall faction flagpole + waving cloth banner positioned cleanly clear of buildings
	var pole_scale := 1.0 if tier <= 2 else (1.14 if tier == 3 else 1.26)
	var pole_off := Vector3(0.0, 0.0, -0.22) if tier == 1 else (Vector3(0.0, 0.0, -0.34) if tier == 2 else Vector3(0.0, 0.0, -0.44))
	var pole_pos := base + pole_off
	static_st.append_from(EvoWorldMeshKit.get_flagpole_mesh(), 0, _xform(pole_pos, 0.0, pole_scale))
	_spawn_banner(pole_pos + Vector3(0.0, 0.465 * pole_scale, 0.0), pole_scale, faction_col, secondary_col, is_merged)
	return true


func _append_style_flanker(
	style: String,
	pos: Vector3,
	static_st: SurfaceTool,
	is_starving: bool,
	rng: RandomNumberGenerator
) -> void:
	match style:
		"war":
			static_st.append_from(EvoWorldMeshKit.get_watchtower_mesh(), 0, _xform(pos, 0.0, 0.86))
		"trade":
			static_st.append_from(EvoWorldMeshKit.get_caravan_cart_mesh(), 0, _xform(pos, 0.45, 1.05))
		"expansion":
			static_st.append_from(EvoWorldMeshKit.get_tent_mesh(), 0, _xform(pos, 0.25, 0.90))
		"cooperation", "innovation":
			var l_xform := _xform(pos, 0.0, 1.0)
			static_st.append_from(EvoWorldMeshKit.get_road_lantern_mesh(), 0, l_xform)
			_embers.append({
				"pos": l_xform * Vector3(0.052, 0.168, 0.0),
				"scale": 0.34,
				"color": Color(0.55, 0.58, 0.65, 1.0) if is_starving else Color(2.15, 1.65, 0.55, 1.0),
				"phase": rng.randf() * TAU,
				"flicker": 0.0 if is_starving else 0.12
			})


func _register_hearth(
	flame_pos: Vector3,
	is_starving: bool,
	is_selected: bool,
	tier: int,
	rng: RandomNumberGenerator,
	light_candidates: Array[Dictionary]
) -> void:
	if is_starving:
		_embers.append({
			"pos": flame_pos,
			"scale": 0.46,
			"color": Color(0.38, 0.42, 0.48, 1.0),
			"phase": rng.randf() * TAU,
			"flicker": 0.0
		})
		return
	_embers.append({
		"pos": flame_pos,
		"scale": 0.62,
		"color": Color(2.45, 1.25, 0.28, 1.0),
		"phase": rng.randf() * TAU,
		"flicker": 0.26
	})
	light_candidates.append({
		"pos": flame_pos + Vector3(0.0, 0.16, 0.0),
		"priority": (11 if is_selected else (6 if tier == 1 else 4)),
		"energy": 0.85 if tier == 1 else 0.72,
		"phase": rng.randf() * TAU
	})


func _spawn_banner(
	mount_pos: Vector3,
	scale_val: float,
	primary_col: Color,
	secondary_col: Color,
	is_split: bool
) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = FLAG_SHADER
	mat.set_shader_parameter("flag_color", primary_col)
	mat.set_shader_parameter("secondary_color", secondary_col)
	mat.set_shader_parameter("split_flag", 1.0 if is_split else 0.0)
	mat.set_shader_parameter("wind_strength", _wind_strength)
	_banner_mats.append(mat)

	var mi := MeshInstance3D.new()
	mi.mesh = EvoWorldMeshKit.get_banner_cloth_mesh()
	mi.material_override = mat
	mi.transform = Transform3D(Basis(Vector3.UP, -0.32).scaled(Vector3.ONE * scale_val), mount_pos)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_banners_root.add_child(mi)


func _build_deme_walls(
	state: EvoTypes.WorldState,
	deme: EvoTypes.Deme,
	urban_hexes: Array[String],
	static_st: SurfaceTool
) -> bool:
	var wall_tier := deme.defense_tier
	if wall_tier <= 0 and urban_hexes.size() > 1:
		wall_tier = 2
	if wall_tier <= 0:
		return false
	wall_tier = clampi(wall_tier, 1, 3)

	var urban_set: Dictionary = {}
	for hid: String in urban_hexes:
		urban_set[hid] = true

	var vert_sum: Dictionary = {}
	var vert_min_y: Dictionary = {}
	var vert_count: Dictionary = {}
	var hex_corner_keys: Dictionary = {}

	for hid: String in urban_hexes:
		var cell: EvoTypes.HexCell = state.cells[hid]
		var center := EvoWorldCoords.cell_world_pos(cell, state.sea_level)
		var true_corners := EvoWorldCoords.hex_corners_xz(center, EvoWorldCoords.HEX_RADIUS)
		var inset_corners := EvoWorldCoords.hex_corners_xz(center, WALL_RADIUS)
		var keys: Array[String] = []
		keys.resize(6)
		for v in range(6):
			var tc := true_corners[v]
			var k := "%d_%d" % [roundi(tc.x * 20.0), roundi(tc.z * 20.0)]
			keys[v] = k
			if not vert_count.has(k):
				vert_sum[k] = inset_corners[v]
				vert_min_y[k] = center.y
				vert_count[k] = 1
			else:
				vert_sum[k] = (vert_sum[k] as Vector3) + inset_corners[v]
				vert_min_y[k] = minf(float(vert_min_y[k]), center.y)
				vert_count[k] = int(vert_count[k]) + 1
		hex_corner_keys[hid] = keys

	var vert_pos: Dictionary = {}
	for k: String in vert_count.keys():
		var avg := (vert_sum[k] as Vector3) / float(vert_count[k])
		vert_pos[k] = Vector3(avg.x, float(vert_min_y[k]), avg.z)

	var seg_mesh := EvoWorldMeshKit.get_wall_segment_mesh(wall_tier)
	var gate_mesh := EvoWorldMeshKit.get_wall_gate_mesh(wall_tier)
	var tower_mesh := EvoWorldMeshKit.get_wall_tower_mesh(wall_tier)
	var exterior_verts: Dictionary = {}
	var emitted := false
	var capital_id := deme.hex_id if urban_set.has(deme.hex_id) else urban_hexes[0]

	for hid: String in urban_hexes:
		var cell: EvoTypes.HexCell = state.cells[hid]
		var keys: Array = hex_corner_keys[hid]
		var exterior_edges: Array[int] = []
		var gate_edges: Dictionary = {}

		for e in range(6):
			var nb_id := EvoWorldCoords.neighbor_id(cell, EvoWorldCoords.EDGE_TO_DIR[e])
			if urban_set.has(nb_id):
				continue
			exterior_edges.append(e)
			if state.cells.has(nb_id):
				var nb: EvoTypes.HexCell = state.cells[nb_id]
				if not EvoWorldCoords.is_water_cell(nb, state.sea_level):
					if not nb.deme_ids.is_empty() or nb.land_use == "crops" or nb.land_use == "pasture":
						if gate_edges.size() < 2:
							gate_edges[e] = true

		if gate_edges.is_empty() and not exterior_edges.is_empty() and hid == capital_id:
			var best_e := exterior_edges[0]
			var best_score := -INF
			for e: int in exterior_edges:
				var out_n := EvoWorldCoords.hex_edge_normal_xz(e)
				var nb_id := EvoWorldCoords.neighbor_id(cell, EvoWorldCoords.EDGE_TO_DIR[e])
				var water_pen := -10.0 if (state.cells.has(nb_id) and EvoWorldCoords.is_water_cell(state.cells[nb_id], state.sea_level)) else 0.0
				var score := out_n.z + water_pen
				if score > best_score:
					best_score = score
					best_e = e
			gate_edges[best_e] = true

		for e: int in exterior_edges:
			var k0: String = keys[e]
			var k1: String = keys[(e + 1) % 6]
			var p0: Vector3 = vert_pos[k0]
			var p1: Vector3 = vert_pos[k1]
			exterior_verts[k0] = p0
			exterior_verts[k1] = p1

			var span_xz := Vector3(p1.x - p0.x, 0.0, p1.z - p0.z)
			var edge_len := span_xz.length()
			if edge_len < 0.05:
				continue
			var x_axis := span_xz / edge_len
			var z_axis := x_axis.cross(Vector3.UP).normalized()
			var out_n := EvoWorldCoords.hex_edge_normal_xz(e)
			if z_axis.dot(out_n) < 0.0:
				x_axis = -x_axis
				z_axis = -z_axis
			var mid := (p0 + p1) * 0.5
			var base_y := minf(p0.y, p1.y) - 0.024
			var xform := Transform3D(Basis(x_axis * edge_len, Vector3.UP, z_axis), Vector3(mid.x, base_y, mid.z))
			static_st.append_from(gate_mesh if gate_edges.has(e) else seg_mesh, 0, xform)
			emitted = true

	if wall_tier >= 2:
		for vp: Vector3 in exterior_verts.values():
			static_st.append_from(tower_mesh, 0, Transform3D(Basis.IDENTITY, Vector3(vp.x, vp.y - 0.024, vp.z)))
	else:
		var post_basis := Basis.from_scale(Vector3(0.72, 0.88, 0.72))
		for vp: Vector3 in exterior_verts.values():
			static_st.append_from(tower_mesh, 0, Transform3D(post_basis, Vector3(vp.x, vp.y - 0.02, vp.z)))

	return emitted


func _spawn_villagers_for_hex(
	state: EvoTypes.WorldState,
	deme: EvoTypes.Deme,
	cell: EvoTypes.HexCell,
	center: Vector3,
	tier: int,
	faction_col: Color,
	is_capital: bool,
	rural_by_owner: Dictionary,
	rng: RandomNumberGenerator
) -> void:
	var tunic := faction_col.lightened(0.14)
	var base_y := center.y + (PLAZA_TOP_Y if tier >= 2 else 0.0)
	var orbit_center := Vector3(center.x, base_y, center.z)
	var inner_count := clampi(tier + 1, 2, 5) if is_capital else 2

	for i in range(inner_count):
		var r := rng.randf_range(0.18, 0.30) if tier == 1 else rng.randf_range(0.24, 0.44)
		_villagers.append({
			"center": orbit_center,
			"rx": r,
			"rz": r * rng.randf_range(0.82, 1.16),
			"phase": TAU * float(i) / float(inner_count) + rng.randf_range(-0.3, 0.3),
			"speed": rng.randf_range(0.65, 1.05) * (1.0 if i % 2 == 0 else -1.0),
			"scale": rng.randf_range(0.92, 1.06),
			"color": tunic,
			"is_line_patrol": false
		})

	if not is_capital:
		return

	if deme.defense_posture == "patrol_fields":
		var owned_rural: Array = rural_by_owner[deme.id] if rural_by_owner.has(deme.id) else []
		var patrol_tint := faction_col.lightened(0.26)
		if not owned_rural.is_empty():
			var patrol_count := mini(owned_rural.size(), 2)
			for i in range(patrol_count):
				var r_cell: EvoTypes.HexCell = state.cells[str(owned_rural[i])]
				var target_pos := EvoWorldCoords.cell_world_pos(r_cell, state.sea_level)
				_villagers.append({
					"center": center,
					"patrol_to": target_pos,
					"phase": rng.randf() * TAU,
					"speed": rng.randf_range(0.32, 0.44),
					"scale": 1.08,
					"color": patrol_tint,
					"is_line_patrol": true
				})
		else:
			_add_perimeter_guards(center, 2, 0.68, patrol_tint, rng)
	elif deme.defense_posture == "mobilized_garrison":
		var guard_r := 0.72 if deme.defense_tier == 0 else 0.87
		_add_perimeter_guards(center, 3, guard_r, faction_col.lightened(0.32), rng)


func _add_perimeter_guards(
	center: Vector3,
	count: int,
	radius: float,
	color: Color,
	rng: RandomNumberGenerator
) -> void:
	for i in range(count):
		_villagers.append({
			"center": center,
			"rx": radius,
			"rz": radius,
			"phase": TAU * float(i) / float(count) + rng.randf_range(-0.15, 0.15),
			"speed": 0.92,
			"scale": 1.12,
			"color": color,
			"is_line_patrol": false
		})


func _add_siege_visuals(
	state: EvoTypes.WorldState,
	deme: EvoTypes.Deme,
	cell: EvoTypes.HexCell,
	center: Vector3,
	is_capital: bool,
	rng: RandomNumberGenerator,
	static_st: SurfaceTool
) -> void:
	_crisis_rings.append({
		"pos": center + Vector3(0.0, 0.044, 0.0),
		"color": Color(2.40, 0.14, 0.12, 0.95),
		"phase": rng.randf() * TAU,
		"pulse_speed": 4.4
	})

	for s_i in range(7):
		var is_spark := s_i >= 5
		_siege_smoke.append({
			"base": center + Vector3(rng.randf_range(-0.24, 0.24), 0.24, rng.randf_range(-0.24, 0.24)),
			"phase": float(s_i) / 7.0 + rng.randf() * 0.10,
			"drift": Vector2(rng.randf_range(-0.08, 0.08), rng.randf_range(-0.08, 0.08)),
			"height": rng.randf_range(0.95, 1.40),
			"radius": 0.36 if is_spark else rng.randf_range(0.92, 1.38),
			"is_spark": is_spark
		})

	if not is_capital:
		return

	# Place 2 besieging catapults on exterior edge(s), aimed directly toward the settlement center
	var aim_dir := Vector3(-0.75, 0.0, 0.65).normalized()
	if deme.besieged_by_id != "" and state.demes.has(deme.besieged_by_id):
		var attacker: EvoTypes.Deme = state.demes[deme.besieged_by_id]
		if state.cells.has(attacker.hex_id):
			var att_pos := EvoWorldCoords.cell_world_pos(state.cells[attacker.hex_id], state.sea_level)
			var delta_xz := Vector3(att_pos.x - center.x, 0.0, att_pos.z - center.z)
			if delta_xz.length_squared() > 0.01:
				aim_dir = delta_xz.normalized()

	var best_edge := 0
	var best_dot := -INF
	for e in range(6):
		var n := EvoWorldCoords.hex_edge_normal_xz(e)
		var d := n.dot(aim_dir)
		if d > best_dot:
			best_dot = d
			best_edge = e

	var catapult_mesh := EvoWorldMeshKit.get_catapult_mesh()
	for offset_e: int in [0, 1]:
		var e_idx := (best_edge + offset_e) % 6
		var mid := EvoWorldCoords.hex_edge_midpoint(center, e_idx, 0.94)
		var nb_id := EvoWorldCoords.neighbor_id(cell, EvoWorldCoords.EDGE_TO_DIR[e_idx])
		if state.cells.has(nb_id) and not EvoWorldCoords.is_water_cell(state.cells[nb_id], state.sea_level):
			mid.y = EvoWorldCoords.cell_surface_y(state.cells[nb_id], state.sea_level)
		var to_center := Vector3(center.x - mid.x, 0.0, center.z - mid.z).normalized()
		var cat_basis := Basis.looking_at(to_center, Vector3.UP).scaled(Vector3.ONE * 1.18)
		static_st.append_from(catapult_mesh, 0, Transform3D(cat_basis, mid))


func _add_epidemic_visuals(center: Vector3, rng: RandomNumberGenerator) -> void:
	for r_i in range(2):
		_miasma_rings.append({
			"center": center,
			"phase": float(r_i) * PI + rng.randf() * 0.5,
			"base_y": 0.16 + float(r_i) * 0.14,
			"radius": 0.72 + float(r_i) * 0.10
		})
	for o_i in range(5):
		_miasma_orbs.append({
			"center": center,
			"phase": TAU * float(o_i) / 5.0 + rng.randf() * 0.4,
			"orbit_r": rng.randf_range(0.22, 0.52),
			"base_y": rng.randf_range(0.24, 0.50),
			"radius": rng.randf_range(0.68, 1.05)
		})


func _spawn_capped_hearth_lights(candidates: Array[Dictionary]) -> void:
	if candidates.is_empty() or DisplayServer.get_name() == "headless":
		return
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["priority"]) > int(b["priority"])
	)
	var count := mini(candidates.size(), MAX_HEARTH_LIGHTS)
	for i in range(count):
		var c: Dictionary = candidates[i]
		var light := OmniLight3D.new()
		light.position = c["pos"] as Vector3
		light.light_color = Color("#ff8f33")
		light.light_energy = float(c["energy"])
		light.omni_range = 1.75
		light.omni_attenuation = 1.95
		light.shadow_enabled = false
		_lights_root.add_child(light)
		_hearth_lights.append({
			"light": light,
			"base_energy": float(c["energy"]),
			"phase": float(c["phase"])
		})


func _update_dynamic_effects() -> void:
	# 1. Orbiting & patrolling 3D villagers
	if not _villagers.is_empty():
		var mm := _villager_mm.multimesh
		for i in range(_villagers.size()):
			var v: Dictionary = _villagers[i]
			var pos: Vector3
			var dir_xz: Vector3
			if bool(v["is_line_patrol"]):
				var c: Vector3 = v["center"]
				var dst: Vector3 = v["patrol_to"]
				var cycle := fposmod(_anim_time * float(v["speed"]) + float(v["phase"]), 2.0)
				var forward := cycle < 1.0
				var t := cycle if forward else (2.0 - cycle)
				pos = c.lerp(dst, lerpf(0.28, 0.85, t))
				dir_xz = Vector3(dst.x - c.x, 0.0, dst.z - c.z) * (1.0 if forward else -1.0)
			else:
				var c: Vector3 = v["center"]
				var ang := float(v["phase"]) + _anim_time * float(v["speed"])
				var rx := float(v["rx"])
				var rz := float(v["rz"])
				pos = c + Vector3(cos(ang) * rx, 0.0, sin(ang) * rz)
				var sgn := 1.0 if float(v["speed"]) >= 0.0 else -1.0
				dir_xz = Vector3(-sin(ang) * rx * sgn, 0.0, cos(ang) * rz * sgn)
			var bob := absf(sin(_anim_time * 7.8 + float(i) * 1.3)) * 0.022
			pos.y += bob
			var facing := Basis.looking_at(dir_xz.normalized(), Vector3.UP) if dir_xz.length_squared() > 1e-6 else Basis.IDENTITY
			facing = facing.scaled(Vector3.ONE * float(v["scale"]))
			mm.set_instance_transform(i, Transform3D(facing, pos))
			mm.set_instance_color(i, v["color"] as Color)

	# 2. Flickering campfire flames & Tier IV emissive lantern orbs
	if not _embers.is_empty():
		var mm := _ember_mm.multimesh
		for i in range(_embers.size()):
			var e: Dictionary = _embers[i]
			var flick := float(e["flicker"])
			var pulse := 1.0 + flick * (0.65 * sin(_anim_time * 9.5 + float(e["phase"])) + 0.35 * sin(_anim_time * 16.3 + float(e["phase"]) * 1.9))
			var sc := float(e["scale"]) * pulse
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(sc, sc * (1.0 + flick * 0.6), sc)), e["pos"] as Vector3))
			var base_col: Color = e["color"]
			mm.set_instance_color(i, Color(base_col.r * pulse, base_col.g * pulse, base_col.b * pulse, 1.0))

	# 3. Capped flickering hearth OmniLight3Ds
	for h: Dictionary in _hearth_lights:
		var light: OmniLight3D = h["light"]
		var phase := float(h["phase"])
		var flick := 1.0 + 0.16 * sin(_anim_time * 8.4 + phase) + 0.09 * sin(_anim_time * 14.7 + phase * 1.7)
		light.light_energy = float(h["base_energy"]) * flick

	# 4. Selection / lineage halos
	if not _halos.is_empty():
		var mm := _halo_mm.multimesh
		for i in range(_halos.size()):
			var h: Dictionary = _halos[i]
			var breathe := 1.0 + 0.018 * sin(_anim_time * 3.2 + float(h["phase"]))
			var sc := float(h["scale"]) * breathe
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(sc, 1.0, sc)), h["pos"] as Vector3))
			mm.set_instance_color(i, h["color"] as Color)

	# 5. Pulsing crimson siege & amber famine rings
	if not _crisis_rings.is_empty():
		var mm := _crisis_ring_mm.multimesh
		for i in range(_crisis_rings.size()):
			var r: Dictionary = _crisis_rings[i]
			var wave := 0.5 + 0.5 * sin(_anim_time * float(r["pulse_speed"]) + float(r["phase"]))
			var sc := lerpf(0.95, 1.06, wave)
			var col: Color = r["color"]
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(sc, 1.0, sc)), r["pos"] as Vector3))
			mm.set_instance_color(i, Color(col.r, col.g, col.b, col.a * lerpf(0.55, 1.0, wave)))

	# 6. Rising siege smoke plumes & embers
	if not _siege_smoke.is_empty():
		var mm := _siege_smoke_mm.multimesh
		for i in range(_siege_smoke.size()):
			var s: Dictionary = _siege_smoke[i]
			var speed := 0.58 if bool(s["is_spark"]) else 0.32
			var life := fposmod(_anim_time * speed + float(s["phase"]), 1.0)
			var base_pos: Vector3 = s["base"]
			var drift: Vector2 = s["drift"]
			var wind := 0.16 + _wind_strength * 0.22
			var pos := base_pos + Vector3(
				drift.x * life + wind * life * 0.85,
				life * float(s["height"]),
				drift.y * life + wind * life * 0.50
			)
			var rad := float(s["radius"]) * (lerpf(1.1, 0.3, life) if bool(s["is_spark"]) else lerpf(0.55, 1.85, life))
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * rad), pos))
			if bool(s["is_spark"]):
				mm.set_instance_color(i, Color(2.5, 0.62, 0.12, sin(life * PI) * 0.95))
			else:
				var shade := lerpf(0.09, 0.24, life)
				mm.set_instance_color(i, Color(shade, shade * 0.94, shade * 0.92, sin(life * PI) * 0.66))

	# 7. Epidemic undulating toxic-lime miasma rings & mist orbs
	if not _miasma_rings.is_empty():
		var mm := _miasma_ring_mm.multimesh
		for i in range(_miasma_rings.size()):
			var mr: Dictionary = _miasma_rings[i]
			var wave := sin(_anim_time * 2.1 + float(mr["phase"]))
			var c: Vector3 = mr["center"]
			var y := c.y + float(mr["base_y"]) + wave * 0.06
			var sc := float(mr["radius"]) * (1.0 + 0.09 * cos(_anim_time * 1.8 + float(mr["phase"])))
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(sc, 1.0, sc)), Vector3(c.x, y, c.z)))
			mm.set_instance_color(i, Color(0.32, 1.48, 0.08, 0.50 + 0.16 * wave))

	if not _miasma_orbs.is_empty():
		var mm := _miasma_orb_mm.multimesh
		for i in range(_miasma_orbs.size()):
			var mo: Dictionary = _miasma_orbs[i]
			var ang := float(mo["phase"]) + _anim_time * 0.75
			var bob := sin(_anim_time * 2.4 + float(mo["phase"]) * 1.4) * 0.08
			var c: Vector3 = mo["center"]
			var r := float(mo["orbit_r"])
			var pos := Vector3(c.x + cos(ang) * r, c.y + float(mo["base_y"]) + bob, c.z + sin(ang) * r)
			var sc := float(mo["radius"]) * (0.88 + 0.18 * sin(_anim_time * 3.1 + float(mo["phase"])))
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(sc, sc * 0.75, sc)), pos))
			mm.set_instance_color(i, Color(0.30, 1.38, 0.08, 0.36))


func _apply_static_mm(
	mmi: MultiMeshInstance3D,
	xforms: Array[Transform3D],
	colors: Array[Color]
) -> void:
	var mm := mmi.multimesh
	mm.instance_count = xforms.size()
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, colors[i])
	mmi.visible = not xforms.is_empty()


func _allocate_dynamic_mm(mmi: MultiMeshInstance3D, count: int) -> void:
	mmi.multimesh.instance_count = count
	mmi.visible = count > 0


static func resolve_cultural_style(deme: EvoTypes.Deme) -> String:
	match deme.strategy_id:
		"strat-war":
			return "war"
		"strat-trade":
			return "trade"
		"strat-cooperation":
			return "cooperation"
		"strat-expansion":
			return "expansion"
		"strat-innovation":
			return "innovation"
	var martial := float(deme.ethos["martial"])
	var mercantile := float(deme.ethos["mercantile"])
	var communal := float(deme.ethos["communal"])
	if martial >= mercantile and martial >= communal and martial > 0.15:
		return "war"
	if mercantile >= communal and mercantile > 0.15:
		return "trade"
	if deme.innovation_counter >= 0.45 or deme.cultural_trait_ids.size() >= 3:
		return "innovation"
	if deme.urban_hex_ids.size() > 1 or str(deme.chosen_action["type"]) == "settle":
		return "expansion"
	return "cooperation"


static func _get_style_landmark_mesh(style: String) -> ArrayMesh:
	match style:
		"war":
			return EvoWorldMeshKit.get_citadel_keep_mesh()
		"trade":
			return EvoWorldMeshKit.get_market_pavilion_mesh()
		"cooperation":
			return EvoWorldMeshKit.get_sanctuary_arch_mesh()
		"expansion":
			return EvoWorldMeshKit.get_longhouse_mesh()
		"innovation":
			return EvoWorldMeshKit.get_observatory_dome_mesh()
	return EvoWorldMeshKit.get_sanctuary_arch_mesh()


static func _get_tier4_secondary_mesh(style: String) -> ArrayMesh:
	match style:
		"war", "innovation":
			return EvoWorldMeshKit.get_watchtower_mesh()
		"trade":
			return EvoWorldMeshKit.get_granary_mesh()
		"expansion":
			return EvoWorldMeshKit.get_watchtower_mesh()
	return EvoWorldMeshKit.get_granary_mesh()


static func _is_deme_starving(deme: EvoTypes.Deme) -> bool:
	if deme.last_food_need > 0.0 and deme.last_food_intake < deme.last_food_need * 0.85:
		return true
	return deme.get_vital_status() == "starving"


static func _resolve_urban_hexes(state: EvoTypes.WorldState, deme: EvoTypes.Deme) -> Array[String]:
	var source: Array[String] = deme.urban_hex_ids if not deme.urban_hex_ids.is_empty() else [deme.hex_id]
	var out: Array[String] = []
	for hid: String in source:
		if state.cells.has(hid) and not EvoWorldCoords.is_water_cell(state.cells[hid], state.sea_level) and not out.has(hid):
			out.append(hid)
	return out


static func _collect_rural_hexes_by_owner(state: EvoTypes.WorldState) -> Dictionary:
	var result: Dictionary = {}
	for cell: EvoTypes.HexCell in state.cells.values():
		if cell.owner_deme_id != "" and (cell.land_use == "crops" or cell.land_use == "pasture"):
			if not result.has(cell.owner_deme_id):
				result[cell.owner_deme_id] = []
			(result[cell.owner_deme_id] as Array).append(cell.id)
	return result


static func _xform(pos: Vector3, yaw: float, sc: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc), pos)


static func _get_hex_halo_mesh() -> ArrayMesh:
	if _hex_halo_mesh == null:
		_hex_halo_mesh = _build_ring_mesh(0.86, 0.94, 0.036, 6, deg_to_rad(-30.0))
	return _hex_halo_mesh


static func _get_circle_ring_mesh() -> ArrayMesh:
	if _circle_ring_mesh == null:
		_circle_ring_mesh = _build_ring_mesh(0.84, 0.93, 0.026, 24, 0.0)
	return _circle_ring_mesh


static func _build_ring_mesh(
	inner_r: float,
	outer_r: float,
	height: float,
	segs: int,
	angle_offset: float
) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var white := Color.WHITE
	for i in range(segs):
		var a0 := angle_offset + TAU * float(i) / float(segs)
		var a1 := angle_offset + TAU * float((i + 1) % segs) / float(segs)
		var in0 := Vector3(cos(a0) * inner_r, height, sin(a0) * inner_r)
		var in1 := Vector3(cos(a1) * inner_r, height, sin(a1) * inner_r)
		var out0 := Vector3(cos(a0) * outer_r, 0.0, sin(a0) * outer_r)
		var out1 := Vector3(cos(a1) * outer_r, 0.0, sin(a1) * outer_r)
		st.set_color(white)
		st.add_vertex(in0)
		st.set_color(white)
		st.add_vertex(out0)
		st.set_color(white)
		st.add_vertex(out1)
		st.set_color(white)
		st.add_vertex(in0)
		st.set_color(white)
		st.add_vertex(out1)
		st.set_color(white)
		st.add_vertex(in1)
	st.generate_normals()
	return st.commit()
