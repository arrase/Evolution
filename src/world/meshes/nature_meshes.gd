class_name EvoNatureMeshes
extends RefCounted

# Terrain accents (mountains, rocks), biome flora, ruins, and rural farm/defense props.


static func get_mountain_peak_mesh(variant: int = 0) -> ArrayMesh:
	var v := posmod(variant, 3)
	var key := "mountain_peak_%d" % v
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	var rock_dark := Color("#464850")
	var rock_mid := Color("#666972")
	var snow_col := Color("#d2dee8")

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
		EvoMeshPrimitives.quad(st, mid_ring[n], mid_ring[i], base_ring[i], base_ring[n], rock_mid, rock_mid, rock_dark, rock_dark)
		EvoMeshPrimitives.tri(st, apex, mid_ring[i], mid_ring[n], snow_col, snow_col.darkened(0.08), snow_col.darkened(0.08))

	var shoulder_off := Vector3(0.32 if v != 1 else -0.34, -0.04, 0.22 if v != 2 else -0.24)
	EvoMeshPrimitives.add_cylinder(st, shoulder_off, 0.34, 0.16, 0.34, 6, rock_dark, rock_mid, false)
	EvoMeshPrimitives.add_cylinder(st, shoulder_off + Vector3(0.0, 0.34, 0.0), 0.16, 0.0, 0.26, 6, rock_mid, snow_col, false)

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_rock_cluster_mesh(variant: int = 0) -> ArrayMesh:
	var v := posmod(variant, 2)
	var key := "rock_cluster_%d" % v
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	var rock_a := Color("#5d6268")
	var rock_b := Color("#777c80")
	var moss := Color("#50694c")
	EvoMeshPrimitives.add_sphere(st, Vector3(0.0, 0.06, 0.0), Vector3(0.11, 0.085, 0.095), 6, 3, rock_a, rock_b if v == 0 else moss)
	EvoMeshPrimitives.add_sphere(st, Vector3(0.10, 0.045, 0.05), Vector3(0.07, 0.055, 0.065), 5, 3, rock_a.darkened(0.12), rock_b)
	EvoMeshPrimitives.add_sphere(st, Vector3(-0.08, 0.04, 0.06), Vector3(0.065, 0.05, 0.06), 5, 3, rock_a, rock_a.lightened(0.15))

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_broadleaf_tree_mesh(variant: int = 0) -> ArrayMesh:
	var v := posmod(variant, 3)
	var key := "broadleaf_tree_%d" % v
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	var trunk_bot := Color("#4a311d")
	var trunk_top := Color("#634228")
	var leaf_palettes := [
		[Color("#28543a"), Color("#457850")],
		[Color("#2d5e40"), Color("#518758")],
		[Color("#234b38"), Color("#3c6e4d")]
	]
	var leaf_bot: Color = leaf_palettes[v][0]
	var leaf_top: Color = leaf_palettes[v][1]

	var trunk_h := 0.16 + float(v) * 0.025
	EvoMeshPrimitives.add_cylinder(st, Vector3.ZERO, 0.032, 0.018, trunk_h, 5, trunk_bot, trunk_top, false)
	EvoMeshPrimitives.add_sphere(st, Vector3(0.0, trunk_h + 0.09, 0.0), Vector3(0.125, 0.105, 0.125), 7, 4, leaf_bot, leaf_top)
	EvoMeshPrimitives.add_sphere(st, Vector3(0.07, trunk_h + 0.05, 0.05), Vector3(0.085, 0.075, 0.085), 6, 3, leaf_bot, leaf_top.lightened(0.06))
	EvoMeshPrimitives.add_sphere(st, Vector3(-0.07, trunk_h + 0.06, -0.04), Vector3(0.088, 0.075, 0.088), 6, 3, leaf_bot.darkened(0.05), leaf_top)
	if v == 1:
		EvoMeshPrimitives.add_sphere(st, Vector3(0.0, trunk_h + 0.15, -0.02), Vector3(0.075, 0.065, 0.075), 6, 3, leaf_bot, leaf_top.lightened(0.10))

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_acacia_tree_mesh() -> ArrayMesh:
	var key := "acacia_tree"
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	var bark_bot := Color("#4a3320")
	var bark_top := Color("#63472d")
	var leaf_bot := Color("#536b34")
	var leaf_top := Color("#859c52")

	EvoMeshPrimitives.add_cylinder(st, Vector3.ZERO, 0.028, 0.016, 0.18, 5, bark_bot, bark_top, false)
	EvoMeshPrimitives.add_cylinder(st, Vector3(0.0, 0.14, 0.0), 0.014, 0.010, 0.09, 5, bark_top, bark_top, false, false, Basis(Vector3(0, 0, 1), -0.45))
	EvoMeshPrimitives.add_cylinder(st, Vector3(0.0, 0.15, 0.0), 0.013, 0.009, 0.08, 5, bark_top, bark_top, false, false, Basis(Vector3(0, 0, 1), 0.50))
	EvoMeshPrimitives.add_cylinder(st, Vector3(0.0, 0.21, 0.0), 0.16, 0.19, 0.045, 7, leaf_bot, leaf_top, true, true)
	EvoMeshPrimitives.add_cylinder(st, Vector3(0.06, 0.24, 0.03), 0.11, 0.13, 0.032, 7, leaf_bot, leaf_top.lightened(0.08), true, true)
	EvoMeshPrimitives.add_cylinder(st, Vector3(-0.07, 0.23, -0.02), 0.10, 0.12, 0.030, 7, leaf_bot.darkened(0.06), leaf_top, true, true)

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_pine_tree_mesh(variant: int = 0) -> ArrayMesh:
	var v := posmod(variant, 2)
	var key := "pine_tree_%d" % v
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	var trunk := Color("#4b311d")
	var pine_bot := Color("#1c4234") if v == 0 else Color("#264c44")
	var pine_top := Color("#33634b") if v == 0 else Color("#b8cad6")

	EvoMeshPrimitives.add_cylinder(st, Vector3.ZERO, 0.028, 0.018, 0.09, 5, trunk.darkened(0.15), trunk, false)
	EvoMeshPrimitives.add_cylinder(st, Vector3(0.0, 0.07, 0.0), 0.13, 0.0, 0.15, 6, pine_bot, pine_top, false, true)
	EvoMeshPrimitives.add_cylinder(st, Vector3(0.0, 0.15, 0.0), 0.105, 0.0, 0.14, 6, pine_bot, pine_top, false, true, Basis.IDENTITY, 0.35)
	EvoMeshPrimitives.add_cylinder(st, Vector3(0.0, 0.23, 0.0), 0.078, 0.0, 0.13, 6, pine_bot.lightened(0.06), pine_top.lightened(0.08), false, true, Basis.IDENTITY, 0.70)

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_cactus_mesh() -> ArrayMesh:
	var key := "cactus"
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	var c_bot := Color("#3b613f")
	var c_top := Color("#5b8555")
	EvoMeshPrimitives.add_cylinder(st, Vector3.ZERO, 0.034, 0.030, 0.22, 6, c_bot, c_top, true)
	EvoMeshPrimitives.add_box(st, Vector3(0.048, 0.11, 0.0), Vector3(0.055, 0.036, 0.036), c_bot.lerp(c_top, 0.5))
	EvoMeshPrimitives.add_cylinder(st, Vector3(0.068, 0.11, 0.0), 0.022, 0.020, 0.085, 6, c_bot, c_top, true)
	EvoMeshPrimitives.add_box(st, Vector3(-0.044, 0.13, 0.0), Vector3(0.048, 0.032, 0.032), c_bot.lerp(c_top, 0.6))
	EvoMeshPrimitives.add_cylinder(st, Vector3(-0.062, 0.13, 0.0), 0.020, 0.018, 0.065, 6, c_bot, c_top, true)

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_coastal_reeds_mesh() -> ArrayMesh:
	var key := "coastal_reeds"
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	var stem_bot := Color("#3b5e3b")
	var stem_top := Color("#698c53")
	var cattail := Color("#5c3a20")
	var offsets := [
		Vector2(0.0, 0.0), Vector2(0.05, 0.02), Vector2(-0.05, 0.03),
		Vector2(0.02, -0.05), Vector2(-0.04, -0.04), Vector2(0.07, -0.02), Vector2(-0.07, 0.01)
	]
	for i in range(offsets.size()):
		var o: Vector2 = offsets[i]
		var h := 0.14 + float(i % 3) * 0.035
		var lean := Basis(Vector3(0, 0, 1), float(i - 3) * 0.06)
		EvoMeshPrimitives.add_cylinder(st, Vector3(o.x, 0.0, o.y), 0.011, 0.004, h, 4, stem_bot, stem_top, false, false, lean)
		if i < 3:
			EvoMeshPrimitives.add_cylinder(st, Vector3(o.x, h * 0.72, o.y), 0.016, 0.015, 0.035, 5, cattail, cattail.lightened(0.12), true, true, lean)

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_ruins_mesh() -> ArrayMesh:
	var key := "ruins"
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	var stone_dark := Color("#544d46")
	var stone_mid := Color("#7d756b")
	var ash := Color("#3b3532")
	EvoMeshPrimitives.add_box(st, Vector3(-0.11, 0.09, 0.0), Vector3(0.07, 0.18, 0.07), stone_mid)
	EvoMeshPrimitives.add_box(st, Vector3(0.11, 0.065, 0.0), Vector3(0.07, 0.13, 0.07), stone_mid)
	EvoMeshPrimitives.add_box(st, Vector3(-0.02, 0.175, 0.0), Vector3(0.22, 0.05, 0.08), stone_dark, Basis(Vector3(0, 0, 1), -0.18))
	EvoMeshPrimitives.add_cylinder(st, Vector3(0.02, 0.028, 0.12), 0.032, 0.032, 0.18, 6, stone_dark, stone_mid, true, true, Basis(Vector3(0, 0, 1), 1.48))
	EvoMeshPrimitives.add_sphere(st, Vector3(-0.12, 0.03, 0.10), Vector3(0.055, 0.035, 0.05), 5, 3, ash, stone_dark)
	EvoMeshPrimitives.add_sphere(st, Vector3(0.14, 0.025, -0.09), Vector3(0.05, 0.03, 0.045), 5, 3, ash, stone_mid)

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_crop_patch_mesh() -> ArrayMesh:
	var key := "crop_patch"
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	var soil := Color("#543a21")
	var wheat_bot := Color("#b58730")
	var wheat_top := Color("#dbbc65")
	EvoMeshPrimitives.add_box(st, Vector3(0.0, 0.012, 0.0), Vector3(0.50, 0.024, 0.38), soil)
	for i in range(-2, 3):
		var z_off := float(i) * 0.072
		EvoMeshPrimitives.add_pitched_roof(st, Vector3(0.0, 0.022, z_off), 0.44, 0.052, 0.046, wheat_top, wheat_bot, false)

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_windmill_tower_mesh() -> ArrayMesh:
	var key := "windmill_tower"
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	var stone_base := Color("#68625b")
	var plaster := Color("#e4dac8")
	var roof := Color("#823f2c")
	var wood := Color("#472c18")
	EvoMeshPrimitives.add_cylinder(st, Vector3.ZERO, 0.135, 0.12, 0.08, 8, stone_base.darkened(0.14), stone_base, false)
	EvoMeshPrimitives.add_cylinder(st, Vector3(0.0, 0.08, 0.0), 0.12, 0.082, 0.28, 8, plaster.darkened(0.08), plaster, true)
	EvoMeshPrimitives.add_cylinder(st, Vector3(0.0, 0.35, 0.0), 0.105, 0.0, 0.11, 8, roof.darkened(0.12), roof, false, true)
	EvoMeshPrimitives.add_box(st, Vector3(0.0, 0.06, 0.115), Vector3(0.06, 0.10, 0.03), wood)
	EvoMeshPrimitives.add_cylinder(st, Vector3(0.0, 0.34, 0.07), 0.022, 0.022, 0.05, 6, wood, wood, true, false, Basis(Vector3(1, 0, 0), PI * 0.5))

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_windmill_blades_mesh() -> ArrayMesh:
	var key := "windmill_blades"
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	var spar := Color("#4a2d18")
	var sail := Color("#ebe1cc")
	EvoMeshPrimitives.add_box(st, Vector3.ZERO, Vector3(0.035, 0.035, 0.035), spar)
	for i in range(4):
		var rot := Basis(Vector3(0, 0, 1), float(i) * PI * 0.5)
		EvoMeshPrimitives.add_box(st, rot * Vector3(0.0, 0.125, 0.0), Vector3(0.018, 0.25, 0.014), spar, rot)
		EvoMeshPrimitives.add_box(st, rot * Vector3(0.028, 0.145, 0.004), Vector3(0.048, 0.17, 0.008), sail, rot)

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_pasture_pen_mesh() -> ArrayMesh:
	var key := "pasture_pen"
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	var wood := Color("#5e3e22")
	var wool := Color("#e8e2d5")
	var head := Color("#2c2723")
	var hw := 0.21
	var hd := 0.16
	for sx in [-hw, 0.0, hw]:
		for sz in [-hd, hd]:
			EvoMeshPrimitives.add_box(st, Vector3(sx, 0.045, sz), Vector3(0.024, 0.09, 0.024), wood)
	for sz in [-hd, hd]:
		EvoMeshPrimitives.add_box(st, Vector3(0.0, 0.065, sz), Vector3(hw * 2.0, 0.016, 0.014), wood.lightened(0.08))
		EvoMeshPrimitives.add_box(st, Vector3(0.0, 0.035, sz), Vector3(hw * 2.0, 0.016, 0.014), wood)
	for sx in [-hw, hw]:
		EvoMeshPrimitives.add_box(st, Vector3(sx, 0.065, 0.0), Vector3(0.014, 0.016, hd * 2.0), wood.lightened(0.08))
		EvoMeshPrimitives.add_box(st, Vector3(sx, 0.035, 0.0), Vector3(0.014, 0.016, hd * 2.0), wood)

	var herd := [Vector3(-0.08, 0.036, -0.04), Vector3(0.06, 0.036, 0.03), Vector3(-0.02, 0.036, 0.07)]
	for s_pos: Vector3 in herd:
		EvoMeshPrimitives.add_sphere(st, s_pos, Vector3(0.042, 0.032, 0.028), 6, 3, wool.darkened(0.08), wool)
		EvoMeshPrimitives.add_sphere(st, s_pos + Vector3(0.040, 0.008, 0.0), Vector3(0.016, 0.015, 0.014), 5, 3, head, head.lightened(0.1))

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_watchtower_mesh() -> ArrayMesh:
	var key := "watchtower"
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	var stone := Color("#6f6a63")
	var wood := Color("#54351d")
	var roof := Color("#7d3828")
	EvoMeshPrimitives.add_cylinder(st, Vector3.ZERO, 0.11, 0.088, 0.28, 4, stone.darkened(0.14), stone, true, false, Basis.IDENTITY, PI * 0.25)
	EvoMeshPrimitives.add_box(st, Vector3(0.0, 0.30, 0.0), Vector3(0.19, 0.04, 0.19), wood)
	for sx in [-0.075, 0.075]:
		for sz in [-0.075, 0.075]:
			EvoMeshPrimitives.add_box(st, Vector3(sx, 0.36, sz), Vector3(0.022, 0.09, 0.022), wood.lightened(0.08))
	EvoMeshPrimitives.add_cylinder(st, Vector3(0.0, 0.39, 0.0), 0.155, 0.0, 0.10, 4, roof.darkened(0.12), roof, false, true, Basis.IDENTITY, PI * 0.25)

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh
