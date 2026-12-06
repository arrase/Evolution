class_name EvoWorldCoords
extends RefCounted

const HEX_RADIUS: float = 1.0
const SQRT3: float = 1.7320508075688772
const HALF_SQRT3: float = 0.8660254037844386
const WATER_Y: float = 0.0
const SEA_FLOOR_Y: float = -0.85

# Edge index e (corner e -> corner (e+1)%6) maps to HexMath.DIRECTIONS index (self-inverse).
const EDGE_TO_DIR: Array[int] = [0, 5, 4, 3, 2, 1]

# 3 opposite-face axis normals for pointy-top hex prism slab picking.
const SLAB_NORMALS_XZ: Array[Vector2] = [
	Vector2(1.0, 0.0),
	Vector2(0.5, HALF_SQRT3),
	Vector2(-0.5, HALF_SQRT3)
]

static var _unit_corners_xz: PackedVector2Array = PackedVector2Array()
static var _edge_normals_xz: PackedVector3Array = PackedVector3Array()


static func _ensure_tables() -> void:
	if not _unit_corners_xz.is_empty():
		return
	_unit_corners_xz.resize(6)
	_edge_normals_xz.resize(6)
	for i in range(6):
		var c_rad := deg_to_rad(60.0 * float(i) - 30.0)
		_unit_corners_xz[i] = Vector2(cos(c_rad), sin(c_rad))
		var e_rad := deg_to_rad(60.0 * float(i))
		_edge_normals_xz[i] = Vector3(cos(e_rad), 0.0, sin(e_rad))


static func hex_to_xz(q: int, r: int, hex_radius: float = HEX_RADIUS) -> Vector3:
	var x := hex_radius * SQRT3 * (float(q) + float(r) * 0.5)
	var z := hex_radius * 1.5 * float(r)
	return Vector3(x, 0.0, z)


static func xz_to_axial(x: float, z: float, hex_radius: float = HEX_RADIUS) -> Vector2i:
	var fq := (SQRT3 / 3.0 * x - (1.0 / 3.0) * z) / hex_radius
	var fr := ((2.0 / 3.0) * z) / hex_radius
	var fs := -fq - fr

	var rq := roundi(fq)
	var rr := roundi(fr)
	var rs := roundi(fs)

	var dq := absf(float(rq) - fq)
	var dr := absf(float(rr) - fr)
	var ds := absf(float(rs) - fs)

	if dq > dr and dq > ds:
		rq = -rr - rs
	elif dr > ds:
		rr = -rq - rs
	return Vector2i(rq, rr)


static func is_water_cell(cell: EvoTypes.HexCell, sea_level: float) -> bool:
	return cell.biome == "ocean" or cell.altitude < sea_level


static func cell_top_y(cell: EvoTypes.HexCell, sea_level: float) -> float:
	if is_water_cell(cell, sea_level):
		var depth_t := clampf((sea_level - cell.altitude) / maxf(0.12, sea_level), 0.0, 1.0)
		return lerpf(-0.34, -0.78, depth_t)

	var rel_alt := clampf((cell.altitude - sea_level) / maxf(0.15, 1.0 - sea_level), 0.0, 1.0)
	match cell.biome:
		"coastal_shallows":
			return lerpf(0.14, 0.28, clampf(rel_alt * 2.4, 0.0, 1.0))
		"tropical_forest":
			return lerpf(0.36, 0.70, rel_alt)
		"savanna":
			return lerpf(0.34, 0.74, rel_alt)
		"arid_steppe":
			return lerpf(0.55, 0.90, rel_alt)
		"tundra":
			return lerpf(0.58, 0.95, rel_alt)
		"high_mountain":
			var m_t := clampf((cell.altitude - 0.65) / 0.35, 0.0, 1.0)
			return lerpf(0.68, 0.88, m_t)
	return lerpf(0.34, 0.75, rel_alt)


static func cell_surface_y(cell: EvoTypes.HexCell, sea_level: float) -> float:
	return maxf(WATER_Y, cell_top_y(cell, sea_level))


static func cell_world_pos(cell: EvoTypes.HexCell, sea_level: float, y_offset: float = 0.0) -> Vector3:
	var xz := hex_to_xz(cell.q, cell.r)
	return Vector3(xz.x, cell_surface_y(cell, sea_level) + y_offset, xz.z)


static func hex_id_to_world(state: EvoTypes.WorldState, hex_id: String, y_offset: float = 0.0) -> Vector3:
	var cell: EvoTypes.HexCell = state.cells[hex_id]
	return cell_world_pos(cell, state.sea_level, y_offset)


static func hex_corners_xz(center: Vector3, radius: float = HEX_RADIUS) -> PackedVector3Array:
	_ensure_tables()
	var pts := PackedVector3Array()
	pts.resize(6)
	for i in range(6):
		var c := _unit_corners_xz[i]
		pts[i] = Vector3(center.x + c.x * radius, center.y, center.z + c.y * radius)
	return pts


static func hex_edge_midpoint(center: Vector3, edge_idx: int, radius: float = HEX_RADIUS) -> Vector3:
	_ensure_tables()
	var c0 := _unit_corners_xz[edge_idx % 6]
	var c1 := _unit_corners_xz[(edge_idx + 1) % 6]
	var mid := (c0 + c1) * 0.5
	return Vector3(center.x + mid.x * radius, center.y, center.z + mid.y * radius)


static func hex_edge_normal_xz(edge_idx: int) -> Vector3:
	_ensure_tables()
	return _edge_normals_xz[edge_idx % 6]


static func neighbor_id(cell: EvoTypes.HexCell, dir_idx: int) -> String:
	var d := HexMath.DIRECTIONS[dir_idx]
	return HexMath.make_id(cell.q + d.x, cell.r + d.y)


static func map_bounds_xz(state: EvoTypes.WorldState) -> Array[Vector3]:
	if state.cells.is_empty():
		var r := float(maxi(1, state.map_radius)) * HEX_RADIUS * 1.8
		return [Vector3(-r, 0.0, -r), Vector3(r, 0.0, r)]
	var min_x := INF
	var max_x := -INF
	var min_z := INF
	var max_z := -INF
	for cell: EvoTypes.HexCell in state.cells.values():
		var p := hex_to_xz(cell.q, cell.r)
		min_x = minf(min_x, p.x - HEX_RADIUS)
		max_x = maxf(max_x, p.x + HEX_RADIUS)
		min_z = minf(min_z, p.z - HEX_RADIUS)
		max_z = maxf(max_z, p.z + HEX_RADIUS)
	return [Vector3(min_x, 0.0, min_z), Vector3(max_x, 0.0, max_z)]


static func _right_perp_xz(p0: Vector3, p1: Vector3) -> Vector3:
	var dx := p1.x - p0.x
	var dz := p1.z - p0.z
	var len_sq := dx * dx + dz * dz
	if len_sq < 1e-6:
		return Vector3.RIGHT
	var inv_len := 1.0 / sqrt(len_sq)
	return Vector3(-dz * inv_len, 0.0, dx * inv_len)


# Order-invariant perpendicular axis so antisymmetric lane_offset(A, B) == -lane_offset(B, A)
# separates opposing traffic onto opposite sides of the centerline in 3D world space.
static func _canonical_perp_xz(p0: Vector3, p1: Vector3) -> Vector3:
	if p1.x < p0.x - 1e-5 or (absf(p1.x - p0.x) <= 1e-5 and p1.z < p0.z):
		return _right_perp_xz(p1, p0)
	return _right_perp_xz(p0, p1)


static func lane_offset(from_id: String, to_id: String, lane_index: int = 0, lane_spacing: float = 0.16) -> float:
	var dir_sign := 1.0 if from_id < to_id else -1.0
	if lane_index == 0:
		return dir_sign * lane_spacing * 0.5
	var side := 1.0 if (lane_index % 2 == 1) else -1.0
	var tier := 0.5 + float(lane_index) * 0.5
	return dir_sign * side * tier * lane_spacing


static func sample_arc(
	p0: Vector3,
	p1: Vector3,
	apex_height: float,
	t: float,
	lateral_offset: float = 0.0
) -> Vector3:
	var u := 1.0 - t
	var perp := _canonical_perp_xz(p0, p1)
	var mid_y := maxf(p0.y, p1.y) + apex_height
	var ctrl := Vector3((p0.x + p1.x) * 0.5, mid_y, (p0.z + p1.z) * 0.5) + perp * (lateral_offset * 2.0)
	return (u * u) * p0 + (2.0 * u * t) * ctrl + (t * t) * p1


static func sample_cubic_arc(
	p0: Vector3,
	p1: Vector3,
	apex_height: float,
	t: float,
	lateral_offset: float = 0.0
) -> Vector3:
	var u := 1.0 - t
	var perp := _canonical_perp_xz(p0, p1)
	var peak_y := maxf(p0.y, p1.y) + apex_height
	var c0 := p0.lerp(p1, 0.25)
	c0.y = lerpf(p0.y, peak_y, 0.92)
	c0 += perp * (lateral_offset * 1.25)
	var c1 := p0.lerp(p1, 0.75)
	c1.y = lerpf(p1.y, peak_y, 0.92)
	c1 += perp * (lateral_offset * 1.25)
	return (u * u * u) * p0 + (3.0 * u * u * t) * c0 + (3.0 * u * t * t) * c1 + (t * t * t) * p1


static func sample_ground_path(
	p0: Vector3,
	p1: Vector3,
	t: float,
	state: EvoTypes.WorldState,
	lateral_offset: float = 0.0,
	y_clearance: float = 0.04,
	bridge_lift: float = 0.18
) -> Vector3:
	var perp := _canonical_perp_xz(p0, p1)
	var bell := sin(clampf(t, 0.0, 1.0) * PI)
	var pos := p0.lerp(p1, t) + perp * (lateral_offset * bell)
	var axial := xz_to_axial(pos.x, pos.z)
	var hid := HexMath.make_id(axial.x, axial.y)
	var base_y := lerpf(p0.y, p1.y, t)
	if state.cells.has(hid):
		var cell: EvoTypes.HexCell = state.cells[hid]
		if is_water_cell(cell, state.sea_level):
			base_y = WATER_Y + bridge_lift * bell
		else:
			var surf_y := cell_top_y(cell, state.sea_level)
			base_y = maxf(surf_y, lerpf(p0.y, p1.y, t))
	pos.y = base_y + y_clearance
	return pos


static func pick_hex_from_ray(
	ray_origin: Vector3,
	ray_dir: Vector3,
	state: EvoTypes.WorldState
) -> String:
	var d_len := ray_dir.length()
	if d_len < 1e-6:
		return ""
	var rd := ray_dir / d_len
	var apothem := HEX_RADIUS * HALF_SQRT3
	var best_t := INF
	var best_id := ""

	for cell: EvoTypes.HexCell in state.cells.values():
		var center := hex_to_xz(cell.q, cell.r)
		var top_y := cell_surface_y(cell, state.sea_level)
		if cell.biome == "high_mountain" and not is_water_cell(cell, state.sea_level):
			top_y += 0.24

		var t_min := 0.0
		var t_max := best_t
		var ox := ray_origin.x - center.x
		var oz := ray_origin.z - center.z

		# Y slab [SEA_FLOOR_Y, top_y]
		if absf(rd.y) < 1e-6:
			if ray_origin.y < SEA_FLOOR_Y or ray_origin.y > top_y:
				continue
		else:
			var inv_y := 1.0 / rd.y
			var ty0 := (SEA_FLOOR_Y - ray_origin.y) * inv_y
			var ty1 := (top_y - ray_origin.y) * inv_y
			if ty0 > ty1:
				var tmp := ty0
				ty0 = ty1
				ty1 = tmp
			t_min = maxf(t_min, ty0)
			t_max = minf(t_max, ty1)
			if t_min > t_max:
				continue

		# 3 opposite-face vertical hex slabs
		var hit := true
		for n: Vector2 in SLAB_NORMALS_XZ:
			var o_proj := ox * n.x + oz * n.y
			var d_proj := rd.x * n.x + rd.z * n.y
			if absf(d_proj) < 1e-6:
				if absf(o_proj) > apothem:
					hit = false
					break
			else:
				var inv_d := 1.0 / d_proj
				var ts0 := (-apothem - o_proj) * inv_d
				var ts1 := (apothem - o_proj) * inv_d
				if ts0 > ts1:
					var tmp_s := ts0
					ts0 = ts1
					ts1 = tmp_s
				t_min = maxf(t_min, ts0)
				t_max = minf(t_max, ts1)
				if t_min > t_max:
					hit = false
					break

		if hit and t_min > 0.0 and t_min < best_t:
			best_t = t_min
			best_id = cell.id

	return best_id


# ============================================================================
# SHARED WORLD HELPERS (Canonical SSOT for hash, transforms, deme/hex lookup)
# ============================================================================

static func hex_hash(q: int, r: int, salt: int = 0) -> int:
	return absi((q * 73856093) ^ (r * 19349663) ^ (salt * 83492791))


static func hash_float(seed_val: int, salt: int) -> float:
	var h := absi((seed_val * 2654435761) ^ (salt * 1597334677)) % 10000
	return float(h) / 10000.0


static func yaw_scale_xform(pos: Vector3, yaw: float, sc: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc), pos)


static func resolve_deme_color(
	state: EvoTypes.WorldState,
	deme: EvoTypes.Deme,
	fallback: Color = Color("#E07A5F")
) -> Color:
	if deme.color != "":
		return Color.from_string(deme.color, fallback)
	if state.strategies_catalog.has(deme.strategy_id):
		var strat: EvoTypes.StrategyDef = state.strategies_catalog[deme.strategy_id]
		return Color.from_string(strat.color, fallback)
	return fallback


static func resolve_deme_color_by_id(
	state: EvoTypes.WorldState,
	deme_id: String,
	fallback: Color = Color("#d4a959")
) -> Color:
	if deme_id != "" and state.demes.has(deme_id):
		return resolve_deme_color(state, state.demes[deme_id], fallback)
	return fallback


static func resolve_urban_hexes(state: EvoTypes.WorldState, deme: EvoTypes.Deme) -> Array[String]:
	var source: Array[String] = deme.urban_hex_ids if not deme.urban_hex_ids.is_empty() else [deme.hex_id]
	var out: Array[String] = []
	for hid: String in source:
		if state.cells.has(hid) and not is_water_cell(state.cells[hid], state.sea_level) and not out.has(hid):
			out.append(hid)
	return out


static func collect_urban_hex_map(state: EvoTypes.WorldState) -> Dictionary:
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


static func resolve_cell_owner(state: EvoTypes.WorldState, cell: EvoTypes.HexCell) -> Dictionary:
	if not cell.deme_ids.is_empty() and state.demes.has(cell.deme_ids[0]):
		return {"deme": state.demes[cell.deme_ids[0]], "is_urban": true}
	if cell.owner_deme_id != "" and (cell.land_use == "crops" or cell.land_use == "pasture") and state.demes.has(cell.owner_deme_id):
		return {"deme": state.demes[cell.owner_deme_id], "is_urban": false}
	return {"deme": null, "is_urban": false}


static func find_living_deme_on_hex(state: EvoTypes.WorldState, hex_id: String) -> String:
	if state == null or not state.cells.has(hex_id):
		return ""
	var cell: EvoTypes.HexCell = state.cells[hex_id]
	for did in cell.deme_ids:
		if state.demes.has(did) and (state.demes[did] as EvoTypes.Deme).population > 0:
			return did
	for d: EvoTypes.Deme in state.demes.values():
		if d.population > 0 and (d.hex_id == hex_id or d.urban_hex_ids.has(hex_id)):
			return d.id
	return ""
