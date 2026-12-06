class_name EvoRouteGeometry
extends RefCounted

# Pure static ground-route sampling, automatic arched water bridges, road strips, and flat-beveled ribbons.


static func safe_looking_at(forward: Vector3) -> Basis:
	var dir := forward.normalized() if forward.length_squared() >= 1e-6 else Vector3.FORWARD
	var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
	return Basis.looking_at(dir, up)


static func closest_urban_pair(state: EvoTypes.WorldState, a: EvoTypes.Deme, b: EvoTypes.Deme) -> Array[String]:
	var best_a := a.hex_id
	var best_b := b.hex_id
	var best_d := 999999
	for ha in a.urban_hex_ids:
		if not state.cells.has(ha):
			continue
		var ca: EvoTypes.HexCell = state.cells[ha]
		for hb in b.urban_hex_ids:
			if not state.cells.has(hb):
				continue
			var cb: EvoTypes.HexCell = state.cells[hb]
			var dist := HexMath.hex_distance(ca.q, ca.r, cb.q, cb.r)
			if dist < best_d:
				best_d = dist
				best_a = ha
				best_b = hb
	return [best_a, best_b]


static func closest_urban_to_hex(state: EvoTypes.WorldState, deme: EvoTypes.Deme, target_hex: String) -> String:
	if not state.cells.has(target_hex):
		return deme.hex_id
	var tc: EvoTypes.HexCell = state.cells[target_hex]
	var best := deme.hex_id
	var best_d := 999999
	for ha in deme.urban_hex_ids:
		if not state.cells.has(ha):
			continue
		var ca: EvoTypes.HexCell = state.cells[ha]
		var dist := HexMath.hex_distance(ca.q, ca.r, tc.q, tc.r)
		if dist < best_d:
			best_d = dist
			best = ha
	return best


static func sample_route_with_bridges(
	state: EvoTypes.WorldState,
	from_hex: String,
	to_hex: String,
	lateral_offset: float,
	trim_start: float = 0.34,
	trim_end: float = 0.34
) -> Dictionary:
	var p0 := EvoWorldCoords.hex_id_to_world(state, from_hex, 0.0)
	var p1 := EvoWorldCoords.hex_id_to_world(state, to_hex, 0.0)
	var xz_diff := Vector3(p1.x - p0.x, 0.0, p1.z - p0.z)
	var xz_dist := xz_diff.length()
	if xz_dist < 0.05:
		return {"points": PackedVector3Array([p0, p1]), "water": [false, false] as Array[bool], "bridges": [] as Array[Transform3D]}

	var xz_dir := xz_diff / xz_dist
	var eff_start := minf(trim_start, xz_dist * 0.28)
	var eff_end := minf(trim_end, xz_dist * 0.28)
	var s0 := Vector3(p0.x + xz_dir.x * eff_start, p0.y, p0.z + xz_dir.z * eff_start)
	var s1 := Vector3(p1.x - xz_dir.x * eff_end, p1.y, p1.z - xz_dir.z * eff_end)
	var span_dist := Vector2(s1.x - s0.x, s1.z - s0.z).length()
	var steps := clampi(int(ceil(span_dist * 5.5)), 14, 52)

	var pts := PackedVector3Array()
	pts.resize(steps + 1)
	var water: Array[bool] = []
	water.resize(steps + 1)

	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var pt := EvoWorldCoords.sample_ground_path(s0, s1, t, state, lateral_offset, 0.025, 0.22)
		var axial := EvoWorldCoords.xz_to_axial(pt.x, pt.z)
		var hid := HexMath.make_id(axial.x, axial.y)
		pts[i] = pt
		water[i] = state.cells.has(hid) and EvoWorldCoords.is_water_cell(state.cells[hid], state.sea_level)

	var bridges: Array[Transform3D] = []
	var idx := 0
	while idx <= steps:
		if not water[idx]:
			idx += 1
			continue
		var w_start := idx
		while idx <= steps and water[idx]:
			idx += 1
		var w_end := idx - 1
		var a_idx := maxi(0, w_start - 1)
		var b_idx := mini(steps, w_end + 1)
		var shore_a := pts[a_idx]
		var shore_b := pts[b_idx]
		var w_span := Vector2(shore_b.x - shore_a.x, shore_b.z - shore_a.z).length()
		if w_span < 0.12:
			continue

		var base_ya := clampf(shore_a.y - 0.04, EvoWorldCoords.WATER_Y + 0.15, EvoWorldCoords.WATER_Y + 0.32)
		var base_yb := clampf(shore_b.y - 0.04, EvoWorldCoords.WATER_Y + 0.15, EvoWorldCoords.WATER_Y + 0.32)
		var seg_count := maxi(1, int(ceil(w_span / 0.90)))
		var w_fwd := Vector3(shore_b.x - shore_a.x, 0.0, shore_b.z - shore_a.z).normalized()
		var base_rot := safe_looking_at(w_fwd)

		for s_i in range(seg_count):
			var u0 := float(s_i) / float(seg_count)
			var u1 := float(s_i + 1) / float(seg_count)
			var um := (u0 + u1) * 0.5
			var pa := shore_a.lerp(shore_b, u0)
			var pb := shore_a.lerp(shore_b, u1)
			var seg_mid := (pa + pb) * 0.5
			seg_mid.y = lerpf(base_ya, base_yb, um) + sin(um * PI) * 0.06
			var seg_len := maxf(0.24, Vector2(pb.x - pa.x, pb.z - pa.z).length() * 1.04)
			var y_scale := maxf(1.15, (seg_mid.y + 0.12) / 0.35)
			bridges.append(Transform3D(base_rot.scaled_local(Vector3(1.16, y_scale, seg_len)), seg_mid))

		for k in range(a_idx, b_idx + 1):
			var lu := float(k - a_idx) / float(maxi(1, b_idx - a_idx))
			var bridge_xz := shore_a.lerp(shore_b, lu)
			var local_arch := sin(fposmod(lu * float(seg_count), 1.0) * PI) * 0.10
			var deck_base := lerpf(base_ya, base_yb, lu) + sin(lu * PI) * 0.06
			var deck_scale := maxf(1.15, (deck_base + 0.12) / 0.35)
			pts[k] = Vector3(bridge_xz.x, deck_base + (local_arch + 0.03) * deck_scale, bridge_xz.z)

	return {"points": pts, "water": water, "bridges": bridges}


# Allocation-free polyline sampling (returns Transform3D with origin=pos and basis.z=tangent direction)
static func sample_polyline_pos(pts: PackedVector3Array, t: float) -> Vector3:
	var n := pts.size()
	if n == 0:
		return Vector3.ZERO
	if n == 1:
		return pts[0]
	var fidx := clampf(t, 0.0, 1.0) * float(n - 1)
	var i0 := mini(n - 2, int(floor(fidx)))
	return pts[i0].lerp(pts[i0 + 1], fidx - float(i0))


static func sample_polyline_dir(pts: PackedVector3Array, t: float) -> Vector3:
	var n := pts.size()
	if n < 2:
		return Vector3.FORWARD
	var fidx := clampf(t, 0.0, 1.0) * float(n - 1)
	var i0 := mini(n - 2, int(floor(fidx)))
	var diff := pts[i0 + 1] - pts[i0]
	return diff.normalized() if diff.length_squared() > 1e-6 else Vector3.FORWARD


static func pick_land_sample(route: Dictionary, target_t: float) -> Dictionary:
	var pts: PackedVector3Array = route["points"]
	var water: Array[bool] = route["water"]
	var n := pts.size()
	if n < 2:
		return {"valid": false, "pos": Vector3.ZERO, "dir": Vector3.FORWARD}
	var best_idx := clampi(int(round(target_t * float(n - 1))), 0, n - 1)
	if water[best_idx]:
		var found := -1
		for d in range(1, n):
			if best_idx - d >= 0 and not water[best_idx - d]:
				found = best_idx - d
				break
			if best_idx + d < n and not water[best_idx + d]:
				found = best_idx + d
				break
		if found < 0:
			return {"valid": false, "pos": Vector3.ZERO, "dir": Vector3.FORWARD}
		best_idx = found
	var u := float(best_idx) / float(maxi(1, n - 1))
	return {"valid": true, "pos": sample_polyline_pos(pts, u), "dir": sample_polyline_dir(pts, u)}


static func append_road_strip(
	st: SurfaceTool,
	pts: PackedVector3Array,
	water: Array[bool],
	width: float,
	center_col: Color,
	curb_col: Color,
	broken_dashed: bool = false
) -> void:
	var n := pts.size()
	if n < 2:
		return
	var half_in := width * 0.34
	var half_out := width * 0.56
	for i in range(n - 1):
		if water[i] or water[i + 1]:
			continue
		if broken_dashed and (i % 3 == 2):
			continue
		var a := pts[i]
		var b := pts[i + 1]
		var seg := Vector3(b.x - a.x, 0.0, b.z - a.z)
		if seg.length_squared() < 1e-6:
			continue
		var right := Vector3(-seg.z, 0.0, seg.x).normalized()
		var al_out := a - right * half_out + Vector3(0.0, 0.004, 0.0)
		var al_in := a - right * half_in + Vector3(0.0, 0.022, 0.0)
		var ar_in := a + right * half_in + Vector3(0.0, 0.022, 0.0)
		var ar_out := a + right * half_out + Vector3(0.0, 0.004, 0.0)

		var bl_out := b - right * half_out + Vector3(0.0, 0.004, 0.0)
		var bl_in := b - right * half_in + Vector3(0.0, 0.022, 0.0)
		var br_in := b + right * half_in + Vector3(0.0, 0.022, 0.0)
		var br_out := b + right * half_out + Vector3(0.0, 0.004, 0.0)

		EvoMeshPrimitives.tri(st, al_out, bl_out, bl_in, curb_col, curb_col, center_col)
		EvoMeshPrimitives.tri(st, al_out, bl_in, al_in, curb_col, center_col, center_col)
		EvoMeshPrimitives.tri(st, al_in, bl_in, br_in, center_col, center_col, center_col)
		EvoMeshPrimitives.tri(st, al_in, br_in, ar_in, center_col, center_col, center_col)
		EvoMeshPrimitives.tri(st, ar_in, br_in, br_out, center_col, center_col, curb_col)
		EvoMeshPrimitives.tri(st, ar_in, br_out, ar_out, center_col, curb_col, curb_col)


static func build_low_ribbon_path(ground_pts: PackedVector3Array, apex: float) -> PackedVector3Array:
	var segs := 28
	var pts := PackedVector3Array()
	pts.resize(segs + 1)
	var floor_y := PackedFloat32Array()
	floor_y.resize(segs + 1)

	for i in range(segs + 1):
		var t := float(i) / float(segs)
		var gp := sample_polyline_pos(ground_pts, t)
		var lift := lerpf(0.14, apex, sin(t * PI))
		floor_y[i] = gp.y + 0.12
		pts[i] = Vector3(gp.x, gp.y + lift, gp.z)

	for _pass in range(2):
		var next_y := PackedFloat32Array()
		next_y.resize(segs + 1)
		next_y[0] = pts[0].y
		next_y[segs] = pts[segs].y
		for i in range(1, segs):
			var avg := pts[i - 1].y * 0.25 + pts[i].y * 0.50 + pts[i + 1].y * 0.25
			next_y[i] = maxf(floor_y[i], avg)
		for i in range(1, segs):
			pts[i].y = next_y[i]

	return pts


static func slice_polyline(pts: PackedVector3Array, t_start: float, t_end: float) -> PackedVector3Array:
	var segs := 24
	var sliced := PackedVector3Array()
	sliced.resize(segs + 1)
	for i in range(segs + 1):
		var u := float(i) / float(segs)
		sliced[i] = sample_polyline_pos(pts, lerpf(t_start, t_end, u))
	return sliced


static func polyline_length(pts: PackedVector3Array) -> float:
	var total := 0.0
	for i in range(1, pts.size()):
		total += pts[i - 1].distance_to(pts[i])
	return total


static func build_arc_ribbon_mesh(pts: PackedVector3Array, half_width: float) -> ArrayMesh:
	var st := EvoMeshPrimitives.begin()
	var n := pts.size()
	if n < 2:
		return st.commit()

	var l_out := PackedVector3Array()
	var l_in := PackedVector3Array()
	var r_in := PackedVector3Array()
	var r_out := PackedVector3Array()
	l_out.resize(n)
	l_in.resize(n)
	r_in.resize(n)
	r_out.resize(n)

	var bevel_h := half_width * 0.16
	for i in range(n):
		var prev_p := pts[maxi(0, i - 1)]
		var next_p := pts[mini(n - 1, i + 1)]
		var tang := next_p - prev_p
		tang = tang.normalized() if tang.length_squared() > 1e-6 else Vector3.FORWARD
		var ref_up := Vector3.UP if absf(tang.dot(Vector3.UP)) < 0.96 else Vector3.RIGHT
		var side := tang.cross(ref_up).normalized()
		var up := side.cross(tang).normalized()
		var u := float(i) / float(n - 1)
		var taper := lerpf(0.84, 1.0, minf(1.0, u * 5.0))
		var w := half_width * taper
		l_out[i] = pts[i] - side * w
		l_in[i] = pts[i] - side * (w * 0.56) + up * bevel_h
		r_in[i] = pts[i] + side * (w * 0.56) + up * bevel_h
		r_out[i] = pts[i] + side * w

	var w_col := Color.WHITE
	for i in range(n - 1):
		var u0 := float(i) / float(n - 1)
		var u1 := float(i + 1) / float(n - 1)
		EvoMeshPrimitives.quad(st, l_out[i], l_out[i + 1], l_in[i + 1], l_in[i], w_col, w_col, w_col, w_col, Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 0.22), Vector2(u0, 0.22))
		EvoMeshPrimitives.quad(st, l_in[i], l_in[i + 1], r_in[i + 1], r_in[i], w_col, w_col, w_col, w_col, Vector2(u0, 0.22), Vector2(u1, 0.22), Vector2(u1, 0.78), Vector2(u0, 0.78))
		EvoMeshPrimitives.quad(st, r_in[i], r_in[i + 1], r_out[i + 1], r_out[i], w_col, w_col, w_col, w_col, Vector2(u0, 0.78), Vector2(u1, 0.78), Vector2(u1, 1.0), Vector2(u0, 1.0))

	return EvoMeshPrimitives.finish(st)
