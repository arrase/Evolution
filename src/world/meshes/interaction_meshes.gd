class_name EvoInteractionMeshes
extends RefCounted

# Inter-group interaction 3D models (directional moving models face -Z) and tactical FX meshes.


static func get_caravan_cart_mesh() -> ArrayMesh:
	var key := "caravan_cart"
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	var wood := Color("#8c5c32")
	var wheel := Color("#4f311a")
	var cargo_a := Color("#e0b86c")
	var cargo_b := Color("#b86b35")
	EvoMeshPrimitives.add_box(st, Vector3(0.0, 0.062, 0.02), Vector3(0.11, 0.048, 0.17), wood)
	EvoMeshPrimitives.add_box(st, Vector3(-0.035, 0.055, -0.105), Vector3(0.014, 0.014, 0.10), wood.darkened(0.1))
	EvoMeshPrimitives.add_box(st, Vector3(0.035, 0.055, -0.105), Vector3(0.014, 0.014, 0.10), wood.darkened(0.1))
	var wheel_rot := Basis(Vector3(0, 0, 1), PI * 0.5)
	for sx in [-0.060, 0.076]:
		for sz in [-0.035, 0.075]:
			EvoMeshPrimitives.add_cylinder(st, Vector3(sx, 0.036, sz), 0.036, 0.036, 0.016, 8, wheel, wheel.lightened(0.12), true, true, wheel_rot)
	EvoMeshPrimitives.add_box(st, Vector3(-0.018, 0.105, 0.045), Vector3(0.065, 0.052, 0.068), cargo_a)
	EvoMeshPrimitives.add_sphere(st, Vector3(0.025, 0.102, -0.015), Vector3(0.042, 0.036, 0.045), 6, 3, cargo_b, cargo_b.lightened(0.12))

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_tribute_cart_mesh() -> ArrayMesh:
	var key := "tribute_cart"
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	var dark_wood := Color("#4c2e4f")
	var gold := Color("#f5c242")
	var wheel := Color("#3b2618")
	EvoMeshPrimitives.add_box(st, Vector3(0.0, 0.062, 0.02), Vector3(0.115, 0.046, 0.17), dark_wood)
	EvoMeshPrimitives.add_box(st, Vector3(-0.036, 0.055, -0.105), Vector3(0.014, 0.014, 0.10), dark_wood)
	EvoMeshPrimitives.add_box(st, Vector3(0.036, 0.055, -0.105), Vector3(0.014, 0.014, 0.10), dark_wood)
	var wheel_rot := Basis(Vector3(0, 0, 1), PI * 0.5)
	for sx in [-0.062, 0.078]:
		for sz in [-0.035, 0.075]:
			EvoMeshPrimitives.add_cylinder(st, Vector3(sx, 0.036, sz), 0.036, 0.036, 0.016, 8, wheel, gold.darkened(0.25), true, true, wheel_rot)
	EvoMeshPrimitives.add_box(st, Vector3(0.0, 0.112, 0.02), Vector3(0.088, 0.064, 0.11), gold)
	EvoMeshPrimitives.add_cylinder(st, Vector3(0.0, 0.144, 0.075), 0.044, 0.044, 0.11, 6, gold.darkened(0.08), gold.lightened(0.16), true, true, Basis(Vector3(1, 0, 0), -PI * 0.5))

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_settler_wagon_mesh() -> ArrayMesh:
	var key := "settler_wagon"
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	var wood := Color("#7d5029")
	var wheel := Color("#4d2e16")
	var canvas := Color("#f7f2e4")
	EvoMeshPrimitives.add_box(st, Vector3(0.0, 0.065, 0.02), Vector3(0.12, 0.048, 0.20), wood)
	EvoMeshPrimitives.add_box(st, Vector3(-0.038, 0.058, -0.12), Vector3(0.014, 0.014, 0.10), wood)
	EvoMeshPrimitives.add_box(st, Vector3(0.038, 0.058, -0.12), Vector3(0.014, 0.014, 0.10), wood)
	var wheel_rot := Basis(Vector3(0, 0, 1), PI * 0.5)
	for sx in [-0.066, 0.082]:
		for sz in [-0.045, 0.085]:
			EvoMeshPrimitives.add_cylinder(st, Vector3(sx, 0.038, sz), 0.038, 0.038, 0.016, 8, wheel, wheel.lightened(0.1), true, true, wheel_rot)
	EvoMeshPrimitives.add_box(st, Vector3(0.0, 0.105, 0.02), Vector3(0.115, 0.05, 0.19), canvas.darkened(0.06))
	EvoMeshPrimitives.add_cylinder(st, Vector3(0.0, 0.125, 0.115), 0.058, 0.058, 0.19, 8, canvas.darkened(0.08), canvas, true, true, Basis(Vector3(1, 0, 0), -PI * 0.5))

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_warband_unit_mesh() -> ArrayMesh:
	var key := "warband_unit"
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	var tunic := Color("#f5f5f5")
	var steel := Color("#cfd6de")
	var shaft := Color("#6e4726")
	EvoMeshPrimitives.add_cylinder(st, Vector3.ZERO, 0.045, 0.030, 0.135, 6, tunic.darkened(0.14), tunic, true)
	EvoMeshPrimitives.add_sphere(st, Vector3(0.0, 0.165, 0.0), Vector3(0.034, 0.036, 0.034), 6, 3, steel.darkened(0.12), steel)
	EvoMeshPrimitives.add_box(st, Vector3(-0.048, 0.095, -0.034), Vector3(0.018, 0.095, 0.062), tunic, Basis(Vector3(0, 1, 0), 0.35))
	var spear_rot := Basis(Vector3(1, 0, 0), -0.32)
	EvoMeshPrimitives.add_cylinder(st, Vector3(0.048, 0.05, 0.01), 0.008, 0.007, 0.24, 5, shaft, shaft, false, false, spear_rot)
	EvoMeshPrimitives.add_cylinder(st, Vector3(0.048, 0.05, 0.01) + spear_rot * Vector3(0.0, 0.24, 0.0), 0.018, 0.0, 0.055, 4, steel, Color.WHITE, false, false, spear_rot)

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_raider_unit_mesh() -> ArrayMesh:
	var key := "raider_unit"
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	var body := Color("#f0f0f0")
	var blade := Color("#d4dbe3")
	var lean := Basis(Vector3(1, 0, 0), -0.22)
	EvoMeshPrimitives.add_cylinder(st, Vector3.ZERO, 0.038, 0.025, 0.125, 6, body.darkened(0.15), body, true, false, lean)
	EvoMeshPrimitives.add_sphere(st, Vector3(0.0, 0.15, -0.025), Vector3(0.030, 0.030, 0.030), 6, 3, body.darkened(0.22), body)
	EvoMeshPrimitives.add_cylinder(st, Vector3(-0.045, 0.09, -0.04), 0.036, 0.036, 0.014, 7, body.darkened(0.12), body, true, true, Basis(Vector3(0, 0, 1), PI * 0.5))
	EvoMeshPrimitives.add_box(st, Vector3(0.05, 0.135, -0.055), Vector3(0.016, 0.11, 0.036), blade, Basis(Vector3(1, 0, 0), -0.65))

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_catapult_mesh() -> ArrayMesh:
	var key := "catapult"
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	var timber := Color("#784d27")
	var dark_wood := Color("#4f3017")
	var stone := Color("#b8b3ab")
	EvoMeshPrimitives.add_box(st, Vector3(-0.065, 0.045, 0.0), Vector3(0.028, 0.036, 0.24), timber)
	EvoMeshPrimitives.add_box(st, Vector3(0.065, 0.045, 0.0), Vector3(0.028, 0.036, 0.24), timber)
	EvoMeshPrimitives.add_box(st, Vector3(0.0, 0.045, -0.09), Vector3(0.15, 0.032, 0.032), dark_wood)
	EvoMeshPrimitives.add_box(st, Vector3(0.0, 0.045, 0.09), Vector3(0.15, 0.032, 0.032), dark_wood)
	var wheel_rot := Basis(Vector3(0, 0, 1), PI * 0.5)
	for sx in [-0.079, 0.097]:
		for sz in [-0.075, 0.075]:
			EvoMeshPrimitives.add_cylinder(st, Vector3(sx, 0.032, sz), 0.032, 0.032, 0.018, 7, dark_wood, timber, true, true, wheel_rot)
	EvoMeshPrimitives.add_box(st, Vector3(-0.065, 0.125, -0.03), Vector3(0.024, 0.14, 0.028), timber)
	EvoMeshPrimitives.add_box(st, Vector3(0.065, 0.125, -0.03), Vector3(0.024, 0.14, 0.028), timber)
	EvoMeshPrimitives.add_box(st, Vector3(0.0, 0.18, -0.03), Vector3(0.16, 0.028, 0.032), dark_wood)
	var arm_rot := Basis(Vector3(1, 0, 0), 0.72)
	EvoMeshPrimitives.add_box(st, Vector3(0.0, 0.13, 0.04), Vector3(0.024, 0.024, 0.22), timber.lightened(0.08), arm_rot)
	EvoMeshPrimitives.add_sphere(st, Vector3(0.0, 0.195, 0.115), Vector3(0.036, 0.034, 0.036), 6, 3, stone.darkened(0.15), stone)

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_boulder_mesh() -> ArrayMesh:
	var key := "boulder"
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	EvoMeshPrimitives.add_sphere(st, Vector3.ZERO, Vector3(0.065, 0.058, 0.062), 6, 4, Color("#736d68"), Color("#b8b2aa"))
	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_pact_arch_mesh() -> ArrayMesh:
	var key := "pact_arch"
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	var stone := Color("#dcd3c2")
	var gold := Color("#f0be48")
	var emerald := Color("#12b8a6")
	EvoMeshPrimitives.add_box(st, Vector3(-0.13, 0.11, 0.0), Vector3(0.055, 0.22, 0.065), stone)
	EvoMeshPrimitives.add_box(st, Vector3(0.13, 0.11, 0.0), Vector3(0.055, 0.22, 0.065), stone)
	EvoMeshPrimitives.add_box(st, Vector3(0.0, 0.235, 0.0), Vector3(0.34, 0.055, 0.075), stone.lightened(0.06))
	EvoMeshPrimitives.add_box(st, Vector3(0.0, 0.275, 0.0), Vector3(0.16, 0.032, 0.082), gold)
	EvoMeshPrimitives.add_sphere(st, Vector3(0.0, 0.238, 0.0), Vector3(0.032, 0.032, 0.048), 6, 3, emerald, emerald.lightened(0.25))

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_road_lantern_mesh() -> ArrayMesh:
	var key := "road_lantern"
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	var iron := Color("#333840")
	var glow := Color("#ffe07d")
	EvoMeshPrimitives.add_cylinder(st, Vector3.ZERO, 0.015, 0.011, 0.21, 5, iron, iron.lightened(0.1), true)
	EvoMeshPrimitives.add_box(st, Vector3(0.03, 0.20, 0.0), Vector3(0.065, 0.014, 0.014), iron)
	EvoMeshPrimitives.add_box(st, Vector3(0.052, 0.168, 0.0), Vector3(0.034, 0.044, 0.034), glow)
	EvoMeshPrimitives.add_cylinder(st, Vector3(0.052, 0.19, 0.0), 0.028, 0.0, 0.025, 4, iron, iron, false, true, Basis.IDENTITY, PI * 0.25)

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_barricade_mesh() -> ArrayMesh:
	var key := "barricade"
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	var wood := Color("#6b4426")
	var spike := Color("#a87b4c")
	EvoMeshPrimitives.add_box(st, Vector3(0.0, 0.065, 0.0), Vector3(0.42, 0.032, 0.032), wood)
	for i in range(4):
		var px := lerpf(-0.16, 0.16, float(i) / 3.0)
		var r_a := Basis(Vector3(1, 0, 0), 0.62)
		var r_b := Basis(Vector3(1, 0, 0), -0.62)
		EvoMeshPrimitives.add_cylinder(st, Vector3(px, 0.0, -0.05), 0.016, 0.004, 0.17, 5, wood, spike, false, false, r_a)
		EvoMeshPrimitives.add_cylinder(st, Vector3(px, 0.0, 0.05), 0.016, 0.004, 0.17, 5, wood, spike, false, false, r_b)

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_bridge_segment_mesh() -> ArrayMesh:
	var key := "bridge_segment"
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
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
		EvoMeshPrimitives.add_box(st, Vector3(0.0, arch_y + 0.018, z), Vector3(0.24, 0.028, 0.155), plank if i % 2 == 0 else plank.darkened(0.08), rot)
		EvoMeshPrimitives.add_box(st, Vector3(-0.115, arch_y + 0.068, z), Vector3(0.018, 0.022, 0.175), beam, rot)
		EvoMeshPrimitives.add_box(st, Vector3(0.115, arch_y + 0.068, z), Vector3(0.018, 0.022, 0.175), beam, rot)
	for pz in [-0.36, 0.0, 0.36]:
		for px in [-0.105, 0.105]:
			EvoMeshPrimitives.add_cylinder(st, Vector3(px, -0.35, pz), 0.022, 0.020, 0.48, 5, beam.darkened(0.18), beam, true)

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_crown_tether_mesh() -> ArrayMesh:
	var key := "crown_tether"
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	var white_gold := Color("#ffe985")
	var band_col := Color("#d9a326")
	var velvet := Color("#7e22ce")
	EvoMeshPrimitives.add_cylinder(st, Vector3.ZERO, 0.115, 0.135, 0.062, 10, band_col, white_gold, true, true)
	EvoMeshPrimitives.add_sphere(st, Vector3(0.0, 0.055, 0.0), Vector3(0.105, 0.052, 0.105), 10, 4, velvet.darkened(0.12), velvet, true)
	for i in range(5):
		var a := TAU * float(i) / 5.0
		var p := Vector3(cos(a) * 0.118, 0.056, sin(a) * 0.118)
		EvoMeshPrimitives.add_cylinder(st, p, 0.032, 0.0, 0.078, 4, band_col, Color.WHITE, false)
		EvoMeshPrimitives.add_sphere(st, p + Vector3(0.0, 0.082, 0.0), Vector3(0.018, 0.018, 0.018), 5, 3, white_gold, Color.WHITE)

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_shield_dome_mesh() -> ArrayMesh:
	var key := "shield_dome"
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	EvoMeshPrimitives.add_sphere(st, Vector3.ZERO, Vector3(0.58, 0.44, 0.58), 16, 7, Color(0.85, 0.96, 1.0), Color.WHITE, true)
	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_boundary_post_mesh() -> ArrayMesh:
	var key := "boundary_post"
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	EvoMeshPrimitives.add_cylinder(st, Vector3.ZERO, 0.036, 0.026, 0.13, 4, Color("#cccccc"), Color("#f5f5f5"), false, false, Basis.IDENTITY, PI * 0.25)
	EvoMeshPrimitives.add_cylinder(st, Vector3(0.0, 0.13, 0.0), 0.026, 0.0, 0.05, 4, Color("#f5f5f5"), Color.WHITE, false, false, Basis.IDENTITY, PI * 0.25)

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_orb_mesh() -> ArrayMesh:
	var key := "orb"
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	EvoMeshPrimitives.add_sphere(st, Vector3.ZERO, Vector3(0.08, 0.08, 0.08), 8, 5, Color(0.92, 0.92, 0.92), Color.WHITE)
	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_tactical_arrowhead_mesh() -> ArrayMesh:
	var key := "tactical_arrowhead"
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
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

	EvoMeshPrimitives.tri(st, r_top, a_t, b_t, top_ridge, top_edge, top_edge)
	EvoMeshPrimitives.tri(st, r_top, b_t, c_t, top_ridge, top_edge, top_edge.darkened(0.04))
	EvoMeshPrimitives.tri(st, r_top, c_t, d_t, top_ridge, top_edge.darkened(0.04), top_edge)
	EvoMeshPrimitives.tri(st, r_top, d_t, a_t, top_ridge, top_edge, top_edge)

	EvoMeshPrimitives.quad(st, a_t, a_b, b_b, b_t, side_top, side_bot, side_bot, side_top)
	EvoMeshPrimitives.quad(st, b_t, b_b, c_b, c_t, side_top, side_bot, side_bot, side_top)
	EvoMeshPrimitives.quad(st, c_t, c_b, d_b, d_t, side_top, side_bot, side_bot, side_top)
	EvoMeshPrimitives.quad(st, d_t, d_b, a_b, a_t, side_top, side_bot, side_bot, side_top)

	EvoMeshPrimitives.tri(st, a_b, d_b, c_b, bot_col, bot_col, bot_col)
	EvoMeshPrimitives.tri(st, a_b, c_b, b_b, bot_col, bot_col, bot_col)

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_envoy_figure_mesh() -> ArrayMesh:
	var key := "envoy_figure"
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	var robe_bot := Color("#ded8cc")
	var robe_top := Color("#f7f4ec")
	var mantle := Color("#ffffff")
	var gold := Color("#f2c249")
	var brass := Color("#c79332")
	var skin := Color("#f0cfb0")
	var parchment := Color("#fff7dc")
	var seal := Color("#dc2626")

	EvoMeshPrimitives.add_cylinder(st, Vector3.ZERO, 0.056, 0.032, 0.200, 7, robe_bot, robe_top, true)
	EvoMeshPrimitives.add_cylinder(st, Vector3(0.0, 0.110, 0.0), 0.046, 0.044, 0.022, 7, brass, gold, false)
	EvoMeshPrimitives.add_cylinder(st, Vector3(0.0, 0.168, 0.0), 0.052, 0.030, 0.048, 7, mantle.darkened(0.08), mantle, true)

	EvoMeshPrimitives.add_sphere(st, Vector3(0.0, 0.242, 0.0), Vector3(0.033, 0.034, 0.033), 6, 3, skin.darkened(0.10), skin)
	EvoMeshPrimitives.add_cylinder(st, Vector3(0.0, 0.252, 0.0), 0.035, 0.035, 0.013, 7, brass, gold, false)

	var staff_x := 0.058
	var staff_z := -0.016
	EvoMeshPrimitives.add_cylinder(st, Vector3(staff_x, 0.0, staff_z), 0.010, 0.008, 0.298, 6, brass.darkened(0.12), brass, true)
	EvoMeshPrimitives.add_cylinder(st, Vector3(staff_x, 0.296, staff_z), 0.020, 0.0, 0.048, 4, gold, Color("#fff3b0"), false, true)
	EvoMeshPrimitives.add_box(st, Vector3(staff_x - 0.020, 0.312, staff_z), Vector3(0.034, 0.012, 0.010), gold, Basis(Vector3(0, 0, 1), -0.45))
	EvoMeshPrimitives.add_box(st, Vector3(staff_x + 0.020, 0.312, staff_z), Vector3(0.034, 0.012, 0.010), gold, Basis(Vector3(0, 0, 1), 0.45))

	var scroll_rot := Basis(Vector3(0, 0, 1), PI * 0.5) * Basis(Vector3(0, 1, 0), 0.30)
	EvoMeshPrimitives.add_cylinder(st, Vector3(-0.020, 0.145, -0.042), 0.016, 0.016, 0.072, 6, parchment.darkened(0.08), parchment, true, true, scroll_rot)
	EvoMeshPrimitives.add_sphere(st, Vector3(-0.052, 0.145, -0.056), Vector3(0.012, 0.012, 0.012), 5, 3, seal.darkened(0.10), seal)

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_standard_bearer_mesh() -> ArrayMesh:
	var key := "standard_bearer"
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	var tunic := Color("#f5f5f5")
	var steel := Color("#cfd6de")
	var shaft := Color("#6e4726")
	var gold := Color("#f0c451")
	var banner := Color("#ffffff")

	EvoMeshPrimitives.add_cylinder(st, Vector3.ZERO, 0.048, 0.032, 0.145, 6, tunic.darkened(0.14), tunic, true)
	EvoMeshPrimitives.add_sphere(st, Vector3(0.0, 0.175, 0.0), Vector3(0.036, 0.038, 0.036), 6, 3, steel.darkened(0.12), steel)
	EvoMeshPrimitives.add_box(st, Vector3(0.0, 0.214, -0.004), Vector3(0.014, 0.024, 0.062), banner)
	EvoMeshPrimitives.add_box(st, Vector3(-0.052, 0.100, -0.036), Vector3(0.018, 0.100, 0.066), tunic, Basis(Vector3(0, 1, 0), 0.35))

	var pole_x := 0.054
	var pole_z := -0.012
	EvoMeshPrimitives.add_cylinder(st, Vector3(pole_x, 0.0, pole_z), 0.010, 0.008, 0.388, 6, shaft.darkened(0.12), shaft, true)
	EvoMeshPrimitives.add_cylinder(st, Vector3(pole_x, 0.386, pole_z), 0.018, 0.0, 0.042, 4, gold.darkened(0.10), Color("#fff4b8"), false, true)
	EvoMeshPrimitives.add_box(st, Vector3(pole_x, 0.365, pole_z + 0.075), Vector3(0.018, 0.014, 0.165), shaft.lightened(0.08))

	EvoMeshPrimitives.add_box(st, Vector3(pole_x, 0.300, pole_z + 0.052), Vector3(0.014, 0.124, 0.095), banner, Basis(Vector3(0, 1, 0), 0.08))
	EvoMeshPrimitives.add_box(st, Vector3(pole_x + 0.008, 0.302, pole_z + 0.128), Vector3(0.012, 0.104, 0.072), banner.darkened(0.05), Basis(Vector3(0, 1, 0), -0.14))

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_interaction_ring_mesh() -> ArrayMesh:
	var key := "interaction_ring"
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	var segs := 28
	var r_in := 0.74
	var r_out := 1.0
	for i in range(segs):
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var p0 := Vector3(cos(a0) * r_in, 0.02, sin(a0) * r_in)
		var p1 := Vector3(cos(a0) * r_out, 0.02, sin(a0) * r_out)
		var p2 := Vector3(cos(a1) * r_out, 0.02, sin(a1) * r_out)
		var p3 := Vector3(cos(a1) * r_in, 0.02, sin(a1) * r_in)
		var u0 := float(i) / float(segs)
		var u1 := float(i + 1) / float(segs)
		EvoMeshPrimitives.quad(st, p0, p1, p2, p3, Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE, Vector2(u0, 0.0), Vector2(u0, 1.0), Vector2(u1, 1.0), Vector2(u1, 0.0))

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_solo_aura_mesh() -> ArrayMesh:
	var key := "solo_aura"
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	var segs := 18
	var h := 0.90
	var r_bot := 0.56
	var r_top := 0.44
	for i in range(segs):
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var b0 := Vector3(cos(a0) * r_bot, 0.0, sin(a0) * r_bot)
		var b1 := Vector3(cos(a1) * r_bot, 0.0, sin(a1) * r_bot)
		var t1 := Vector3(cos(a1) * r_top, h, sin(a1) * r_top)
		var t0 := Vector3(cos(a0) * r_top, h, sin(a0) * r_top)
		EvoMeshPrimitives.quad(st, b0, b1, t1, t0, Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE, Vector2(0.0, 0.30), Vector2(0.0, 0.70), Vector2(1.0, 0.70), Vector2(1.0, 0.30))

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_flame_mesh() -> ArrayMesh:
	var key := "interaction_flame"
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	var segs := 6
	var r_base := 0.085
	var r_mid := 0.055
	var h_mid := 0.13
	var h_tip := 0.28
	var col_base := Color("#d9531e")
	var col_mid := Color("#f2ae2e")
	var col_tip := Color("#fde68a")
	var tip := Vector3(0.0, h_tip, 0.0)
	for i in range(segs):
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var b0 := Vector3(cos(a0) * r_base, 0.0, sin(a0) * r_base)
		var b1 := Vector3(cos(a1) * r_base, 0.0, sin(a1) * r_base)
		var m0 := Vector3(cos(a0 + 0.25) * r_mid, h_mid, sin(a0 + 0.25) * r_mid)
		var m1 := Vector3(cos(a1 + 0.25) * r_mid, h_mid, sin(a1 + 0.25) * r_mid)
		EvoMeshPrimitives.tri(st, b0, m1, m0, col_base, col_mid, col_mid)
		EvoMeshPrimitives.tri(st, b0, b1, m1, col_base, col_base, col_mid)
		EvoMeshPrimitives.tri(st, m0, m1, tip, col_mid, col_mid, col_tip)

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_pedestal_mesh() -> ArrayMesh:
	var key := "vassal_pedestal"
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	var stone_bot := Color("#6b655e")
	var stone_top := Color("#9c958b")
	var gold_trim := Color("#d4a947")
	var segs := 8
	var r0 := 0.16
	var r1 := 0.135
	var h := 0.14
	for i in range(segs):
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var b0 := Vector3(cos(a0) * r0, 0.0, sin(a0) * r0)
		var b1 := Vector3(cos(a1) * r0, 0.0, sin(a1) * r0)
		var t0 := Vector3(cos(a0) * r1, h, sin(a0) * r1)
		var t1 := Vector3(cos(a1) * r1, h, sin(a1) * r1)
		EvoMeshPrimitives.tri(st, t1, t0, b0, stone_top, stone_top, stone_bot)
		EvoMeshPrimitives.tri(st, t1, b0, b1, stone_top, stone_bot, stone_bot)
		EvoMeshPrimitives.tri(st, Vector3(0.0, h, 0.0), t0, t1, gold_trim, stone_top, stone_top)

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh
