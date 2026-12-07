class_name EvoSettlements3D
extends Node3D

const FLAG_SHADER: Shader = preload("res://src/world/shaders/flag_wave_3d.gdshader")
const PLAZA_TOP_Y: float = EvoSettlementBuilder.PLAZA_TOP_Y
const MAX_HEARTH_LIGHTS: int = 8

var _wind_strength: float = 0.45
var _anim_time: float = 0.0

var _static_mat: StandardMaterial3D
var _plaza_mat: StandardMaterial3D
var _villager_mat: StandardMaterial3D
var _banner_mat: ShaderMaterial
var _emissive_mat: StandardMaterial3D
var _ring_mat: StandardMaterial3D
var _smoke_mat: StandardMaterial3D
var _miasma_mat: StandardMaterial3D

var _static_batch: MeshInstance3D
var _plaza_mm: MultiMeshInstance3D
var _banner_mm: MultiMeshInstance3D
var _villager_mm: MultiMeshInstance3D
var _ember_mm: MultiMeshInstance3D
var _halo_mm: MultiMeshInstance3D
var _crisis_ring_mm: MultiMeshInstance3D
var _siege_smoke_mm: MultiMeshInstance3D
var _miasma_ring_mm: MultiMeshInstance3D
var _miasma_orb_mm: MultiMeshInstance3D

var _lights_root: Node3D
var _anchors: Dictionary = {} # deme_id -> Vector3

# Animated runtime pools
var _villagers: Array[Dictionary] = []
var _embers: Array[Dictionary] = []
var _hearth_lights: Array[Dictionary] = []
var _halos: Array[Dictionary] = []
var _crisis_rings: Array[Dictionary] = []
var _siege_smoke: Array[Dictionary] = []
var _miasma_rings: Array[Dictionary] = []
var _miasma_orbs: Array[Dictionary] = []


static func clear_cache() -> void:
	EvoMeshPrimitives.clear_cache()


static func resolve_cultural_style(deme: EvoTypes.Deme) -> String:
	return EvoSettlementBuilder.resolve_cultural_style(deme)


func _init() -> void:
	_static_mat = EvoMeshPrimitives.make_vertex_color_material(0.80, 0.04, false)
	_plaza_mat = EvoMeshPrimitives.make_vertex_color_material(0.84, 0.0, false)
	_villager_mat = EvoMeshPrimitives.make_vertex_color_material(0.76, 0.0, false)

	_banner_mat = ShaderMaterial.new()
	_banner_mat.shader = FLAG_SHADER
	_banner_mat.set_shader_parameter("use_instance_colors", true)
	_banner_mat.set_shader_parameter("wind_strength", _wind_strength)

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
	_miasma_mat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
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

	var hex_halo_mesh := EvoMeshPrimitives.get_ring_mesh(0.86, 0.94, 0.036, 6, deg_to_rad(-30.0))
	var circle_ring_mesh := EvoMeshPrimitives.get_ring_mesh(0.84, 0.93, 0.026, 24, 0.0)
	var orb_mesh := EvoInteractionMeshes.get_orb_mesh()

	_plaza_mm = _add_mm("SettlementPlazas", EvoSettlementMeshes.get_plaza_disk_mesh(), _plaza_mat, true, true)
	_banner_mm = _add_mm("SettlementBanners", EvoSettlementMeshes.get_banner_cloth_mesh(), _banner_mat, true, true, true)
	_villager_mm = _add_mm("SettlementVillagers", EvoSettlementMeshes.get_villager_mesh(), _villager_mat, true, true)
	_ember_mm = _add_mm("SettlementEmbers", orb_mesh, _emissive_mat, true, false)
	_halo_mm = _add_mm("SettlementSelectionHalos", hex_halo_mesh, _ring_mat, true, false)
	_crisis_ring_mm = _add_mm("SettlementCrisisRings", circle_ring_mesh, _ring_mat, true, false)
	_siege_smoke_mm = _add_mm("SettlementSiegeSmoke", orb_mesh, _smoke_mat, true, false)
	_miasma_ring_mm = _add_mm("SettlementMiasmaRings", circle_ring_mesh, _miasma_mat, true, false)
	_miasma_orb_mm = _add_mm("SettlementMiasmaOrbs", orb_mesh, _miasma_mat, true, false)

	_lights_root = Node3D.new()
	_lights_root.name = "SettlementHearthLights"
	add_child(_lights_root)


func _add_mm(
	node_name: String,
	mesh: ArrayMesh,
	mat: Material,
	use_colors: bool,
	casts_shadow: bool,
	use_custom_data: bool = false
) -> MultiMeshInstance3D:
	var mmi := EvoMeshPrimitives.make_multimesh_node(node_name, mesh, mat, use_colors, casts_shadow, use_custom_data)
	add_child(mmi)
	return mmi


func set_wind_strength(w: float) -> void:
	_wind_strength = clampf(w, 0.0, 1.5)
	_banner_mat.set_shader_parameter("wind_strength", _wind_strength)


func get_settlement_anchor_3d(deme_id: String) -> Vector3:
	if _anchors.has(deme_id):
		return _anchors[deme_id] as Vector3
	return Vector3.ZERO


func update_highlights(
	state: EvoTypes.WorldState,
	_selected_deme_id: String = "",
	highlighted_lineage_id: String = ""
) -> void:
	_halos.clear()
	if highlighted_lineage_id != "":
		for deme: EvoTypes.Deme in state.demes.values():
			if deme.population <= 0 or deme.lineage_id != highlighted_lineage_id:
				continue
			for hid: String in EvoWorldCoords.resolve_urban_hexes(state, deme):
				var cell: EvoTypes.HexCell = state.cells[hid]
				var center := EvoWorldCoords.cell_world_pos(cell, state.sea_level)
				_halos.append({
					"pos": center + Vector3(0.0, 0.038, 0.0),
					"color": Color(0.95, 0.78, 0.32, 0.76),
					"phase": float(cell.q) * 0.4,
					"scale": 0.99
				})

	_allocate_dynamic_mm(_halo_mm, _halos.size())
	var mm := _halo_mm.multimesh
	for i in range(_halos.size()):
		mm.set_instance_color(i, _halos[i]["color"] as Color)
	_update_halo_transforms()


func rebuild(
	state: EvoTypes.WorldState,
	selected_deme_id: String = "",
	highlighted_lineage_id: String = ""
) -> void:
	_clear_hearth_lights()
	_anchors.clear()
	_villagers.clear()
	_embers.clear()
	_hearth_lights.clear()
	_halos.clear()
	_crisis_rings.clear()
	_siege_smoke.clear()
	_miasma_rings.clear()
	_miasma_orbs.clear()

	var static_st := EvoMeshPrimitives.begin()
	var has_static_geo := false

	var plaza_xforms: Array[Transform3D] = []
	var plaza_colors: Array[Color] = []
	var banners: Array[Dictionary] = []
	var light_candidates: Array[Dictionary] = []
	var rural_by_owner := _collect_rural_hexes_by_owner(state)
	var rng := RandomNumberGenerator.new()

	for deme: EvoTypes.Deme in state.demes.values():
		if deme.population <= 0:
			continue

		var urban_hexes := EvoWorldCoords.resolve_urban_hexes(state, deme)
		if urban_hexes.is_empty():
			continue

		var tier := deme.get_village_tier()
		var style := EvoSettlementBuilder.resolve_cultural_style(deme)
		var faction_col := EvoWorldCoords.resolve_deme_color(state, deme)
		var is_merged := deme.merged_count > 0 or urban_hexes.size() > 1 or deme.secondary_color != ""
		var gold_fallback := EvoVisualPalette.get_interaction_color("milestone")
		var secondary_col := Color.from_string(deme.secondary_color, gold_fallback) if deme.secondary_color != "" else gold_fallback
		var is_starving := deme.get_vital_status() == "starving"
		var is_selected := deme.id == selected_deme_id
		var is_lineage_hl := highlighted_lineage_id != "" and deme.lineage_id == highlighted_lineage_id
		var capital_id := deme.hex_id if urban_hexes.has(deme.hex_id) else urban_hexes[0]

		for hid: String in urban_hexes:
			var cell: EvoTypes.HexCell = state.cells[hid]
			var center := EvoWorldCoords.cell_world_pos(cell, state.sea_level)
			var is_capital := hid == capital_id
			rng.seed = EvoWorldCoords.hex_hash(cell.q, cell.r, deme.id.hash())

			if is_capital:
				var anchor_h := 0.72 if tier == 1 else (0.78 if tier == 2 else (0.94 if tier == 3 else 1.12))
				_anchors[deme.id] = center + Vector3(0.0, anchor_h, 0.0)

			var effective_tier := tier if is_capital else clampi(tier - 1, 2, 3)
			has_static_geo = EvoSettlementBuilder.build_urban_hex_architecture(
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
				banners,
				_embers,
				light_candidates
			) or has_static_geo

			_spawn_villagers_for_hex(state, deme, center, effective_tier, faction_col, is_capital, rural_by_owner, rng)

			if is_lineage_hl:
				_halos.append({
					"pos": center + Vector3(0.0, 0.038, 0.0),
					"color": Color(0.95, 0.78, 0.32, 0.76),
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
					"color": Color(0.90, 0.62, 0.14, 0.82),
					"phase": rng.randf() * TAU,
					"pulse_speed": 2.4
				})

		has_static_geo = EvoSettlementBuilder.build_deme_walls(state, deme, urban_hexes, static_st) or has_static_geo

	if has_static_geo:
		_static_batch.mesh = static_st.commit()
		_static_batch.visible = true
	else:
		_static_batch.mesh = null
		_static_batch.visible = false

	EvoMeshPrimitives.apply_multimesh_transforms(_plaza_mm, plaza_xforms, plaza_colors)
	_apply_banners_mm(banners)
	_allocate_dynamic_mm(_villager_mm, _villagers.size())
	_allocate_dynamic_mm(_ember_mm, _embers.size())
	_allocate_dynamic_mm(_halo_mm, _halos.size())
	_allocate_dynamic_mm(_crisis_ring_mm, _crisis_rings.size())
	_allocate_dynamic_mm(_siege_smoke_mm, _siege_smoke.size())
	_allocate_dynamic_mm(_miasma_ring_mm, _miasma_rings.size())
	_allocate_dynamic_mm(_miasma_orb_mm, _miasma_orbs.size())

	_write_static_dynamic_mm_attrs()
	_spawn_capped_hearth_lights(light_candidates)
	_update_dynamic_effects()


func _process(delta: float) -> void:
	if _villagers.is_empty() and _embers.is_empty() and _hearth_lights.is_empty() \
			and _halos.is_empty() and _crisis_rings.is_empty() and _siege_smoke.is_empty() \
			and _miasma_rings.is_empty() and _miasma_orbs.is_empty():
		return
	_anim_time += delta
	_update_dynamic_effects()


func _register_hearth(
	flame_pos: Vector3,
	is_starving: bool,
	is_selected: bool,
	tier: int,
	rng: RandomNumberGenerator,
	light_candidates: Array[Dictionary]
) -> void:
	EvoSettlementBuilder.register_hearth(flame_pos, is_starving, is_selected, tier, rng, _embers, light_candidates)


func _clear_hearth_lights() -> void:
	for child in _lights_root.get_children():
		_lights_root.remove_child(child)
		child.free()


func _apply_banners_mm(banners: Array[Dictionary]) -> void:
	var mm := _banner_mm.multimesh
	if banners.is_empty():
		mm.instance_count = 0
		_banner_mm.visible = false
		return
	mm.instance_count = banners.size()
	for i in range(banners.size()):
		var b: Dictionary = banners[i]
		mm.set_instance_transform(i, b["xform"] as Transform3D)
		mm.set_instance_color(i, b["primary_lin"] as Color)
		mm.set_instance_custom_data(i, b["custom"] as Color)
	_banner_mm.visible = true


func _write_static_dynamic_mm_attrs() -> void:
	var v_mm := _villager_mm.multimesh
	for i in range(_villagers.size()):
		v_mm.set_instance_color(i, _villagers[i]["color"] as Color)

	var h_mm := _halo_mm.multimesh
	for i in range(_halos.size()):
		h_mm.set_instance_color(i, _halos[i]["color"] as Color)

	var e_mm := _ember_mm.multimesh
	for i in range(_embers.size()):
		var e: Dictionary = _embers[i]
		var sc := float(e["scale"])
		e_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * sc), e["pos"] as Vector3))
		e_mm.set_instance_color(i, e["color"] as Color)

	var mo_mm := _miasma_orb_mm.multimesh
	var orb_col := Color(0.44, 0.68, 0.22, 0.24)
	for i in range(_miasma_orbs.size()):
		mo_mm.set_instance_color(i, orb_col)


func _spawn_villagers_for_hex(
	state: EvoTypes.WorldState,
	deme: EvoTypes.Deme,
	center: Vector3,
	tier: int,
	faction_col: Color,
	is_capital: bool,
	rural_by_owner: Dictionary,
	rng: RandomNumberGenerator
) -> void:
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
			"color": faction_col,
			"is_line_patrol": false
		})

	if not is_capital:
		return

	if deme.defense_posture == "patrol_fields":
		var owned_rural: Array = rural_by_owner[deme.id] if rural_by_owner.has(deme.id) else []
		var patrol_tint := faction_col.lightened(0.10)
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
		_add_perimeter_guards(center, 3, guard_r, faction_col.lightened(0.14), rng)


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
		"color": Color(0.88, 0.16, 0.14, 0.88),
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

	if is_capital:
		EvoSettlementBuilder.append_siege_catapults(state, deme, cell, center, static_st)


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
		light.light_color = Color("#ffb066")
		light.light_energy = float(c["energy"])
		light.omni_range = 0.88
		light.omni_attenuation = 1.95
		light.shadow_enabled = false
		_lights_root.add_child(light)
		_hearth_lights.append({
			"light": light,
			"base_energy": float(c["energy"]),
			"phase": float(c["phase"])
		})


func _update_halo_transforms() -> void:
	if _halos.is_empty():
		return
	var mm := _halo_mm.multimesh
	for i in range(_halos.size()):
		var h: Dictionary = _halos[i]
		var breathe := 1.0 + 0.018 * sin(_anim_time * 3.2 + float(h["phase"]))
		var sc := float(h["scale"]) * breathe
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(sc, 1.0, sc)), h["pos"] as Vector3))


func _update_dynamic_effects() -> void:
	# 1. Orbiting & patrolling 3D villagers (static faction colors written once in rebuild)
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
			pos.y += absf(sin(_anim_time * 7.8 + float(i) * 1.3)) * 0.022
			var facing := Basis.looking_at(dir_xz.normalized(), Vector3.UP) if dir_xz.length_squared() > 1e-6 else Basis.IDENTITY
			facing = facing.scaled(Vector3.ONE * float(v["scale"]))
			mm.set_instance_transform(i, Transform3D(facing, pos))

	# 2. Flickering campfire flames & Tier IV emissive lantern orbs (skip static snuffed embers)
	if not _embers.is_empty():
		var mm := _ember_mm.multimesh
		for i in range(_embers.size()):
			var e: Dictionary = _embers[i]
			var flick := float(e["flicker"])
			if flick == 0.0:
				continue
			var pulse := 1.0 + flick * (0.65 * sin(_anim_time * 9.5 + float(e["phase"])) + 0.35 * sin(_anim_time * 16.3 + float(e["phase"]) * 1.9))
			var sc := float(e["scale"]) * pulse
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(sc, sc * (1.0 + flick * 0.6), sc)), e["pos"] as Vector3))
			var base_col: Color = e["color"]
			mm.set_instance_color(i, Color(base_col.r * pulse, base_col.g * pulse, base_col.b * pulse, 1.0))

	# 3. Capped hearth OmniLight3Ds
	for h: Dictionary in _hearth_lights:
		var light: OmniLight3D = h["light"]
		var flick := 1.0 + 0.04 * sin(_anim_time * 3.0 + float(h["phase"]))
		light.light_energy = float(h["base_energy"]) * flick

	# 4. Selection / lineage halos
	_update_halo_transforms()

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
		var wind := 0.16 + _wind_strength * 0.22
		for i in range(_siege_smoke.size()):
			var s: Dictionary = _siege_smoke[i]
			var is_spark := bool(s["is_spark"])
			var speed := 0.58 if is_spark else 0.32
			var life := fposmod(_anim_time * speed + float(s["phase"]), 1.0)
			var base_pos: Vector3 = s["base"]
			var drift: Vector2 = s["drift"]
			var pos := base_pos + Vector3(
				drift.x * life + wind * life * 0.85,
				life * float(s["height"]),
				drift.y * life + wind * life * 0.50
			)
			var rad := float(s["radius"]) * (lerpf(1.1, 0.3, life) if is_spark else lerpf(0.55, 1.85, life))
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * rad), pos))
			if is_spark:
				mm.set_instance_color(i, Color(2.5, 0.62, 0.12, sin(life * PI) * 0.95))
			else:
				var shade := lerpf(0.09, 0.24, life)
				mm.set_instance_color(i, Color(shade, shade * 0.94, shade * 0.92, sin(life * PI) * 0.66))

	# 7. Epidemic soft translucent miasma rings & mist orbs
	if not _miasma_rings.is_empty():
		var mm := _miasma_ring_mm.multimesh
		for i in range(_miasma_rings.size()):
			var mr: Dictionary = _miasma_rings[i]
			var wave := sin(_anim_time * 2.1 + float(mr["phase"]))
			var c: Vector3 = mr["center"]
			var y := c.y + float(mr["base_y"]) + wave * 0.06
			var sc := float(mr["radius"]) * (1.0 + 0.09 * cos(_anim_time * 1.8 + float(mr["phase"])))
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(sc, 1.0, sc)), Vector3(c.x, y, c.z)))
			mm.set_instance_color(i, Color(0.46, 0.72, 0.24, 0.26 + 0.06 * wave))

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


func _allocate_dynamic_mm(mmi: MultiMeshInstance3D, count: int) -> void:
	mmi.multimesh.instance_count = count
	mmi.visible = count > 0


static func _collect_rural_hexes_by_owner(state: EvoTypes.WorldState) -> Dictionary:
	var result: Dictionary = {}
	for cell: EvoTypes.HexCell in state.cells.values():
		if cell.owner_deme_id != "" and (cell.land_use == "crops" or cell.land_use == "pasture"):
			if not result.has(cell.owner_deme_id):
				result[cell.owner_deme_id] = []
			(result[cell.owner_deme_id] as Array).append(cell.id)
	return result
