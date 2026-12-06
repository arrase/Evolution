class_name EvoWorldMeshKit
extends RefCounted

# Cached procedural stylized low-poly 3D ArrayMesh kit for the hex tabletop diorama.
# Scale convention: HEX_RADIUS = 1.0, ground plane at Y = 0.0.
# Directional moving/path models face -Z (Godot canonical forward for Basis.looking_at).

static var _cache: Dictionary = {}


static func clear_cache() -> void:
	_cache.clear()


static func make_vertex_color_material(
	roughness: float = 0.82,
	metallic: float = 0.0,
	cull_disabled: bool = false
) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = roughness
	mat.metallic = metallic
	if cull_disabled:
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


# ============================================================================
# PRIMITIVE GEOMETRY BUILDERS (Godot clockwise front-face winding)
# ============================================================================

static func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func _finish(st: SurfaceTool) -> ArrayMesh:
	st.generate_normals()
	return st.commit()


static func _tri(
	st: SurfaceTool,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	col_a: Color,
	col_b: Color,
	col_c: Color,
	uv_a: Vector2 = Vector2.ZERO,
	uv_b: Vector2 = Vector2.ZERO,
	uv_c: Vector2 = Vector2.ZERO
) -> void:
	st.set_color(col_a)
	st.set_uv(uv_a)
	st.add_vertex(a)
	st.set_color(col_b)
	st.set_uv(uv_b)
	st.add_vertex(b)
	st.set_color(col_c)
	st.set_uv(uv_c)
	st.add_vertex(c)


static func _quad(
	st: SurfaceTool,
	p0: Vector3,
	p1: Vector3,
	p2: Vector3,
	p3: Vector3,
	c0: Color,
	c1: Color,
	c2: Color,
	c3: Color,
	uv0: Vector2 = Vector2(0, 0),
	uv1: Vector2 = Vector2(1, 0),
	uv2: Vector2 = Vector2(1, 1),
	uv3: Vector2 = Vector2(0, 1)
) -> void:
	_tri(st, p0, p1, p2, c0, c1, c2, uv0, uv1, uv2)
	_tri(st, p0, p2, p3, c0, c2, c3, uv0, uv2, uv3)


static func _add_box(
	st: SurfaceTool,
	center: Vector3,
	size: Vector3,
	col: Color,
	xform: Basis = Basis.IDENTITY
) -> void:
	var hx := size.x * 0.5
	var hy := size.y * 0.5
	var hz := size.z * 0.5
	var top_col := col.lightened(0.08)
	var side_top := col
	var side_bot := col.darkened(0.18)
	var bot_col := col.darkened(0.28)

	var v000 := center + xform * Vector3(-hx, -hy, -hz)
	var v100 := center + xform * Vector3(hx, -hy, -hz)
	var v101 := center + xform * Vector3(hx, -hy, hz)
	var v001 := center + xform * Vector3(-hx, -hy, hz)
	var v010 := center + xform * Vector3(-hx, hy, -hz)
	var v110 := center + xform * Vector3(hx, hy, -hz)
	var v111 := center + xform * Vector3(hx, hy, hz)
	var v011 := center + xform * Vector3(-hx, hy, hz)

	_quad(st, v010, v110, v111, v011, top_col, top_col, top_col, top_col) # +Y
	_quad(st, v001, v101, v100, v000, bot_col, bot_col, bot_col, bot_col) # -Y
	_quad(st, v011, v111, v101, v001, side_top, side_top, side_bot, side_bot) # +Z
	_quad(st, v110, v010, v000, v100, side_top, side_top, side_bot, side_bot) # -Z
	_quad(st, v111, v110, v100, v101, side_top, side_top, side_bot, side_bot) # +X
	_quad(st, v010, v011, v001, v000, side_top, side_top, side_bot, side_bot) # -X


static func _add_cylinder(
	st: SurfaceTool,
	base_center: Vector3,
	r_bot: float,
	r_top: float,
	height: float,
	sides: int,
	col_bot: Color,
	col_top: Color,
	cap_top: bool = true,
	cap_bot: bool = false,
	xform: Basis = Basis.IDENTITY,
	angle_offset: float = 0.0
) -> void:
	var bot_pts: Array[Vector3] = []
	var top_pts: Array[Vector3] = []
	bot_pts.resize(sides)
	top_pts.resize(sides)
	for i in range(sides):
		var a := angle_offset + TAU * float(i) / float(sides)
		var ca := cos(a)
		var sa := sin(a)
		bot_pts[i] = base_center + xform * Vector3(ca * r_bot, 0.0, sa * r_bot)
		top_pts[i] = base_center + xform * Vector3(ca * r_top, height, sa * r_top)

	var c_top_mid := base_center + xform * Vector3(0.0, height, 0.0)
	var c_bot_mid := base_center
	var cap_top_col := col_top.lightened(0.08)
	var cap_bot_col := col_bot.darkened(0.18)

	for i in range(sides):
		var n := (i + 1) % sides
		if r_top > 0.0005:
			_quad(st, top_pts[n], top_pts[i], bot_pts[i], bot_pts[n], col_top, col_top, col_bot, col_bot)
			if cap_top:
				_tri(st, c_top_mid, top_pts[i], top_pts[n], cap_top_col, cap_top_col, cap_top_col)
		else:
			_tri(st, c_top_mid, bot_pts[i], bot_pts[n], cap_top_col, col_bot, col_bot)
		if cap_bot and r_bot > 0.0005:
			_tri(st, c_bot_mid, bot_pts[n], bot_pts[i], cap_bot_col, cap_bot_col, cap_bot_col)


static func _add_sphere(
	st: SurfaceTool,
	center: Vector3,
	radii: Vector3,
	segs: int,
	rings: int,
	col_bot: Color,
	col_top: Color,
	hemi_only: bool = false
) -> void:
	var min_lat := 0.0 if hemi_only else -PI * 0.5
	var max_lat := PI * 0.5
	var grid: Array[Array] = []
	for r_i in range(rings + 1):
		var v := float(r_i) / float(rings)
		var lat := lerpf(min_lat, max_lat, v)
		var cl := cos(lat)
		var sl := sin(lat)
		var row: Array[Vector3] = []
		row.resize(segs)
		for s_i in range(segs):
			var lon := TAU * float(s_i) / float(segs)
			row[s_i] = center + Vector3(cos(lon) * cl * radii.x, sl * radii.y, sin(lon) * cl * radii.z)
		grid.append(row)

	for r_i in range(rings):
		var v0 := float(r_i) / float(rings)
		var v1 := float(r_i + 1) / float(rings)
		var c0 := col_bot.lerp(col_top, v0)
		var c1 := col_bot.lerp(col_top, v1)
		for s_i in range(segs):
			var n := (s_i + 1) % segs
			var b0: Vector3 = grid[r_i][s_i]
			var b1: Vector3 = grid[r_i][n]
			var t0: Vector3 = grid[r_i + 1][s_i]
			var t1: Vector3 = grid[r_i + 1][n]
			var u0 := float(s_i) / float(segs)
			var u1 := float(s_i + 1) / float(segs)
			if r_i == 0 and not hemi_only:
				_tri(st, b0, t1, t0, c0, c1, c1, Vector2(u0, v0), Vector2(u1, v1), Vector2(u0, v1))
			elif r_i == rings - 1:
				_tri(st, t0, b0, b1, c1, c0, c0, Vector2(u0, v1), Vector2(u0, v0), Vector2(u1, v0))
			else:
				_quad(
					st,
					t1, t0, b0, b1,
					c1, c1, c0, c0,
					Vector2(u1, v1), Vector2(u0, v1), Vector2(u0, v0), Vector2(u1, v0)
				)


static func _add_pitched_roof(
	st: SurfaceTool,
	base_center: Vector3,
	width_x: float,
	length_z: float,
	roof_h: float,
	col_roof: Color,
	col_gable: Color,
	ridge_along_z: bool = true
) -> void:
	var hx := width_x * 0.5
	var hz := length_z * 0.5
	var top_col := col_roof.lightened(0.10)
	var bot_col := col_roof.darkened(0.12)
	var gab_bot := col_gable.darkened(0.10)

	if ridge_along_z:
		var fl := base_center + Vector3(-hx, 0.0, hz)
		var fr := base_center + Vector3(hx, 0.0, hz)
		var br := base_center + Vector3(hx, 0.0, -hz)
		var bl := base_center + Vector3(-hx, 0.0, -hz)
		var rf := base_center + Vector3(0.0, roof_h, hz)
		var rb := base_center + Vector3(0.0, roof_h, -hz)
		_quad(st, rf, rb, br, fr, top_col, top_col, bot_col, bot_col) # +X slope
		_quad(st, rb, rf, fl, bl, top_col, top_col, bot_col, bot_col) # -X slope
		_tri(st, rf, fr, fl, col_gable, gab_bot, gab_bot) # +Z gable
		_tri(st, rb, bl, br, col_gable, gab_bot, gab_bot) # -Z gable
	else:
		var fl := base_center + Vector3(-hx, 0.0, hz)
		var fr := base_center + Vector3(hx, 0.0, hz)
		var br := base_center + Vector3(hx, 0.0, -hz)
		var bl := base_center + Vector3(-hx, 0.0, -hz)
		var rl := base_center + Vector3(-hx, roof_h, 0.0)
		var rr := base_center + Vector3(hx, roof_h, 0.0)
		_quad(st, rl, rr, fr, fl, top_col, top_col, bot_col, bot_col) # +Z slope
		_quad(st, rr, rl, bl, br, top_col, top_col, bot_col, bot_col) # -Z slope
		_tri(st, rr, br, fr, col_gable, gab_bot, gab_bot) # +X gable
		_tri(st, rl, fl, bl, col_gable, gab_bot, gab_bot) # -X gable


# ============================================================================
# TERRAIN ACCENTS (Mountains & Rocks)
# ============================================================================

static func get_mountain_peak_mesh(variant: int = 0) -> ArrayMesh:
	var v := posmod(variant, 3)
	var key := "mountain_peak_%d" % v
	if _cache.has(key):
		return _cache[key]

	var st := _begin()
	var rock_dark := Color("#545258")
	var rock_mid := Color("#767378")
	var snow_col := Color("#eef5fb")

	var main_h := 0.88 + float(v) * 0.10
	var main_r := 0.56 + float(v % 2) * 0.07
	var sides := 7
	var mid_h := main_h * 0.56
	var mid_r := main_r * 0.48
	var base_ring: Array[Vector3] = []
	var mid_ring: Array[Vector3] = []
	for i in range(sides):
		var a := TAU * float(i) / float(sides) + float(v) * 0.45
		var jag_b := 0.82 + 0.30 * absf(sin(float(i * 3 + v) * 1.4))
		var jag_m := 0.78 + 0.28 * absf(cos(float(i * 2 + v) * 1.7))
		base_ring.append(Vector3(cos(a) * main_r * jag_b, -0.05, sin(a) * main_r * jag_b))
		mid_ring.append(Vector3(cos(a + 0.14) * mid_r * jag_m, mid_h * (0.90 + 0.16 * sin(float(i + v))), sin(a + 0.14) * mid_r * jag_m))
	var apex := Vector3(0.04 * float(v - 1), main_h, -0.03 * float(v - 1))

	for i in range(sides):
		var n := (i + 1) % sides
		_quad(st, mid_ring[n], mid_ring[i], base_ring[i], base_ring[n], rock_mid, rock_mid, rock_dark, rock_dark)
		_tri(st, apex, mid_ring[i], mid_ring[n], snow_col, snow_col.darkened(0.08), snow_col.darkened(0.08))

	# Secondary shoulder peak for rich alpine silhouette
	var shoulder_off := Vector3(0.32 if v != 1 else -0.34, -0.04, 0.22 if v != 2 else -0.24)
	_add_cylinder(st, shoulder_off, 0.34, 0.16, 0.34, 6, rock_dark, rock_mid, false)
	_add_cylinder(st, shoulder_off + Vector3(0.0, 0.34, 0.0), 0.16, 0.0, 0.26, 6, rock_mid, snow_col, false)

	var mesh := _finish(st)
	_cache[key] = mesh
	return mesh


static func get_rock_cluster_mesh(variant: int = 0) -> ArrayMesh:
	var v := posmod(variant, 2)
	var key := "rock_cluster_%d" % v
	if _cache.has(key):
		return _cache[key]

	var st := _begin()
	var rock_a := Color("#6b7075")
	var rock_b := Color("#888d8f")
	var moss := Color("#5b7a52")
	_add_sphere(st, Vector3(0.0, 0.06, 0.0), Vector3(0.11, 0.085, 0.095), 6, 3, rock_a, rock_b if v == 0 else moss)
	_add_sphere(st, Vector3(0.10, 0.045, 0.05), Vector3(0.07, 0.055, 0.065), 5, 3, rock_a.darkened(0.12), rock_b)
	_add_sphere(st, Vector3(-0.08, 0.04, 0.06), Vector3(0.065, 0.05, 0.06), 5, 3, rock_a, rock_a.lightened(0.15))

	var mesh := _finish(st)
	_cache[key] = mesh
	return mesh


# ============================================================================
# BIOME FLORA & RURAL PROPS
# ============================================================================

static func get_broadleaf_tree_mesh(variant: int = 0) -> ArrayMesh:
	var v := posmod(variant, 3)
	var key := "broadleaf_tree_%d" % v
	if _cache.has(key):
		return _cache[key]

	var st := _begin()
	var trunk_bot := Color("#5c3a21")
	var trunk_top := Color("#784d2c")
	var leaf_palettes := [
		[Color("#1f6b33"), Color("#3fa34d")],
		[Color("#25783c"), Color("#56b85a")],
		[Color("#1b5e35"), Color("#348c4c")]
	]
	var leaf_bot: Color = leaf_palettes[v][0]
	var leaf_top: Color = leaf_palettes[v][1]

	var trunk_h := 0.16 + float(v) * 0.025
	_add_cylinder(st, Vector3.ZERO, 0.032, 0.018, trunk_h, 5, trunk_bot, trunk_top, false)
	_add_sphere(st, Vector3(0.0, trunk_h + 0.09, 0.0), Vector3(0.125, 0.105, 0.125), 7, 4, leaf_bot, leaf_top)
	_add_sphere(st, Vector3(0.07, trunk_h + 0.05, 0.05), Vector3(0.085, 0.075, 0.085), 6, 3, leaf_bot, leaf_top.lightened(0.06))
	_add_sphere(st, Vector3(-0.07, trunk_h + 0.06, -0.04), Vector3(0.088, 0.075, 0.088), 6, 3, leaf_bot.darkened(0.05), leaf_top)
	if v == 1:
		_add_sphere(st, Vector3(0.0, trunk_h + 0.15, -0.02), Vector3(0.075, 0.065, 0.075), 6, 3, leaf_bot, leaf_top.lightened(0.10))

	var mesh := _finish(st)
	_cache[key] = mesh
	return mesh


static func get_acacia_tree_mesh() -> ArrayMesh:
	var key := "acacia_tree"
	if _cache.has(key):
		return _cache[key]

	var st := _begin()
	var bark_bot := Color("#543822")
	var bark_top := Color("#735032")
	var leaf_bot := Color("#5c8529")
	var leaf_top := Color("#9ec447")

	_add_cylinder(st, Vector3.ZERO, 0.028, 0.016, 0.18, 5, bark_bot, bark_top, false)
	_add_cylinder(st, Vector3(0.0, 0.14, 0.0), 0.014, 0.010, 0.09, 5, bark_top, bark_top, false, false, Basis(Vector3(0, 0, 1), -0.45))
	_add_cylinder(st, Vector3(0.0, 0.15, 0.0), 0.013, 0.009, 0.08, 5, bark_top, bark_top, false, false, Basis(Vector3(0, 0, 1), 0.50))
	# Iconic wide flat-topped savanna umbrella canopy
	_add_cylinder(st, Vector3(0.0, 0.21, 0.0), 0.16, 0.19, 0.045, 7, leaf_bot, leaf_top, true, true)
	_add_cylinder(st, Vector3(0.06, 0.24, 0.03), 0.11, 0.13, 0.032, 7, leaf_bot, leaf_top.lightened(0.08), true, true)
	_add_cylinder(st, Vector3(-0.07, 0.23, -0.02), 0.10, 0.12, 0.030, 7, leaf_bot.darkened(0.06), leaf_top, true, true)

	var mesh := _finish(st)
	_cache[key] = mesh
	return mesh


static func get_pine_tree_mesh(variant: int = 0) -> ArrayMesh:
	var v := posmod(variant, 2)
	var key := "pine_tree_%d" % v
	if _cache.has(key):
		return _cache[key]

	var st := _begin()
	var trunk := Color("#593a23")
	var pine_bot := Color("#1a4d36") if v == 0 else Color("#285c4b")
	var pine_top := Color("#2f7a53") if v == 0 else Color("#ddecf5")

	_add_cylinder(st, Vector3.ZERO, 0.028, 0.018, 0.09, 5, trunk.darkened(0.15), trunk, false)
	_add_cylinder(st, Vector3(0.0, 0.07, 0.0), 0.13, 0.0, 0.15, 6, pine_bot, pine_top, false, true)
	_add_cylinder(st, Vector3(0.0, 0.15, 0.0), 0.105, 0.0, 0.14, 6, pine_bot, pine_top, false, true, Basis.IDENTITY, 0.35)
	_add_cylinder(st, Vector3(0.0, 0.23, 0.0), 0.078, 0.0, 0.13, 6, pine_bot.lightened(0.06), pine_top.lightened(0.08), false, true, Basis.IDENTITY, 0.70)

	var mesh := _finish(st)
	_cache[key] = mesh
	return mesh


static func get_cactus_mesh() -> ArrayMesh:
	var key := "cactus"
	if _cache.has(key):
		return _cache[key]

	var st := _begin()
	var c_bot := Color("#3d7541")
	var c_top := Color("#66a856")
	_add_cylinder(st, Vector3.ZERO, 0.034, 0.030, 0.22, 6, c_bot, c_top, true)
	_add_box(st, Vector3(0.048, 0.11, 0.0), Vector3(0.055, 0.036, 0.036), c_bot.lerp(c_top, 0.5))
	_add_cylinder(st, Vector3(0.068, 0.11, 0.0), 0.022, 0.020, 0.085, 6, c_bot, c_top, true)
	_add_box(st, Vector3(-0.044, 0.13, 0.0), Vector3(0.048, 0.032, 0.032), c_bot.lerp(c_top, 0.6))
	_add_cylinder(st, Vector3(-0.062, 0.13, 0.0), 0.020, 0.018, 0.065, 6, c_bot, c_top, true)

	var mesh := _finish(st)
	_cache[key] = mesh
	return mesh


static func get_coastal_reeds_mesh() -> ArrayMesh:
	var key := "coastal_reeds"
	if _cache.has(key):
		return _cache[key]

	var st := _begin()
	var stem_bot := Color("#3c7036")
	var stem_top := Color("#78ab4e")
	var cattail := Color("#694124")
	var offsets := [
		Vector2(0.0, 0.0), Vector2(0.05, 0.02), Vector2(-0.05, 0.03),
		Vector2(0.02, -0.05), Vector2(-0.04, -0.04), Vector2(0.07, -0.02), Vector2(-0.07, 0.01)
	]
	for i in range(offsets.size()):
		var o: Vector2 = offsets[i]
		var h := 0.14 + float(i % 3) * 0.035
		var lean := Basis(Vector3(0, 0, 1), float(i - 3) * 0.06)
		_add_cylinder(st, Vector3(o.x, 0.0, o.y), 0.011, 0.004, h, 4, stem_bot, stem_top, false, false, lean)
		if i < 3:
			_add_cylinder(st, Vector3(o.x, h * 0.72, o.y), 0.016, 0.015, 0.035, 5, cattail, cattail.lightened(0.12), true, true, lean)

	var mesh := _finish(st)
	_cache[key] = mesh
	return mesh


static func get_ruins_mesh() -> ArrayMesh:
	var key := "ruins"
	if _cache.has(key):
		return _cache[key]

	var st := _begin()
	var stone_dark := Color("#544d46")
	var stone_mid := Color("#7d756b")
	var ash := Color("#3b3532")
	# Broken archway + toppled column + rubble
	_add_box(st, Vector3(-0.11, 0.09, 0.0), Vector3(0.07, 0.18, 0.07), stone_mid)
	_add_box(st, Vector3(0.11, 0.065, 0.0), Vector3(0.07, 0.13, 0.07), stone_mid)
	_add_box(st, Vector3(-0.02, 0.175, 0.0), Vector3(0.22, 0.05, 0.08), stone_dark, Basis(Vector3(0, 0, 1), -0.18))
	_add_cylinder(st, Vector3(0.02, 0.028, 0.12), 0.032, 0.032, 0.18, 6, stone_dark, stone_mid, true, true, Basis(Vector3(0, 0, 1), 1.48))
	_add_sphere(st, Vector3(-0.12, 0.03, 0.10), Vector3(0.055, 0.035, 0.05), 5, 3, ash, stone_dark)
	_add_sphere(st, Vector3(0.14, 0.025, -0.09), Vector3(0.05, 0.03, 0.045), 5, 3, ash, stone_mid)

	var mesh := _finish(st)
	_cache[key] = mesh
	return mesh


static func get_crop_patch_mesh() -> ArrayMesh:
	var key := "crop_patch"
	if _cache.has(key):
		return _cache[key]

	var st := _begin()
	var soil := Color("#6e4c2a")
	var wheat_bot := Color("#c7962c")
	var wheat_top := Color("#f2d06b")
	_add_box(st, Vector3(0.0, 0.012, 0.0), Vector3(0.50, 0.024, 0.38), soil)
	for i in range(-2, 3):
		var z_off := float(i) * 0.072
		_add_pitched_roof(st, Vector3(0.0, 0.022, z_off), 0.44, 0.052, 0.046, wheat_top, wheat_bot, false)

	var mesh := _finish(st)
	_cache[key] = mesh
	return mesh


static func get_windmill_tower_mesh() -> ArrayMesh:
	var key := "windmill_tower"
	if _cache.has(key):
		return _cache[key]

	var st := _begin()
	var stone_base := Color("#8c8276")
	var plaster := Color("#e8dcc8")
	var roof := Color("#8f432b")
	var wood := Color("#5e3a20")
	_add_cylinder(st, Vector3.ZERO, 0.135, 0.12, 0.08, 8, stone_base.darkened(0.14), stone_base, false)
	_add_cylinder(st, Vector3(0.0, 0.08, 0.0), 0.12, 0.082, 0.28, 8, plaster.darkened(0.08), plaster, true)
	_add_cylinder(st, Vector3(0.0, 0.35, 0.0), 0.105, 0.0, 0.11, 8, roof.darkened(0.12), roof, false, true)
	_add_box(st, Vector3(0.0, 0.06, 0.115), Vector3(0.06, 0.10, 0.03), wood)
	_add_cylinder(st, Vector3(0.0, 0.34, 0.07), 0.022, 0.022, 0.05, 6, wood, wood, true, false, Basis(Vector3(1, 0, 0), PI * 0.5))

	var mesh := _finish(st)
	_cache[key] = mesh
	return mesh


static func get_windmill_blades_mesh() -> ArrayMesh:
	var key := "windmill_blades"
	if _cache.has(key):
		return _cache[key]

	var st := _begin()
	var spar := Color("#633e22")
	var sail := Color("#f5ebd6")
	_add_box(st, Vector3.ZERO, Vector3(0.035, 0.035, 0.035), spar)
	for i in range(4):
		var rot := Basis(Vector3(0, 0, 1), float(i) * PI * 0.5)
		_add_box(st, rot * Vector3(0.0, 0.125, 0.0), Vector3(0.018, 0.25, 0.014), spar, rot)
		_add_box(st, rot * Vector3(0.028, 0.145, 0.004), Vector3(0.048, 0.17, 0.008), sail, rot)

	var mesh := _finish(st)
	_cache[key] = mesh
	return mesh


static func get_pasture_pen_mesh() -> ArrayMesh:
	var key := "pasture_pen"
	if _cache.has(key):
		return _cache[key]

	var st := _begin()
	var wood := Color("#78512e")
	var wool := Color("#f0ece1")
	var head := Color("#3b3530")
	var hw := 0.21
	var hd := 0.16
	# Corner & mid fence posts
	for sx in [-hw, 0.0, hw]:
		for sz in [-hd, hd]:
			_add_box(st, Vector3(sx, 0.045, sz), Vector3(0.024, 0.09, 0.024), wood)
	for sz in [-hd, hd]:
		_add_box(st, Vector3(0.0, 0.065, sz), Vector3(hw * 2.0, 0.016, 0.014), wood.lightened(0.08))
		_add_box(st, Vector3(0.0, 0.035, sz), Vector3(hw * 2.0, 0.016, 0.014), wood)
	for sx in [-hw, hw]:
		_add_box(st, Vector3(sx, 0.065, 0.0), Vector3(0.014, 0.016, hd * 2.0), wood.lightened(0.08))
		_add_box(st, Vector3(sx, 0.035, 0.0), Vector3(0.014, 0.016, hd * 2.0), wood)

	# 3 stylized sheep grazing inside
	var herd := [Vector3(-0.08, 0.036, -0.04), Vector3(0.06, 0.036, 0.03), Vector3(-0.02, 0.036, 0.07)]
	for s_pos: Vector3 in herd:
		_add_sphere(st, s_pos, Vector3(0.042, 0.032, 0.028), 6, 3, wool.darkened(0.08), wool)
		_add_sphere(st, s_pos + Vector3(0.040, 0.008, 0.0), Vector3(0.016, 0.015, 0.014), 5, 3, head, head.lightened(0.1))

	var mesh := _finish(st)
	_cache[key] = mesh
	return mesh


static func get_watchtower_mesh() -> ArrayMesh:
	var key := "watchtower"
	if _cache.has(key):
		return _cache[key]

	var st := _begin()
	var stone := Color("#857e75")
	var wood := Color("#6b4426")
	var roof := Color("#8a3c29")
	_add_cylinder(st, Vector3.ZERO, 0.11, 0.088, 0.28, 4, stone.darkened(0.14), stone, true, false, Basis.IDENTITY, PI * 0.25)
	_add_box(st, Vector3(0.0, 0.30, 0.0), Vector3(0.19, 0.04, 0.19), wood)
	for sx in [-0.075, 0.075]:
		for sz in [-0.075, 0.075]:
			_add_box(st, Vector3(sx, 0.36, sz), Vector3(0.022, 0.09, 0.022), wood.lightened(0.08))
	_add_cylinder(st, Vector3(0.0, 0.39, 0.0), 0.155, 0.0, 0.10, 4, roof.darkened(0.12), roof, false, true, Basis.IDENTITY, PI * 0.25)

	var mesh := _finish(st)
	_cache[key] = mesh
	return mesh


# ============================================================================
# SETTLEMENT BUILDINGS (Tiers I-IV x 5 Styles)
# ============================================================================

static func get_tent_mesh() -> ArrayMesh:
	var key := "tent"
	if _cache.has(key):
		return _cache[key]

	var st := _begin()
	var canvas := Color("#dfc79c")
	var trim := Color("#9c5a32")
	var door := Color("#2b1c12")
	_add_pitched_roof(st, Vector3.ZERO, 0.20, 0.24, 0.16, canvas, canvas.darkened(0.10), true)
	_add_box(st, Vector3(0.0, 0.16, 0.0), Vector3(0.020, 0.020, 0.27), trim)
	_add_box(st, Vector3(0.0, 0.048, 0.118), Vector3(0.068, 0.092, 0.016), door)

	var mesh := _finish(st)
	_cache[key] = mesh
	return mesh


static func get_campfire_mesh() -> ArrayMesh:
	var key := "campfire"
	if _cache.has(key):
		return _cache[key]

	var st := _begin()
	var stone := Color("#66625e")
	var log_col := Color("#4f311b")
	var flame_out := Color("#ff6b1a")
	var flame_in := Color("#ffe066")
	for i in range(7):
		var a := TAU * float(i) / 7.0
		_add_sphere(st, Vector3(cos(a) * 0.085, 0.022, sin(a) * 0.085), Vector3(0.028, 0.020, 0.026), 5, 3, stone.darkened(0.15), stone)
	_add_cylinder(st, Vector3(-0.04, 0.025, 0.0), 0.016, 0.014, 0.11, 5, log_col, log_col, true, true, Basis(Vector3(0, 0, 1), -1.25))
	_add_cylinder(st, Vector3(0.04, 0.025, 0.0), 0.016, 0.014, 0.11, 5, log_col, log_col, true, true, Basis(Vector3(0, 0, 1), 1.25))
	_add_cylinder(st, Vector3(0.0, 0.03, 0.0), 0.052, 0.0, 0.12, 6, flame_out, flame_in, false)
	_add_cylinder(st, Vector3(0.02, 0.035, -0.015), 0.032, 0.0, 0.09, 5, flame_out, flame_in, false)

	var mesh := _finish(st)
	_cache[key] = mesh
	return mesh


static func get_cottage_mesh() -> ArrayMesh:
	var key := "cottage"
	if _cache.has(key):
		return _cache[key]

	var st := _begin()
	var stone := Color("#7d756c")
	var wall := Color("#e8dcc4")
	var roof := Color("#a84d32")
	var wood := Color("#5e3b22")
	_add_box(st, Vector3(0.0, 0.02, 0.0), Vector3(0.22, 0.04, 0.20), stone)
	_add_box(st, Vector3(0.0, 0.095, 0.0), Vector3(0.20, 0.12, 0.18), wall)
	_add_pitched_roof(st, Vector3(0.0, 0.152, 0.0), 0.24, 0.22, 0.115, roof, wall.darkened(0.06), true)
	_add_box(st, Vector3(0.06, 0.23, -0.04), Vector3(0.042, 0.10, 0.042), stone.lightened(0.08))
	_add_box(st, Vector3(0.0, 0.065, 0.092), Vector3(0.048, 0.085, 0.016), wood)

	var mesh := _finish(st)
	_cache[key] = mesh
	return mesh


static func get_granary_mesh() -> ArrayMesh:
	var key := "granary"
	if _cache.has(key):
		return _cache[key]

	var st := _begin()
	var stone := Color("#857d72")
	var timber := Color("#b88c58")
	var thatch := Color("#c79b44")
	var band := Color("#614023")
	_add_cylinder(st, Vector3.ZERO, 0.125, 0.12, 0.05, 8, stone.darkened(0.14), stone, false)
	_add_cylinder(st, Vector3(0.0, 0.05, 0.0), 0.115, 0.115, 0.16, 8, timber.darkened(0.08), timber, true)
	_add_cylinder(st, Vector3(0.0, 0.12, 0.0), 0.120, 0.120, 0.018, 8, band, band, false)
	_add_cylinder(st, Vector3(0.0, 0.205, 0.0), 0.145, 0.0, 0.115, 8, thatch.darkened(0.12), thatch, false, true)
	_add_box(st, Vector3(0.0, 0.065, 0.115), Vector3(0.065, 0.09, 0.04), band)

	var mesh := _finish(st)
	_cache[key] = mesh
	return mesh


static func get_longhouse_mesh() -> ArrayMesh:
	var key := "longhouse"
	if _cache.has(key):
		return _cache[key]

	var st := _begin()
	var wood_wall := Color("#8c5e35")
	var dark_beam := Color("#4f3018")
	var roof := Color("#6e472b")
	_add_box(st, Vector3(0.0, 0.06, 0.0), Vector3(0.20, 0.12, 0.36), wood_wall)
	_add_pitched_roof(st, Vector3(0.0, 0.118, 0.0), 0.25, 0.40, 0.135, roof, wood_wall.darkened(0.06), true)
	_add_box(st, Vector3(0.0, 0.255, 0.0), Vector3(0.025, 0.024, 0.44), dark_beam)
	for rz in [-0.14, 0.0, 0.14]:
		_add_box(st, Vector3(0.0, 0.06, rz), Vector3(0.215, 0.12, 0.024), dark_beam)
	_add_box(st, Vector3(0.0, 0.055, 0.184), Vector3(0.065, 0.095, 0.018), dark_beam)

	var mesh := _finish(st)
	_cache[key] = mesh
	return mesh


static func get_market_pavilion_mesh() -> ArrayMesh:
	var key := "market_pavilion"
	if _cache.has(key):
		return _cache[key]

	var st := _begin()
	var stone := Color("#b8ad9c")
	var wood := Color("#694326")
	var canopy_a := Color("#d96b27")
	var canopy_b := Color("#f5ebd1")
	var crate := Color("#a87843")
	_add_box(st, Vector3(0.0, 0.02, 0.0), Vector3(0.32, 0.04, 0.26), stone)
	for sx in [-0.13, 0.13]:
		for sz in [-0.10, 0.10]:
			_add_box(st, Vector3(sx, 0.11, sz), Vector3(0.024, 0.16, 0.024), wood)
	# Striped bazaar roof
	_add_pitched_roof(st, Vector3(-0.08, 0.185, 0.0), 0.16, 0.28, 0.095, canopy_a, canopy_a, true)
	_add_pitched_roof(st, Vector3(0.08, 0.185, 0.0), 0.16, 0.28, 0.095, canopy_b, canopy_b, true)
	# Cargo crates & barrels underneath
	_add_box(st, Vector3(-0.06, 0.065, 0.02), Vector3(0.06, 0.055, 0.06), crate)
	_add_box(st, Vector3(0.05, 0.06, -0.02), Vector3(0.055, 0.048, 0.055), crate.lightened(0.10))
	_add_cylinder(st, Vector3(0.07, 0.04, 0.05), 0.026, 0.026, 0.055, 6, wood, wood.lightened(0.1), true)

	var mesh := _finish(st)
	_cache[key] = mesh
	return mesh


static func get_citadel_keep_mesh() -> ArrayMesh:
	var key := "citadel_keep"
	if _cache.has(key):
		return _cache[key]

	var st := _begin()
	var stone_base := Color("#78736e")
	var stone_main := Color("#9c958c")
	var roof_slate := Color("#3d4f63")
	var iron := Color("#2a2e33")
	var gold := Color("#e0b24c")
	# Stepped fortress plinth + main keep body
	_add_box(st, Vector3(0.0, 0.035, 0.0), Vector3(0.36, 0.07, 0.34), stone_base)
	_add_box(st, Vector3(0.0, 0.17, 0.0), Vector3(0.28, 0.22, 0.26), stone_main)
	# Central tall spire keep
	_add_box(st, Vector3(0.0, 0.34, -0.02), Vector3(0.15, 0.18, 0.15), stone_main.lightened(0.06))
	_add_cylinder(st, Vector3(0.0, 0.43, -0.02), 0.115, 0.0, 0.13, 4, roof_slate.darkened(0.12), roof_slate, false, true, Basis.IDENTITY, PI * 0.25)
	_add_sphere(st, Vector3(0.0, 0.565, -0.02), Vector3(0.022, 0.022, 0.022), 6, 3, gold, gold.lightened(0.18))
	# 4 corner turrets
	for sx in [-0.145, 0.145]:
		for sz in [-0.135, 0.135]:
			_add_cylinder(st, Vector3(sx, 0.04, sz), 0.055, 0.050, 0.28, 6, stone_base, stone_main, true)
			_add_cylinder(st, Vector3(sx, 0.32, sz), 0.062, 0.0, 0.08, 6, roof_slate.darkened(0.1), roof_slate, false, true)
	# Arched iron gate
	_add_box(st, Vector3(0.0, 0.10, 0.135), Vector3(0.08, 0.11, 0.02), iron)

	var mesh := _finish(st)
	_cache[key] = mesh
	return mesh


static func get_sanctuary_arch_mesh() -> ArrayMesh:
	var key := "sanctuary_arch"
	if _cache.has(key):
		return _cache[key]

	var st := _begin()
	var marble := Color("#ede6d8")
	var marble_base := Color("#ccc2b0")
	var roof_teal := Color("#3a8775")
	var gold := Color("#ebb94d")
	# Stepped podium
	_add_box(st, Vector3(0.0, 0.025, 0.0), Vector3(0.36, 0.05, 0.28), marble_base)
	_add_box(st, Vector3(0.0, 0.06, 0.0), Vector3(0.30, 0.03, 0.22), marble)
	# 6 colonnade columns
	for sx in [-0.12, 0.0, 0.12]:
		for sz in [-0.08, 0.08]:
			_add_cylinder(st, Vector3(sx, 0.075, sz), 0.026, 0.022, 0.21, 6, marble_base, marble, true)
	# Entablature & classical pediment roof
	_add_box(st, Vector3(0.0, 0.30, 0.0), Vector3(0.32, 0.038, 0.24), marble)
	_add_pitched_roof(st, Vector3(0.0, 0.318, 0.0), 0.34, 0.26, 0.11, roof_teal, marble, false)
	# Central golden unity brazier
	_add_cylinder(st, Vector3(0.0, 0.075, 0.0), 0.042, 0.055, 0.07, 6, gold.darkened(0.15), gold, true)
	_add_sphere(st, Vector3(0.0, 0.165, 0.0), Vector3(0.035, 0.045, 0.035), 6, 3, Color("#ff8a2b"), Color("#fff08a"))

	var mesh := _finish(st)
	_cache[key] = mesh
	return mesh


static func get_observatory_dome_mesh() -> ArrayMesh:
	var key := "observatory_dome"
	if _cache.has(key):
		return _cache[key]

	var st := _begin()
	var stone := Color("#918c85")
	var cream := Color("#dfd6c5")
	var copper := Color("#3d998d")
	var brass := Color("#deb04b")
	# Octagonal tower base
	_add_cylinder(st, Vector3.ZERO, 0.18, 0.16, 0.07, 8, stone.darkened(0.14), stone, true)
	_add_cylinder(st, Vector3(0.0, 0.07, 0.0), 0.145, 0.14, 0.19, 8, cream.darkened(0.08), cream, true)
	# Copper observatory dome
	_add_sphere(st, Vector3(0.0, 0.255, 0.0), Vector3(0.145, 0.145, 0.145), 10, 5, copper.darkened(0.10), copper.lightened(0.14), true)
	# Angled brass telescope tube protruding boldly from the copper dome + brass collar ring
	var scope_rot := Basis(Vector3(1, 0, 0), 0.78)
	_add_cylinder(st, Vector3(0.0, 0.30, 0.06), 0.030, 0.038, 0.18, 6, brass.darkened(0.14), brass, true, false, scope_rot)
	_add_cylinder(st, Vector3(0.0, 0.255, 0.0), 0.152, 0.152, 0.024, 10, brass.darkened(0.12), brass, false)

	var mesh := _finish(st)
	_cache[key] = mesh
	return mesh


static func get_plaza_disk_mesh() -> ArrayMesh:
	var key := "plaza_disk"
	if _cache.has(key):
		return _cache[key]

	var st := _begin()
	var rim := Color("#8a7d6c")
	var stone := Color("#c7bca8")
	var inner := Color("#ddd4c3")
	_add_cylinder(st, Vector3.ZERO, 0.54, 0.50, 0.028, 12, rim.darkened(0.14), rim, true)
	_add_cylinder(st, Vector3(0.0, 0.026, 0.0), 0.45, 0.44, 0.012, 12, stone, inner, true)

	var mesh := _finish(st)
	_cache[key] = mesh
	return mesh


static func get_wall_segment_mesh(tier: int = 1) -> ArrayMesh:
	var t := clampi(tier, 1, 3)
	var key := "wall_segment_%d" % t
	if _cache.has(key):
		return _cache[key]

	var st := _begin()
	if t == 1:
		# Timber palisade: sharpened logs along X in [-0.5, 0.5]
		var wood := Color("#78502e")
		var tip := Color("#b5895a")
		var count := 9
		for i in range(count):
			var px := lerpf(-0.44, 0.44, float(i) / float(count - 1))
			var h := 0.15 + float(i % 2) * 0.022
			_add_cylinder(st, Vector3(px, 0.0, 0.0), 0.036, 0.032, h, 5, wood.darkened(0.12), wood, false)
			_add_cylinder(st, Vector3(px, h, 0.0), 0.032, 0.0, 0.045, 5, wood, tip, false)
		_add_box(st, Vector3(0.0, 0.095, 0.026), Vector3(1.0, 0.024, 0.020), wood.darkened(0.10))
		_add_box(st, Vector3(0.0, 0.045, 0.026), Vector3(1.0, 0.024, 0.020), wood.darkened(0.14))
	elif t == 2:
		# Crenellated stone curtain wall
		var stone := Color("#969087")
		_add_box(st, Vector3(0.0, 0.095, 0.0), Vector3(1.0, 0.19, 0.10), stone)
		for i in range(5):
			var px := lerpf(-0.40, 0.40, float(i) / 4.0)
			_add_box(st, Vector3(px, 0.215, 0.0), Vector3(0.12, 0.055, 0.11), stone.lightened(0.06))
	else:
		# Tier 3 heavy fortress bastion rampart with gilded trim
		var stone := Color("#8a8682")
		var trim := Color("#d9ad4c")
		_add_box(st, Vector3(0.0, 0.04, 0.0), Vector3(1.0, 0.08, 0.16), stone.darkened(0.14))
		_add_box(st, Vector3(0.0, 0.14, 0.0), Vector3(1.0, 0.20, 0.13), stone)
		_add_box(st, Vector3(0.0, 0.22, 0.0), Vector3(1.0, 0.024, 0.145), trim)
		for i in range(5):
			var px := lerpf(-0.40, 0.40, float(i) / 4.0)
			_add_box(st, Vector3(px, 0.265, 0.0), Vector3(0.13, 0.065, 0.14), stone.lightened(0.08))

	var mesh := _finish(st)
	_cache[key] = mesh
	return mesh


static func get_wall_tower_mesh(tier: int = 1) -> ArrayMesh:
	var t := clampi(tier, 1, 3)
	var key := "wall_tower_%d" % t
	if _cache.has(key):
		return _cache[key]

	var st := _begin()
	if t == 1:
		var wood := Color("#78502e")
		_add_box(st, Vector3(0.0, 0.11, 0.0), Vector3(0.13, 0.22, 0.13), wood)
		_add_box(st, Vector3(0.0, 0.23, 0.0), Vector3(0.16, 0.03, 0.16), wood.lightened(0.10))
	elif t == 2:
		var stone := Color("#969087")
		_add_cylinder(st, Vector3.ZERO, 0.095, 0.088, 0.26, 8, stone.darkened(0.12), stone, true)
		_add_cylinder(st, Vector3(0.0, 0.26, 0.0), 0.105, 0.105, 0.045, 8, stone, stone.lightened(0.08), true)
	else:
		var stone := Color("#8a8682")
		var roof := Color("#3d4f63")
		var gold := Color("#e0b24c")
		_add_cylinder(st, Vector3.ZERO, 0.12, 0.105, 0.30, 8, stone.darkened(0.14), stone, true)
		_add_cylinder(st, Vector3(0.0, 0.30, 0.0), 0.125, 0.0, 0.11, 8, roof.darkened(0.12), roof, false, true)
		_add_sphere(st, Vector3(0.0, 0.415, 0.0), Vector3(0.020, 0.020, 0.020), 5, 3, gold, gold.lightened(0.18))

	var mesh := _finish(st)
	_cache[key] = mesh
	return mesh


static func get_wall_gate_mesh(tier: int = 1) -> ArrayMesh:
	var t := clampi(tier, 1, 3)
	var key := "wall_gate_%d" % t
	if _cache.has(key):
		return _cache[key]

	var st := _begin()
	var col := Color("#78502e") if t == 1 else (Color("#969087") if t == 2 else Color("#8a8682"))
	var h := 0.18 if t == 1 else (0.23 if t == 2 else 0.27)
	var th := 0.09 if t == 1 else (0.12 if t == 2 else 0.15)
	# Left & right wall stubs leaving open central gate road
	_add_box(st, Vector3(-0.34, h * 0.5, 0.0), Vector3(0.32, h, th), col)
	_add_box(st, Vector3(0.34, h * 0.5, 0.0), Vector3(0.32, h, th), col)
	# Twin gateposts + overhead lintel
	_add_box(st, Vector3(-0.17, (h + 0.07) * 0.5, 0.0), Vector3(0.09, h + 0.07, th + 0.04), col.lightened(0.05))
	_add_box(st, Vector3(0.17, (h + 0.07) * 0.5, 0.0), Vector3(0.09, h + 0.07, th + 0.04), col.lightened(0.05))
	_add_box(st, Vector3(0.0, h + 0.02, 0.0), Vector3(0.42, 0.065, th + 0.03), col.lightened(0.08))
	if t == 3:
		_add_box(st, Vector3(0.0, h + 0.06, 0.0), Vector3(0.38, 0.024, th + 0.04), Color("#e0b24c"))

	var mesh := _finish(st)
	_cache[key] = mesh
	return mesh


static func get_flagpole_mesh() -> ArrayMesh:
	var key := "flagpole"
	if _cache.has(key):
		return _cache[key]

	var st := _begin()
	var mast := Color("#6b4423")
	var gold := Color("#f0c24d")
	_add_cylinder(st, Vector3.ZERO, 0.018, 0.011, 0.56, 6, mast.darkened(0.15), mast, true)
	_add_sphere(st, Vector3(0.0, 0.575, 0.0), Vector3(0.026, 0.026, 0.026), 6, 3, gold.darkened(0.1), gold.lightened(0.18))

	var mesh := _finish(st)
	_cache[key] = mesh
	return mesh


static func get_banner_cloth_mesh() -> ArrayMesh:
	var key := "banner_cloth"
	if _cache.has(key):
		return _cache[key]

	# Subdivided swallowtail pennant anchored at x=0, extending to +X (UV.x = 0 -> 1 for cloth wave shader).
	var st := _begin()
	var segs := 8
	var w := 0.28
	var half_h := 0.075
	var white := Color(1.0, 1.0, 1.0)
	for i in range(segs):
		var u0 := float(i) / float(segs)
		var u1 := float(i + 1) / float(segs)
		var x0 := u0 * w
		var x1 := u1 * w
		var taper0 := lerpf(1.0, 0.72, u0)
		var taper1 := lerpf(1.0, 0.72, u1)
		var p0 := Vector3(x0, half_h * taper0, 0.0)
		var p1 := Vector3(x1, half_h * taper1, 0.0)
		var p2 := Vector3(x1, -half_h * taper1, 0.0)
		var p3 := Vector3(x0, -half_h * taper0, 0.0)
		_quad(st, p0, p1, p2, p3, white, white, white.darkened(0.08), white.darkened(0.08), Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 1.0), Vector2(u0, 1.0))

	var mesh := _finish(st)
	_cache[key] = mesh
	return mesh


static func get_villager_mesh() -> ArrayMesh:
	var key := "villager"
	if _cache.has(key):
		return _cache[key]

	var st := _begin()
	# Bright neutral tunic so faction color tinting pops vibrantly
	var tunic_bot := Color("#d8d8d8")
	var tunic_top := Color("#ffffff")
	var head := Color("#f2d4b8")
	_add_cylinder(st, Vector3.ZERO, 0.036, 0.022, 0.105, 6, tunic_bot, tunic_top, true)
	_add_sphere(st, Vector3(0.0, 0.132, 0.0), Vector3(0.028, 0.028, 0.028), 6, 3, head.darkened(0.08), head)

	var mesh := _finish(st)
	_cache[key] = mesh
	return mesh


# ============================================================================
# PILLAR #1: INTER-GROUP INTERACTION 3D MODELS (Directional models face -Z)
# ============================================================================

static func get_caravan_cart_mesh() -> ArrayMesh:
	var key := "caravan_cart"
	if _cache.has(key):
		return _cache[key]

	var st := _begin()
	var wood := Color("#8c5c32")
	var wheel := Color("#4f311a")
	var cargo_a := Color("#e0b86c")
	var cargo_b := Color("#b86b35")
	# Bed & pull shafts facing -Z
	_add_box(st, Vector3(0.0, 0.062, 0.02), Vector3(0.11, 0.048, 0.17), wood)
	_add_box(st, Vector3(-0.035, 0.055, -0.105), Vector3(0.014, 0.014, 0.10), wood.darkened(0.1))
	_add_box(st, Vector3(0.035, 0.055, -0.105), Vector3(0.014, 0.014, 0.10), wood.darkened(0.1))
	# 4 symmetrical wheels
	var wheel_rot := Basis(Vector3(0, 0, 1), PI * 0.5)
	for sx in [-0.060, 0.076]:
		for sz in [-0.035, 0.075]:
			_add_cylinder(st, Vector3(sx, 0.036, sz), 0.036, 0.036, 0.016, 8, wheel, wheel.lightened(0.12), true, true, wheel_rot)
	# Cargo crates & grain sacks
	_add_box(st, Vector3(-0.018, 0.105, 0.045), Vector3(0.065, 0.052, 0.068), cargo_a)
	_add_sphere(st, Vector3(0.025, 0.102, -0.015), Vector3(0.042, 0.036, 0.045), 6, 3, cargo_b, cargo_b.lightened(0.12))

	var mesh := _finish(st)
	_cache[key] = mesh
	return mesh


static func get_tribute_cart_mesh() -> ArrayMesh:
	var key := "tribute_cart"
	if _cache.has(key):
		return _cache[key]

	var st := _begin()
	var dark_wood := Color("#4c2e4f")
	var gold := Color("#f5c242")
	var wheel := Color("#3b2618")
	_add_box(st, Vector3(0.0, 0.062, 0.02), Vector3(0.115, 0.046, 0.17), dark_wood)
	_add_box(st, Vector3(-0.036, 0.055, -0.105), Vector3(0.014, 0.014, 0.10), dark_wood)
	_add_box(st, Vector3(0.036, 0.055, -0.105), Vector3(0.014, 0.014, 0.10), dark_wood)
	var wheel_rot := Basis(Vector3(0, 0, 1), PI * 0.5)
	for sx in [-0.062, 0.078]:
		for sz in [-0.035, 0.075]:
			_add_cylinder(st, Vector3(sx, 0.036, sz), 0.036, 0.036, 0.016, 8, wheel, gold.darkened(0.25), true, true, wheel_rot)
	# Gleaming golden tribute chest
	_add_box(st, Vector3(0.0, 0.112, 0.02), Vector3(0.088, 0.064, 0.11), gold)
	_add_cylinder(st, Vector3(0.0, 0.144, 0.075), 0.044, 0.044, 0.11, 6, gold.darkened(0.08), gold.lightened(0.16), true, true, Basis(Vector3(1, 0, 0), -PI * 0.5))

	var mesh := _finish(st)
	_cache[key] = mesh
	return mesh


static func get_settler_wagon_mesh() -> ArrayMesh:
	var key := "settler_wagon"
	if _cache.has(key):
		return _cache[key]

	var st := _begin()
	var wood := Color("#7d5029")
	var wheel := Color("#4d2e16")
	var canvas := Color("#f7f2e4")
	_add_box(st, Vector3(0.0, 0.065, 0.02), Vector3(0.12, 0.048, 0.20), wood)
	_add_box(st, Vector3(-0.038, 0.058, -0.12), Vector3(0.014, 0.014, 0.10), wood)
	_add_box(st, Vector3(0.038, 0.058, -0.12), Vector3(0.014, 0.014, 0.10), wood)
	var wheel_rot := Basis(Vector3(0, 0, 1), PI * 0.5)
	for sx in [-0.066, 0.082]:
		for sz in [-0.045, 0.085]:
			_add_cylinder(st, Vector3(sx, 0.038, sz), 0.038, 0.038, 0.016, 8, wheel, wheel.lightened(0.1), true, true, wheel_rot)
	# Arched white canvas covered hood
	_add_box(st, Vector3(0.0, 0.105, 0.02), Vector3(0.115, 0.05, 0.19), canvas.darkened(0.06))
	_add_cylinder(st, Vector3(0.0, 0.125, 0.115), 0.058, 0.058, 0.19, 8, canvas.darkened(0.08), canvas, true, true, Basis(Vector3(1, 0, 0), -PI * 0.5))

	var mesh := _finish(st)
	_cache[key] = mesh
	return mesh


static func get_warband_unit_mesh() -> ArrayMesh:
	var key := "warband_unit"
	if _cache.has(key):
		return _cache[key]

	var st := _begin()
	# Bright neutral armor/shield so faction tinting pops, dark steel spear & helm accent
	var tunic := Color("#f5f5f5")
	var steel := Color("#cfd6de")
	var shaft := Color("#6e4726")
	_add_cylinder(st, Vector3.ZERO, 0.045, 0.030, 0.135, 6, tunic.darkened(0.14), tunic, true)
	_add_sphere(st, Vector3(0.0, 0.165, 0.0), Vector3(0.034, 0.036, 0.034), 6, 3, steel.darkened(0.12), steel)
	# Kite shield held forward-left (-Z, -X)
	_add_box(st, Vector3(-0.048, 0.095, -0.034), Vector3(0.018, 0.095, 0.062), tunic, Basis(Vector3(0, 1, 0), 0.35))
	# Raised spear facing forward-right (-Z, +X)
	var spear_rot := Basis(Vector3(1, 0, 0), -0.32)
	_add_cylinder(st, Vector3(0.048, 0.05, 0.01), 0.008, 0.007, 0.24, 5, shaft, shaft, false, false, spear_rot)
	_add_cylinder(st, Vector3(0.048, 0.05, 0.01) + spear_rot * Vector3(0.0, 0.24, 0.0), 0.018, 0.0, 0.055, 4, steel, Color.WHITE, false, false, spear_rot)

	var mesh := _finish(st)
	_cache[key] = mesh
	return mesh


static func get_raider_unit_mesh() -> ArrayMesh:
	var key := "raider_unit"
	if _cache.has(key):
		return _cache[key]

	var st := _begin()
	var body := Color("#f0f0f0")
	var blade := Color("#d4dbe3")
	var lean := Basis(Vector3(1, 0, 0), -0.22)
	_add_cylinder(st, Vector3.ZERO, 0.038, 0.025, 0.125, 6, body.darkened(0.15), body, true, false, lean)
	_add_sphere(st, Vector3(0.0, 0.15, -0.025), Vector3(0.030, 0.030, 0.030), 6, 3, body.darkened(0.22), body)
	# Round buckler + raised raiding blade
	_add_cylinder(st, Vector3(-0.045, 0.09, -0.04), 0.036, 0.036, 0.014, 7, body.darkened(0.12), body, true, true, Basis(Vector3(0, 0, 1), PI * 0.5))
	_add_box(st, Vector3(0.05, 0.135, -0.055), Vector3(0.016, 0.11, 0.036), blade, Basis(Vector3(1, 0, 0), -0.65))

	var mesh := _finish(st)
	_cache[key] = mesh
	return mesh


static func get_catapult_mesh() -> ArrayMesh:
	var key := "catapult"
	if _cache.has(key):
		return _cache[key]

	var st := _begin()
	var timber := Color("#784d27")
	var dark_wood := Color("#4f3017")
	var stone := Color("#b8b3ab")
	# Base frame + 4 small wheels facing -Z
	_add_box(st, Vector3(-0.065, 0.045, 0.0), Vector3(0.028, 0.036, 0.24), timber)
	_add_box(st, Vector3(0.065, 0.045, 0.0), Vector3(0.028, 0.036, 0.24), timber)
	_add_box(st, Vector3(0.0, 0.045, -0.09), Vector3(0.15, 0.032, 0.032), dark_wood)
	_add_box(st, Vector3(0.0, 0.045, 0.09), Vector3(0.15, 0.032, 0.032), dark_wood)
	var wheel_rot := Basis(Vector3(0, 0, 1), PI * 0.5)
	for sx in [-0.079, 0.097]:
		for sz in [-0.075, 0.075]:
			_add_cylinder(st, Vector3(sx, 0.032, sz), 0.032, 0.032, 0.018, 7, dark_wood, timber, true, true, wheel_rot)
	# Upright A-frame posts + crossbar
	_add_box(st, Vector3(-0.065, 0.125, -0.03), Vector3(0.024, 0.14, 0.028), timber)
	_add_box(st, Vector3(0.065, 0.125, -0.03), Vector3(0.024, 0.14, 0.028), timber)
	_add_box(st, Vector3(0.0, 0.18, -0.03), Vector3(0.16, 0.028, 0.032), dark_wood)
	# Cocked throwing arm + stone boulder in cup
	var arm_rot := Basis(Vector3(1, 0, 0), 0.72)
	_add_box(st, Vector3(0.0, 0.13, 0.04), Vector3(0.024, 0.024, 0.22), timber.lightened(0.08), arm_rot)
	_add_sphere(st, Vector3(0.0, 0.195, 0.115), Vector3(0.036, 0.034, 0.036), 6, 3, stone.darkened(0.15), stone)

	var mesh := _finish(st)
	_cache[key] = mesh
	return mesh


static func get_boulder_mesh() -> ArrayMesh:
	var key := "boulder"
	if _cache.has(key):
		return _cache[key]

	var st := _begin()
	_add_sphere(st, Vector3.ZERO, Vector3(0.065, 0.058, 0.062), 6, 4, Color("#736d68"), Color("#b8b2aa"))
	var mesh := _finish(st)
	_cache[key] = mesh
	return mesh


static func get_pact_arch_mesh() -> ArrayMesh:
	var key := "pact_arch"
	if _cache.has(key):
		return _cache[key]

	var st := _begin()
	var stone := Color("#e0d8c8")
	var gold := Color("#f0be48")
	var emerald := Color("#10b981")
	_add_box(st, Vector3(-0.13, 0.11, 0.0), Vector3(0.055, 0.22, 0.065), stone)
	_add_box(st, Vector3(0.13, 0.11, 0.0), Vector3(0.055, 0.22, 0.065), stone)
	_add_box(st, Vector3(0.0, 0.235, 0.0), Vector3(0.34, 0.055, 0.075), stone.lightened(0.06))
	_add_box(st, Vector3(0.0, 0.275, 0.0), Vector3(0.16, 0.032, 0.082), gold)
	_add_sphere(st, Vector3(0.0, 0.238, 0.0), Vector3(0.032, 0.032, 0.048), 6, 3, emerald, emerald.lightened(0.25))

	var mesh := _finish(st)
	_cache[key] = mesh
	return mesh


static func get_road_lantern_mesh() -> ArrayMesh:
	var key := "road_lantern"
	if _cache.has(key):
		return _cache[key]

	var st := _begin()
	var iron := Color("#333840")
	var glow := Color("#ffe07d")
	_add_cylinder(st, Vector3.ZERO, 0.015, 0.011, 0.21, 5, iron, iron.lightened(0.1), true)
	_add_box(st, Vector3(0.03, 0.20, 0.0), Vector3(0.065, 0.014, 0.014), iron)
	_add_box(st, Vector3(0.052, 0.168, 0.0), Vector3(0.034, 0.044, 0.034), glow)
	_add_cylinder(st, Vector3(0.052, 0.19, 0.0), 0.028, 0.0, 0.025, 4, iron, iron, false, true, Basis.IDENTITY, PI * 0.25)

	var mesh := _finish(st)
	_cache[key] = mesh
	return mesh


static func get_barricade_mesh() -> ArrayMesh:
	var key := "barricade"
	if _cache.has(key):
		return _cache[key]

	var st := _begin()
	var wood := Color("#6b4426")
	var spike := Color("#a87b4c")
	_add_box(st, Vector3(0.0, 0.065, 0.0), Vector3(0.42, 0.032, 0.032), wood)
	for i in range(4):
		var px := lerpf(-0.16, 0.16, float(i) / 3.0)
		var r_a := Basis(Vector3(1, 0, 0), 0.62)
		var r_b := Basis(Vector3(1, 0, 0), -0.62)
		_add_cylinder(st, Vector3(px, 0.0, -0.05), 0.016, 0.004, 0.17, 5, wood, spike, false, false, r_a)
		_add_cylinder(st, Vector3(px, 0.0, 0.05), 0.016, 0.004, 0.17, 5, wood, spike, false, false, r_b)

	var mesh := _finish(st)
	_cache[key] = mesh
	return mesh


static func get_bridge_segment_mesh() -> ArrayMesh:
	var key := "bridge_segment"
	if _cache.has(key):
		return _cache[key]

	# Arched timber bridge spanning Z in [-0.5, 0.5]
	var st := _begin()
	var plank := Color("#a37143")
	var beam := Color("#5c3a1e")
	var segs := 6
	for i in range(segs):
		var t0 := float(i) / float(segs)
		var t1 := float(i + 1) / float(segs)
		var tm := (t0 + t1) * 0.5
		var z := lerpf(-0.5, 0.5, tm)
		var arch_y := sin(tm * PI) * 0.10
		var tilt := cos(tm * PI) * 0.24
		var rot := Basis(Vector3(1, 0, 0), -tilt)
		_add_box(st, Vector3(0.0, arch_y + 0.018, z), Vector3(0.24, 0.028, 0.155), plank if i % 2 == 0 else plank.darkened(0.08), rot)
		# Side guardrails
		_add_box(st, Vector3(-0.115, arch_y + 0.068, z), Vector3(0.018, 0.022, 0.175), beam, rot)
		_add_box(st, Vector3(0.115, arch_y + 0.068, z), Vector3(0.018, 0.022, 0.175), beam, rot)
	# Support pilings descending into water
	for pz in [-0.36, 0.0, 0.36]:
		for px in [-0.105, 0.105]:
			_add_cylinder(st, Vector3(px, -0.35, pz), 0.022, 0.020, 0.48, 5, beam.darkened(0.18), beam, true)

	var mesh := _finish(st)
	_cache[key] = mesh
	return mesh


static func get_crown_tether_mesh() -> ArrayMesh:
	var key := "crown_tether"
	if _cache.has(key):
		return _cache[key]

	var st := _begin()
	var white_gold := Color("#ffe985")
	var band_col := Color("#d9a326")
	var velvet := Color("#7e22ce")
	_add_cylinder(st, Vector3.ZERO, 0.115, 0.135, 0.062, 10, band_col, white_gold, true, true)
	_add_sphere(st, Vector3(0.0, 0.055, 0.0), Vector3(0.105, 0.052, 0.105), 10, 4, velvet.darkened(0.12), velvet, true)
	for i in range(5):
		var a := TAU * float(i) / 5.0
		var p := Vector3(cos(a) * 0.118, 0.056, sin(a) * 0.118)
		_add_cylinder(st, p, 0.032, 0.0, 0.078, 4, band_col, Color.WHITE, false)
		_add_sphere(st, p + Vector3(0.0, 0.082, 0.0), Vector3(0.018, 0.018, 0.018), 5, 3, white_gold, Color.WHITE)

	var mesh := _finish(st)
	_cache[key] = mesh
	return mesh


static func get_shield_dome_mesh() -> ArrayMesh:
	var key := "shield_dome"
	if _cache.has(key):
		return _cache[key]

	var st := _begin()
	_add_sphere(st, Vector3.ZERO, Vector3(0.58, 0.44, 0.58), 16, 7, Color(0.85, 0.96, 1.0), Color.WHITE, true)
	var mesh := _finish(st)
	_cache[key] = mesh
	return mesh


static func get_boundary_post_mesh() -> ArrayMesh:
	var key := "boundary_post"
	if _cache.has(key):
		return _cache[key]

	var st := _begin()
	# Bright neutral obelisk so faction color tints it crisply
	_add_cylinder(st, Vector3.ZERO, 0.036, 0.026, 0.13, 4, Color("#cccccc"), Color("#f5f5f5"), false, false, Basis.IDENTITY, PI * 0.25)
	_add_cylinder(st, Vector3(0.0, 0.13, 0.0), 0.026, 0.0, 0.05, 4, Color("#f5f5f5"), Color.WHITE, false, false, Basis.IDENTITY, PI * 0.25)

	var mesh := _finish(st)
	_cache[key] = mesh
	return mesh


static func get_orb_mesh() -> ArrayMesh:
	var key := "orb"
	if _cache.has(key):
		return _cache[key]

	var st := _begin()
	_add_sphere(st, Vector3.ZERO, Vector3(0.08, 0.08, 0.08), 8, 5, Color(0.92, 0.92, 0.92), Color.WHITE)
	var mesh := _finish(st)
	_cache[key] = mesh
	return mesh


static func get_tactical_arrowhead_mesh() -> ArrayMesh:
	var key := "tactical_arrowhead"
	if _cache.has(key):
		return _cache[key]

	# Crisp beveled 3D strategy arrowhead pointing -Z (width ~0.25, length ~0.30, thickness ~0.06).
	# Bright neutral vertex shading so StandardMaterial3D.albedo_color tints cleanly.
	var st := _begin()
	var top_ridge := Color("#ffffff")
	var top_edge := Color("#eaeaea")
	var side_top := Color("#d2d2d2")
	var side_bot := Color("#9c9c9c")
	var bot_col := Color("#888888")

	var r_top := Vector3(0.0, 0.036, -0.015)
	var a_t := Vector3(0.0, 0.006, -0.170)
	var b_t := Vector3(0.125, 0.006, 0.130)
	var c_t := Vector3(0.0, 0.018, 0.065)
	var d_t := Vector3(-0.125, 0.006, 0.130)

	var a_b := Vector3(0.0, -0.024, -0.155)
	var b_b := Vector3(0.115, -0.024, 0.122)
	var c_b := Vector3(0.0, -0.024, 0.060)
	var d_b := Vector3(-0.115, -0.024, 0.122)

	# 4 beveled upper crown facets (clockwise viewed from +Y)
	_tri(st, r_top, a_t, b_t, top_ridge, top_edge, top_edge)
	_tri(st, r_top, b_t, c_t, top_ridge, top_edge, top_edge.darkened(0.04))
	_tri(st, r_top, c_t, d_t, top_ridge, top_edge.darkened(0.04), top_edge)
	_tri(st, r_top, d_t, a_t, top_ridge, top_edge, top_edge)

	# 4 beveled perimeter side skirts
	_quad(st, a_t, a_b, b_b, b_t, side_top, side_bot, side_bot, side_top)
	_quad(st, b_t, b_b, c_b, c_t, side_top, side_bot, side_bot, side_top)
	_quad(st, c_t, c_b, d_b, d_t, side_top, side_bot, side_bot, side_top)
	_quad(st, d_t, d_b, a_b, a_t, side_top, side_bot, side_bot, side_top)

	# Bottom cap (clockwise viewed from -Y)
	_tri(st, a_b, d_b, c_b, bot_col, bot_col, bot_col)
	_tri(st, a_b, c_b, b_b, bot_col, bot_col, bot_col)

	var mesh := _finish(st)
	_cache[key] = mesh
	return mesh


static func get_envoy_figure_mesh() -> ArrayMesh:
	var key := "envoy_figure"
	if _cache.has(key):
		return _cache[key]

	# Robed diplomatic herald (~0.34u tall, facing -Z) holding brass staff with golden olive crest & scroll.
	var st := _begin()
	var robe_bot := Color("#ded8cc")
	var robe_top := Color("#f7f4ec")
	var mantle := Color("#ffffff")
	var gold := Color("#f2c249")
	var brass := Color("#c79332")
	var skin := Color("#f0cfb0")
	var parchment := Color("#fff7dc")
	var seal := Color("#dc2626")

	# Flowing diplomatic robe, waist sash & shoulder mantle
	_add_cylinder(st, Vector3.ZERO, 0.056, 0.032, 0.200, 7, robe_bot, robe_top, true)
	_add_cylinder(st, Vector3(0.0, 0.110, 0.0), 0.046, 0.044, 0.022, 7, brass, gold, false)
	_add_cylinder(st, Vector3(0.0, 0.168, 0.0), 0.052, 0.030, 0.048, 7, mantle.darkened(0.08), mantle, true)

	# Head & golden diplomat circlet
	_add_sphere(st, Vector3(0.0, 0.242, 0.0), Vector3(0.033, 0.034, 0.033), 6, 3, skin.darkened(0.10), skin)
	_add_cylinder(st, Vector3(0.0, 0.252, 0.0), 0.035, 0.035, 0.013, 7, brass, gold, false)

	# Tall brass staff on right (+X) crowned with golden olive/sunburst crest (~0.345u)
	var staff_x := 0.058
	var staff_z := -0.016
	_add_cylinder(st, Vector3(staff_x, 0.0, staff_z), 0.010, 0.008, 0.298, 6, brass.darkened(0.12), brass, true)
	_add_cylinder(st, Vector3(staff_x, 0.296, staff_z), 0.020, 0.0, 0.048, 4, gold, Color("#fff3b0"), false, true)
	_add_box(st, Vector3(staff_x - 0.020, 0.312, staff_z), Vector3(0.034, 0.012, 0.010), gold, Basis(Vector3(0, 0, 1), -0.45))
	_add_box(st, Vector3(staff_x + 0.020, 0.312, staff_z), Vector3(0.034, 0.012, 0.010), gold, Basis(Vector3(0, 0, 1), 0.45))

	# Rolled golden diplomatic scroll held forward-left (-X, -Z)
	var scroll_rot := Basis(Vector3(0, 0, 1), PI * 0.5) * Basis(Vector3(0, 1, 0), 0.30)
	_add_cylinder(st, Vector3(-0.020, 0.145, -0.042), 0.016, 0.016, 0.072, 6, parchment.darkened(0.08), parchment, true, true, scroll_rot)
	_add_sphere(st, Vector3(-0.052, 0.145, -0.056), Vector3(0.012, 0.012, 0.012), 5, 3, seal.darkened(0.10), seal)

	var mesh := _finish(st)
	_cache[key] = mesh
	return mesh


static func get_standard_bearer_mesh() -> ArrayMesh:
	var key := "standard_bearer"
	if _cache.has(key):
		return _cache[key]

	# Marching warband leader (~0.42u tall, facing -Z) carrying a tall vertical faction war banner.
	var st := _begin()
	var tunic := Color("#f5f5f5")
	var steel := Color("#cfd6de")
	var shaft := Color("#6e4726")
	var gold := Color("#f0c451")
	var banner := Color("#ffffff")

	# Armored soldier body, crested steel helm & forward-left kite shield
	_add_cylinder(st, Vector3.ZERO, 0.048, 0.032, 0.145, 6, tunic.darkened(0.14), tunic, true)
	_add_sphere(st, Vector3(0.0, 0.175, 0.0), Vector3(0.036, 0.038, 0.036), 6, 3, steel.darkened(0.12), steel)
	_add_box(st, Vector3(0.0, 0.214, -0.004), Vector3(0.014, 0.024, 0.062), banner)
	_add_box(st, Vector3(-0.052, 0.100, -0.036), Vector3(0.018, 0.100, 0.066), tunic, Basis(Vector3(0, 1, 0), 0.35))

	# Tall vertical war standard pole (+X) reaching ~0.425u with golden spear finial
	var pole_x := 0.054
	var pole_z := -0.012
	_add_cylinder(st, Vector3(pole_x, 0.0, pole_z), 0.010, 0.008, 0.388, 6, shaft.darkened(0.12), shaft, true)
	_add_cylinder(st, Vector3(pole_x, 0.386, pole_z), 0.018, 0.0, 0.042, 4, gold.darkened(0.10), Color("#fff4b8"), false, true)
	_add_box(st, Vector3(pole_x, 0.365, pole_z + 0.075), Vector3(0.018, 0.014, 0.165), shaft.lightened(0.08))

	# Vertical trailing war banner cloth (bright white so faction albedo tint pops cleanly)
	_add_box(st, Vector3(pole_x, 0.300, pole_z + 0.052), Vector3(0.014, 0.124, 0.095), banner, Basis(Vector3(0, 1, 0), 0.08))
	_add_box(st, Vector3(pole_x + 0.008, 0.302, pole_z + 0.128), Vector3(0.012, 0.104, 0.072), banner.darkened(0.05), Basis(Vector3(0, 1, 0), -0.14))

	var mesh := _finish(st)
	_cache[key] = mesh
	return mesh
