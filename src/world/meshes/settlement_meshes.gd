class_name EvoSettlementMeshes
extends RefCounted

# Settlement buildings (Tiers I-IV x 5 styles), plazas, walls, flags, and villagers.


static func get_tent_mesh() -> ArrayMesh:
	var key := "tent"
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	var canvas := Color("#efe3cc")
	var trim := Color("#7c3f23")
	var door := Color("#22160f")
	EvoMeshPrimitives.add_pitched_roof(st, Vector3.ZERO, 0.20, 0.24, 0.16, canvas, canvas.darkened(0.10), true)
	EvoMeshPrimitives.add_box(st, Vector3(0.0, 0.16, 0.0), Vector3(0.020, 0.020, 0.27), trim)
	EvoMeshPrimitives.add_box(st, Vector3(0.0, 0.048, 0.118), Vector3(0.068, 0.092, 0.016), door)

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_campfire_mesh() -> ArrayMesh:
	var key := "campfire"
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	var stone := Color("#66625e")
	var log_col := Color("#4f311b")
	var flame_out := Color("#ff6b1a")
	var flame_in := Color("#ffe066")
	for i in range(7):
		var a := TAU * float(i) / 7.0
		EvoMeshPrimitives.add_sphere(st, Vector3(cos(a) * 0.085, 0.022, sin(a) * 0.085), Vector3(0.028, 0.020, 0.026), 5, 3, stone.darkened(0.15), stone)
	EvoMeshPrimitives.add_cylinder(st, Vector3(-0.04, 0.025, 0.0), 0.016, 0.014, 0.11, 5, log_col, log_col, true, true, Basis(Vector3(0, 0, 1), -1.25))
	EvoMeshPrimitives.add_cylinder(st, Vector3(0.04, 0.025, 0.0), 0.016, 0.014, 0.11, 5, log_col, log_col, true, true, Basis(Vector3(0, 0, 1), 1.25))
	EvoMeshPrimitives.add_cylinder(st, Vector3(0.0, 0.03, 0.0), 0.052, 0.0, 0.12, 6, flame_out, flame_in, false)
	EvoMeshPrimitives.add_cylinder(st, Vector3(0.02, 0.035, -0.015), 0.032, 0.0, 0.09, 5, flame_out, flame_in, false)

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_cottage_mesh() -> ArrayMesh:
	var key := "cottage"
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	var stone := Color("#5a544e")
	var wall := Color("#f2ead9")
	var roof := Color("#9c4030")
	var wood := Color("#3d2515")
	EvoMeshPrimitives.add_box(st, Vector3(0.0, 0.02, 0.0), Vector3(0.22, 0.04, 0.20), stone)
	EvoMeshPrimitives.add_box(st, Vector3(0.0, 0.095, 0.0), Vector3(0.20, 0.12, 0.18), wall)
	EvoMeshPrimitives.add_pitched_roof(st, Vector3(0.0, 0.152, 0.0), 0.24, 0.22, 0.115, roof, wall.darkened(0.06), true)
	EvoMeshPrimitives.add_box(st, Vector3(0.06, 0.23, -0.04), Vector3(0.042, 0.10, 0.042), stone.lightened(0.08))
	EvoMeshPrimitives.add_box(st, Vector3(0.0, 0.065, 0.092), Vector3(0.048, 0.085, 0.016), wood)

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_granary_mesh() -> ArrayMesh:
	var key := "granary"
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	var stone := Color("#615b54")
	var timber := Color("#9e7448")
	var thatch := Color("#b88b3a")
	var band := Color("#422916")
	EvoMeshPrimitives.add_cylinder(st, Vector3.ZERO, 0.125, 0.12, 0.05, 8, stone.darkened(0.14), stone, false)
	EvoMeshPrimitives.add_cylinder(st, Vector3(0.0, 0.05, 0.0), 0.115, 0.115, 0.16, 8, timber.darkened(0.08), timber, true)
	EvoMeshPrimitives.add_cylinder(st, Vector3(0.0, 0.12, 0.0), 0.120, 0.120, 0.018, 8, band, band, false)
	EvoMeshPrimitives.add_cylinder(st, Vector3(0.0, 0.205, 0.0), 0.145, 0.0, 0.115, 8, thatch.darkened(0.12), thatch, false, true)
	EvoMeshPrimitives.add_box(st, Vector3(0.0, 0.065, 0.115), Vector3(0.065, 0.09, 0.04), band)

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_longhouse_mesh() -> ArrayMesh:
	var key := "longhouse"
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	var wood_wall := Color("#784f2c")
	var dark_beam := Color("#382010")
	var roof := Color("#523522")
	EvoMeshPrimitives.add_box(st, Vector3(0.0, 0.06, 0.0), Vector3(0.20, 0.12, 0.36), wood_wall)
	EvoMeshPrimitives.add_pitched_roof(st, Vector3(0.0, 0.118, 0.0), 0.25, 0.40, 0.135, roof, wood_wall.darkened(0.06), true)
	EvoMeshPrimitives.add_box(st, Vector3(0.0, 0.255, 0.0), Vector3(0.025, 0.024, 0.44), dark_beam)
	for rz in [-0.14, 0.0, 0.14]:
		EvoMeshPrimitives.add_box(st, Vector3(0.0, 0.06, rz), Vector3(0.215, 0.12, 0.024), dark_beam)
	EvoMeshPrimitives.add_box(st, Vector3(0.0, 0.055, 0.184), Vector3(0.065, 0.095, 0.018), dark_beam)

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_market_pavilion_mesh() -> ArrayMesh:
	var key := "market_pavilion"
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	var stone := Color("#9e9689")
	var wood := Color("#4a2e19")
	var canopy_a := Color("#c95822")
	var canopy_b := Color("#f5eedb")
	var crate := Color("#966838")
	EvoMeshPrimitives.add_box(st, Vector3(0.0, 0.02, 0.0), Vector3(0.32, 0.04, 0.26), stone)
	for sx in [-0.13, 0.13]:
		for sz in [-0.10, 0.10]:
			EvoMeshPrimitives.add_box(st, Vector3(sx, 0.11, sz), Vector3(0.024, 0.16, 0.024), wood)
	EvoMeshPrimitives.add_pitched_roof(st, Vector3(-0.08, 0.185, 0.0), 0.16, 0.28, 0.095, canopy_a, canopy_a, true)
	EvoMeshPrimitives.add_pitched_roof(st, Vector3(0.08, 0.185, 0.0), 0.16, 0.28, 0.095, canopy_b, canopy_b, true)
	EvoMeshPrimitives.add_box(st, Vector3(-0.06, 0.065, 0.02), Vector3(0.06, 0.055, 0.06), crate)
	EvoMeshPrimitives.add_box(st, Vector3(0.05, 0.06, -0.02), Vector3(0.055, 0.048, 0.055), crate.lightened(0.10))
	EvoMeshPrimitives.add_cylinder(st, Vector3(0.07, 0.04, 0.05), 0.026, 0.026, 0.055, 6, wood, wood.lightened(0.1), true)

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_citadel_keep_mesh() -> ArrayMesh:
	var key := "citadel_keep"
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	var stone_base := Color("#5c5957")
	var stone_main := Color("#8d8882")
	var roof_slate := Color("#2b3e54")
	var iron := Color("#1f2329")
	var gold := Color("#e2b54d")
	EvoMeshPrimitives.add_box(st, Vector3(0.0, 0.035, 0.0), Vector3(0.36, 0.07, 0.34), stone_base)
	EvoMeshPrimitives.add_box(st, Vector3(0.0, 0.17, 0.0), Vector3(0.28, 0.22, 0.26), stone_main)
	EvoMeshPrimitives.add_box(st, Vector3(0.0, 0.34, -0.02), Vector3(0.15, 0.18, 0.15), stone_main.lightened(0.06))
	EvoMeshPrimitives.add_cylinder(st, Vector3(0.0, 0.43, -0.02), 0.115, 0.0, 0.13, 4, roof_slate.darkened(0.12), roof_slate, false, true, Basis.IDENTITY, PI * 0.25)
	EvoMeshPrimitives.add_sphere(st, Vector3(0.0, 0.565, -0.02), Vector3(0.022, 0.022, 0.022), 6, 3, gold, gold.lightened(0.18))
	for sx in [-0.145, 0.145]:
		for sz in [-0.135, 0.135]:
			EvoMeshPrimitives.add_cylinder(st, Vector3(sx, 0.04, sz), 0.055, 0.050, 0.28, 6, stone_base, stone_main, true)
			EvoMeshPrimitives.add_cylinder(st, Vector3(sx, 0.32, sz), 0.062, 0.0, 0.08, 6, roof_slate.darkened(0.1), roof_slate, false, true)
	EvoMeshPrimitives.add_box(st, Vector3(0.0, 0.10, 0.135), Vector3(0.08, 0.11, 0.02), iron)

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_sanctuary_arch_mesh() -> ArrayMesh:
	var key := "sanctuary_arch"
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	var marble := Color("#f2ece0")
	var marble_base := Color("#b3aa9c")
	var roof_teal := Color("#286e64")
	var gold := Color("#e5b74e")
	EvoMeshPrimitives.add_box(st, Vector3(0.0, 0.025, 0.0), Vector3(0.36, 0.05, 0.28), marble_base)
	EvoMeshPrimitives.add_box(st, Vector3(0.0, 0.06, 0.0), Vector3(0.30, 0.03, 0.22), marble)
	for sx in [-0.12, 0.0, 0.12]:
		for sz in [-0.08, 0.08]:
			EvoMeshPrimitives.add_cylinder(st, Vector3(sx, 0.075, sz), 0.026, 0.022, 0.21, 6, marble_base, marble, true)
	EvoMeshPrimitives.add_box(st, Vector3(0.0, 0.30, 0.0), Vector3(0.32, 0.038, 0.24), marble)
	EvoMeshPrimitives.add_pitched_roof(st, Vector3(0.0, 0.318, 0.0), 0.34, 0.26, 0.11, roof_teal, marble, false)
	EvoMeshPrimitives.add_cylinder(st, Vector3(0.0, 0.075, 0.0), 0.042, 0.055, 0.07, 6, gold.darkened(0.15), gold, true)
	EvoMeshPrimitives.add_sphere(st, Vector3(0.0, 0.165, 0.0), Vector3(0.035, 0.045, 0.035), 6, 3, Color("#ff8a2b"), Color("#fff08a"))

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_observatory_dome_mesh() -> ArrayMesh:
	var key := "observatory_dome"
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	var stone := Color("#6d6964")
	var cream := Color("#e8dfd0")
	var copper := Color("#2c7c73")
	var brass := Color("#deb04b")
	EvoMeshPrimitives.add_cylinder(st, Vector3.ZERO, 0.18, 0.16, 0.07, 8, stone.darkened(0.14), stone, true)
	EvoMeshPrimitives.add_cylinder(st, Vector3(0.0, 0.07, 0.0), 0.145, 0.14, 0.19, 8, cream.darkened(0.08), cream, true)
	EvoMeshPrimitives.add_sphere(st, Vector3(0.0, 0.255, 0.0), Vector3(0.145, 0.145, 0.145), 10, 5, copper.darkened(0.10), copper.lightened(0.14), true)
	var scope_rot := Basis(Vector3(1, 0, 0), 0.78)
	EvoMeshPrimitives.add_cylinder(st, Vector3(0.0, 0.30, 0.06), 0.030, 0.038, 0.18, 6, brass.darkened(0.14), brass, true, false, scope_rot)
	EvoMeshPrimitives.add_cylinder(st, Vector3(0.0, 0.255, 0.0), 0.152, 0.152, 0.024, 10, brass.darkened(0.12), brass, false)

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_plaza_disk_mesh() -> ArrayMesh:
	var key := "plaza_disk"
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	var rim := Color("#4a4847")
	var stone := Color("#7a7672")
	var inner := Color("#928d87")
	EvoMeshPrimitives.add_cylinder(st, Vector3.ZERO, 0.54, 0.50, 0.028, 12, rim.darkened(0.14), rim, true)
	EvoMeshPrimitives.add_cylinder(st, Vector3(0.0, 0.026, 0.0), 0.45, 0.44, 0.012, 12, stone, inner, true)

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_wall_segment_mesh(tier: int = 1) -> ArrayMesh:
	var t := clampi(tier, 1, 3)
	var key := "wall_segment_%d" % t
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	if t == 1:
		var wood := Color("#5e3d22")
		var tip := Color("#9e744b")
		var count := 9
		for i in range(count):
			var px := lerpf(-0.44, 0.44, float(i) / float(count - 1))
			var h := 0.15 + float(i % 2) * 0.022
			EvoMeshPrimitives.add_cylinder(st, Vector3(px, 0.0, 0.0), 0.036, 0.032, h, 5, wood.darkened(0.12), wood, false)
			EvoMeshPrimitives.add_cylinder(st, Vector3(px, h, 0.0), 0.032, 0.0, 0.045, 5, wood, tip, false)
		EvoMeshPrimitives.add_box(st, Vector3(0.0, 0.095, 0.026), Vector3(1.0, 0.024, 0.020), wood.darkened(0.10))
		EvoMeshPrimitives.add_box(st, Vector3(0.0, 0.045, 0.026), Vector3(1.0, 0.024, 0.020), wood.darkened(0.14))
	elif t == 2:
		var stone := Color("#7d7871")
		EvoMeshPrimitives.add_box(st, Vector3(0.0, 0.095, 0.0), Vector3(1.0, 0.19, 0.10), stone)
		for i in range(5):
			var px := lerpf(-0.40, 0.40, float(i) / 4.0)
			EvoMeshPrimitives.add_box(st, Vector3(px, 0.215, 0.0), Vector3(0.12, 0.055, 0.11), stone.lightened(0.16))
	else:
		var stone := Color("#6a6b70")
		var trim := Color("#d4a959")
		EvoMeshPrimitives.add_box(st, Vector3(0.0, 0.04, 0.0), Vector3(1.0, 0.08, 0.16), stone.darkened(0.14))
		EvoMeshPrimitives.add_box(st, Vector3(0.0, 0.14, 0.0), Vector3(1.0, 0.20, 0.13), stone)
		EvoMeshPrimitives.add_box(st, Vector3(0.0, 0.22, 0.0), Vector3(1.0, 0.024, 0.145), trim)
		for i in range(5):
			var px := lerpf(-0.40, 0.40, float(i) / 4.0)
			EvoMeshPrimitives.add_box(st, Vector3(px, 0.265, 0.0), Vector3(0.13, 0.065, 0.14), stone.lightened(0.14))

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_wall_tower_mesh(tier: int = 1) -> ArrayMesh:
	var t := clampi(tier, 1, 3)
	var key := "wall_tower_%d" % t
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	if t == 1:
		var wood := Color("#5e3d22")
		EvoMeshPrimitives.add_box(st, Vector3(0.0, 0.11, 0.0), Vector3(0.13, 0.22, 0.13), wood)
		EvoMeshPrimitives.add_box(st, Vector3(0.0, 0.23, 0.0), Vector3(0.16, 0.03, 0.16), wood.lightened(0.10))
	elif t == 2:
		var stone := Color("#7d7871")
		EvoMeshPrimitives.add_cylinder(st, Vector3.ZERO, 0.095, 0.088, 0.26, 8, stone.darkened(0.12), stone, true)
		EvoMeshPrimitives.add_cylinder(st, Vector3(0.0, 0.26, 0.0), 0.105, 0.105, 0.045, 8, stone, stone.lightened(0.08), true)
	else:
		var stone := Color("#6a6b70")
		var roof := Color("#2b3e54")
		var gold := Color("#e2b54d")
		EvoMeshPrimitives.add_cylinder(st, Vector3.ZERO, 0.12, 0.105, 0.30, 8, stone.darkened(0.14), stone, true)
		EvoMeshPrimitives.add_cylinder(st, Vector3(0.0, 0.30, 0.0), 0.125, 0.0, 0.11, 8, roof.darkened(0.12), roof, false, true)
		EvoMeshPrimitives.add_sphere(st, Vector3(0.0, 0.415, 0.0), Vector3(0.020, 0.020, 0.020), 5, 3, gold, gold.lightened(0.18))

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_wall_gate_mesh(tier: int = 1) -> ArrayMesh:
	var t := clampi(tier, 1, 3)
	var key := "wall_gate_%d" % t
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	var col := Color("#5e3d22") if t == 1 else (Color("#7d7871") if t == 2 else Color("#6a6b70"))
	var h := 0.18 if t == 1 else (0.23 if t == 2 else 0.27)
	var th := 0.09 if t == 1 else (0.12 if t == 2 else 0.15)
	EvoMeshPrimitives.add_box(st, Vector3(-0.34, h * 0.5, 0.0), Vector3(0.32, h, th), col)
	EvoMeshPrimitives.add_box(st, Vector3(0.34, h * 0.5, 0.0), Vector3(0.32, h, th), col)
	EvoMeshPrimitives.add_box(st, Vector3(-0.17, (h + 0.07) * 0.5, 0.0), Vector3(0.09, h + 0.07, th + 0.04), col.lightened(0.05))
	EvoMeshPrimitives.add_box(st, Vector3(0.17, (h + 0.07) * 0.5, 0.0), Vector3(0.09, h + 0.07, th + 0.04), col.lightened(0.05))
	EvoMeshPrimitives.add_box(st, Vector3(0.0, h + 0.02, 0.0), Vector3(0.42, 0.065, th + 0.03), col.lightened(0.08))
	if t == 3:
		EvoMeshPrimitives.add_box(st, Vector3(0.0, h + 0.06, 0.0), Vector3(0.38, 0.024, th + 0.04), Color("#d4a959"))

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_flagpole_mesh() -> ArrayMesh:
	var key := "flagpole"
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	var mast := Color("#6b4423")
	var gold := Color("#f0c24d")
	EvoMeshPrimitives.add_cylinder(st, Vector3.ZERO, 0.018, 0.011, 0.56, 6, mast.darkened(0.15), mast, true)
	EvoMeshPrimitives.add_sphere(st, Vector3(0.0, 0.575, 0.0), Vector3(0.026, 0.026, 0.026), 6, 3, gold.darkened(0.1), gold.lightened(0.18))

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_banner_cloth_mesh() -> ArrayMesh:
	var key := "banner_cloth"
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	# Subdivided swallowtail pennant anchored at x=0, extending to +X (UV.x = 0 -> 1 for cloth wave shader).
	# Pure white vertex colors so MultiMesh COLOR carries exact primary linear dye color.
	var st := EvoMeshPrimitives.begin()
	var segs := 8
	var w := 0.28
	var half_h := 0.075
	var white := Color.WHITE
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
		EvoMeshPrimitives.quad(st, p0, p1, p2, p3, white, white, white, white, Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 1.0), Vector2(u0, 1.0))

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh


static func get_villager_mesh() -> ArrayMesh:
	var key := "villager"
	if EvoMeshPrimitives._cache.has(key):
		return EvoMeshPrimitives._cache[key]

	var st := EvoMeshPrimitives.begin()
	var tunic_bot := Color("#bdbdbd")
	var tunic_top := Color("#ffffff")
	var head := Color("#efd0b0")
	EvoMeshPrimitives.add_cylinder(st, Vector3.ZERO, 0.036, 0.022, 0.105, 6, tunic_bot, tunic_top, true)
	EvoMeshPrimitives.add_sphere(st, Vector3(0.0, 0.132, 0.0), Vector3(0.028, 0.028, 0.028), 6, 3, head.darkened(0.08), head)

	var mesh := EvoMeshPrimitives.finish(st)
	EvoMeshPrimitives._cache[key] = mesh
	return mesh
