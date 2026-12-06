class_name EvoInteractions3D
extends Node3D

const ARC_SHADER: Shader = preload("res://src/world/shaders/interaction_arc_3d.gdshader")

const MAX_LAYER_B_ARCS: int = 5
const BEAT1_TYPES: Array[String] = [
	"offer_pact", "offer_union", "demand_tribute", "break_pact", "proposal_rejected", "envoy"
]
const BEAT2_TYPES: Array[String] = [
	"trade", "exchange", "trade_blocked", "aid", "cooperate", "raid", "raid_repelled",
	"war", "conquer", "war_repelled", "siege", "betrayal", "betray", "revolt",
	"pillage", "tribute", "pay_tribute", "vassal", "pact", "accept_pact",
	"walled_union", "union", "merge", "absorption", "ally_support", "symbiosis"
]
const BILATERAL_TYPES: Array[String] = ["pact", "accept_pact", "walled_union", "union", "merge"]
const LAYER_B_CART_TYPES: Array[String] = ["trade", "exchange", "aid", "cooperate", "tribute", "pay_tribute", "vassal"]

var replay_seconds: float = 2.2
var replay_speed_scale: float = 1.0

var _state: EvoTypes.WorldState = null
var _selected_deme_id: String = ""
var _show_intentions: bool = false
var _lang: String = "es"
var _active_filter: String = "all"

var _spotlight_active: bool = false
var _spotlight_from_hex: String = ""
var _spotlight_to_hex: String = ""
var _spotlight_event_type: String = ""

var _anim_time: float = 0.0
var _replay_elapsed: float = 0.0
var _post_replay_elapsed: float = 0.0
var _effective_replay_dur: float = 2.2
var _last_replay_sig: String = ""

var _layer1_root := Node3D.new()
var _layer2_root := Node3D.new()
var _spotlight_temp_root := Node3D.new()

var _ground_groups: Dictionary = {} # category -> Node3D
var _vassal_nodes: Array[Node3D] = [] # visible in diplomacy OR economy
var _ground_movers: Array[Dictionary] = []
var _crown_tethers: Array[Dictionary] = [] # kept empty (grounded crown milestones need zero floating tether leaks)

var _arc_entries: Array[Dictionary] = []
var _solo_entries: Array[Dictionary] = []
var _temp_spotlight_entry: Dictionary = {}

static var _ring_mesh: ArrayMesh = null
static var _solo_aura_mesh: ArrayMesh = null
static var _flame_mesh: ArrayMesh = null
static var _pedestal_mesh: ArrayMesh = null
static var _vc_mat_rough: StandardMaterial3D = null
static var _vc_mat_metal: StandardMaterial3D = null


func _init() -> void:
	name = "EvoInteractions3D"
	_layer1_root.name = "Layer1GroundInfrastructure"
	_layer2_root.name = "Layer2TacticalArrowsActors"
	_spotlight_temp_root.name = "SpotlightTempArc"
	add_child(_layer1_root)
	add_child(_layer2_root)
	add_child(_spotlight_temp_root)
	_ensure_shared_assets()


func _ready() -> void:
	set_process(true)


func rebuild(
	state: EvoTypes.WorldState,
	selected_deme_id: String = "",
	show_intentions: bool = false,
	p_lang: String = ""
) -> void:
	_state = state
	_selected_deme_id = selected_deme_id
	_show_intentions = show_intentions
	if p_lang != "":
		_lang = p_lang

	_clear_children(_layer1_root)
	_clear_children(_layer2_root)
	_clear_temp_spotlight()
	_ground_groups.clear()
	_vassal_nodes.clear()
	_ground_movers.clear()
	_crown_tethers.clear()
	_arc_entries.clear()
	_solo_entries.clear()

	for cat in ["conflict", "diplomacy", "economy", "ecology"]:
		var grp := Node3D.new()
		grp.name = "Ground_%s" % cat
		_layer1_root.add_child(grp)
		_ground_groups[cat] = grp

	var collected := _collect_turn_interactions(state)
	var rendered_inter: Array[Dictionary] = _apply_clutter_cap(state, collected["inter_hex"])
	var solo_items: Array[Dictionary] = collected["solo"]
	var layer_b_cart_pairs: Dictionary = {}
	for ev in rendered_inter:
		var ev_type := str(ev["type"])
		if LAYER_B_CART_TYPES.has(ev_type):
			var fh := str(ev["from_hex"])
			var th := str(ev["to_hex"])
			layer_b_cart_pairs[EvoTypes.make_pair_key(fh, th)] = true

	_build_layer1_ground(state, layer_b_cart_pairs)
	_build_layer2_interactions(state, rendered_inter, solo_items)
	_build_intentions(state)

	var event_sig: String = collected["signature"]
	_effective_replay_dur = maxf(0.45, replay_seconds / maxf(0.25, replay_speed_scale))
	if event_sig != _last_replay_sig:
		_last_replay_sig = event_sig
		var has_playable := false
		for entry in _arc_entries:
			if not bool(entry["is_intention"]):
				has_playable = true
				break
		if not has_playable and not _solo_entries.is_empty():
			has_playable = true
		_replay_elapsed = 0.0 if has_playable else _effective_replay_dur
		_post_replay_elapsed = 0.0 if has_playable else 1.0

	if _spotlight_active:
		_sync_spotlight_temp_arc()
	_apply_filter_and_spotlight()
	_update_animations(0.0)


func set_interaction_filter(filter_id: String) -> void:
	_active_filter = filter_id if filter_id != "" else "all"
	_apply_filter_and_spotlight()
	_update_animations(0.0)


func set_spotlight_event(from_hex: String, to_hex: String, event_type: String) -> void:
	_spotlight_active = (from_hex != "" or to_hex != "")
	_spotlight_from_hex = from_hex
	_spotlight_to_hex = to_hex if to_hex != "" else from_hex
	_spotlight_event_type = event_type
	_sync_spotlight_temp_arc()
	_apply_filter_and_spotlight()
	_update_animations(0.0)


func clear_spotlight_event() -> void:
	_spotlight_active = false
	_spotlight_from_hex = ""
	_spotlight_to_hex = ""
	_spotlight_event_type = ""
	_clear_temp_spotlight()
	_apply_filter_and_spotlight()
	_update_animations(0.0)


func replay_single_event(ev: Dictionary) -> void:
	if _state == null or ev.is_empty():
		return
	var ev_type := str(ev["type"])
	var from_hex := str(ev["from_hex"]) if ev.has("from_hex") else ""
	var to_hex := str(ev["to_hex"]) if ev.has("to_hex") else from_hex
	if to_hex == "":
		to_hex = from_hex
	if from_hex == "" or not _state.cells.has(from_hex):
		return
	_spotlight_active = true
	_spotlight_from_hex = from_hex
	_spotlight_to_hex = to_hex
	_spotlight_event_type = ev_type
	_clear_temp_spotlight()

	if from_hex != to_hex and _state.cells.has(to_hex):
		var entry := _create_arc_entry(_state, ev, 0, _spotlight_temp_root, false, true)
		entry["temp_replay_t"] = 0.0
		_temp_spotlight_entry = entry
	else:
		var solo := _create_solo_entry(_state, ev, _spotlight_temp_root, true)
		solo["temp_replay_t"] = 0.0
		_temp_spotlight_entry = solo

	_apply_filter_and_spotlight()
	_update_animations(0.0)


func is_turn_replay_complete() -> bool:
	return _replay_elapsed >= _effective_replay_dur


func get_active_badges() -> Array[Dictionary]:
	var badges: Array[Dictionary] = []
	for entry in _arc_entries:
		if not _is_entry_visible(entry):
			continue
		if bool(entry["is_intention"]) and not bool(entry["is_selected_intention"]):
			continue
		var sel_bonus := 60 if (_selected_deme_id != "" and not _spotlight_active and _entry_involves_selected(entry)) else 0
		badges.append({
			"world_pos": entry["badge_pos"],
			"event_type": str(entry["event_type"]),
			"label": str(entry["badge_label"]),
			"color": entry["color"],
			"envoy": str(entry["envoy"]),
			"from_hex": str(entry["from_hex"]),
			"to_hex": str(entry["to_hex"]),
			"dim_factor": float(entry["dim_factor"]),
			"priority": int(entry["priority"]) + sel_bonus + (40 if _entry_matches_spotlight(entry) else 0)
		})
	for solo in _solo_entries:
		if not _is_entry_visible(solo):
			continue
		var sel_bonus := 60 if (_selected_deme_id != "" and not _spotlight_active and _entry_involves_selected(solo)) else 0
		badges.append({
			"world_pos": solo["badge_pos"],
			"event_type": str(solo["event_type"]),
			"label": str(solo["badge_label"]),
			"color": solo["color"],
			"envoy": str(solo["envoy"]),
			"from_hex": str(solo["from_hex"]),
			"to_hex": str(solo["to_hex"]),
			"dim_factor": float(solo["dim_factor"]),
			"priority": int(solo["priority"]) + sel_bonus + (40 if _entry_matches_spotlight(solo) else 0)
		})
	if not _temp_spotlight_entry.is_empty():
		badges.append({
			"world_pos": _temp_spotlight_entry["badge_pos"],
			"event_type": str(_temp_spotlight_entry["event_type"]),
			"label": str(_temp_spotlight_entry["badge_label"]),
			"color": _temp_spotlight_entry["color"],
			"envoy": str(_temp_spotlight_entry["envoy"]),
			"from_hex": str(_temp_spotlight_entry["from_hex"]),
			"to_hex": str(_temp_spotlight_entry["to_hex"]),
			"dim_factor": float(_temp_spotlight_entry["dim_factor"]),
			"priority": 120
		})
	badges.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["priority"]) > int(b["priority"])
	)
	return badges


func get_active_interaction_count() -> int:
	var count := 0
	for entry in _arc_entries:
		if not bool(entry["is_intention"]) and _is_entry_visible(entry):
			count += 1
	for solo in _solo_entries:
		if _is_entry_visible(solo):
			count += 1
	return count


func _process(delta: float) -> void:
	_anim_time += delta
	_effective_replay_dur = maxf(0.45, replay_seconds / maxf(0.25, replay_speed_scale))
	if _replay_elapsed < _effective_replay_dur:
		var remain := _effective_replay_dur - _replay_elapsed
		if delta <= remain:
			_replay_elapsed += delta
		else:
			_replay_elapsed = _effective_replay_dur
			_post_replay_elapsed = minf(2.0, _post_replay_elapsed + (delta - remain))
	else:
		_post_replay_elapsed = minf(2.0, _post_replay_elapsed + delta)
	_update_animations(delta)


# ============================================================================
# SHARED PROCEDURAL ASSETS & MATERIALS
# ============================================================================

static func _ensure_shared_assets() -> void:
	if _vc_mat_rough == null:
		_vc_mat_rough = EvoWorldMeshKit.make_vertex_color_material(0.84, 0.0, false)
	if _vc_mat_metal == null:
		_vc_mat_metal = EvoWorldMeshKit.make_vertex_color_material(0.38, 0.38, false)
	if _ring_mesh == null:
		_ring_mesh = _build_ring_mesh()
	if _solo_aura_mesh == null:
		_solo_aura_mesh = _build_solo_aura_mesh()
	if _flame_mesh == null:
		_flame_mesh = _build_flame_mesh()
	if _pedestal_mesh == null:
		_pedestal_mesh = _build_pedestal_mesh()


static func _build_ring_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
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
		_st_quad(st, p0, p1, p2, p3, Color.WHITE, Vector2(u0, 0.0), Vector2(u0, 1.0), Vector2(u1, 1.0), Vector2(u1, 0.0))
	st.generate_normals()
	return st.commit()


static func _build_solo_aura_mesh() -> ArrayMesh:
	# Compact grounded 0.90u semantic aura collar replacing old 2.55u sky laser beams
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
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
		_st_quad(st, b0, b1, t1, t0, Color.WHITE, Vector2(0.0, 0.30), Vector2(0.0, 0.70), Vector2(1.0, 0.70), Vector2(1.0, 0.30))
	st.generate_normals()
	return st.commit()


static func _build_flame_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 6
	var r_base := 0.085
	var r_mid := 0.055
	var h_mid := 0.13
	var h_tip := 0.28
	var col_base := Color("#d9531e")
	var col_mid := Color("#f59e0b")
	var col_tip := Color("#fde68a")
	var tip := Vector3(0.0, h_tip, 0.0)
	for i in range(segs):
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var b0 := Vector3(cos(a0) * r_base, 0.0, sin(a0) * r_base)
		var b1 := Vector3(cos(a1) * r_base, 0.0, sin(a1) * r_base)
		var m0 := Vector3(cos(a0 + 0.25) * r_mid, h_mid, sin(a0 + 0.25) * r_mid)
		var m1 := Vector3(cos(a1 + 0.25) * r_mid, h_mid, sin(a1 + 0.25) * r_mid)
		_st_tri_c(st, b0, m1, m0, col_base, col_mid, col_mid)
		_st_tri_c(st, b0, b1, m1, col_base, col_base, col_mid)
		_st_tri_c(st, m0, m1, tip, col_mid, col_mid, col_tip)
	st.generate_normals()
	return st.commit()


static func _build_pedestal_mesh() -> ArrayMesh:
	# Grounded stone milestone plinth for vassalage Crown Milestone
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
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
		_st_tri_c(st, t1, t0, b0, stone_top, stone_top, stone_bot)
		_st_tri_c(st, t1, b0, b1, stone_top, stone_bot, stone_bot)
		_st_tri_c(st, Vector3(0.0, h, 0.0), t0, t1, gold_trim, stone_top, stone_top)
	st.generate_normals()
	return st.commit()


static func _st_tri_c(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	st.set_color(ca)
	st.add_vertex(a)
	st.set_color(cb)
	st.add_vertex(b)
	st.set_color(cc)
	st.add_vertex(c)


static func _st_quad(
	st: SurfaceTool,
	p0: Vector3,
	p1: Vector3,
	p2: Vector3,
	p3: Vector3,
	col: Color,
	uv0: Vector2,
	uv1: Vector2,
	uv2: Vector2,
	uv3: Vector2
) -> void:
	st.set_color(col)
	st.set_uv(uv0)
	st.add_vertex(p0)
	st.set_color(col)
	st.set_uv(uv1)
	st.add_vertex(p1)
	st.set_color(col)
	st.set_uv(uv2)
	st.add_vertex(p2)

	st.set_color(col)
	st.set_uv(uv0)
	st.add_vertex(p0)
	st.set_color(col)
	st.set_uv(uv2)
	st.add_vertex(p2)
	st.set_color(col)
	st.set_uv(uv3)
	st.add_vertex(p3)


static func _make_tinted_unit_mat(tint: Color, emission_strength: float = 0.0) -> StandardMaterial3D:
	var mat := EvoWorldMeshKit.make_vertex_color_material(0.74, 0.08, false)
	mat.albedo_color = tint
	if emission_strength > 0.0:
		mat.emission_enabled = true
		mat.emission = tint
		mat.emission_energy_multiplier = minf(emission_strength, 0.45)
	return mat


static func _make_arrowhead_mat(col: Color) -> StandardMaterial3D:
	var mat := EvoWorldMeshKit.make_vertex_color_material(0.58, 0.08, false)
	mat.albedo_color = Color(col.r, col.g, col.b, 0.86)
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 0.28
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return mat


static func _make_calm_fx_mat(
	col: Color,
	energy: float = 0.65,
	alpha: float = 0.72,
	cull_disabled: bool = true
) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(col.r * 0.72, col.g * 0.72, col.b * 0.72, alpha)
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = minf(energy, 0.90)
	mat.roughness = 0.92
	mat.metallic = 0.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	if cull_disabled:
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


static func _make_arc_shader_mat(
	arc_col: Color,
	sec_col: Color,
	pattern_mode: int,
	flow_speed: float,
	emission_energy: float,
	arc_length: float,
	opacity_scale: float = 0.74
) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = ARC_SHADER
	mat.set_shader_parameter("arc_color", arc_col)
	mat.set_shader_parameter("secondary_color", sec_col)
	mat.set_shader_parameter("pattern_mode", pattern_mode)
	mat.set_shader_parameter("flow_speed", flow_speed)
	mat.set_shader_parameter("dim_factor", 1.0)
	mat.set_shader_parameter("progress_reveal", 1.0)
	mat.set_shader_parameter("emission_energy", clampf(emission_energy, 0.22, 0.48))
	mat.set_shader_parameter("arc_length", arc_length)
	mat.set_shader_parameter("opacity_scale", opacity_scale)
	return mat


static func _safe_looking_at(forward: Vector3) -> Basis:
	var dir := forward
	if dir.length_squared() < 1e-6:
		dir = Vector3.FORWARD
	else:
		dir = dir.normalized()
	var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
	return Basis.looking_at(dir, up)


static func _clear_children(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


static func _deme_color(state: EvoTypes.WorldState, deme_id: String, fallback: Color = Color("#d4a959")) -> Color:
	if deme_id != "" and state.demes.has(deme_id):
		var d: EvoTypes.Deme = state.demes[deme_id]
		if d.color != "":
			return Color.from_string(d.color, fallback)
		if state.strategies_catalog.has(d.strategy_id):
			return Color((state.strategies_catalog[d.strategy_id] as EvoTypes.StrategyDef).color)
	return fallback


static func _closest_urban_pair(state: EvoTypes.WorldState, a: EvoTypes.Deme, b: EvoTypes.Deme) -> Array[String]:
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


static func _closest_urban_to_hex(state: EvoTypes.WorldState, deme: EvoTypes.Deme, target_hex: String) -> String:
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


# ============================================================================
# GROUND ROUTE SAMPLING + AUTOMATIC 3D WATER BRIDGES
# ============================================================================

static func _sample_route_with_bridges(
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
		var is_w := state.cells.has(hid) and EvoWorldCoords.is_water_cell(state.cells[hid], state.sea_level)
		pts[i] = pt
		water[i] = is_w

	# Detect contiguous water spans and replace flat road segments with arched 3D wooden bridges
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
		var base_rot := _safe_looking_at(w_fwd)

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
			var xform := Transform3D(base_rot.scaled_local(Vector3(1.16, y_scale, seg_len)), seg_mid)
			bridges.append(xform)

		# Lift route points over the wooden bridge deck and center XZ onto bridge planks
		for k in range(a_idx, b_idx + 1):
			var lu := float(k - a_idx) / float(maxi(1, b_idx - a_idx))
			var bridge_xz := shore_a.lerp(shore_b, lu)
			var local_arch := sin(fposmod(lu * float(seg_count), 1.0) * PI) * 0.10
			var deck_base := lerpf(base_ya, base_yb, lu) + sin(lu * PI) * 0.06
			var deck_scale := maxf(1.15, (deck_base + 0.12) / 0.35)
			pts[k] = Vector3(bridge_xz.x, deck_base + (local_arch + 0.03) * deck_scale, bridge_xz.z)

	return {"points": pts, "water": water, "bridges": bridges}


static func _sample_polyline(pts: PackedVector3Array, t: float) -> Dictionary:
	var n := pts.size()
	if n == 0:
		return {"pos": Vector3.ZERO, "dir": Vector3.FORWARD}
	if n == 1:
		return {"pos": pts[0], "dir": Vector3.FORWARD}
	var clamped := clampf(t, 0.0, 1.0)
	var fidx := clamped * float(n - 1)
	var i0 := mini(n - 2, int(floor(fidx)))
	var i1 := i0 + 1
	var frac := fidx - float(i0)
	var pos := pts[i0].lerp(pts[i1], frac)
	var diff := pts[i1] - pts[i0]
	var dir := diff.normalized() if diff.length_squared() > 1e-6 else Vector3.FORWARD
	return {"pos": pos, "dir": dir}


static func _pick_land_sample(route: Dictionary, target_t: float) -> Dictionary:
	var pts: PackedVector3Array = route["points"]
	var water: Array[bool] = route["water"]
	var n := pts.size()
	if n < 2:
		return {"valid": false}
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
			return {"valid": false}
		best_idx = found
	var sample := _sample_polyline(pts, float(best_idx) / float(maxi(1, n - 1)))
	sample["valid"] = true
	return sample


static func _append_road_strip(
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

		_st_tri_c(st, al_out, bl_out, bl_in, curb_col, curb_col, center_col)
		_st_tri_c(st, al_out, bl_in, al_in, curb_col, center_col, center_col)
		_st_tri_c(st, al_in, bl_in, br_in, center_col, center_col, center_col)
		_st_tri_c(st, al_in, br_in, ar_in, center_col, center_col, center_col)
		_st_tri_c(st, ar_in, br_in, br_out, center_col, center_col, curb_col)
		_st_tri_c(st, ar_in, br_out, ar_out, center_col, curb_col, curb_col)


static func _add_multimesh(
	parent: Node3D,
	mesh: ArrayMesh,
	material: Material,
	xforms: Array[Transform3D],
	colors: Array[Color] = [],
	cast_shadow: bool = true
) -> MultiMeshInstance3D:
	if xforms.is_empty():
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not colors.is_empty()
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
		if mm.use_colors:
			mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = material
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
	return mmi


# ============================================================================
# LAYER A: QUIET, GROUNDED DIPLOMATIC INFRASTRUCTURE (ZERO SKY BEAMS)
# ============================================================================

func _build_layer1_ground(state: EvoTypes.WorldState, layer_b_cart_pairs: Dictionary) -> void:
	var road_sts: Dictionary = {}
	var bridges_by_cat: Dictionary = {}
	for cat in ["conflict", "diplomacy", "economy", "ecology"]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		road_sts[cat] = st
		bridges_by_cat[cat] = [] as Array[Transform3D]

	var pact_arches: Array[Transform3D] = []
	var barricades: Array[Transform3D] = []
	var broken_stones: Array[Transform3D] = []
	var post_xforms: Array[Transform3D] = []
	var post_colors: Array[Color] = []

	var vassal_road_st := SurfaceTool.new()
	vassal_road_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var vassal_bridges: Array[Transform3D] = []

	var handled_vassal_pairs: Dictionary = {}
	var handled_trade_pairs: Dictionary = {}

	# 1. Walled Union Avenues (clean sandstone-gold boulevard + timber bridges)
	for deme: EvoTypes.Deme in state.demes.values():
		if deme.population <= 0 or deme.urban_hex_ids.size() <= 1:
			continue
		for i in range(deme.urban_hex_ids.size()):
			var ha := deme.urban_hex_ids[i]
			if not state.cells.has(ha):
				continue
			var ca: EvoTypes.HexCell = state.cells[ha]
			for j in range(i + 1, deme.urban_hex_ids.size()):
				var hb := deme.urban_hex_ids[j]
				if not state.cells.has(hb):
					continue
				var cb: EvoTypes.HexCell = state.cells[hb]
				if HexMath.hex_distance(ca.q, ca.r, cb.q, cb.r) != 1:
					continue
				var route := _sample_route_with_bridges(state, ha, hb, 0.0, 0.24, 0.24)
				_append_road_strip(road_sts["diplomacy"], route["points"], route["water"], 0.23, Color("#e2c786"), Color("#a67c2e"))
				for bx: Transform3D in route["bridges"]:
					(bridges_by_cat["diplomacy"] as Array[Transform3D]).append(bx)

	# 2. Persistent Bilateral Relations (Pact roads, Vassal milestones, Feud barricades)
	for pk in state.relations.keys():
		var rel: EvoTypes.Relation = state.relations[pk]
		if not state.demes.has(rel.id_a) or not state.demes.has(rel.id_b):
			continue
		var da: EvoTypes.Deme = state.demes[rel.id_a]
		var db: EvoTypes.Deme = state.demes[rel.id_b]
		if da.population <= 0 or db.population <= 0:
			continue
		var pair := _closest_urban_pair(state, da, db)
		var ha := pair[0]
		var hb := pair[1]
		if ha == hb:
			continue

		if rel.pact_turns > 0:
			var route := _sample_route_with_bridges(state, ha, hb, 0.0, 0.34, 0.34)
			_append_road_strip(road_sts["diplomacy"], route["points"], route["water"], 0.21, Color("#dbd3c2"), Color("#2d8a68"))
			for bx: Transform3D in route["bridges"]:
				(bridges_by_cat["diplomacy"] as Array[Transform3D]).append(bx)
			var mid := _sample_polyline(route["points"], 0.5)
			var mid_dir_flat := Vector3((mid["dir"] as Vector3).x, 0.0, (mid["dir"] as Vector3).z)
			pact_arches.append(Transform3D(_safe_looking_at(mid_dir_flat).scaled_local(Vector3.ONE * 1.65), mid["pos"]))

		if rel.vassal_of != "" and (rel.vassal_of == rel.id_a or rel.vassal_of == rel.id_b):
			var vassal_id := rel.id_b if rel.vassal_of == rel.id_a else rel.id_a
			var overlord_id := rel.vassal_of
			var v_deme: EvoTypes.Deme = state.demes[vassal_id]
			var o_deme: EvoTypes.Deme = state.demes[overlord_id]
			var vpair := _closest_urban_pair(state, v_deme, o_deme)
			var vpair_k := EvoTypes.make_pair_key(vpair[0], vpair[1])
			var lat := EvoWorldCoords.lane_offset(vpair[0], vpair[1], 1, 0.16) if rel.pact_turns > 0 else 0.0
			var vroute := _sample_route_with_bridges(state, vpair[0], vpair[1], lat, 0.34, 0.34)
			_append_road_strip(vassal_road_st, vroute["points"], vroute["water"], 0.18, Color("#59526b"), Color("#c99d32"))
			for bx: Transform3D in vroute["bridges"]:
				vassal_bridges.append(bx)
			handled_vassal_pairs[vpair_k] = true

			var vassal_group := Node3D.new()
			vassal_group.name = "VassalMilestone_%s" % pk
			_layer1_root.add_child(vassal_group)
			_vassal_nodes.append(vassal_group)
			_spawn_vassal_milestone_and_cart(vassal_group, vroute, not layer_b_cart_pairs.has(vpair_k))

		if rel.feud_turns > 0:
			var lat_f := EvoWorldCoords.lane_offset(ha, hb, 0, 0.14) if rel.vassal_of != "" else 0.0
			var froute := _sample_route_with_bridges(state, ha, hb, lat_f, 0.34, 0.34)
			_append_road_strip(road_sts["conflict"], froute["points"], froute["water"], 0.19, Color("#362b2b"), Color("#9c3333"))
			for bx: Transform3D in froute["bridges"]:
				(bridges_by_cat["conflict"] as Array[Transform3D]).append(bx)
			_place_feud_barricades(froute, barricades)

	# 3. Persistent Trade, Aid & Tribute Roads (skip Layer A cart whenever Layer B already animates one on this pair)
	var directed_flows: Dictionary = {}
	for fl: EvoTypes.HexEdgeFlow in state.active_flows:
		if fl.from_hex_id == fl.to_hex_id or not state.cells.has(fl.from_hex_id) or not state.cells.has(fl.to_hex_id):
			continue
		if fl.flow_type in ["exchange", "trade", "cooperate", "aid", "tribute"]:
			var dkey := "%s>%s:%s" % [fl.from_hex_id, fl.to_hex_id, fl.flow_type]
			directed_flows[dkey] = fl

	for dkey in directed_flows.keys():
		var fl: EvoTypes.HexEdgeFlow = directed_flows[dkey]
		var pair_k := EvoTypes.make_pair_key(fl.from_hex_id, fl.to_hex_id)
		var rev_key := "%s>%s:%s" % [fl.to_hex_id, fl.from_hex_id, fl.flow_type]
		var is_mutual := directed_flows.has(rev_key)
		var skip_cart := layer_b_cart_pairs.has(pair_k)

		if fl.flow_type in ["exchange", "trade"]:
			var lat := EvoWorldCoords.lane_offset(fl.from_hex_id, fl.to_hex_id, 0, 0.20) if is_mutual else 0.0
			var route := _sample_route_with_bridges(state, fl.from_hex_id, fl.to_hex_id, lat, 0.34, 0.34)
			if not handled_trade_pairs.has(pair_k):
				handled_trade_pairs[pair_k] = true
				_append_road_strip(road_sts["economy"], route["points"], route["water"], 0.17, Color("#b8a68c"), Color("#c98a2e"))
				for bx: Transform3D in route["bridges"]:
					(bridges_by_cat["economy"] as Array[Transform3D]).append(bx)
			if not skip_cart:
				_spawn_ground_cart(_ground_groups["economy"], route["points"], "caravan", 0.22, 0.0 if fl.from_hex_id < fl.to_hex_id else 0.48)
		elif fl.flow_type in ["cooperate", "aid"]:
			var lat := EvoWorldCoords.lane_offset(fl.from_hex_id, fl.to_hex_id, 1, 0.16)
			var route := _sample_route_with_bridges(state, fl.from_hex_id, fl.to_hex_id, lat, 0.34, 0.34)
			_append_road_strip(road_sts["diplomacy"], route["points"], route["water"], 0.15, Color("#8ec2b8"), Color("#2b9e8f"))
			for bx: Transform3D in route["bridges"]:
				(bridges_by_cat["diplomacy"] as Array[Transform3D]).append(bx)
			if not skip_cart:
				_spawn_ground_cart(_ground_groups["diplomacy"], route["points"], "caravan", 0.26, 0.20)
		elif fl.flow_type == "tribute" and not handled_vassal_pairs.has(pair_k):
			var route := _sample_route_with_bridges(state, fl.from_hex_id, fl.to_hex_id, 0.0, 0.34, 0.34)
			_append_road_strip(road_sts["economy"], route["points"], route["water"], 0.17, Color("#59526b"), Color("#c99d32"))
			for bx: Transform3D in route["bridges"]:
				(bridges_by_cat["economy"] as Array[Transform3D]).append(bx)
			if not skip_cart:
				_spawn_ground_cart(_ground_groups["economy"], route["points"], "tribute", 0.22, 0.15)

	# 4. Severed Betrayal / Disused Connections (cracked broken stones, zero neon fissure rings)
	for conn: Dictionary in state.disused_connections:
		var ha := str(conn["from_hex_id"]) if conn.has("from_hex_id") else ""
		var hb := str(conn["to_hex_id"]) if conn.has("to_hex_id") else ""
		if ha == "" or hb == "" or ha == hb or not state.cells.has(ha) or not state.cells.has(hb):
			continue
		var droute := _sample_route_with_bridges(state, ha, hb, EvoWorldCoords.lane_offset(ha, hb, 1, 0.18), 0.34, 0.34)
		_append_road_strip(road_sts["conflict"], droute["points"], droute["water"], 0.16, Color("#453b42"), Color("#944058"), true)
		for bx: Transform3D in droute["bridges"]:
			(bridges_by_cat["conflict"] as Array[Transform3D]).append(bx)
		var ruin_spot := _pick_land_sample(droute, 0.5)
		if bool(ruin_spot["valid"]):
			var rdir: Vector3 = ruin_spot["dir"]
			var rot := _safe_looking_at(Vector3(rdir.x, 0.0, rdir.z))
			broken_stones.append(Transform3D(rot.scaled_local(Vector3.ONE * 0.85), ruin_spot["pos"]))

	# 5. Rural Hinterland Ownership (tidy faction boundary posts + subtle earthen farm tracks)
	for cell: EvoTypes.HexCell in state.cells.values():
		if cell.owner_deme_id == "" or cell.land_use not in ["crops", "pasture"]:
			continue
		if not state.demes.has(cell.owner_deme_id):
			continue
		var owner: EvoTypes.Deme = state.demes[cell.owner_deme_id]
		if owner.population <= 0:
			continue
		var fcol := _deme_color(state, owner.id)
		var center := EvoWorldCoords.cell_world_pos(cell, state.sea_level, 0.0)
		var corners := EvoWorldCoords.hex_corners_xz(center, EvoWorldCoords.HEX_RADIUS * 0.82)
		var placed_corner: Dictionary = {}
		for edge_idx in range(6):
			var nid := EvoWorldCoords.neighbor_id(cell, EvoWorldCoords.EDGE_TO_DIR[edge_idx])
			var same_realm := false
			if state.cells.has(nid):
				var ncell: EvoTypes.HexCell = state.cells[nid]
				same_realm = (ncell.owner_deme_id == owner.id or owner.urban_hex_ids.has(nid))
			if same_realm:
				continue
			for ci in [edge_idx, (edge_idx + 1) % 6]:
				if placed_corner.has(ci):
					continue
				placed_corner[ci] = true
				post_xforms.append(Transform3D(Basis.IDENTITY, corners[ci]))
				post_colors.append(fcol)

		var parent_hex := _closest_urban_to_hex(state, owner, cell.id)
		if parent_hex != cell.id and state.cells.has(parent_hex):
			var farm_route := _sample_route_with_bridges(state, cell.id, parent_hex, 0.0, 0.22, 0.34)
			_append_road_strip(road_sts["economy"], farm_route["points"], farm_route["water"], 0.10, Color("#8c6f4b"), Color("#a88b63"))
			for bx: Transform3D in farm_route["bridges"]:
				(bridges_by_cat["economy"] as Array[Transform3D]).append(bx)

	# Commit batched road meshes & static MultiMeshes per category
	for cat in ["conflict", "diplomacy", "economy", "ecology"]:
		var st: SurfaceTool = road_sts[cat]
		st.generate_normals()
		var road_mesh := st.commit()
		if road_mesh.get_surface_count() > 0:
			var mi := MeshInstance3D.new()
			mi.mesh = road_mesh
			mi.material_override = _vc_mat_rough
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			(_ground_groups[cat] as Node3D).add_child(mi)
		_add_multimesh(_ground_groups[cat], EvoWorldMeshKit.get_bridge_segment_mesh(), _vc_mat_rough, bridges_by_cat[cat])

	vassal_road_st.generate_normals()
	var vassal_mesh := vassal_road_st.commit()
	if vassal_mesh.get_surface_count() > 0 or not vassal_bridges.is_empty():
		var vr_holder := Node3D.new()
		vr_holder.name = "VassalRoads"
		_layer1_root.add_child(vr_holder)
		_vassal_nodes.append(vr_holder)
		if vassal_mesh.get_surface_count() > 0:
			var vmi := MeshInstance3D.new()
			vmi.mesh = vassal_mesh
			vmi.material_override = _vc_mat_rough
			vmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			vr_holder.add_child(vmi)
		_add_multimesh(vr_holder, EvoWorldMeshKit.get_bridge_segment_mesh(), _vc_mat_rough, vassal_bridges)

	_add_multimesh(_ground_groups["diplomacy"], EvoWorldMeshKit.get_pact_arch_mesh(), _vc_mat_rough, pact_arches)
	_add_multimesh(_ground_groups["conflict"], EvoWorldMeshKit.get_barricade_mesh(), _vc_mat_rough, barricades)
	_add_multimesh(_ground_groups["conflict"], EvoWorldMeshKit.get_ruins_mesh(), _vc_mat_rough, broken_stones)
	_add_multimesh(
		_ground_groups["economy"],
		EvoWorldMeshKit.get_boundary_post_mesh(),
		EvoWorldMeshKit.make_vertex_color_material(0.70, 0.08, false),
		post_xforms,
		post_colors
	)


func _spawn_vassal_milestone_and_cart(parent: Node3D, route: Dictionary, spawn_cart: bool) -> void:
	# Grounded Stone/Gold Crown Milestone standing neatly beside road midpoint (zero floating sky beam!)
	var spot := _pick_land_sample(route, 0.5)
	if bool(spot["valid"]):
		var pos: Vector3 = spot["pos"]
		var raw_dir: Vector3 = spot["dir"]
		var flat_dir := Vector3(raw_dir.x, 0.0, raw_dir.z)
		var dir := flat_dir.normalized() if flat_dir.length_squared() > 1e-6 else Vector3.FORWARD
		var right := Vector3(-dir.z, 0.0, dir.x).normalized()
		var milestone_pos := pos + right * 0.24

		var plinth := MeshInstance3D.new()
		plinth.mesh = _pedestal_mesh
		plinth.material_override = _vc_mat_rough
		plinth.position = milestone_pos
		parent.add_child(plinth)

		var crown := MeshInstance3D.new()
		crown.mesh = EvoWorldMeshKit.get_crown_tether_mesh()
		crown.material_override = _vc_mat_metal
		crown.scale = Vector3.ONE * 1.45
		crown.position = milestone_pos + Vector3(0.0, 0.135, 0.0)
		parent.add_child(crown)

	if spawn_cart:
		_spawn_ground_cart(parent, route["points"], "tribute", 0.22, 0.10)


func _place_feud_barricades(route: Dictionary, barricades: Array[Transform3D]) -> void:
	var pts: PackedVector3Array = route["points"]
	var water: Array[bool] = route["water"]
	var n := pts.size()
	if n < 2:
		return
	for t_val in [0.44, 0.56]:
		var idx := clampi(int(round(t_val * float(n - 1))), 0, n - 1)
		if water[idx]:
			idx = clampi(int(round((0.18 if t_val < 0.5 else 0.82) * float(n - 1))), 0, n - 1)
			if water[idx]:
				continue
		var sample := _sample_polyline(pts, float(idx) / float(maxi(1, n - 1)))
		var pos: Vector3 = sample["pos"]
		var raw_dir: Vector3 = sample["dir"]
		var dir := Vector3(raw_dir.x, 0.0, raw_dir.z).normalized() if Vector2(raw_dir.x, raw_dir.z).length_squared() > 1e-6 else Vector3.FORWARD
		var right := Vector3(-dir.z, 0.0, dir.x).normalized()
		var offset_s := -0.10 if t_val < 0.5 else 0.10
		var rot := _safe_looking_at(dir).rotated(Vector3.UP, 0.22 if t_val < 0.5 else -0.22)
		barricades.append(Transform3D(rot.scaled_local(Vector3.ONE * 1.25), pos + right * offset_s))


func _spawn_ground_cart(
	parent: Node3D,
	pts: PackedVector3Array,
	kind: String,
	speed: float,
	phase: float
) -> void:
	var cart := MeshInstance3D.new()
	cart.mesh = EvoWorldMeshKit.get_tribute_cart_mesh() if kind == "tribute" else EvoWorldMeshKit.get_caravan_cart_mesh()
	cart.material_override = _vc_mat_metal if kind == "tribute" else _vc_mat_rough
	cart.scale = Vector3.ONE * 1.45
	parent.add_child(cart)

	_ground_movers.append({
		"node": cart,
		"points": pts,
		"speed": speed,
		"phase": phase,
		"bob_amp": 0.014,
		"base_scale": 1.45
	})


# ============================================================================
# LAYER B: CALM TACTICAL ARROWS, SOLID 3D ARROWHEADS & OVERSIZED 3D ACTORS
# ============================================================================

func _collect_turn_interactions(state: EvoTypes.WorldState) -> Dictionary:
	var events_src: Array[Dictionary] = state.turn_events if not state.turn_events.is_empty() else state.last_turn_events
	var inter_hex: Array[Dictionary] = []
	var solo: Array[Dictionary] = []
	var covered: Dictionary = {}
	var mutual_trade_pairs: Dictionary = {}
	var sig_parts := PackedStringArray([str(state.generation)])

	for ev: Dictionary in events_src:
		if not ev.has("type"):
			continue
		var ev_type := str(ev["type"])
		if ev_type == "weather":
			continue
		var fh := str(ev["from_hex"]) if ev.has("from_hex") else ""
		var th := str(ev["to_hex"]) if ev.has("to_hex") else fh
		if th == "":
			th = fh
		if fh == "" or not state.cells.has(fh):
			continue

		if ev_type in ["trade", "exchange"] and ev.has("mutual") and bool(ev["mutual"]):
			var from_d := str(ev["from_deme"]) if ev.has("from_deme") else fh
			var to_d := str(ev["to_deme"]) if ev.has("to_deme") else th
			var mpair := EvoTypes.make_pair_key(from_d, to_d)
			covered["%s>%s:%s" % [fh, th, _canonical_flow_key(ev_type)]] = true
			covered["%s>%s:%s" % [th, fh, _canonical_flow_key(ev_type)]] = true
			if mutual_trade_pairs.has(mpair):
				continue
			mutual_trade_pairs[mpair] = true
		else:
			covered["%s>%s:%s" % [fh, th, _canonical_flow_key(ev_type)]] = true

		sig_parts.append("%s:%s>%s" % [ev_type, fh, th])
		if fh != th and state.cells.has(th):
			inter_hex.append(ev)
		else:
			solo.append(ev)

	# Include uncovered active_flows
	for fl: EvoTypes.HexEdgeFlow in state.active_flows:
		if fl.from_hex_id == fl.to_hex_id or not state.cells.has(fl.from_hex_id) or not state.cells.has(fl.to_hex_id):
			continue
		var mapped_type := _flow_to_event_type(fl.flow_type)
		var key := "%s>%s:%s" % [fl.from_hex_id, fl.to_hex_id, _canonical_flow_key(mapped_type)]
		if covered.has(key):
			continue
		covered[key] = true
		sig_parts.append("%s:%s>%s" % [mapped_type, fl.from_hex_id, fl.to_hex_id])
		inter_hex.append({
			"type": mapped_type,
			"from_hex": fl.from_hex_id,
			"to_hex": fl.to_hex_id,
			"from_deme": fl.from_deme_id,
			"to_deme": fl.to_deme_id,
			"magnitude": fl.intensity * 20.0,
			"casualties": 0
		})

	return {
		"inter_hex": inter_hex,
		"solo": solo,
		"signature": "|".join(sig_parts)
	}


func _apply_clutter_cap(state: EvoTypes.WorldState, inter_hex: Array[Dictionary]) -> Array[Dictionary]:
	if inter_hex.size() <= MAX_LAYER_B_ARCS:
		return inter_hex

	var ranked: Array[Dictionary] = []
	for i in range(inter_hex.size()):
		var ev := inter_hex[i]
		var ev_type := str(ev["type"])
		var score := _event_priority(ev_type) * 1000
		if ev.has("casualties"):
			score += int(ev["casualties"]) * 4
		if ev.has("magnitude"):
			score += int(round(float(ev["magnitude"])))
		ranked.append({"idx": i, "score": score, "ev": ev})

	ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["score"]) > int(b["score"])
	)

	var keep_idx: Dictionary = {}
	for k in range(mini(MAX_LAYER_B_ARCS, ranked.size())):
		keep_idx[int(ranked[k]["idx"])] = true

	if _selected_deme_id != "":
		for i in range(inter_hex.size()):
			if not keep_idx.has(i) and _raw_event_involves_deme(state, inter_hex[i], _selected_deme_id):
				keep_idx[i] = true

	var filtered: Array[Dictionary] = []
	for i in range(inter_hex.size()):
		if keep_idx.has(i):
			filtered.append(inter_hex[i])
	return filtered


func _build_layer2_interactions(
	state: EvoTypes.WorldState,
	inter_hex: Array[Dictionary],
	solo_items: Array[Dictionary]
) -> void:
	var pair_band_counts: Dictionary = {}
	for ev in inter_hex:
		var ev_type := str(ev["type"])
		var from_hex := str(ev["from_hex"])
		var to_hex := str(ev["to_hex"])
		var band := _arc_band_name(ev_type)
		var slot_key := "%s|%s" % [EvoTypes.make_pair_key(from_hex, to_hex), band]
		var lane_idx := int(pair_band_counts[slot_key]) if pair_band_counts.has(slot_key) else 0
		pair_band_counts[slot_key] = lane_idx + 1
		var entry := _create_arc_entry(state, ev, lane_idx, _layer2_root, false, false)
		_arc_entries.append(entry)

	for ev in solo_items:
		var solo := _create_solo_entry(state, ev, _layer2_root, false)
		_solo_entries.append(solo)


func _build_intentions(state: EvoTypes.WorldState) -> void:
	var lane_counts: Dictionary = {}
	for deme: EvoTypes.Deme in state.demes.values():
		if deme.population <= 0:
			continue
		var act_type := str(deme.chosen_action["type"]) if deme.chosen_action.has("type") else "none"
		var target_str := str(deme.chosen_action["target"]) if deme.chosen_action.has("target") else ""
		if act_type == "" or act_type == "none" or target_str == "":
			continue

		var is_selected := (deme.id == _selected_deme_id)
		# Default quiet: when show_intentions is false, show ONLY the selected settlement's next-turn arrow
		if not _show_intentions and not is_selected:
			continue

		var from_hex := deme.hex_id
		var to_hex := ""
		if state.demes.has(target_str):
			var pair := _closest_urban_pair(state, deme, state.demes[target_str])
			from_hex = pair[0]
			to_hex = pair[1]
		elif state.cells.has(target_str):
			to_hex = target_str
			from_hex = _closest_urban_to_hex(state, deme, to_hex)

		if to_hex == "" or from_hex == to_hex or not state.cells.has(from_hex) or not state.cells.has(to_hex):
			continue

		var pk := EvoTypes.make_pair_key(from_hex, to_hex)
		var lane_idx := int(lane_counts[pk]) if lane_counts.has(pk) else 0
		lane_counts[pk] = lane_idx + 1

		var intent_ev := {
			"type": act_type,
			"from_hex": from_hex,
			"to_hex": to_hex,
			"from_deme": deme.id,
			"to_deme": target_str if state.demes.has(target_str) else "",
			"actor_name": deme.name,
			"target_name": (state.demes[target_str] as EvoTypes.Deme).name if state.demes.has(target_str) else ""
		}
		var entry := _create_arc_entry(state, intent_ev, lane_idx, _layer2_root, true, false)
		entry["is_selected_intention"] = is_selected
		_arc_entries.append(entry)


func _create_arc_entry(
	state: EvoTypes.WorldState,
	ev: Dictionary,
	lane_idx: int,
	parent: Node3D,
	is_intention: bool,
	is_temp_spotlight: bool
) -> Dictionary:
	var ev_type := str(ev["type"])
	var from_hex := str(ev["from_hex"])
	var to_hex := str(ev["to_hex"])
	var from_deme := str(ev["from_deme"]) if ev.has("from_deme") else ""
	var to_deme := str(ev["to_deme"]) if ev.has("to_deme") else ""

	var root := Node3D.new()
	root.name = "Arc_%s_%s_%s" % [ev_type, from_hex, to_hex]
	parent.add_child(root)

	var p0 := EvoWorldCoords.hex_id_to_world(state, from_hex, 0.20)
	var p1 := EvoWorldCoords.hex_id_to_world(state, to_hex, 0.20)
	var lat := EvoWorldCoords.lane_offset(from_hex, to_hex, lane_idx, 0.24)
	if ev_type == "epidemic_spread" and lane_idx == 0:
		lat += 0.18
	var apex := _arc_apex_height(ev_type, is_intention) + float(lane_idx) * 0.08

	var ground_route := _sample_route_with_bridges(state, from_hex, to_hex, lat, 0.36, 0.36)
	var ground_pts: PackedVector3Array = ground_route["points"]
	var arc_pts := _build_low_ribbon_path(ground_pts, apex)
	var is_dual := not is_intention and _uses_dual_arrowheads(ev_type, ev)
	var ribbon_pts := _slice_polyline(arc_pts, 0.14 if is_dual else 0.0, 0.86 if is_dual else 0.88)
	var arc_len := _polyline_length(ribbon_pts)

	var base_col := EvoUiStyle.get_interaction_color(ev_type)
	var sec_col := _secondary_color(ev_type, base_col, ev)
	var pattern_mode := 3 if is_intention else _pattern_mode_for(ev_type)
	var flow_speed := _flow_speed_for(ev_type, is_intention)
	var energy := 0.26 if is_intention else _emission_energy_for(ev_type, ev)
	var half_w := 0.075 if is_intention else _ribbon_half_width(ev_type, ev)
	var init_opacity := 0.54 if is_intention else 0.74

	var ribbon_mat := _make_arc_shader_mat(base_col, sec_col, pattern_mode, flow_speed, energy, arc_len, init_opacity)
	var ribbon_mi := MeshInstance3D.new()
	ribbon_mi.mesh = _build_arc_ribbon_mesh(ribbon_pts, half_w)
	ribbon_mi.material_override = ribbon_mat
	ribbon_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ribbon_mi)

	# Attach solid 3D beveled tactical arrowhead(s) pointing Actor -> Target (dual for mutual trade / pact / union)
	var arrowheads := _attach_arrowheads(root, ribbon_pts, base_col, is_dual, is_intention)

	var actor_col := _deme_color(state, from_deme, base_col)
	var target_col := _deme_color(state, to_deme, sec_col)
	var beat := _event_beat(ev_type)
	var beat_win := _beat_window(beat)
	var mid_idx := arc_pts.size() / 2

	var entry: Dictionary = {
		"root": root,
		"ribbon_mat": ribbon_mat,
		"arrowheads": arrowheads,
		"event_type": ev_type,
		"from_hex": from_hex,
		"to_hex": to_hex,
		"from_deme": from_deme,
		"to_deme": to_deme,
		"color": base_col,
		"secondary_color": sec_col,
		"arc_points": arc_pts,
		"ribbon_points": ribbon_pts,
		"ground_points": ground_pts,
		"p0": p0,
		"p1": p1,
		"apex": apex,
		"lat": lat,
		"beat_start": beat_win.x,
		"beat_end": beat_win.y,
		"is_intention": is_intention,
		"is_selected_intention": false,
		"is_temp_spotlight": is_temp_spotlight,
		"dim_factor": 1.0,
		"badge_pos": arc_pts[mid_idx] + Vector3(0.0, 0.24, 0.0),
		"badge_label": _format_badge_label(ev_type, ev, is_intention, _lang),
		"envoy": str(ev["envoy"]) if ev.has("envoy") else "",
		"priority": 25 if is_intention else _event_priority(ev_type),
		"units": [] as Array[Dictionary],
		"rings": [] as Array[Dictionary],
		"sparks": [] as Array[Dictionary],
		"shield_dome": null,
		"catapults": [] as Array[Dictionary],
		"boulders": [] as Array[Dictionary],
		"flames": [] as Array[Dictionary]
	}

	if not is_intention:
		_attach_arc_kinetics(entry, ev, actor_col, target_col, base_col, sec_col)

	return entry


func _attach_arrowheads(
	root: Node3D,
	ribbon_pts: PackedVector3Array,
	base_col: Color,
	is_dual: bool,
	is_intention: bool
) -> Array[Dictionary]:
	var heads: Array[Dictionary] = []
	var head_mesh := EvoWorldMeshKit.get_tactical_arrowhead_mesh()
	var sc := 0.86 if is_intention else 1.15

	var fwd_mat := _make_arrowhead_mat(base_col)
	var fwd_mi := MeshInstance3D.new()
	fwd_mi.mesh = head_mesh
	fwd_mi.material_override = fwd_mat
	fwd_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fwd_s := _sample_polyline(ribbon_pts, 1.0)
	fwd_mi.transform = Transform3D(_safe_looking_at(fwd_s["dir"]).scaled_local(Vector3.ONE * sc), fwd_s["pos"])
	root.add_child(fwd_mi)
	heads.append({
		"node": fwd_mi,
		"mat": fwd_mat,
		"reverse": false,
		"base_scale": sc
	})

	if is_dual:
		var rev_mat := _make_arrowhead_mat(base_col)
		var rev_mi := MeshInstance3D.new()
		rev_mi.mesh = head_mesh
		rev_mi.material_override = rev_mat
		rev_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var rev_s := _sample_polyline(ribbon_pts, 0.0)
		rev_mi.transform = Transform3D(_safe_looking_at(-rev_s["dir"]).scaled_local(Vector3.ONE * sc), rev_s["pos"])
		root.add_child(rev_mi)
		heads.append({
			"node": rev_mi,
			"mat": rev_mat,
			"reverse": true,
			"base_scale": sc
		})

	return heads


func _create_solo_entry(
	state: EvoTypes.WorldState,
	ev: Dictionary,
	parent: Node3D,
	is_temp_spotlight: bool
) -> Dictionary:
	var ev_type := str(ev["type"])
	var hex_id := str(ev["to_hex"]) if (ev.has("to_hex") and str(ev["to_hex"]) != "") else str(ev["from_hex"])
	var from_deme := str(ev["from_deme"]) if ev.has("from_deme") else ""
	var to_deme := str(ev["to_deme"]) if ev.has("to_deme") else from_deme
	var root := Node3D.new()
	root.name = "Solo_%s_%s" % [ev_type, hex_id]
	parent.add_child(root)

	var base_pos := EvoWorldCoords.hex_id_to_world(state, hex_id, 0.04)
	var col := EvoUiStyle.get_interaction_color(ev_type)
	var sec_col := _secondary_color(ev_type, col, ev)

	# Compact grounded 0.90u semantic ring collar (replaces 2.55u sky laser!)
	var aura_mat := _make_arc_shader_mat(col, sec_col, 4 if ev_type == "epidemic" else 1, 1.0, 0.34, 1.4, 0.56)
	var aura := MeshInstance3D.new()
	aura.mesh = _solo_aura_mesh
	aura.material_override = aura_mat
	aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	aura.position = base_pos
	root.add_child(aura)

	var ring_mat := _make_calm_fx_mat(col, 0.62, 0.72, true)
	var ring := MeshInstance3D.new()
	ring.mesh = _ring_mesh
	ring.material_override = ring_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position = base_pos + Vector3(0.0, 0.04, 0.0)
	root.add_child(ring)

	var motes: Array[Dictionary] = []
	for i in range(3):
		var orb := MeshInstance3D.new()
		orb.mesh = EvoWorldMeshKit.get_orb_mesh()
		orb.material_override = _make_calm_fx_mat(sec_col, 0.55, 0.68, false)
		orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		orb.scale = Vector3.ONE * 0.45
		root.add_child(orb)
		motes.append({"node": orb, "phase": float(i) / 3.0})

	var beat := _event_beat(ev_type)
	var beat_win := _beat_window(beat)
	return {
		"root": root,
		"pillar_mat": aura_mat,
		"ring": ring,
		"ring_mat": ring_mat,
		"motes": motes,
		"base_pos": base_pos,
		"event_type": ev_type,
		"from_hex": hex_id,
		"to_hex": hex_id,
		"from_deme": from_deme,
		"to_deme": to_deme,
		"color": col,
		"beat_start": beat_win.x,
		"beat_end": beat_win.y,
		"is_intention": false,
		"is_temp_spotlight": is_temp_spotlight,
		"dim_factor": 1.0,
		"badge_pos": base_pos + Vector3(0.0, 0.96, 0.0),
		"badge_label": _format_badge_label(ev_type, ev, false, _lang),
		"envoy": str(ev["envoy"]) if ev.has("envoy") else "",
		"priority": _event_priority(ev_type)
	}


func _attach_arc_kinetics(
	entry: Dictionary,
	ev: Dictionary,
	actor_col: Color,
	target_col: Color,
	base_col: Color,
	sec_col: Color
) -> void:
	var root: Node3D = entry["root"]
	var ev_type: String = entry["event_type"]
	var p1: Vector3 = entry["p1"]
	var ground_pts: PackedVector3Array = entry["ground_points"]
	var units: Array[Dictionary] = entry["units"]
	var rings: Array[Dictionary] = entry["rings"]
	var sparks: Array[Dictionary] = entry["sparks"]

	match ev_type:
		"war", "conquer", "revolt":
			# Marching 3-unit army column (scale 1.65): 1 standard-bearer leader + 2 warbands
			var soldier_mat := _make_tinted_unit_mat(actor_col.lightened(0.10), 0.14)
			var leader := MeshInstance3D.new()
			leader.mesh = EvoWorldMeshKit.get_standard_bearer_mesh()
			leader.material_override = soldier_mat
			leader.scale = Vector3.ONE * 1.65
			root.add_child(leader)
			units.append({
				"node": leader,
				"mode": "ground_march",
				"offset": 0.0,
				"lateral": 0.0,
				"speed": 0.44,
				"base_scale": 1.65
			})
			for i in range(2):
				var u := MeshInstance3D.new()
				u.mesh = EvoWorldMeshKit.get_warband_unit_mesh()
				u.material_override = soldier_mat
				u.scale = Vector3.ONE * 1.65
				root.add_child(u)
				units.append({
					"node": u,
					"mode": "ground_march",
					"offset": 0.095 + float(i) * 0.02,
					"lateral": -0.14 if i == 0 else 0.14,
					"speed": 0.44,
					"base_scale": 1.65
				})
			_add_impact_ring(root, rings, p1, base_col, 0.90, "shockwave")
			_add_spark_burst(root, sparks, p1 + Vector3(0.0, 0.16, 0.0), sec_col, 5, 0.44)

		"war_repelled", "raid_repelled":
			var is_war := ev_type == "war_repelled"
			var soldier_mat := _make_tinted_unit_mat(actor_col.lightened(0.10), 0.12)
			for i in range(2):
				var u := MeshInstance3D.new()
				if is_war and i == 0:
					u.mesh = EvoWorldMeshKit.get_standard_bearer_mesh()
				elif is_war:
					u.mesh = EvoWorldMeshKit.get_warband_unit_mesh()
				else:
					u.mesh = EvoWorldMeshKit.get_raider_unit_mesh()
				u.material_override = soldier_mat
				u.scale = Vector3.ONE * 1.58
				root.add_child(u)
				units.append({
					"node": u,
					"mode": "rebound",
					"offset": float(i) * 0.08,
					"lateral": -0.11 if i == 0 else 0.11,
					"speed": 0.52,
					"base_scale": 1.58
				})
			# Clean restrained translucent steel-blue bastion shield dome (alpha 0.34, ZERO white bloom!)
			var dome := MeshInstance3D.new()
			dome.mesh = EvoWorldMeshKit.get_shield_dome_mesh()
			var dome_mat := StandardMaterial3D.new()
			dome_mat.albedo_color = Color(0.28, 0.62, 0.88, 0.34)
			dome_mat.emission_enabled = true
			dome_mat.emission = Color("#38bdf8")
			dome_mat.emission_energy_multiplier = 0.52
			dome_mat.roughness = 0.45
			dome_mat.metallic = 0.12
			dome_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			dome_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			dome_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			dome.material_override = dome_mat
			dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			dome.position = Vector3(p1.x, p1.y - 0.14, p1.z)
			dome.scale = Vector3.ONE * 1.24
			root.add_child(dome)
			entry["shield_dome"] = {"node": dome, "mat": dome_mat}
			_add_impact_ring(root, rings, p1, Color("#38bdf8"), 0.92, "pulse")

		"raid", "pillage":
			# 2 fast leaning raiders (scale 1.60) + localized torch flame & smoke over scorched field
			var raider_mat := _make_tinted_unit_mat(actor_col.lightened(0.12), 0.14)
			for i in range(2):
				var u := MeshInstance3D.new()
				u.mesh = EvoWorldMeshKit.get_raider_unit_mesh()
				u.material_override = raider_mat
				u.scale = Vector3.ONE * 1.60
				root.add_child(u)
				units.append({
					"node": u,
					"mode": "ground_march",
					"offset": float(i) * 0.09,
					"lateral": -0.12 if i == 0 else 0.12,
					"speed": 0.60,
					"base_scale": 1.60
				})
			_add_impact_ring(root, rings, p1, base_col, 0.78, "shockwave")
			var flames: Array[Dictionary] = entry["flames"]
			var f_offsets: Array[Vector3] = [Vector3(-0.18, 0.0, 0.10), Vector3(0.14, 0.0, -0.12)]
			if ev_type != "pillage":
				f_offsets = [Vector3(0.08, 0.0, 0.06)]
			for fi in range(f_offsets.size()):
				var fl_mi := MeshInstance3D.new()
				fl_mi.mesh = _flame_mesh
				var fl_mat := EvoWorldMeshKit.make_vertex_color_material(0.55, 0.0, true)
				fl_mat.emission_enabled = true
				fl_mat.emission = Color("#ea580c")
				fl_mat.emission_energy_multiplier = 0.85
				fl_mi.material_override = fl_mat
				fl_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var fpos := Vector3(p1.x, p1.y - 0.14, p1.z) + f_offsets[fi]
				fl_mi.position = fpos
				root.add_child(fl_mi)
				flames.append({"node": fl_mi, "base_pos": fpos, "phase": float(fi) * 2.1, "is_smoke": false})

				var sm := MeshInstance3D.new()
				sm.mesh = EvoWorldMeshKit.get_orb_mesh()
				sm.material_override = _make_calm_fx_mat(Color("#475569"), 0.18, 0.44, false)
				sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				sm.position = fpos + Vector3(0.0, 0.24, 0.0)
				root.add_child(sm)
				flames.append({"node": sm, "base_pos": fpos, "phase": float(fi) * 1.9 + 0.4, "is_smoke": true})

		"betrayal", "betray":
			var raider_mat := _make_tinted_unit_mat(actor_col.lightened(0.10), 0.14)
			for i in range(2):
				var u := MeshInstance3D.new()
				u.mesh = EvoWorldMeshKit.get_raider_unit_mesh()
				u.material_override = raider_mat
				u.scale = Vector3.ONE * 1.58
				root.add_child(u)
				units.append({
					"node": u,
					"mode": "ground_march",
					"offset": float(i) * 0.09,
					"lateral": -0.11 if i == 0 else 0.11,
					"speed": 0.56,
					"base_scale": 1.58
				})
			_add_impact_ring(root, rings, p1, base_col, 0.96, "shockwave")
			_add_spark_burst(root, sparks, p1 + Vector3(0.0, 0.18, 0.0), sec_col, 6, 0.48)

		"siege":
			# 2 bold wooden catapults (scale 1.70) firing dark stone boulders with warm amber trail
			var catapults: Array[Dictionary] = entry["catapults"]
			var boulders: Array[Dictionary] = entry["boulders"]
			var aim_sample := _sample_polyline(ground_pts, 0.34)
			var base_cat_pos: Vector3 = aim_sample["pos"]
			var cat_dir := Vector3(p1.x - base_cat_pos.x, 0.0, p1.z - base_cat_pos.z).normalized()
			var cat_right := Vector3(-cat_dir.z, 0.0, cat_dir.x).normalized()
			var boulder_mat := _make_tinted_unit_mat(Color("#574f48"), 0.22)
			boulder_mat.emission = Color("#d97706")
			for ci in range(2):
				var side_off := -0.28 if ci == 0 else 0.28
				var cpos := base_cat_pos + cat_right * side_off
				var cat := MeshInstance3D.new()
				cat.mesh = EvoWorldMeshKit.get_catapult_mesh()
				cat.material_override = _vc_mat_rough
				var crot := _safe_looking_at(cat_dir)
				cat.transform = Transform3D(crot.scaled_local(Vector3.ONE * 1.70), cpos)
				root.add_child(cat)
				catapults.append({"node": cat, "base_pos": cpos, "base_rot": crot, "phase": float(ci) * 0.5})

				var bld := MeshInstance3D.new()
				bld.mesh = EvoWorldMeshKit.get_boulder_mesh()
				bld.material_override = boulder_mat
				bld.scale = Vector3.ONE * 1.65
				root.add_child(bld)
				var trail_nodes: Array[Node3D] = []
				for ti in range(2):
					var tr_orb := MeshInstance3D.new()
					tr_orb.mesh = EvoWorldMeshKit.get_orb_mesh()
					tr_orb.material_override = _make_calm_fx_mat(Color("#f59e0b") if ti == 0 else Color("#d97706"), 0.78, 0.52 - float(ti) * 0.16, false)
					tr_orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					tr_orb.scale = Vector3.ONE * (0.68 - float(ti) * 0.18)
					root.add_child(tr_orb)
					trail_nodes.append(tr_orb)
				boulders.append({
					"node": bld,
					"trails": trail_nodes,
					"start": cpos + Vector3(0.0, 0.28, 0.0),
					"end": p1 + Vector3(0.0, 0.10, 0.0),
					"apex": 1.24 + float(ci) * 0.16,
					"phase": float(ci) * 0.45 + 0.18
				})
			_add_impact_ring(root, rings, p1, Color("#dc2626"), 0.92, "shockwave")
			_add_spark_burst(root, sparks, p1 + Vector3(0.0, 0.14, 0.0), Color("#f59e0b"), 5, 0.40)

		"ally_support":
			var ally_mat := _make_tinted_unit_mat(actor_col.lightened(0.12), 0.14)
			var leader := MeshInstance3D.new()
			leader.mesh = EvoWorldMeshKit.get_standard_bearer_mesh()
			leader.material_override = ally_mat
			leader.scale = Vector3.ONE * 1.58
			root.add_child(leader)
			units.append({"node": leader, "mode": "ground_march", "offset": 0.0, "lateral": 0.0, "speed": 0.48, "base_scale": 1.58})
			for i in range(2):
				var u := MeshInstance3D.new()
				u.mesh = EvoWorldMeshKit.get_warband_unit_mesh()
				u.material_override = ally_mat
				u.scale = Vector3.ONE * 1.58
				root.add_child(u)
				units.append({"node": u, "mode": "ground_march", "offset": 0.09, "lateral": -0.13 if i == 0 else 0.13, "speed": 0.48, "base_scale": 1.58})
			_add_impact_ring(root, rings, p1, sec_col, 0.84, "pulse")

		"trade", "exchange":
			var is_mutual := bool(ev["mutual"]) if ev.has("mutual") else false
			var cart_a := MeshInstance3D.new()
			cart_a.mesh = EvoWorldMeshKit.get_caravan_cart_mesh()
			cart_a.material_override = _vc_mat_rough
			cart_a.scale = Vector3.ONE * 1.62
			root.add_child(cart_a)
			units.append({"node": cart_a, "mode": "ground_cart", "offset": 0.22, "lateral": 0.11 if is_mutual else 0.0, "speed": 0.28, "reverse": false, "base_scale": 1.62})
			if is_mutual:
				var cart_b := MeshInstance3D.new()
				cart_b.mesh = EvoWorldMeshKit.get_caravan_cart_mesh()
				cart_b.material_override = _vc_mat_rough
				cart_b.scale = Vector3.ONE * 1.62
				root.add_child(cart_b)
				units.append({"node": cart_b, "mode": "ground_cart", "offset": 0.68, "lateral": -0.11, "speed": 0.28, "reverse": true, "base_scale": 1.62})

		"trade_blocked":
			var cart := MeshInstance3D.new()
			cart.mesh = EvoWorldMeshKit.get_caravan_cart_mesh()
			cart.material_override = _vc_mat_rough
			cart.scale = Vector3.ONE * 1.60
			root.add_child(cart)
			units.append({"node": cart, "mode": "rebound", "offset": 0.0, "lateral": 0.0, "speed": 0.42, "base_scale": 1.60})
			var mid_g := _sample_polyline(ground_pts, 0.56)
			var bar := MeshInstance3D.new()
			bar.mesh = EvoWorldMeshKit.get_barricade_mesh()
			bar.material_override = _vc_mat_rough
			var bdir := Vector3((mid_g["dir"] as Vector3).x, 0.0, (mid_g["dir"] as Vector3).z)
			bar.transform = Transform3D(_safe_looking_at(bdir).scaled_local(Vector3.ONE * 1.45), mid_g["pos"])
			root.add_child(bar)

		"aid", "cooperate":
			var is_rescue := bool(ev["is_rescue"]) if ev.has("is_rescue") else false
			var cart := MeshInstance3D.new()
			cart.mesh = EvoWorldMeshKit.get_caravan_cart_mesh()
			cart.material_override = _vc_mat_rough
			cart.scale = Vector3.ONE * 1.62
			root.add_child(cart)
			units.append({"node": cart, "mode": "ground_cart", "offset": 0.0, "lateral": 0.0, "speed": 0.34 if is_rescue else 0.28, "reverse": false, "base_scale": 1.62})
			_add_impact_ring(root, rings, p1, Color("#2dd4bf"), 0.88 if is_rescue else 0.76, "soothe")

		"pact", "accept_pact", "walled_union", "union", "merge", "symbiosis":
			# 2 robed diplomatic heralds (scale 1.65) meeting cleanly at road midpoint!
			var envoy_a := MeshInstance3D.new()
			envoy_a.mesh = EvoWorldMeshKit.get_envoy_figure_mesh()
			envoy_a.material_override = _make_tinted_unit_mat(actor_col.lerp(Color.WHITE, 0.55), 0.10)
			envoy_a.scale = Vector3.ONE * 1.65
			root.add_child(envoy_a)
			units.append({"node": envoy_a, "mode": "ground_meet", "offset": 0.0, "lateral": 0.0, "speed": 0.34, "reverse": false, "base_scale": 1.65})

			var envoy_b := MeshInstance3D.new()
			envoy_b.mesh = EvoWorldMeshKit.get_envoy_figure_mesh()
			envoy_b.material_override = _make_tinted_unit_mat(target_col.lerp(Color.WHITE, 0.55), 0.10)
			envoy_b.scale = Vector3.ONE * 1.65
			root.add_child(envoy_b)
			units.append({"node": envoy_b, "mode": "ground_meet", "offset": 0.0, "lateral": 0.0, "speed": 0.34, "reverse": true, "base_scale": 1.65})
			_add_impact_ring(root, rings, p1, base_col, 0.82, "soothe")

		"offer_pact", "offer_union", "absorption", "envoy":
			# 1 robed diplomatic herald (scale 1.65) marching Actor -> Target
			var envoy := MeshInstance3D.new()
			envoy.mesh = EvoWorldMeshKit.get_envoy_figure_mesh()
			envoy.material_override = _make_tinted_unit_mat(actor_col.lerp(Color.WHITE, 0.55), 0.10)
			envoy.scale = Vector3.ONE * 1.65
			root.add_child(envoy)
			units.append({"node": envoy, "mode": "ground_march", "offset": 0.0, "lateral": 0.0, "speed": 0.38, "reverse": false, "base_scale": 1.65})
			_add_impact_ring(root, rings, p1, base_col, 0.78, "soothe")

		"break_pact", "proposal_rejected":
			# 1 robed diplomatic herald (scale 1.65) marching out and recoiling back
			var is_cb := bool(ev["casus_belli"]) if ev.has("casus_belli") else false
			var rcol := Color("#ef4444") if (is_cb or ev_type == "break_pact") else Color("#94a3b8")
			var envoy := MeshInstance3D.new()
			envoy.mesh = EvoWorldMeshKit.get_envoy_figure_mesh()
			envoy.material_override = _make_tinted_unit_mat(actor_col.lerp(Color.WHITE, 0.55), 0.08)
			envoy.scale = Vector3.ONE * 1.65
			root.add_child(envoy)
			units.append({"node": envoy, "mode": "rebound", "offset": 0.0, "lateral": 0.0, "speed": 0.44, "base_scale": 1.65})
			var mid_g := _sample_polyline(ground_pts, 0.56)["pos"] as Vector3
			_add_spark_burst(root, sparks, mid_g + Vector3(0.0, 0.24, 0.0), rcol, 5, 0.34)
			if ev_type == "break_pact":
				_add_impact_ring(root, rings, p1, Color("#fb923c"), 0.80, "shockwave")

		"demand_tribute", "tribute", "pay_tribute", "vassal":
			if ev_type in ["tribute", "pay_tribute", "vassal"]:
				var tcart := MeshInstance3D.new()
				tcart.mesh = EvoWorldMeshKit.get_tribute_cart_mesh()
				tcart.material_override = _vc_mat_metal
				tcart.scale = Vector3.ONE * 1.62
				root.add_child(tcart)
				units.append({"node": tcart, "mode": "ground_cart", "offset": 0.0, "lateral": 0.0, "speed": 0.28, "reverse": false, "base_scale": 1.62})
			if ev_type in ["demand_tribute", "vassal"]:
				var envoy := MeshInstance3D.new()
				envoy.mesh = EvoWorldMeshKit.get_envoy_figure_mesh()
				envoy.material_override = _make_tinted_unit_mat(actor_col.lerp(Color.WHITE, 0.50), 0.10)
				envoy.scale = Vector3.ONE * 1.65
				root.add_child(envoy)
				units.append({"node": envoy, "mode": "ground_march", "offset": 0.16 if ev_type == "vassal" else 0.0, "lateral": 0.12 if ev_type == "vassal" else 0.0, "speed": 0.36, "reverse": false, "base_scale": 1.65})
			_add_impact_ring(root, rings, p1, base_col, 0.78, "pulse")

		"colonize", "settle", "migration", "migrate", "refugee_flight", "city_split":
			var wagon := MeshInstance3D.new()
			wagon.mesh = EvoWorldMeshKit.get_settler_wagon_mesh()
			wagon.material_override = _vc_mat_rough
			wagon.scale = Vector3.ONE * 1.65
			root.add_child(wagon)
			units.append({"node": wagon, "mode": "ground_cart", "offset": 0.0, "lateral": 0.0, "speed": 0.30, "reverse": false, "base_scale": 1.65})
			_add_impact_ring(root, rings, p1, base_col, 0.82, "soothe")

		"epidemic_spread", "epidemic":
			for i in range(3):
				var spore := MeshInstance3D.new()
				spore.mesh = EvoWorldMeshKit.get_orb_mesh()
				spore.material_override = _make_calm_fx_mat(sec_col, 0.45, 0.64, false)
				spore.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				spore.scale = Vector3.ONE * (0.48 + float(i % 2) * 0.18)
				root.add_child(spore)
				units.append({"node": spore, "mode": "spore_orb", "offset": float(i) / 3.0, "speed": 0.26})
			_add_impact_ring(root, rings, p1, Color("#84cc16"), 0.88, "pulse")

		_:
			var envoy := MeshInstance3D.new()
			envoy.mesh = EvoWorldMeshKit.get_envoy_figure_mesh()
			envoy.material_override = _make_tinted_unit_mat(actor_col.lerp(Color.WHITE, 0.55), 0.08)
			envoy.scale = Vector3.ONE * 1.60
			root.add_child(envoy)
			units.append({"node": envoy, "mode": "ground_march", "offset": 0.0, "lateral": 0.0, "speed": 0.36, "reverse": false, "base_scale": 1.60})
			_add_impact_ring(root, rings, p1, base_col, 0.78, "soothe")


func _add_impact_ring(
	parent: Node3D,
	rings: Array[Dictionary],
	pos: Vector3,
	col: Color,
	max_r: float,
	kind: String
) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _ring_mesh
	var mat := _make_calm_fx_mat(col, 0.68, 0.72, true)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(pos.x, pos.y - 0.14, pos.z)
	parent.add_child(mi)
	rings.append({"node": mi, "mat": mat, "max_r": max_r, "kind": kind})


func _add_spark_burst(
	parent: Node3D,
	sparks: Array[Dictionary],
	origin: Vector3,
	col: Color,
	count: int,
	radius: float
) -> void:
	var mat := _make_calm_fx_mat(col, 0.85, 0.80, false)
	for i in range(count):
		var a := TAU * float(i) / float(count) + 0.3
		var sp := MeshInstance3D.new()
		sp.mesh = EvoWorldMeshKit.get_orb_mesh()
		sp.material_override = mat
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sp.scale = Vector3.ONE * 0.38
		parent.add_child(sp)
		sparks.append({
			"node": sp,
			"origin": origin,
			"dir": Vector3(cos(a), 0.55 + float(i % 2) * 0.35, sin(a)).normalized(),
			"radius": radius,
			"phase": float(i) * 0.17
		})


# ============================================================================
# REAL-TIME ANIMATION LOOP (3-Beat Choreography -> Calm Ambient Persistence)
# ============================================================================

func _update_animations(delta: float) -> void:
	var in_tree := is_inside_tree()
	for mover in _ground_movers:
		var raw_node: Variant = mover["node"]
		if not is_instance_valid(raw_node):
			continue
		var node := raw_node as Node3D
		if in_tree and not node.is_visible_in_tree():
			continue
		var pts: PackedVector3Array = mover["points"]
		var u := fposmod(_anim_time * float(mover["speed"]) + float(mover["phase"]), 1.0)
		var sample := _sample_polyline(pts, u)
		var pos: Vector3 = sample["pos"]
		pos.y += absf(sin(_anim_time * 11.0 + float(mover["phase"]) * 8.0)) * float(mover["bob_amp"])
		var sc := float(mover["base_scale"])
		node.transform = Transform3D(_safe_looking_at(sample["dir"]).scaled_local(Vector3.ONE * sc), pos)

	var norm_replay := clampf(_replay_elapsed / maxf(0.01, _effective_replay_dur), 0.0, 1.0)
	for entry in _arc_entries:
		_animate_arc_entry(entry, norm_replay)
	for solo in _solo_entries:
		_animate_solo_entry(solo, norm_replay)

	if not _temp_spotlight_entry.is_empty():
		var tr_t := float(_temp_spotlight_entry["temp_replay_t"]) if _temp_spotlight_entry.has("temp_replay_t") else 1.0
		tr_t = minf(1.0, tr_t + delta / 1.15)
		_temp_spotlight_entry["temp_replay_t"] = tr_t
		if _temp_spotlight_entry.has("arc_points"):
			_animate_arc_entry(_temp_spotlight_entry, tr_t, true)
		else:
			_animate_solo_entry(_temp_spotlight_entry, tr_t, true)


func _animate_arc_entry(entry: Dictionary, norm_replay: float, force_local: bool = false) -> void:
	var raw_root: Variant = entry["root"]
	if not is_instance_valid(raw_root):
		return
	var root := raw_root as Node3D
	if not root.visible:
		return

	var ribbon_mat: ShaderMaterial = entry["ribbon_mat"]
	var is_intention := bool(entry["is_intention"])
	var reveal := 1.0
	var local_t := 1.0
	if not is_intention:
		if force_local:
			local_t = norm_replay
			reveal = clampf(local_t / 0.72, 0.0, 1.0)
		else:
			var b0 := float(entry["beat_start"])
			var b1 := float(entry["beat_end"])
			if norm_replay < b0:
				reveal = 0.0
				local_t = 0.0
			elif norm_replay < b1:
				local_t = clampf((norm_replay - b0) / maxf(0.01, b1 - b0), 0.0, 1.0)
				reveal = clampf(local_t / 0.72, 0.0, 1.0)
			else:
				reveal = 1.0
				local_t = 1.0

	ribbon_mat.set_shader_parameter("progress_reveal", reveal)

	# Smoothly settle opacity from 0.74 during active turn beat to 0.42 in calm ambient rest
	var dim_val := float(entry["dim_factor"])
	var is_spot := dim_val > 1.05 or bool(entry["is_temp_spotlight"])
	var settle_t := clampf(_post_replay_elapsed / 0.65, 0.0, 1.0) if (not force_local and local_t >= 0.999) else 0.0
	var opacity := 0.54 if is_intention else (0.78 if is_spot else lerpf(0.74, 0.42, settle_t))
	ribbon_mat.set_shader_parameter("opacity_scale", opacity)

	# Sync 3D tactical arrowheads with ribbon reveal & focus opacity
	var arc_pts: PackedVector3Array = entry["arc_points"]
	var ribbon_pts: PackedVector3Array = entry["ribbon_points"]
	var heads: Array[Dictionary] = entry["arrowheads"]
	for h_info in heads:
		var hnode: Node3D = h_info["node"]
		var hmat: StandardMaterial3D = h_info["mat"]
		var is_rev := bool(h_info["reverse"])
		var h_scale := float(h_info["base_scale"])
		if is_intention:
			hnode.visible = true
		elif is_rev:
			hnode.visible = reveal >= 0.10
		else:
			hnode.visible = reveal >= 0.05
			if hnode.visible:
				var cur_t := clampf(reveal, 0.05, 1.0)
				var hs := _sample_polyline(ribbon_pts, cur_t)
				hnode.transform = Transform3D(_safe_looking_at(hs["dir"]).scaled_local(Vector3.ONE * h_scale), hs["pos"])
		var h_alpha := 0.92 if is_spot else (0.24 if dim_val < 0.35 else (0.52 if is_intention else lerpf(0.88, 0.64, settle_t)))
		hmat.albedo_color.a = h_alpha
		hmat.emission_energy_multiplier = 0.55 if is_spot else (0.12 if dim_val < 0.35 else 0.26)

	if is_intention:
		return

	var active := reveal > 0.01
	var show_kinetics := active and dim_val >= 0.35
	var in_ambient := local_t >= 0.999
	var ground_pts: PackedVector3Array = entry["ground_points"]
	var units: Array[Dictionary] = entry["units"]

	for u_info in units:
		var u_node: Node3D = u_info["node"]
		u_node.visible = show_kinetics
		if not show_kinetics:
			continue
		var mode := str(u_info["mode"])
		var spd := float(u_info["speed"])
		var off := float(u_info["offset"])
		var cycle := fposmod(_anim_time * spd + off, 1.0) if in_ambient else clampf(local_t * 1.15 - off, 0.0, 1.0)

		if mode == "ground_march" or mode == "ground_cart":
			var t_u := (1.0 - cycle) if (u_info.has("reverse") and bool(u_info["reverse"])) else cycle
			var s := _sample_polyline(ground_pts, t_u)
			var pos: Vector3 = s["pos"]
			var raw_dir: Vector3 = -s["dir"] if (u_info.has("reverse") and bool(u_info["reverse"])) else s["dir"]
			var dir := Vector3(raw_dir.x, raw_dir.y * (0.45 if mode == "ground_cart" else 0.0), raw_dir.z)
			var right := Vector3(-raw_dir.z, 0.0, raw_dir.x).normalized()
			pos += right * float(u_info["lateral"])
			var bob_freq := 14.0 if mode == "ground_march" else 10.0
			var bob_h := 0.042 if mode == "ground_march" else 0.014
			pos.y += absf(sin(_anim_time * bob_freq + off * 18.0)) * bob_h
			var u_scale := float(u_info["base_scale"]) if u_info.has("base_scale") else 1.60
			u_node.transform = Transform3D(_safe_looking_at(dir).scaled_local(Vector3.ONE * u_scale), pos)

		elif mode == "ground_meet":
			# Bilateral heralds walk out from both cities and meet cleanly at road midpoint (0.44 / 0.56)
			var walk_t := clampf(cycle / 0.48, 0.0, 1.0)
			var is_rev := u_info.has("reverse") and bool(u_info["reverse"])
			var t_u := lerpf(0.92, 0.56, walk_t) if is_rev else lerpf(0.08, 0.44, walk_t)
			var s := _sample_polyline(ground_pts, t_u)
			var pos: Vector3 = s["pos"]
			var raw_dir: Vector3 = -s["dir"] if is_rev else s["dir"]
			var dir := Vector3(raw_dir.x, 0.0, raw_dir.z)
			if walk_t < 0.99:
				pos.y += absf(sin(_anim_time * 13.0)) * 0.036
			else:
				pos.y += sin(_anim_time * 3.2) * 0.012
			var m_scale := float(u_info["base_scale"]) if u_info.has("base_scale") else 1.65
			u_node.transform = Transform3D(_safe_looking_at(dir).scaled_local(Vector3.ONE * m_scale), pos)

		elif mode == "rebound":
			var prog := cycle
			var t_u := (prog / 0.56) * 0.66 if prog <= 0.56 else lerpf(0.66, 0.20, (prog - 0.56) / 0.44)
			var s := _sample_polyline(ground_pts, t_u)
			var pos: Vector3 = s["pos"]
			var sdir: Vector3 = s["dir"]
			var fwd := Vector3(sdir.x, 0.0, sdir.z) * (1.0 if prog <= 0.56 else -1.0)
			var right := Vector3(-sdir.z, 0.0, sdir.x).normalized()
			pos += right * float(u_info["lateral"])
			if prog > 0.56:
				var rb := (prog - 0.56) / 0.44
				pos.y += sin(rb * PI) * 0.12
			else:
				pos.y += absf(sin(_anim_time * 15.0 + off * 14.0)) * 0.042
			var r_scale := float(u_info["base_scale"]) if u_info.has("base_scale") else 1.58
			u_node.transform = Transform3D(_safe_looking_at(fwd).scaled_local(Vector3.ONE * r_scale), pos)

		elif mode == "spore_orb":
			var s := _sample_polyline(arc_pts, cycle)
			var pos: Vector3 = s["pos"]
			pos.y += sin(_anim_time * 3.2 + off * 9.0) * 0.08
			pos.x += cos(_anim_time * 2.4 + off * 7.0) * 0.06
			u_node.position = pos

	# Siege catapults & dark stone boulders with warm amber trails
	var catapults: Array[Dictionary] = entry["catapults"]
	for cat_info in catapults:
		var cnode: Node3D = cat_info["node"]
		cnode.visible = show_kinetics
		if show_kinetics:
			var launch := fposmod(_anim_time * 0.55 + float(cat_info["phase"]), 1.0)
			var kick := exp(-launch * 14.0) * 0.14
			var brot: Basis = cat_info["base_rot"]
			cnode.transform = Transform3D(brot.rotated(brot.x, kick).scaled_local(Vector3.ONE * 1.70), cat_info["base_pos"])

	var boulders: Array[Dictionary] = entry["boulders"]
	for b_info in boulders:
		var bnode: Node3D = b_info["node"]
		bnode.visible = show_kinetics
		var trails: Array[Node3D] = b_info["trails"]
		if show_kinetics:
			var b_t := fposmod(_anim_time * 0.55 + float(b_info["phase"]), 1.0) if in_ambient else clampf(local_t * 1.25 - float(b_info["phase"]) * 0.25, 0.0, 1.0)
			var bpos := EvoWorldCoords.sample_arc(b_info["start"], b_info["end"], float(b_info["apex"]), b_t, 0.0)
			bnode.position = bpos
			bnode.rotation = Vector3(_anim_time * 6.0, _anim_time * 4.5, 0.0)
			for ti in range(trails.size()):
				var tr_t := maxf(0.0, b_t - float(ti + 1) * 0.055)
				trails[ti].visible = b_t > 0.04
				trails[ti].position = EvoWorldCoords.sample_arc(b_info["start"], b_info["end"], float(b_info["apex"]), tr_t, 0.0)
		else:
			for tr_node in trails:
				tr_node.visible = false

	# Restrained translucent steel-blue bastion shield dome pulse on repelled events
	if entry["shield_dome"] != null:
		var sd: Dictionary = entry["shield_dome"]
		var dnode: Node3D = sd["node"]
		var dmat: StandardMaterial3D = sd["mat"]
		dnode.visible = show_kinetics
		if show_kinetics:
			var impact_pulse := 0.5 + 0.5 * sin(_anim_time * 4.4)
			dnode.scale = Vector3.ONE * (1.20 + 0.05 * impact_pulse)
			dmat.emission_energy_multiplier = 0.44 + 0.22 * impact_pulse

	# Localized torch flames & rising ash smoke
	var flames: Array[Dictionary] = entry["flames"]
	for fl_info in flames:
		var fnode: Node3D = fl_info["node"]
		fnode.visible = show_kinetics
		if not show_kinetics:
			continue
		var ph := float(fl_info["phase"])
		var bpos: Vector3 = fl_info["base_pos"]
		if bool(fl_info["is_smoke"]):
			var rise := fposmod(_anim_time * 0.52 + ph, 1.0)
			fnode.position = bpos + Vector3(sin(_anim_time * 2.0 + ph) * 0.07, 0.14 + rise * 0.46, cos(_anim_time * 1.7 + ph) * 0.06)
			fnode.scale = Vector3.ONE * (0.40 + rise * 0.45)
		else:
			var flick := 0.88 + 0.24 * sin(_anim_time * 11.0 + ph)
			fnode.scale = Vector3(1.0, flick * 1.08, 1.0)

	# Restrained Impact / Soothe Rings
	var ring_dim := 0.35 if dim_val < 0.35 else 1.0
	var rings: Array[Dictionary] = entry["rings"]
	for r_info in rings:
		var rnode: Node3D = r_info["node"]
		var rmat: StandardMaterial3D = r_info["mat"]
		var r_active := active and (in_ambient or local_t >= 0.45)
		rnode.visible = r_active
		if not r_active:
			continue
		var kind := str(r_info["kind"])
		var max_r := float(r_info["max_r"])
		if kind == "pulse":
			var pu := 0.5 + 0.5 * sin(_anim_time * 3.4)
			var sc := lerpf(max_r * 0.76, max_r, pu)
			rnode.scale = Vector3(sc, 1.0, sc)
			rmat.albedo_color.a = lerpf(0.62, 0.34, pu) * ring_dim
		else:
			var wave := fposmod(_anim_time * (0.78 if kind == "shockwave" else 0.48), 1.0)
			var sc := lerpf(0.24, max_r, wave)
			rnode.scale = Vector3(sc, 1.0, sc)
			rmat.albedo_color.a = (1.0 - wave) * 0.72 * ring_dim

	# Impact / Fracture Sparks
	var sparks: Array[Dictionary] = entry["sparks"]
	for sp_info in sparks:
		var snode: Node3D = sp_info["node"]
		var sp_active := show_kinetics and (in_ambient or local_t >= 0.45)
		snode.visible = sp_active
		if not sp_active:
			continue
		var p := fposmod(_anim_time * 0.95 + float(sp_info["phase"]), 1.0)
		var orig: Vector3 = sp_info["origin"]
		var sdir: Vector3 = sp_info["dir"]
		snode.position = orig + sdir * (float(sp_info["radius"]) * p) - Vector3(0.0, p * p * 0.22, 0.0)
		snode.scale = Vector3.ONE * (0.38 * (1.0 - p * 0.75))


func _animate_solo_entry(solo: Dictionary, norm_replay: float, force_local: bool = false) -> void:
	var raw_root: Variant = solo["root"]
	if not is_instance_valid(raw_root):
		return
	var root := raw_root as Node3D
	if not root.visible:
		return
	var reveal := 1.0
	if force_local:
		reveal = clampf(norm_replay / 0.65, 0.0, 1.0)
	else:
		var b0 := float(solo["beat_start"])
		var b1 := float(solo["beat_end"])
		reveal = 0.0 if norm_replay < b0 else clampf((norm_replay - b0) / maxf(0.01, (b1 - b0) * 0.7), 0.0, 1.0)

	(solo["pillar_mat"] as ShaderMaterial).set_shader_parameter("progress_reveal", reveal)
	var solo_dim := 0.32 if float(solo["dim_factor"]) < 0.35 else 1.0
	var active := reveal > 0.02
	var ring: Node3D = solo["ring"]
	var rmat: StandardMaterial3D = solo["ring_mat"]
	ring.visible = active
	if active:
		var wave := fposmod(_anim_time * 0.55, 1.0)
		var sc := lerpf(0.32, 0.92, wave)
		ring.scale = Vector3(sc, 1.0, sc)
		rmat.albedo_color.a = (1.0 - wave) * 0.72 * solo_dim

	var base_pos: Vector3 = solo["base_pos"]
	var show_motes := active and float(solo["dim_factor"]) >= 0.35
	var motes: Array[Dictionary] = solo["motes"]
	for m in motes:
		var mnode: Node3D = m["node"]
		mnode.visible = show_motes
		if show_motes:
			var u := fposmod(_anim_time * 0.42 + float(m["phase"]), 1.0)
			var ang := u * TAU * 1.4 + float(m["phase"]) * TAU
			var rad := lerpf(0.38, 0.14, u)
			mnode.position = base_pos + Vector3(cos(ang) * rad, u * 0.88, sin(ang) * rad)
			mnode.scale = Vector3.ONE * (0.44 * sin(u * PI))


# ============================================================================
# FILTERING, SELECTION-SCOPED FOCUS & SPOTLIGHTING
# ============================================================================

func _is_entry_visible(entry: Dictionary) -> bool:
	return EvoUiStyle.matches_interaction_filter(str(entry["event_type"]), _active_filter)


func _raw_event_involves_deme(state: EvoTypes.WorldState, ev: Dictionary, deme_id: String) -> bool:
	if deme_id == "":
		return false
	if (ev.has("from_deme") and str(ev["from_deme"]) == deme_id) or (ev.has("to_deme") and str(ev["to_deme"]) == deme_id):
		return true
	if state != null and state.demes.has(deme_id):
		var d: EvoTypes.Deme = state.demes[deme_id]
		var fh := str(ev["from_hex"]) if ev.has("from_hex") else ""
		var th := str(ev["to_hex"]) if ev.has("to_hex") else ""
		return d.urban_hex_ids.has(fh) or d.urban_hex_ids.has(th)
	return false


func _entry_involves_selected(entry: Dictionary) -> bool:
	if _selected_deme_id == "":
		return true
	if str(entry["from_deme"]) == _selected_deme_id or str(entry["to_deme"]) == _selected_deme_id:
		return true
	if _state != null and _state.demes.has(_selected_deme_id):
		var d: EvoTypes.Deme = _state.demes[_selected_deme_id]
		return d.urban_hex_ids.has(str(entry["from_hex"])) or d.urban_hex_ids.has(str(entry["to_hex"]))
	return false


func _entry_matches_spotlight(entry: Dictionary) -> bool:
	if not _spotlight_active:
		return false
	var ef := str(entry["from_hex"])
	var et := str(entry["to_hex"])
	var ev_type := str(entry["event_type"])
	var same_pair := (ef == _spotlight_from_hex and et == _spotlight_to_hex) or (ef == _spotlight_to_hex and et == _spotlight_from_hex)
	if not same_pair:
		return false
	return _spotlight_event_type == "" or ev_type == _spotlight_event_type


func _clear_temp_spotlight() -> void:
	_clear_children(_spotlight_temp_root)
	_temp_spotlight_entry = {}


func _sync_spotlight_temp_arc() -> void:
	_clear_temp_spotlight()
	if not _spotlight_active or _state == null:
		return
	for entry in _arc_entries:
		if _entry_matches_spotlight(entry):
			return
	for solo in _solo_entries:
		if _entry_matches_spotlight(solo):
			return
	if _spotlight_from_hex == "" or not _state.cells.has(_spotlight_from_hex):
		return
	var ev_type := _spotlight_event_type if _spotlight_event_type != "" else "envoy"
	var synth_ev := {
		"type": ev_type,
		"from_hex": _spotlight_from_hex,
		"to_hex": _spotlight_to_hex
	}
	if _spotlight_from_hex != _spotlight_to_hex and _state.cells.has(_spotlight_to_hex):
		_temp_spotlight_entry = _create_arc_entry(_state, synth_ev, 0, _spotlight_temp_root, false, true)
		_temp_spotlight_entry["temp_replay_t"] = 1.0
	else:
		_temp_spotlight_entry = _create_solo_entry(_state, synth_ev, _spotlight_temp_root, true)
		_temp_spotlight_entry["temp_replay_t"] = 1.0


func _apply_filter_and_spotlight() -> void:
	for cat in _ground_groups.keys():
		(_ground_groups[cat] as Node3D).visible = (_active_filter == "all" or _active_filter == str(cat))
	var show_vassal := (_active_filter == "all" or _active_filter == "diplomacy" or _active_filter == "economy")
	for vn in _vassal_nodes:
		if is_instance_valid(vn):
			vn.visible = show_vassal

	for entry in _arc_entries:
		var vis := _is_entry_visible(entry)
		var root: Node3D = entry["root"]
		root.visible = vis
		if not vis:
			continue
		var dim := 1.0
		if _spotlight_active:
			dim = 1.4 if _entry_matches_spotlight(entry) else 0.18
		elif bool(entry["is_intention"]):
			dim = 0.48 if bool(entry["is_selected_intention"]) else (0.28 if _selected_deme_id != "" else 0.42)
		elif _selected_deme_id != "":
			dim = 1.0 if _entry_involves_selected(entry) else 0.28
		entry["dim_factor"] = dim
		(entry["ribbon_mat"] as ShaderMaterial).set_shader_parameter("dim_factor", dim)
		_sync_arrowhead_dim(entry, dim)

	for solo in _solo_entries:
		var vis := _is_entry_visible(solo)
		var root: Node3D = solo["root"]
		root.visible = vis
		if not vis:
			continue
		var dim := 1.0
		if _spotlight_active:
			dim = 1.4 if _entry_matches_spotlight(solo) else 0.18
		elif _selected_deme_id != "":
			dim = 1.0 if _entry_involves_selected(solo) else 0.28
		solo["dim_factor"] = dim
		(solo["pillar_mat"] as ShaderMaterial).set_shader_parameter("dim_factor", dim)

	if not _temp_spotlight_entry.is_empty():
		if _temp_spotlight_entry.has("ribbon_mat"):
			_temp_spotlight_entry["dim_factor"] = 1.4
			(_temp_spotlight_entry["ribbon_mat"] as ShaderMaterial).set_shader_parameter("dim_factor", 1.4)
			_sync_arrowhead_dim(_temp_spotlight_entry, 1.4)
		elif _temp_spotlight_entry.has("pillar_mat"):
			_temp_spotlight_entry["dim_factor"] = 1.4
			(_temp_spotlight_entry["pillar_mat"] as ShaderMaterial).set_shader_parameter("dim_factor", 1.4)


func _sync_arrowhead_dim(entry: Dictionary, dim: float) -> void:
	var is_spot := dim > 1.05 or bool(entry["is_temp_spotlight"])
	var is_intention := bool(entry["is_intention"])
	var alpha := 0.92 if is_spot else (0.24 if dim < 0.35 else (0.52 if is_intention else 0.80))
	var energy := 0.55 if is_spot else (0.12 if dim < 0.35 else 0.26)
	for h_info in (entry["arrowheads"] as Array[Dictionary]):
		var hmat: StandardMaterial3D = h_info["mat"]
		hmat.albedo_color.a = alpha
		hmat.emission_energy_multiplier = energy


# ============================================================================
# LOW GROUND-HUGGING FLAT-BEVELED RIBBON BUILDER & STRATIFICATION TABLES
# ============================================================================

static func _build_low_ribbon_path(ground_pts: PackedVector3Array, apex: float) -> PackedVector3Array:
	var segs := 28
	var pts := PackedVector3Array()
	pts.resize(segs + 1)
	var floor_y := PackedFloat32Array()
	floor_y.resize(segs + 1)

	for i in range(segs + 1):
		var t := float(i) / float(segs)
		var gp: Vector3 = _sample_polyline(ground_pts, t)["pos"]
		var lift := lerpf(0.14, apex, sin(t * PI))
		floor_y[i] = gp.y + 0.12
		pts[i] = Vector3(gp.x, gp.y + lift, gp.z)

	# 2-pass gentle vertical smoothing so the low ribbon glides smoothly over hex borders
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


static func _slice_polyline(pts: PackedVector3Array, t_start: float, t_end: float) -> PackedVector3Array:
	var segs := 24
	var sliced := PackedVector3Array()
	sliced.resize(segs + 1)
	for i in range(segs + 1):
		var u := float(i) / float(segs)
		sliced[i] = _sample_polyline(pts, lerpf(t_start, t_end, u))["pos"]
	return sliced


static func _polyline_length(pts: PackedVector3Array) -> float:
	var total := 0.0
	for i in range(1, pts.size()):
		total += pts[i - 1].distance_to(pts[i])
	return total


static func _build_arc_ribbon_mesh(pts: PackedVector3Array, half_width: float) -> ArrayMesh:
	# Single flat-beveled low ground-hugging strategy ribbon (zero tall crossed sky vanes)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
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

	for i in range(n - 1):
		var u0 := float(i) / float(n - 1)
		var u1 := float(i + 1) / float(n - 1)
		_st_quad(st, l_out[i], l_out[i + 1], l_in[i + 1], l_in[i], Color.WHITE, Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 0.22), Vector2(u0, 0.22))
		_st_quad(st, l_in[i], l_in[i + 1], r_in[i + 1], r_in[i], Color.WHITE, Vector2(u0, 0.22), Vector2(u1, 0.22), Vector2(u1, 0.78), Vector2(u0, 0.78))
		_st_quad(st, r_in[i], r_in[i + 1], r_out[i + 1], r_out[i], Color.WHITE, Vector2(u0, 0.78), Vector2(u1, 0.78), Vector2(u1, 1.0), Vector2(u0, 1.0))

	st.generate_normals()
	return st.commit()


static func _uses_dual_arrowheads(ev_type: String, ev: Dictionary) -> bool:
	if BILATERAL_TYPES.has(ev_type):
		return true
	return ev_type in ["trade", "exchange"] and ev.has("mutual") and bool(ev["mutual"])


static func _arc_band_name(ev_type: String) -> String:
	match ev_type:
		"trade", "exchange", "aid", "cooperate", "colonize", "settle", "migration", "migrate", "refugee_flight", "city_split", "epidemic_spread", "epidemic":
			return "low"
		"raid", "pillage", "raid_repelled", "war", "conquer", "revolt", "war_repelled", "siege", "betrayal", "betray", "ally_support", "trade_blocked":
			return "mid"
		"symbiosis", "allopatric_speciation", "cultural_schism":
			return "spire"
	return "high"


static func _arc_apex_height(ev_type: String, is_intention: bool) -> float:
	# Low ground-hugging stratified bands (75% lower than old sky arcs, strictly low < mid < high < spire)
	if is_intention:
		match _arc_band_name(ev_type):
			"low":
				return 0.26
			"mid":
				return 0.38
			"spire":
				return 0.62
			_:
				return 0.50
	match _arc_band_name(ev_type):
		"low":
			return 0.30
		"mid":
			return 0.44
		"spire":
			return 0.72
	return 0.58


static func _pattern_mode_for(ev_type: String) -> int:
	match ev_type:
		"betrayal", "betray", "break_pact":
			return 2
		"epidemic_spread", "epidemic":
			return 4
		"symbiosis", "walled_union", "offer_union", "union", "merge", "absorption", "allopatric_speciation", "cultural_schism":
			return 5
		"pact", "accept_pact", "offer_pact", "envoy", "vassal", "proposal_rejected", "truce":
			return 1
	return 0


static func _secondary_color(ev_type: String, base_col: Color, ev: Dictionary) -> Color:
	match ev_type:
		"war", "conquer", "revolt", "siege":
			return Color("#fb923c")
		"raid", "pillage":
			return Color("#fbbf24")
		"war_repelled", "raid_repelled":
			return Color("#7dd3fc")
		"betrayal", "betray":
			return Color("#d946ef")
		"break_pact":
			return Color("#ef4444")
		"ally_support":
			var role := str(ev["role"]) if ev.has("role") else "defend"
			return Color("#f59e0b") if role == "flank" else Color("#60a5fa")
		"trade", "exchange":
			return Color("#fde047")
		"trade_blocked":
			return Color("#ef4444")
		"aid", "cooperate":
			return Color("#facc15") if (ev.has("is_rescue") and bool(ev["is_rescue"])) else Color("#5eead4")
		"pact", "accept_pact", "offer_pact":
			return Color("#f59e0b")
		"walled_union", "offer_union", "union", "merge", "absorption":
			return Color("#fde047")
		"tribute", "pay_tribute", "demand_tribute", "vassal":
			return Color("#a855f7") if ev_type != "vassal" else Color("#f59e0b")
		"proposal_rejected":
			return Color("#ef4444") if (ev.has("casus_belli") and bool(ev["casus_belli"])) else Color("#cbd5e1")
		"symbiosis":
			return Color("#a855f7")
		"epidemic_spread", "epidemic":
			return Color("#bef264")
		"epidemic_recovered":
			return Color("#67e8f9")
		"colonize", "settle", "migration", "migrate", "refugee_flight", "city_split":
			return Color("#7dd3fc")
	return base_col.lightened(0.24)


static func _flow_speed_for(ev_type: String, is_intention: bool) -> float:
	if is_intention:
		return 0.90
	match ev_type:
		"betrayal", "betray", "break_pact":
			return 1.65
		"raid", "pillage", "war", "conquer", "revolt", "siege", "ally_support":
			return 1.50
		"epidemic_spread", "epidemic":
			return 0.85
		"pact", "offer_pact", "walled_union", "symbiosis", "envoy":
			return 1.05
	return 1.25


static func _emission_energy_for(ev_type: String, ev: Dictionary) -> float:
	# Strictly tamed 0.22..0.48 non-HDR range (ZERO white bloom!)
	match ev_type:
		"betrayal", "betray":
			return 0.44
		"war", "conquer", "siege", "revolt", "symbiosis":
			return 0.40
		"aid":
			return 0.38 if (ev.has("is_rescue") and bool(ev["is_rescue"])) else 0.34
		"epidemic_spread", "epidemic":
			return 0.32
	return 0.34


static func _ribbon_half_width(ev_type: String, ev: Dictionary) -> float:
	match ev_type:
		"war", "conquer", "betrayal", "betray", "walled_union", "symbiosis":
			return 0.118
		"raid", "pillage", "revolt", "pact", "war_repelled", "raid_repelled", "ally_support", "siege":
			return 0.108
		"aid":
			return 0.112 if (ev.has("is_rescue") and bool(ev["is_rescue"])) else 0.098
	return 0.098


static func _event_beat(ev_type: String) -> int:
	if BEAT1_TYPES.has(ev_type):
		return 1
	if BEAT2_TYPES.has(ev_type):
		return 2
	return 3


static func _beat_window(beat: int) -> Vector2:
	if beat == 1:
		return Vector2(0.0, 0.38)
	if beat == 2:
		return Vector2(0.20, 0.78)
	return Vector2(0.54, 1.0)


static func _event_priority(ev_type: String) -> int:
	match ev_type:
		"betrayal", "betray", "siege", "war", "conquer", "revolt":
			return 92
		"war_repelled", "raid_repelled", "raid", "pillage", "ally_support":
			return 84
		"envoy", "pact", "walled_union", "union", "absorption", "vassal", "break_pact":
			return 76
		"trade", "exchange", "trade_blocked", "aid", "tribute", "demand_tribute", "symbiosis", "epidemic_spread":
			return 68
		"offer_pact", "offer_union", "proposal_rejected", "colonize", "migration", "refugee_flight", "city_split":
			return 58
	return 48


static func _flow_to_event_type(flow_type: String) -> String:
	match flow_type:
		"exchange":
			return "trade"
		"cooperate":
			return "aid"
		"migration":
			return "migration"
		"merge":
			return "walled_union"
		"epidemic":
			return "epidemic_spread"
	return flow_type


static func _canonical_flow_key(ev_type: String) -> String:
	match ev_type:
		"exchange", "trade":
			return "trade"
		"cooperate", "aid":
			return "aid"
		"merge", "union", "walled_union":
			return "union"
		"epidemic", "epidemic_spread":
			return "epidemic"
		"conquer", "war":
			return "war"
		"betray", "betrayal":
			return "betrayal"
	return ev_type


static func _format_badge_label(ev_type: String, ev: Dictionary, is_intention: bool, lang: String) -> String:
	var pill := EvoUiStyle.format_interaction_pill(ev_type, lang)
	if is_intention:
		return "→ %s" % pill
	var mag := int(round(float(ev["magnitude"]))) if ev.has("magnitude") else 0
	var cas := int(ev["casualties"]) if ev.has("casualties") else 0
	var stats := PackedStringArray()
	if mag > 0 and ev_type in ["trade", "exchange", "aid", "cooperate", "tribute", "pay_tribute", "demand_tribute", "raid", "pillage", "colonize", "refugee_flight", "city_split", "absorption"]:
		stats.append("+%d" % mag)
	if cas > 0:
		stats.append("-%d" % cas)
	if not stats.is_empty():
		return "%s · %s" % [pill, " ".join(stats)]
	return pill
