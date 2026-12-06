class_name EvoFloraProps3D
extends Node3D

const FOLIAGE_SHADER: Shader = preload("res://src/world/shaders/foliage_wind_3d.gdshader")
const WINDMILL_HUB_LOCAL := Vector3(0.0, 0.34, 0.12)
const HEX_FLAT_RADIUS: float = 0.84
const URBAN_PERIMETER_MIN_R: float = 0.74
const URBAN_PERIMETER_MAX_R: float = 0.80

var _wind_strength: float = 0.45
var _anim_time: float = 0.0

var _foliage_mat: ShaderMaterial
var _rigid_mat: StandardMaterial3D
var _smoke_mat: StandardMaterial3D

var _mm_nodes: Dictionary = {} # String -> MultiMeshInstance3D
var _rigid_batch: MeshInstance3D

# Dynamic animation records:
# _windmills: Array[{hub: Vector3, yaw: float, scale: float, phase: float, speed_mul: float}]
var _windmills: Array[Dictionary] = []
# _smoke_wisps: Array[{base: Vector3, phase: float, drift: Vector2, height: float, radius: float}]
var _smoke_wisps: Array[Dictionary] = []


func _init() -> void:
	_foliage_mat = ShaderMaterial.new()
	_foliage_mat.shader = FOLIAGE_SHADER
	_foliage_mat.set_shader_parameter("wind_strength", _wind_strength)

	_rigid_mat = EvoWorldMeshKit.make_vertex_color_material(0.84, 0.0, false)

	_smoke_mat = StandardMaterial3D.new()
	_smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_smoke_mat.vertex_color_use_as_albedo = true
	_smoke_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	_setup_batches()


func _ready() -> void:
	set_process(true)


func _setup_batches() -> void:
	_register_mm("broadleaf_0", EvoWorldMeshKit.get_broadleaf_tree_mesh(0), _foliage_mat, false, true)
	_register_mm("broadleaf_1", EvoWorldMeshKit.get_broadleaf_tree_mesh(1), _foliage_mat, false, true)
	_register_mm("broadleaf_2", EvoWorldMeshKit.get_broadleaf_tree_mesh(2), _foliage_mat, false, true)
	_register_mm("acacia", EvoWorldMeshKit.get_acacia_tree_mesh(), _foliage_mat, false, true)
	_register_mm("pine_0", EvoWorldMeshKit.get_pine_tree_mesh(0), _foliage_mat, false, true)
	_register_mm("pine_1", EvoWorldMeshKit.get_pine_tree_mesh(1), _foliage_mat, false, true)
	_register_mm("cactus", EvoWorldMeshKit.get_cactus_mesh(), _rigid_mat, false, true)
	_register_mm("coastal_reeds", EvoWorldMeshKit.get_coastal_reeds_mesh(), _foliage_mat, false, false)
	_register_mm("rock_cluster", EvoWorldMeshKit.get_rock_cluster_mesh(0), _rigid_mat, true, true)
	_register_mm("crop_patch", EvoWorldMeshKit.get_crop_patch_mesh(), _rigid_mat, false, false)
	_register_mm("pasture_pen", EvoWorldMeshKit.get_pasture_pen_mesh(), _rigid_mat, false, false)
	_register_mm("windmill_blades", EvoWorldMeshKit.get_windmill_blades_mesh(), _rigid_mat, false, true)
	_register_mm("ruin_smoke", EvoWorldMeshKit.get_orb_mesh(), _smoke_mat, true, false)

	_rigid_batch = MeshInstance3D.new()
	_rigid_batch.name = "RigidRuralAndRuinsBatch"
	_rigid_batch.material_override = _rigid_mat
	_rigid_batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_rigid_batch.visible = false
	add_child(_rigid_batch)


func _register_mm(
	key: String,
	mesh: ArrayMesh,
	mat: Material,
	use_colors: bool,
	casts_shadow: bool
) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = use_colors
	mm.mesh = mesh
	mm.instance_count = 0

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "FloraMM_" + key
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if casts_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visible = false
	add_child(mmi)
	_mm_nodes[key] = mmi


func set_wind_strength(w: float) -> void:
	_wind_strength = clampf(w, 0.0, 1.5)
	_foliage_mat.set_shader_parameter("wind_strength", _wind_strength)


func get_draw_call_count() -> int:
	var count := 0
	for mmi: MultiMeshInstance3D in _mm_nodes.values():
		if mmi.visible and mmi.multimesh.instance_count > 0:
			count += 1
	if _rigid_batch.visible and _rigid_batch.mesh != null:
		count += 1
	return count


func rebuild(state: EvoTypes.WorldState) -> void:
	var buckets: Dictionary = {}
	for key: String in _mm_nodes.keys():
		buckets[key] = []
	var rock_colors: Array[Color] = []

	_windmills.clear()
	_smoke_wisps.clear()

	var rigid_st := SurfaceTool.new()
	rigid_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_rigid_geo := false

	var urban_deme_by_hex := _collect_urban_hex_map(state)
	var recent_extinct: Dictionary = {}
	for hid: String in state.recent_extinction_hexes:
		recent_extinct[hid] = true

	for cell: EvoTypes.HexCell in state.cells.values():
		if EvoWorldCoords.is_water_cell(cell, state.sea_level):
			continue

		var center := EvoWorldCoords.cell_world_pos(cell, state.sea_level)
		var rng := RandomNumberGenerator.new()
		rng.seed = _hex_seed(cell.q, cell.r)
		var k_ratio := clampf(cell.carrying_capacity / maxf(1.0, cell.carrying_capacity_max), 0.0, 1.0)

		if urban_deme_by_hex.has(cell.id):
			var deme: EvoTypes.Deme = urban_deme_by_hex[cell.id]
			var is_walled := deme.defense_tier >= 1 or deme.is_multi_hex()
			if not is_walled and deme.get_village_tier() <= 2:
				_populate_urban_perimeter_trees(state, cell, center, k_ratio, rng, buckets)
			continue

		var has_ruin_clearing := false
		if cell.has_ruins or recent_extinct.has(cell.id):
			has_rigid_geo = _append_ruins(cell, center, rng, rigid_st) or has_rigid_geo
			has_ruin_clearing = true

		if cell.land_use == "crops":
			has_rigid_geo = _populate_crops_hex(state, cell, center, k_ratio, rng, buckets, rigid_st) or has_rigid_geo
			continue

		if cell.land_use == "pasture":
			has_rigid_geo = _populate_pasture_hex(state, cell, center, k_ratio, rng, buckets, rigid_st) or has_rigid_geo
			continue

		_populate_wild_biome(cell, center, k_ratio, rng, buckets, rock_colors, has_ruin_clearing)

	for key: String in _mm_nodes.keys():
		if key == "windmill_blades" or key == "ruin_smoke":
			continue
		var xforms: Array = buckets[key]
		var mmi: MultiMeshInstance3D = _mm_nodes[key]
		var mm: MultiMesh = mmi.multimesh
		mm.instance_count = xforms.size()
		for i in range(xforms.size()):
			mm.set_instance_transform(i, xforms[i] as Transform3D)
			if key == "rock_cluster":
				mm.set_instance_color(i, rock_colors[i])
		mmi.visible = not xforms.is_empty()

	var blade_mm: MultiMesh = (_mm_nodes["windmill_blades"] as MultiMeshInstance3D).multimesh
	blade_mm.instance_count = _windmills.size()
	(_mm_nodes["windmill_blades"] as MultiMeshInstance3D).visible = not _windmills.is_empty()

	var smoke_mm: MultiMesh = (_mm_nodes["ruin_smoke"] as MultiMeshInstance3D).multimesh
	smoke_mm.instance_count = _smoke_wisps.size()
	(_mm_nodes["ruin_smoke"] as MultiMeshInstance3D).visible = not _smoke_wisps.is_empty()

	if has_rigid_geo:
		_rigid_batch.mesh = rigid_st.commit()
		_rigid_batch.visible = true
	else:
		_rigid_batch.mesh = null
		_rigid_batch.visible = false

	_update_dynamic_props()


func _process(delta: float) -> void:
	if _windmills.is_empty() and _smoke_wisps.is_empty():
		return
	_anim_time += delta
	_update_dynamic_props()


func _update_dynamic_props() -> void:
	if not _windmills.is_empty():
		var blade_mm: MultiMesh = (_mm_nodes["windmill_blades"] as MultiMeshInstance3D).multimesh
		var base_speed := 1.15 + _wind_strength * 1.45
		for i in range(_windmills.size()):
			var wm: Dictionary = _windmills[i]
			var angle: float = float(wm["phase"]) + _anim_time * base_speed * float(wm["speed_mul"])
			var b := Basis(Vector3.UP, float(wm["yaw"])) * Basis(Vector3.BACK, angle)
			b = b.scaled(Vector3.ONE * float(wm["scale"]))
			blade_mm.set_instance_transform(i, Transform3D(b, wm["hub"] as Vector3))

	if not _smoke_wisps.is_empty():
		var smoke_mm: MultiMesh = (_mm_nodes["ruin_smoke"] as MultiMeshInstance3D).multimesh
		for i in range(_smoke_wisps.size()):
			var w: Dictionary = _smoke_wisps[i]
			var life := fposmod(_anim_time * 0.24 + float(w["phase"]), 1.0)
			var base_pos: Vector3 = w["base"]
			var drift: Vector2 = w["drift"]
			var wind_push := 0.14 + _wind_strength * 0.18
			var pos := base_pos + Vector3(
				drift.x * life + wind_push * life * 0.85,
				0.08 + life * float(w["height"]),
				drift.y * life + wind_push * life * 0.50
			)
			var s := float(w["radius"]) * lerpf(0.55, 1.65, life)
			smoke_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * s), pos))
			var alpha := sin(life * PI) * 0.48
			var shade := lerpf(0.16, 0.36, life)
			smoke_mm.set_instance_color(i, Color(shade, shade * 0.96, shade * 0.94, alpha))


func _collect_urban_hex_map(state: EvoTypes.WorldState) -> Dictionary:
	var result: Dictionary = {}
	for deme: EvoTypes.Deme in state.demes.values():
		if deme.population <= 0:
			continue
		if deme.urban_hex_ids.is_empty():
			result[deme.hex_id] = deme
		else:
			for hid: String in deme.urban_hex_ids:
				result[hid] = deme
	return result


func _populate_urban_perimeter_trees(
	state: EvoTypes.WorldState,
	cell: EvoTypes.HexCell,
	center: Vector3,
	k_ratio: float,
	rng: RandomNumberGenerator,
	buckets: Dictionary
) -> void:
	var tree_key := _primary_tree_key_for_biome(cell.biome, rng)
	if tree_key == "":
		return
	var max_trees := 3 if k_ratio >= 0.55 else 2
	var open_corners: Array[int] = []
	for corner_idx in range(6):
		var dir_a := EvoWorldCoords.EDGE_TO_DIR[corner_idx]
		var dir_b := EvoWorldCoords.EDGE_TO_DIR[(corner_idx + 5) % 6]
		if not _is_connected_neighbor(state, cell, dir_a) and not _is_connected_neighbor(state, cell, dir_b):
			open_corners.append(corner_idx)
	if open_corners.is_empty():
		open_corners = [0, 2, 4]
	var count := mini(max_trees, open_corners.size())
	var step := maxi(1, open_corners.size() / count)
	for i in range(count):
		var corner_idx := open_corners[(i * step) % open_corners.size()]
		var base_ang := deg_to_rad(60.0 * float(corner_idx) - 30.0) + rng.randf_range(-0.10, 0.10)
		var rad := rng.randf_range(URBAN_PERIMETER_MIN_R, URBAN_PERIMETER_MAX_R)
		var ox := cos(base_ang) * rad
		var oz := sin(base_ang) * rad
		var sc := rng.randf_range(0.76, 0.94)
		var xform := _prop_xform(center + Vector3(ox, -0.01, oz), rng.randf() * TAU, sc)
		(buckets[tree_key] as Array).append(xform)


func _populate_crops_hex(
	state: EvoTypes.WorldState,
	cell: EvoTypes.HexCell,
	center: Vector3,
	k_ratio: float,
	rng: RandomNumberGenerator,
	buckets: Dictionary,
	rigid_st: SurfaceTool
) -> bool:
	var has_tower := _has_rural_watchtower(state, cell)
	var patch_yaw := rng.randf_range(-0.22, 0.22)
	var crop_list: Array = buckets["crop_patch"]
	var patch_offsets: Array[Vector3] = [
		Vector3(-0.25, 0.0, -0.16),
		Vector3(0.22, 0.0, 0.24)
	]
	if not has_tower:
		patch_offsets.append(Vector3(-0.24, 0.0, 0.26))
	for p_off: Vector3 in patch_offsets:
		var jitter := Vector3(rng.randf_range(-0.025, 0.025), 0.0, rng.randf_range(-0.025, 0.025))
		var sc := rng.randf_range(0.84, 0.94) * lerpf(0.84, 1.04, k_ratio)
		crop_list.append(_prop_xform(center + p_off + jitter, patch_yaw + rng.randf_range(-0.10, 0.10), sc))

	var wm_pos := center + Vector3(0.26, 0.0, -0.24)
	var wm_yaw := rng.randf_range(-0.45, 0.30)
	var wm_scale := rng.randf_range(1.04, 1.16)
	var wm_xform := _prop_xform(wm_pos, wm_yaw, wm_scale)
	rigid_st.append_from(EvoWorldMeshKit.get_windmill_tower_mesh(), 0, wm_xform)
	_windmills.append({
		"hub": wm_xform * WINDMILL_HUB_LOCAL,
		"yaw": wm_yaw,
		"scale": wm_scale,
		"phase": rng.randf() * TAU,
		"speed_mul": rng.randf_range(0.85, 1.18)
	})

	if has_tower:
		_append_rural_watchtower_if_needed(state, cell, center + Vector3(-0.26, 0.0, 0.28), rng, rigid_st)
	_scatter_rural_edge_trees(cell, center, rng, buckets)
	return true


func _populate_pasture_hex(
	state: EvoTypes.WorldState,
	cell: EvoTypes.HexCell,
	center: Vector3,
	_k_ratio: float,
	rng: RandomNumberGenerator,
	buckets: Dictionary,
	rigid_st: SurfaceTool
) -> bool:
	var pen_list: Array = buckets["pasture_pen"]
	var pen_a := _prop_xform(center + Vector3(-0.24, 0.0, -0.10), rng.randf_range(-0.35, 0.35), rng.randf_range(0.96, 1.06))
	var pen_b := _prop_xform(center + Vector3(0.24, 0.0, 0.14), rng.randf_range(0.20, 0.75), rng.randf_range(0.94, 1.04))
	pen_list.append(pen_a)
	pen_list.append(pen_b)

	var added_rigid := _append_rural_watchtower_if_needed(state, cell, center + Vector3(0.18, 0.0, -0.34), rng, rigid_st)
	_scatter_rural_edge_trees(cell, center, rng, buckets)
	return added_rigid


func _has_rural_watchtower(state: EvoTypes.WorldState, cell: EvoTypes.HexCell) -> bool:
	if cell.owner_deme_id == "" or not state.demes.has(cell.owner_deme_id):
		return false
	var owner: EvoTypes.Deme = state.demes[cell.owner_deme_id]
	return owner.defense_posture == "patrol_fields" or owner.defense_posture == "mobilized_garrison"


func _append_rural_watchtower_if_needed(
	state: EvoTypes.WorldState,
	cell: EvoTypes.HexCell,
	pos: Vector3,
	rng: RandomNumberGenerator,
	rigid_st: SurfaceTool
) -> bool:
	if not _has_rural_watchtower(state, cell):
		return false
	var owner: EvoTypes.Deme = state.demes[cell.owner_deme_id]
	var sc := 1.08 if owner.defense_posture == "mobilized_garrison" else 0.94
	rigid_st.append_from(EvoWorldMeshKit.get_watchtower_mesh(), 0, _prop_xform(pos, rng.randf() * TAU, sc))
	return true


func _scatter_rural_edge_trees(
	cell: EvoTypes.HexCell,
	center: Vector3,
	rng: RandomNumberGenerator,
	buckets: Dictionary
) -> void:
	var key := _primary_tree_key_for_biome(cell.biome, rng)
	if key == "":
		return
	for i in range(3):
		var corner_idx := (i * 2 + (absi(cell.q + cell.r) % 2)) % 6
		var ang := deg_to_rad(60.0 * float(corner_idx) - 30.0) + rng.randf_range(-0.12, 0.12)
		var rad := rng.randf_range(0.70, 0.79)
		var xform := _prop_xform(center + Vector3(cos(ang) * rad, -0.01, sin(ang) * rad), rng.randf() * TAU, rng.randf_range(0.72, 0.88))
		(buckets[key] as Array).append(xform)


func _append_ruins(
	cell: EvoTypes.HexCell,
	center: Vector3,
	rng: RandomNumberGenerator,
	rigid_st: SurfaceTool
) -> bool:
	var ruins_mesh := EvoWorldMeshKit.get_ruins_mesh()
	var off_a := Vector3(rng.randf_range(-0.16, 0.14), 0.0, rng.randf_range(-0.12, 0.16))
	rigid_st.append_from(ruins_mesh, 0, _prop_xform(center + off_a, rng.randf() * TAU, rng.randf_range(1.02, 1.18)))
	if rng.randf() < 0.55:
		var off_b := -off_a + Vector3(rng.randf_range(-0.14, 0.14), 0.0, rng.randf_range(-0.14, 0.14))
		rigid_st.append_from(ruins_mesh, 0, _prop_xform(center + off_b, rng.randf() * TAU, rng.randf_range(0.80, 0.96)))

	if cell.ruin_turns > 0:
		for w_i in range(4):
			_smoke_wisps.append({
				"base": center + off_a + Vector3(rng.randf_range(-0.08, 0.08), 0.10, rng.randf_range(-0.08, 0.08)),
				"phase": float(w_i) / 4.0 + rng.randf() * 0.18,
				"drift": Vector2(rng.randf_range(-0.06, 0.06), rng.randf_range(-0.06, 0.06)),
				"height": rng.randf_range(0.68, 0.94),
				"radius": rng.randf_range(0.72, 1.02)
			})
	return true


func _populate_wild_biome(
	cell: EvoTypes.HexCell,
	center: Vector3,
	k_ratio: float,
	rng: RandomNumberGenerator,
	buckets: Dictionary,
	rock_colors: Array[Color],
	has_ruin_clearing: bool = false
) -> void:
	var placed: Array[Vector2] = []
	var clear_min_r := 0.56 if has_ruin_clearing else 0.06
	var count_mul := 0.45 if has_ruin_clearing else 1.0
	match cell.biome:
		"tropical_forest", "tropical_rainforest":
			var tree_count := clampi(int(round(lerpf(3.0, 12.0, k_ratio) * count_mul)), 2, 13)
			for i in range(tree_count):
				var pt := _sample_hex_point(rng, clear_min_r, 0.78, 0.22, placed)
				if pt == Vector2.INF:
					continue
				var variant := i % 3
				var sc := rng.randf_range(0.84, 1.24) * lerpf(0.82, 1.06, k_ratio)
				(buckets["broadleaf_%d" % variant] as Array).append(_prop_xform(center + Vector3(pt.x, -0.008, pt.y), rng.randf() * TAU, sc))

		"savanna":
			var acacia_count := clampi(int(round(lerpf(2.0, 6.0, k_ratio) * count_mul)), 1, 7)
			for _i in range(acacia_count):
				var pt := _sample_hex_point(rng, maxf(0.08, clear_min_r), 0.76, 0.28, placed)
				if pt == Vector2.INF:
					continue
				var sc := rng.randf_range(0.86, 1.18) * lerpf(0.84, 1.05, k_ratio)
				(buckets["acacia"] as Array).append(_prop_xform(center + Vector3(pt.x, -0.008, pt.y), rng.randf() * TAU, sc))
			_scatter_rocks(center, 2, Color(1.16, 0.98, 0.78), maxf(0.14, clear_min_r), 0.74, rng, placed, buckets["rock_cluster"], rock_colors)

		"tundra", "alpine_tundra":
			var pine_count := clampi(int(round(lerpf(2.0, 8.0, k_ratio) * count_mul)), 2, 9)
			for i in range(pine_count):
				var pt := _sample_hex_point(rng, maxf(0.08, clear_min_r), 0.76, 0.24, placed)
				if pt == Vector2.INF:
					continue
				var key := "pine_1" if (i % 3 != 0) else "pine_0"
				var sc := rng.randf_range(0.82, 1.16) * lerpf(0.84, 1.04, k_ratio)
				(buckets[key] as Array).append(_prop_xform(center + Vector3(pt.x, -0.008, pt.y), rng.randf() * TAU, sc))
			_scatter_rocks(center, 2, Color(0.92, 0.96, 1.02), maxf(0.16, clear_min_r), 0.74, rng, placed, buckets["rock_cluster"], rock_colors)

		"arid_steppe", "arid_desert":
			var cactus_count := clampi(int(round(lerpf(2.0, 5.0, k_ratio) * count_mul)), 1, 6)
			for _i in range(cactus_count):
				var pt := _sample_hex_point(rng, maxf(0.10, clear_min_r), 0.74, 0.26, placed)
				if pt == Vector2.INF:
					continue
				var sc := rng.randf_range(0.85, 1.22)
				(buckets["cactus"] as Array).append(_prop_xform(center + Vector3(pt.x, -0.008, pt.y), rng.randf() * TAU, sc))
			_scatter_rocks(center, 3, Color(1.24, 0.96, 0.72), maxf(0.10, clear_min_r), 0.74, rng, placed, buckets["rock_cluster"], rock_colors)

		"coastal_shallows", "coastal_marsh":
			var reed_count := clampi(int(round(lerpf(3.0, 7.0, k_ratio))), 2, 8)
			for _i in range(reed_count):
				var pt := _sample_hex_point(rng, 0.44, 0.78, 0.22, placed)
				if pt == Vector2.INF:
					continue
				var sc := rng.randf_range(0.92, 1.26)
				(buckets["coastal_reeds"] as Array).append(_prop_xform(center + Vector3(pt.x, -0.01, pt.y), rng.randf() * TAU, sc))
			_scatter_rocks(center, 1, Color(0.86, 0.95, 0.88), 0.30, 0.72, rng, placed, buckets["rock_cluster"], rock_colors)

		"high_mountain":
			# Keep center clear for EvoHexTerrain3D alpine peaks; place subtle ledge pines and rocks near rim.
			var pine_accents := 2 if k_ratio >= 0.35 else 1
			for _i in range(pine_accents):
				var pt := _sample_hex_point(rng, 0.58, 0.79, 0.24, placed)
				if pt == Vector2.INF:
					continue
				(buckets["pine_1"] as Array).append(_prop_xform(center + Vector3(pt.x, -0.018, pt.y), rng.randf() * TAU, rng.randf_range(0.68, 0.86)))
			_scatter_rocks(center, 2, Color(0.88, 0.90, 0.95), 0.58, 0.79, rng, placed, buckets["rock_cluster"], rock_colors)


func _scatter_rocks(
	center: Vector3,
	count: int,
	tint: Color,
	min_r: float,
	max_r: float,
	rng: RandomNumberGenerator,
	placed: Array[Vector2],
	rock_list: Array,
	rock_colors: Array[Color]
) -> void:
	for _i in range(count):
		var pt := _sample_hex_point(rng, min_r, max_r, 0.22, placed)
		if pt == Vector2.INF:
			continue
		var sc := rng.randf_range(0.78, 1.18)
		rock_list.append(_prop_xform(center + Vector3(pt.x, -0.012, pt.y), rng.randf() * TAU, sc))
		rock_colors.append(tint)


func _sample_hex_point(
	rng: RandomNumberGenerator,
	min_r: float,
	max_r: float,
	min_sep: float,
	placed: Array[Vector2]
) -> Vector2:
	var min_sep_sq := min_sep * min_sep
	for _attempt in range(14):
		var ang := rng.randf() * TAU
		var t := sqrt(rng.randf())
		var r := lerpf(min_r, max_r, t)
		var pt := Vector2(cos(ang) * r, sin(ang) * r)
		if not _inside_hex_flat(pt.x, pt.y, HEX_FLAT_RADIUS):
			continue
		var ok := true
		for prev: Vector2 in placed:
			if pt.distance_squared_to(prev) < min_sep_sq:
				ok = false
				break
		if ok:
			placed.append(pt)
			return pt
	return Vector2.INF


static func _inside_hex_flat(x: float, z: float, flat_radius: float) -> bool:
	var max_apothem := flat_radius * EvoWorldCoords.HALF_SQRT3
	for n: Vector2 in EvoWorldCoords.SLAB_NORMALS_XZ:
		if absf(x * n.x + z * n.y) > max_apothem:
			return false
	return true


static func _primary_tree_key_for_biome(biome: String, rng: RandomNumberGenerator) -> String:
	match biome:
		"tropical_forest", "tropical_rainforest":
			return "broadleaf_%d" % (rng.randi() % 3)
		"savanna":
			return "acacia"
		"tundra", "alpine_tundra":
			return "pine_1"
		"arid_steppe", "arid_desert":
			return "cactus"
		"coastal_shallows", "coastal_marsh":
			return "coastal_reeds"
		"high_mountain":
			return "pine_1"
	return ""


static func _is_connected_neighbor(state: EvoTypes.WorldState, cell: EvoTypes.HexCell, dir_idx: int) -> bool:
	var nid := EvoWorldCoords.neighbor_id(cell, dir_idx)
	if not state.cells.has(nid):
		return false
	var nb: EvoTypes.HexCell = state.cells[nid]
	return not nb.deme_ids.is_empty() or nb.land_use != "wild"


static func _prop_xform(pos: Vector3, yaw: float, sc: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc), pos)


static func _hex_seed(q: int, r: int) -> int:
	return absi((q * 73856093) ^ (r * 19349663) ^ 0x5f3759df)
