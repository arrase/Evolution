class_name EvoMeshPrimitives
extends RefCounted

# Central procedural geometry builders, MultiMesh/material factories, and GPU resource cache.
# Scale convention: HEX_RADIUS = 1.0, ground plane at Y = 0.0.
# Directional moving/path models face -Z (Godot canonical forward for Basis.looking_at).

static var _cache: Dictionary = {}
static var _water_ripple_tex: ImageTexture = null


static func clear_cache() -> void:
	_cache.clear()
	_water_ripple_tex = null


static func get_water_ripple_texture() -> ImageTexture:
	if _water_ripple_tex != null:
		return _water_ripple_tex

	const SIZE: int = 128
	var noise := FastNoiseLite.new()
	noise.seed = 4219
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.045
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 4
	noise.fractal_lacunarity = 2.05
	noise.fractal_gain = 0.48

	var h_img := noise.get_seamless_image(SIZE, SIZE, false, false, 0.15)
	var raw := h_img.get_data()
	var out := PackedByteArray()
	out.resize(SIZE * SIZE * 4)
	var mask := SIZE - 1

	for y in range(SIZE):
		var ym := ((y - 1) & mask) * SIZE
		var y0 := y * SIZE
		var yp := ((y + 1) & mask) * SIZE
		for x in range(SIZE):
			var xm := (x - 1) & mask
			var xp := (x + 1) & mask
			var h_c := float(raw[y0 + x]) / 255.0
			var dh_dx := (float(raw[y0 + xp]) - float(raw[y0 + xm])) * (0.5 / 255.0)
			var dh_dy := (float(raw[yp + x]) - float(raw[ym + x])) * (0.5 / 255.0)
			var gx := clampf(dh_dx * 4.5, -1.0, 1.0)
			var gy := clampf(dh_dy * 4.5, -1.0, 1.0)
			var idx := (y0 + x) * 4
			out[idx] = clampi(roundi((0.5 + 0.5 * gx) * 255.0), 0, 255)
			out[idx + 1] = clampi(roundi((0.5 + 0.5 * gy) * 255.0), 0, 255)
			out[idx + 2] = clampi(roundi(h_c * 255.0), 0, 255)
			out[idx + 3] = 255

	var packed := Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGBA8, out)
	packed.generate_mipmaps()
	_water_ripple_tex = ImageTexture.create_from_image(packed)
	return _water_ripple_tex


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


static func make_multimesh_node(
	node_name: String,
	mesh: ArrayMesh,
	mat: Material,
	use_colors: bool = false,
	casts_shadow: bool = true,
	use_custom_data: bool = false
) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = use_colors
	mm.use_custom_data = use_custom_data
	mm.mesh = mesh
	mm.instance_count = 0

	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if casts_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visible = false
	return mmi


static func apply_multimesh_transforms(
	mmi: MultiMeshInstance3D,
	xforms: Array,
	colors: Array[Color] = []
) -> void:
	var mm := mmi.multimesh
	if xforms.is_empty():
		mm.instance_count = 0
		mmi.visible = false
		return
	mm.instance_count = xforms.size()
	var write_colors := mm.use_colors and not colors.is_empty()
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i] as Transform3D)
		if write_colors:
			mm.set_instance_color(i, colors[i])
	mmi.visible = true


# ============================================================================
# PRIMITIVE GEOMETRY BUILDERS (Godot clockwise front-face winding)
# ============================================================================

static func begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func finish(st: SurfaceTool) -> ArrayMesh:
	st.generate_normals()
	return st.commit()


static func tri(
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


static func quad(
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
	tri(st, p0, p1, p2, c0, c1, c2, uv0, uv1, uv2)
	tri(st, p0, p2, p3, c0, c2, c3, uv0, uv2, uv3)


static func tri_uv2(
	st: SurfaceTool,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	ca: Color,
	cb: Color,
	cc: Color,
	uva: Vector2,
	uvb: Vector2,
	uvc: Vector2,
	uv2: Vector2
) -> void:
	st.set_color(ca)
	st.set_uv(uva)
	st.set_uv2(uv2)
	st.add_vertex(a)
	st.set_color(cb)
	st.set_uv(uvb)
	st.set_uv2(uv2)
	st.add_vertex(b)
	st.set_color(cc)
	st.set_uv(uvc)
	st.set_uv2(uv2)
	st.add_vertex(c)


static func quad_uv2(
	st: SurfaceTool,
	p0: Vector3,
	p1: Vector3,
	p2: Vector3,
	p3: Vector3,
	c0: Color,
	c1: Color,
	c2: Color,
	c3: Color,
	uv0: Vector2,
	uv1: Vector2,
	uv2_p: Vector2,
	uv3: Vector2,
	uv2_meta: Vector2
) -> void:
	tri_uv2(st, p0, p1, p2, c0, c1, c2, uv0, uv1, uv2_p, uv2_meta)
	tri_uv2(st, p0, p2, p3, c0, c2, c3, uv0, uv2_p, uv3, uv2_meta)


static func add_box(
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

	quad(st, v010, v110, v111, v011, top_col, top_col, top_col, top_col) # +Y
	quad(st, v001, v101, v100, v000, bot_col, bot_col, bot_col, bot_col) # -Y
	quad(st, v011, v111, v101, v001, side_top, side_top, side_bot, side_bot) # +Z
	quad(st, v110, v010, v000, v100, side_top, side_top, side_bot, side_bot) # -Z
	quad(st, v111, v110, v100, v101, side_top, side_top, side_bot, side_bot) # +X
	quad(st, v010, v011, v001, v000, side_top, side_top, side_bot, side_bot) # -X


static func add_cylinder(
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
			quad(st, top_pts[n], top_pts[i], bot_pts[i], bot_pts[n], col_top, col_top, col_bot, col_bot)
			if cap_top:
				tri(st, c_top_mid, top_pts[i], top_pts[n], cap_top_col, cap_top_col, cap_top_col)
		else:
			tri(st, c_top_mid, bot_pts[i], bot_pts[n], cap_top_col, col_bot, col_bot)
		if cap_bot and r_bot > 0.0005:
			tri(st, c_bot_mid, bot_pts[n], bot_pts[i], cap_bot_col, cap_bot_col, cap_bot_col)


static func add_sphere(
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
				tri(st, b0, t1, t0, c0, c1, c1, Vector2(u0, v0), Vector2(u1, v1), Vector2(u0, v1))
			elif r_i == rings - 1:
				tri(st, t0, b0, b1, c1, c0, c0, Vector2(u0, v1), Vector2(u0, v0), Vector2(u1, v0))
			else:
				quad(
					st,
					t1, t0, b0, b1,
					c1, c1, c0, c0,
					Vector2(u1, v1), Vector2(u0, v1), Vector2(u0, v0), Vector2(u1, v0)
				)


static func add_pitched_roof(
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

	var fl := base_center + Vector3(-hx, 0.0, hz)
	var fr := base_center + Vector3(hx, 0.0, hz)
	var br := base_center + Vector3(hx, 0.0, -hz)
	var bl := base_center + Vector3(-hx, 0.0, -hz)
	if ridge_along_z:
		var rf := base_center + Vector3(0.0, roof_h, hz)
		var rb := base_center + Vector3(0.0, roof_h, -hz)
		quad(st, rf, rb, br, fr, top_col, top_col, bot_col, bot_col) # +X slope
		quad(st, rb, rf, fl, bl, top_col, top_col, bot_col, bot_col) # -X slope
		tri(st, rf, fr, fl, col_gable, gab_bot, gab_bot) # +Z gable
		tri(st, rb, bl, br, col_gable, gab_bot, gab_bot) # -Z gable
	else:
		var rl := base_center + Vector3(-hx, roof_h, 0.0)
		var rr := base_center + Vector3(hx, roof_h, 0.0)
		quad(st, rl, rr, fr, fl, top_col, top_col, bot_col, bot_col) # +Z slope
		quad(st, rr, rl, bl, br, top_col, top_col, bot_col, bot_col) # -Z slope
		tri(st, rr, br, fr, col_gable, gab_bot, gab_bot) # +X gable
		tri(st, rl, fl, bl, col_gable, gab_bot, gab_bot) # -X gable


static func get_ring_mesh(
	inner_r: float,
	outer_r: float,
	height: float,
	segs: int,
	angle_offset: float = 0.0
) -> ArrayMesh:
	var key := "ring_%.3f_%.3f_%.3f_%d_%.3f" % [inner_r, outer_r, height, segs, angle_offset]
	if _cache.has(key):
		return _cache[key]

	var st := begin()
	var white := Color.WHITE
	for i in range(segs):
		var a0 := angle_offset + TAU * float(i) / float(segs)
		var a1 := angle_offset + TAU * float((i + 1) % segs) / float(segs)
		var in0 := Vector3(cos(a0) * inner_r, height, sin(a0) * inner_r)
		var in1 := Vector3(cos(a1) * inner_r, height, sin(a1) * inner_r)
		var out0 := Vector3(cos(a0) * outer_r, 0.0, sin(a0) * outer_r)
		var out1 := Vector3(cos(a1) * outer_r, 0.0, sin(a1) * outer_r)
		tri(st, in0, out0, out1, white, white, white)
		tri(st, in0, out1, in1, white, white, white)

	var mesh := finish(st)
	_cache[key] = mesh
	return mesh


static func get_hex_bevel_ring_mesh(r_in: float, r_mid: float, r_out: float, height: float) -> ArrayMesh:
	var key := "hex_bevel_ring_%.3f_%.3f_%.3f_%.3f" % [r_in, r_mid, r_out, height]
	if _cache.has(key):
		return _cache[key]

	var st := begin()
	var p_in := EvoWorldCoords.hex_corners_xz(Vector3.ZERO, r_in)
	var p_mid := EvoWorldCoords.hex_corners_xz(Vector3(0.0, height, 0.0), r_mid)
	var p_out := EvoWorldCoords.hex_corners_xz(Vector3.ZERO, r_out)
	var c_peak := Color.WHITE
	var c_edge := Color(0.84, 0.84, 0.84, 0.90)

	for i in range(6):
		var n := (i + 1) % 6
		quad(st, p_in[n], p_in[i], p_mid[i], p_mid[n], c_edge, c_edge, c_peak, c_peak)
		quad(st, p_mid[n], p_mid[i], p_out[i], p_out[n], c_peak, c_peak, c_edge, c_edge)

	var mesh := finish(st)
	_cache[key] = mesh
	return mesh
