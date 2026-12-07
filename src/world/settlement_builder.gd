class_name EvoSettlementBuilder
extends RefCounted

# Pure static geometry & layout builders for Tiers I-IV settlements, curtain walls, gates, and siege props.

const WALL_RADIUS: float = 0.82
const PLAZA_TOP_Y: float = 0.036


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


static func get_style_landmark_mesh(style: String) -> ArrayMesh:
	match style:
		"war":
			return EvoSettlementMeshes.get_citadel_keep_mesh()
		"trade":
			return EvoSettlementMeshes.get_market_pavilion_mesh()
		"cooperation":
			return EvoSettlementMeshes.get_sanctuary_arch_mesh()
		"expansion":
			return EvoSettlementMeshes.get_longhouse_mesh()
		"innovation":
			return EvoSettlementMeshes.get_observatory_dome_mesh()
	return EvoSettlementMeshes.get_sanctuary_arch_mesh()


static func get_tier4_secondary_mesh(style: String) -> ArrayMesh:
	if style in ["war", "innovation", "expansion"]:
		return EvoNatureMeshes.get_watchtower_mesh()
	return EvoSettlementMeshes.get_granary_mesh()


static func register_hearth(
	flame_pos: Vector3,
	is_starving: bool,
	is_selected: bool,
	tier: int,
	rng: RandomNumberGenerator,
	embers: Array[Dictionary],
	light_candidates: Array[Dictionary]
) -> void:
	if is_starving:
		embers.append({
			"pos": flame_pos,
			"scale": 0.46,
			"color": Color(0.38, 0.42, 0.48, 1.0),
			"phase": rng.randf() * TAU,
			"flicker": 0.0
		})
		return
	embers.append({
		"pos": flame_pos,
		"scale": 0.48,
		"color": Color(1.55, 0.86, 0.24, 1.0),
		"phase": rng.randf() * TAU,
		"flicker": 0.24
	})
	light_candidates.append({
		"pos": flame_pos + Vector3(0.0, 0.16, 0.0),
		"priority": (11 if is_selected else (6 if tier == 1 else 4)),
		"energy": 0.22 if tier == 1 else 0.18,
		"phase": rng.randf() * TAU
	})


static func build_urban_hex_architecture(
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
	banners: Array[Dictionary],
	embers: Array[Dictionary],
	light_candidates: Array[Dictionary]
) -> bool:
	var plaza_y := center.y
	if tier >= 2:
		var plaza_scale := 0.86 if tier == 2 else (1.02 if tier == 3 else 1.14)
		plaza_xforms.append(Transform3D(Basis.from_scale(Vector3(plaza_scale, 1.0, plaza_scale)), center))
		var stone_tint := Color.WHITE.lerp(faction_col, 0.22)
		if is_merged:
			stone_tint = stone_tint.lerp(EvoVisualPalette.get_interaction_color("milestone"), 0.14)
		plaza_colors.append(stone_tint)
		plaza_y = center.y + PLAZA_TOP_Y

	var base := Vector3(center.x, plaza_y, center.z)
	var tent_mesh := EvoSettlementMeshes.get_tent_mesh()
	var cottage_mesh := EvoSettlementMeshes.get_cottage_mesh()
	var granary_mesh := EvoSettlementMeshes.get_granary_mesh()
	var campfire_mesh := EvoSettlementMeshes.get_campfire_mesh()
	var landmark_mesh := get_style_landmark_mesh(style)

	match tier:
		1:
			static_st.append_from(campfire_mesh, 0, EvoWorldCoords.yaw_scale_xform(base, rng.randf() * TAU, 1.15))
			register_hearth(base + Vector3(0.0, 0.085, 0.0), is_starving, is_selected, 1, rng, embers, light_candidates)
			var tent_count := 4
			var start_ang := rng.randf_range(0.15, 0.65)
			for i in range(tent_count):
				var ang := start_ang + TAU * float(i) / float(tent_count)
				var rad := rng.randf_range(0.32, 0.37)
				var t_pos := base + Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
				var face_center := atan2(-cos(ang), -sin(ang))
				static_st.append_from(tent_mesh, 0, EvoWorldCoords.yaw_scale_xform(t_pos, face_center, rng.randf_range(0.96, 1.08)))

		2:
			static_st.append_from(campfire_mesh, 0, EvoWorldCoords.yaw_scale_xform(base + Vector3(0.0, 0.0, 0.05), rng.randf() * TAU, 1.05))
			register_hearth(base + Vector3(0.0, 0.08, 0.05), is_starving, is_selected, 2, rng, embers, light_candidates)
			var slots: Array[Vector3] = [
				Vector3(-0.34, 0.0, -0.14),
				Vector3(0.34, 0.0, -0.12),
				Vector3(-0.26, 0.0, 0.28)
			]
			for s_off: Vector3 in slots:
				var yaw := atan2(-s_off.x, -s_off.z) + rng.randf_range(-0.18, 0.18)
				static_st.append_from(cottage_mesh, 0, EvoWorldCoords.yaw_scale_xform(base + s_off, yaw, rng.randf_range(0.95, 1.06)))
			static_st.append_from(granary_mesh, 0, EvoWorldCoords.yaw_scale_xform(base + Vector3(0.28, 0.0, 0.24), rng.randf_range(-0.4, 0.4), 0.98))

		3:
			var lm_scale := 1.18 if (style == "trade" or style == "expansion") else 1.08
			var lm_yaw := 0.36 if style == "trade" else rng.randf_range(-0.16, 0.16)
			static_st.append_from(landmark_mesh, 0, EvoWorldCoords.yaw_scale_xform(base + Vector3(0.0, 0.0, -0.05), lm_yaw, lm_scale))
			var c_slots: Array[Vector3] = [
				Vector3(-0.40, 0.0, -0.08),
				Vector3(0.40, 0.0, -0.06),
				Vector3(-0.30, 0.0, 0.34)
			]
			for s_off: Vector3 in c_slots:
				var yaw := atan2(-s_off.x, -s_off.z) + rng.randf_range(-0.14, 0.14)
				static_st.append_from(cottage_mesh, 0, EvoWorldCoords.yaw_scale_xform(base + s_off, yaw, rng.randf_range(0.94, 1.04)))
			static_st.append_from(granary_mesh, 0, EvoWorldCoords.yaw_scale_xform(base + Vector3(0.32, 0.0, 0.30), rng.randf_range(-0.3, 0.3), 1.02))
			_append_style_flanker(style, base + Vector3(0.0, 0.0, 0.40), static_st, is_starving, rng, embers)
			if not is_starving and is_capital:
				light_candidates.append({
					"pos": base + Vector3(0.0, 0.36, 0.06),
					"priority": (10 if is_selected else 2),
					"energy": 0.38,
					"phase": rng.randf() * TAU
				})

		_:
			var grand_scale := 1.32 if (style == "trade" or style == "expansion") else 1.24
			static_st.append_from(landmark_mesh, 0, EvoWorldCoords.yaw_scale_xform(base + Vector3(0.0, 0.0, -0.04), rng.randf_range(-0.10, 0.10), grand_scale))
			var ring_buildings: Array[Dictionary] = [
				{"mesh": cottage_mesh, "off": Vector3(0.47, 0.0, 0.0), "sc": 0.98},
				{"mesh": granary_mesh, "off": Vector3(0.24, 0.0, 0.41), "sc": 0.98},
				{"mesh": get_tier4_secondary_mesh(style), "off": Vector3(-0.24, 0.0, 0.41), "sc": 0.90},
				{"mesh": cottage_mesh, "off": Vector3(-0.47, 0.0, 0.0), "sc": 0.98},
				{"mesh": cottage_mesh, "off": Vector3(-0.24, 0.0, -0.41), "sc": 0.96},
				{"mesh": cottage_mesh, "off": Vector3(0.24, 0.0, -0.41), "sc": 0.96}
			]
			for item: Dictionary in ring_buildings:
				var off: Vector3 = item["off"]
				var yaw := atan2(-off.x, -off.z) + rng.randf_range(-0.12, 0.12)
				static_st.append_from(item["mesh"] as ArrayMesh, 0, EvoWorldCoords.yaw_scale_xform(base + off, yaw, float(item["sc"])))

			var lantern_mesh := EvoInteractionMeshes.get_road_lantern_mesh()
			var lantern_slots: Array[Vector3] = [
				Vector3(-0.22, 0.0, 0.22),
				Vector3(0.22, 0.0, 0.22),
				Vector3(0.0, 0.0, 0.44)
			]
			for l_off: Vector3 in lantern_slots:
				var l_yaw := atan2(-l_off.x, -l_off.z)
				var l_xform := EvoWorldCoords.yaw_scale_xform(base + l_off, l_yaw, 1.0)
				static_st.append_from(lantern_mesh, 0, l_xform)
				embers.append({
					"pos": l_xform * Vector3(0.052, 0.168, 0.0),
					"scale": 0.36,
					"color": Color(0.55, 0.58, 0.65, 1.0) if is_starving else Color(1.75, 1.30, 0.45, 1.0),
					"phase": rng.randf() * TAU,
					"flicker": 0.0 if is_starving else 0.14
				})

			if not is_starving:
				light_candidates.append({
					"pos": base + Vector3(0.0, 0.42, 0.05),
					"priority": (12 if is_selected else 5),
					"energy": 0.48,
					"phase": rng.randf() * TAU
				})

	var pole_scale := 1.0 if tier <= 2 else (1.14 if tier == 3 else 1.26)
	var pole_off := Vector3(0.0, 0.0, -0.22) if tier == 1 else (Vector3(0.0, 0.0, -0.34) if tier == 2 else Vector3(0.0, 0.0, -0.44))
	var pole_pos := base + pole_off
	static_st.append_from(EvoSettlementMeshes.get_flagpole_mesh(), 0, EvoWorldCoords.yaw_scale_xform(pole_pos, 0.0, pole_scale))

	var mount_pos := pole_pos + Vector3(0.0, 0.465 * pole_scale, 0.0)
	var p_lin := faction_col.srgb_to_linear()
	var s_lin := secondary_col.srgb_to_linear()
	banners.append({
		"xform": Transform3D(Basis(Vector3.UP, -0.32).scaled(Vector3.ONE * pole_scale), mount_pos),
		"primary_lin": Color(p_lin.r, p_lin.g, p_lin.b, 1.0),
		"custom": Color(s_lin.r, s_lin.g, s_lin.b, 1.0 if is_merged else 0.0)
	})
	return true


static func _append_style_flanker(
	style: String,
	pos: Vector3,
	static_st: SurfaceTool,
	is_starving: bool,
	rng: RandomNumberGenerator,
	embers: Array[Dictionary]
) -> void:
	match style:
		"war":
			static_st.append_from(EvoNatureMeshes.get_watchtower_mesh(), 0, EvoWorldCoords.yaw_scale_xform(pos, 0.0, 0.86))
		"trade":
			static_st.append_from(EvoInteractionMeshes.get_caravan_cart_mesh(), 0, EvoWorldCoords.yaw_scale_xform(pos, 0.45, 1.05))
		"expansion":
			static_st.append_from(EvoSettlementMeshes.get_tent_mesh(), 0, EvoWorldCoords.yaw_scale_xform(pos, 0.25, 0.90))
		"cooperation", "innovation":
			var l_xform := EvoWorldCoords.yaw_scale_xform(pos, 0.0, 1.0)
			static_st.append_from(EvoInteractionMeshes.get_road_lantern_mesh(), 0, l_xform)
			embers.append({
				"pos": l_xform * Vector3(0.052, 0.168, 0.0),
				"scale": 0.34,
				"color": Color(0.55, 0.58, 0.65, 1.0) if is_starving else Color(1.65, 1.22, 0.42, 1.0),
				"phase": rng.randf() * TAU,
				"flicker": 0.0 if is_starving else 0.12
			})


static func build_deme_walls(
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

	var corner_data := _compute_merged_wall_vertices(state, urban_hexes)
	var vert_pos: Dictionary = corner_data["vert_pos"]
	var hex_corner_keys: Dictionary = corner_data["hex_corner_keys"]

	var seg_mesh := EvoSettlementMeshes.get_wall_segment_mesh(wall_tier)
	var gate_mesh := EvoSettlementMeshes.get_wall_gate_mesh(wall_tier)
	var tower_mesh := EvoSettlementMeshes.get_wall_tower_mesh(wall_tier)
	var exterior_verts: Dictionary = {}
	var emitted := false
	var capital_id := deme.hex_id if urban_set.has(deme.hex_id) else urban_hexes[0]

	for hid: String in urban_hexes:
		var cell: EvoTypes.HexCell = state.cells[hid]
		var keys: Array = hex_corner_keys[hid]
		var edge_info := _collect_exterior_and_gate_edges(state, cell, urban_set, hid == capital_id)
		var exterior_edges: Array[int] = edge_info["exterior"]
		var gate_edges: Dictionary = edge_info["gates"]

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

	var tower_basis := Basis.IDENTITY if wall_tier >= 2 else Basis.from_scale(Vector3(0.72, 0.88, 0.72))
	var tower_y_off := -0.024 if wall_tier >= 2 else -0.02
	for vp: Vector3 in exterior_verts.values():
		static_st.append_from(tower_mesh, 0, Transform3D(tower_basis, Vector3(vp.x, vp.y + tower_y_off, vp.z)))

	return emitted


static func _compute_merged_wall_vertices(state: EvoTypes.WorldState, urban_hexes: Array[String]) -> Dictionary:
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

	return {"vert_pos": vert_pos, "hex_corner_keys": hex_corner_keys}


static func _collect_exterior_and_gate_edges(
	state: EvoTypes.WorldState,
	cell: EvoTypes.HexCell,
	urban_set: Dictionary,
	is_capital: bool
) -> Dictionary:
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

	if gate_edges.is_empty() and not exterior_edges.is_empty() and is_capital:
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

	return {"exterior": exterior_edges, "gates": gate_edges}


static func append_siege_catapults(
	state: EvoTypes.WorldState,
	deme: EvoTypes.Deme,
	cell: EvoTypes.HexCell,
	center: Vector3,
	static_st: SurfaceTool
) -> void:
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

	var catapult_mesh := EvoInteractionMeshes.get_catapult_mesh()
	for offset_e: int in [0, 1]:
		var e_idx := (best_edge + offset_e) % 6
		var nb_id := EvoWorldCoords.neighbor_id(cell, EvoWorldCoords.EDGE_TO_DIR[e_idx])
		var has_land_nb := state.cells.has(nb_id) and not EvoWorldCoords.is_water_cell(state.cells[nb_id], state.sea_level)
		# Keep catapults grounded on shore instead of floating over coastal ocean water
		var mid := EvoWorldCoords.hex_edge_midpoint(center, e_idx, 0.94 if has_land_nb else 0.76)
		if has_land_nb:
			mid.y = EvoWorldCoords.cell_surface_y(state.cells[nb_id], state.sea_level)
		var to_center := Vector3(center.x - mid.x, 0.0, center.z - mid.z).normalized()
		var cat_basis := Basis.looking_at(to_center, Vector3.UP).scaled(Vector3.ONE * 1.18)
		static_st.append_from(catapult_mesh, 0, Transform3D(cat_basis, mid))
