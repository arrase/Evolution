class_name EvoInteractions3D
extends Node3D

const ARC_SHADER: Shader = preload("res://src/world/shaders/interaction_arc_3d.gdshader")
const MAX_LAYER_B_ARCS: int = 5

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
var _spotlight_event_dict: Dictionary = {}

var _anim_time: float = 0.0
var _replay_elapsed: float = 0.0
var _post_replay_elapsed: float = 0.0
var _effective_replay_dur: float = 2.2
var _last_replay_sig: String = ""

var _layer1_root: EvoGroundInfrastructure3D
var _layer2_events_root := Node3D.new()
var _layer2_intentions_root := Node3D.new()
var _spotlight_temp_root := Node3D.new()

var _crown_tethers: Array = [] # kept empty for Wave-1 test compatibility
var _raw_inter_hex: Array[Dictionary] = []
var _raw_solo_items: Array[Dictionary] = []
var _arc_entries: Array[Dictionary] = []
var _solo_entries: Array[Dictionary] = []
var _temp_spotlight_entry: Dictionary = {}


static func clear_cache() -> void:
	EvoGroundInfrastructure3D.clear_cache()
	EvoMeshPrimitives.clear_cache()


static func _sample_route_with_bridges(
	state: EvoTypes.WorldState,
	from_hex: String,
	to_hex: String,
	lateral_offset: float,
	trim_start: float = 0.34,
	trim_end: float = 0.34
) -> Dictionary:
	return EvoRouteGeometry.sample_route_with_bridges(state, from_hex, to_hex, lateral_offset, trim_start, trim_end)


static func _arc_apex_height(ev_type: String, is_intention: bool) -> float:
	return EvoInteractionSpecs.arc_apex_height(ev_type, is_intention)


func _init() -> void:
	name = "EvoInteractions3D"
	_layer1_root = EvoGroundInfrastructure3D.new()
	_layer2_events_root.name = "Layer2TurnEvents"
	_layer2_intentions_root.name = "Layer2Intentions"
	_spotlight_temp_root.name = "SpotlightTempArc"
	add_child(_layer1_root)
	add_child(_layer2_events_root)
	add_child(_layer2_intentions_root)
	add_child(_spotlight_temp_root)


func _ready() -> void:
	set_process(true)


func reset_world_state() -> void:
	_spotlight_active = false
	_spotlight_from_hex = ""
	_spotlight_to_hex = ""
	_spotlight_event_type = ""
	_spotlight_event_dict = {}
	_last_replay_sig = ""
	_replay_elapsed = 0.0
	_post_replay_elapsed = 0.0
	_raw_inter_hex.clear()
	_raw_solo_items.clear()
	_clear_temp_spotlight()
	_clear_children(_layer2_events_root)
	_clear_children(_layer2_intentions_root)
	_layer1_root.clear()
	_arc_entries.clear()
	_solo_entries.clear()
	_crown_tethers.clear()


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

	var prev_temp_t := float(_temp_spotlight_entry["temp_replay_t"]) if not _temp_spotlight_entry.is_empty() else 1.0
	_clear_children(_layer2_events_root)
	_clear_children(_layer2_intentions_root)
	_clear_temp_spotlight()
	_arc_entries.clear()
	_solo_entries.clear()
	_crown_tethers.clear()

	var collected := _collect_turn_interactions(state)
	_raw_inter_hex = collected["inter_hex"]
	_raw_solo_items = collected["solo"]
	var rendered_inter := _apply_clutter_cap(state, _raw_inter_hex)

	var layer_b_cart_pairs: Dictionary = {}
	for ev in rendered_inter:
		if EvoInteractionSpecs.is_layer_b_cart_type(str(ev["type"])):
			layer_b_cart_pairs[EvoTypes.make_pair_key(str(ev["from_hex"]), str(ev["to_hex"]))] = true

	_layer1_root.rebuild(state, layer_b_cart_pairs)
	_build_layer2_interactions(state, rendered_inter, _raw_solo_items)
	_build_intentions(state)

	var event_sig: String = collected["signature"]
	_effective_replay_dur = maxf(0.45, replay_seconds / maxf(0.25, replay_speed_scale))
	if event_sig != _last_replay_sig:
		_last_replay_sig = event_sig
		var has_playable := not _solo_entries.is_empty()
		if not has_playable:
			for entry in _arc_entries:
				if not bool(entry["is_intention"]):
					has_playable = true
					break
		_replay_elapsed = 0.0 if has_playable else _effective_replay_dur
		_post_replay_elapsed = 0.0 if has_playable else 1.0

	if _spotlight_active:
		_sync_spotlight_temp_arc(prev_temp_t)
	_apply_filter_and_spotlight()
	_update_animations(0.0)


# Lightweight selection/intention refresh that NEVER rebuilds Layer-1 roads, bridges, or boundary posts.
func update_selection(
	state: EvoTypes.WorldState,
	selected_deme_id: String = "",
	show_intentions: bool = false,
	p_lang: String = ""
) -> void:
	if _state != state or (p_lang != "" and p_lang != _lang):
		rebuild(state, selected_deme_id, show_intentions, p_lang)
		return

	_selected_deme_id = selected_deme_id
	_show_intentions = show_intentions

	if _raw_inter_hex.size() > MAX_LAYER_B_ARCS:
		_clear_children(_layer2_events_root)
		_clear_children(_layer2_intentions_root)
		_arc_entries.clear()
		_solo_entries.clear()
		var rendered_inter := _apply_clutter_cap(state, _raw_inter_hex)
		_build_layer2_interactions(state, rendered_inter, _raw_solo_items)
	else:
		_clear_children(_layer2_intentions_root)
		var kept: Array[Dictionary] = []
		for entry in _arc_entries:
			if not bool(entry["is_intention"]):
				kept.append(entry)
		_arc_entries = kept

	_build_intentions(state)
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
	_spotlight_event_dict = {}
	_sync_spotlight_temp_arc(1.0)
	_apply_filter_and_spotlight()
	_update_animations(0.0)


func clear_spotlight_event() -> void:
	_spotlight_active = false
	_spotlight_from_hex = ""
	_spotlight_to_hex = ""
	_spotlight_event_type = ""
	_spotlight_event_dict = {}
	_clear_temp_spotlight()
	_apply_filter_and_spotlight()
	_update_animations(0.0)


func replay_single_event(ev: Dictionary) -> void:
	if _state == null or ev.is_empty():
		return
	var ev_type := str(ev["type"])
	var from_hex := str(ev.get("from_hex", ""))
	var to_hex := str(ev.get("to_hex", from_hex))
	if to_hex == "":
		to_hex = from_hex
	if from_hex == "" or not _state.cells.has(from_hex):
		return
	_spotlight_active = true
	_spotlight_from_hex = from_hex
	_spotlight_to_hex = to_hex
	_spotlight_event_type = ev_type
	_spotlight_event_dict = ev.duplicate()
	_clear_temp_spotlight()

	if from_hex != to_hex and _state.cells.has(to_hex):
		_temp_spotlight_entry = _create_arc_entry(_state, ev, 0, _spotlight_temp_root, false, true)
	else:
		_temp_spotlight_entry = _create_solo_entry(_state, ev, _spotlight_temp_root, true)
	_temp_spotlight_entry["temp_replay_t"] = 0.0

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
		badges.append(_build_badge_record(entry, false))
	for solo in _solo_entries:
		if _is_entry_visible(solo):
			badges.append(_build_badge_record(solo, false))
	if not _temp_spotlight_entry.is_empty():
		badges.append(_build_badge_record(_temp_spotlight_entry, true))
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
# SHARED MATERIAL FACTORIES & TREE CLEANUP
# ============================================================================

static func _make_tinted_unit_mat(tint: Color, emission_strength: float = 0.0) -> StandardMaterial3D:
	var mat := EvoMeshPrimitives.make_vertex_color_material(0.74, 0.08, false)
	mat.albedo_color = tint
	if emission_strength > 0.0:
		mat.emission_enabled = true
		mat.emission = tint
		mat.emission_energy_multiplier = minf(emission_strength, 0.45)
	return mat


static func _make_arrowhead_mat(col: Color) -> StandardMaterial3D:
	var mat := EvoMeshPrimitives.make_vertex_color_material(0.58, 0.08, false)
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


static func _clear_children(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.free()


# ============================================================================
# TURN EVENT COLLECTION, CLUTTER CAP & LAYER 2 BUILDERS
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
		var fh := str(ev.get("from_hex", ""))
		var th := str(ev.get("to_hex", fh))
		if th == "":
			th = fh
		if fh == "" or not state.cells.has(fh):
			continue

		var canon := EvoInteractionSpecs.canonical_flow_key(ev_type)
		if ev_type in ["trade", "exchange"] and bool(ev.get("mutual", false)):
			var mpair := EvoTypes.make_pair_key(str(ev.get("from_deme", fh)), str(ev.get("to_deme", th)))
			covered["%s>%s:%s" % [fh, th, canon]] = true
			covered["%s>%s:%s" % [th, fh, canon]] = true
			if mutual_trade_pairs.has(mpair):
				continue
			mutual_trade_pairs[mpair] = true
		else:
			covered["%s>%s:%s" % [fh, th, canon]] = true

		sig_parts.append("%s:%s>%s" % [ev_type, fh, th])
		if fh != th and state.cells.has(th):
			inter_hex.append(ev)
		else:
			solo.append(ev)

	for fl: EvoTypes.HexEdgeFlow in state.active_flows:
		if fl.from_hex_id == fl.to_hex_id or not state.cells.has(fl.from_hex_id) or not state.cells.has(fl.to_hex_id):
			continue
		var mapped_type := EvoInteractionSpecs.flow_to_event_type(fl.flow_type)
		var key := "%s>%s:%s" % [fl.from_hex_id, fl.to_hex_id, EvoInteractionSpecs.canonical_flow_key(mapped_type)]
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

	return {"inter_hex": inter_hex, "solo": solo, "signature": "|".join(sig_parts)}


func _apply_clutter_cap(state: EvoTypes.WorldState, inter_hex: Array[Dictionary]) -> Array[Dictionary]:
	if inter_hex.size() <= MAX_LAYER_B_ARCS:
		return inter_hex

	var ranked: Array[Dictionary] = []
	for i in range(inter_hex.size()):
		var ev := inter_hex[i]
		var score := EvoInteractionSpecs.event_priority(str(ev["type"])) * 1000
		score += int(ev.get("casualties", 0)) * 4 + int(round(float(ev.get("magnitude", 0.0))))
		ranked.append({"idx": i, "score": score})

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
		var slot_key := "%s|%s" % [EvoTypes.make_pair_key(str(ev["from_hex"]), str(ev["to_hex"])), EvoInteractionSpecs.arc_band_name(ev_type)]
		var lane_idx := int(pair_band_counts[slot_key]) if pair_band_counts.has(slot_key) else 0
		pair_band_counts[slot_key] = lane_idx + 1
		_arc_entries.append(_create_arc_entry(state, ev, lane_idx, _layer2_events_root, false, false))

	for ev in solo_items:
		_solo_entries.append(_create_solo_entry(state, ev, _layer2_events_root, false))


func _build_intentions(state: EvoTypes.WorldState) -> void:
	var lane_counts: Dictionary = {}
	for deme: EvoTypes.Deme in state.demes.values():
		if deme.population <= 0:
			continue
		var act_type := str(deme.chosen_action.get("type", "none"))
		var target_str := str(deme.chosen_action.get("target", ""))
		if act_type == "" or act_type == "none" or target_str == "":
			continue

		var is_selected := (deme.id == _selected_deme_id)
		if not _show_intentions and not is_selected:
			continue

		var from_hex := deme.hex_id
		var to_hex := ""
		var target_deme_id := ""
		var target_name := ""
		if state.demes.has(target_str):
			var target_d: EvoTypes.Deme = state.demes[target_str]
			if target_d.population <= 0:
				continue
			var pair := EvoRouteGeometry.closest_urban_pair(state, deme, target_d)
			from_hex = pair[0]
			to_hex = pair[1]
			target_deme_id = target_str
			target_name = target_d.name
		elif state.cells.has(target_str):
			to_hex = target_str
			from_hex = EvoRouteGeometry.closest_urban_to_hex(state, deme, to_hex)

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
			"to_deme": target_deme_id,
			"actor_name": deme.name,
			"target_name": target_name
		}
		var entry := _create_arc_entry(state, intent_ev, lane_idx, _layer2_intentions_root, true, false)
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
	var from_deme := str(ev.get("from_deme", ""))
	var to_deme := str(ev.get("to_deme", ""))

	var root := Node3D.new()
	root.name = "Arc_%s_%s_%s" % [ev_type, from_hex, to_hex]
	parent.add_child(root)

	var p1 := EvoWorldCoords.hex_id_to_world(state, to_hex, 0.20)
	var lat := EvoWorldCoords.lane_offset(from_hex, to_hex, lane_idx, 0.24)
	if ev_type == "epidemic_spread" and lane_idx == 0:
		lat += 0.18
	var apex := EvoInteractionSpecs.arc_apex_height(ev_type, is_intention) + float(lane_idx) * 0.08

	var ground_route := EvoRouteGeometry.sample_route_with_bridges(state, from_hex, to_hex, lat, 0.36, 0.36)
	var ground_pts: PackedVector3Array = ground_route["points"]
	var arc_pts := EvoRouteGeometry.build_low_ribbon_path(ground_pts, apex)
	var is_dual := not is_intention and EvoInteractionSpecs.uses_dual_arrowheads(ev_type, ev)
	var ribbon_pts := EvoRouteGeometry.slice_polyline(arc_pts, 0.14 if is_dual else 0.0, 0.86 if is_dual else 0.88)
	var arc_len := EvoRouteGeometry.polyline_length(ribbon_pts)

	var base_col := EvoUiStyle.get_interaction_color(ev_type)
	var sec_col := EvoInteractionSpecs.secondary_color(ev_type, base_col, ev)
	var pattern_mode := 3 if is_intention else EvoInteractionSpecs.pattern_mode_for(ev_type)
	var flow_speed := EvoInteractionSpecs.flow_speed_for(ev_type, is_intention)
	var energy := 0.26 if is_intention else EvoInteractionSpecs.emission_energy_for(ev_type, ev)
	var half_w := 0.075 if is_intention else EvoInteractionSpecs.ribbon_half_width(ev_type, ev)
	var init_opacity := 0.54 if is_intention else 0.74

	var ribbon_mat := _make_arc_shader_mat(base_col, sec_col, pattern_mode, flow_speed, energy, arc_len, init_opacity)
	var ribbon_mi := MeshInstance3D.new()
	ribbon_mi.mesh = EvoRouteGeometry.build_arc_ribbon_mesh(ribbon_pts, half_w)
	ribbon_mi.material_override = ribbon_mat
	ribbon_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ribbon_mi)

	var arrowheads := _attach_arrowheads(root, ribbon_pts, base_col, is_dual, is_intention)
	var actor_col := EvoWorldCoords.resolve_deme_color_by_id(state, from_deme, base_col)
	var target_col := EvoWorldCoords.resolve_deme_color_by_id(state, to_deme, sec_col)
	var beat_win := EvoInteractionSpecs.beat_window(EvoInteractionSpecs.event_beat(ev_type))

	var entry: Dictionary = {
		"is_arc": true,
		"root": root,
		"ribbon_mat": ribbon_mat,
		"arrowheads": arrowheads,
		"event_type": ev_type,
		"from_hex": from_hex,
		"to_hex": to_hex,
		"from_deme": from_deme,
		"to_deme": to_deme,
		"color": base_col,
		"arc_points": arc_pts,
		"ribbon_points": ribbon_pts,
		"ground_points": ground_pts,
		"p1": p1,
		"beat_start": beat_win.x,
		"beat_end": beat_win.y,
		"is_intention": is_intention,
		"is_selected_intention": false,
		"is_temp_spotlight": is_temp_spotlight,
		"temp_replay_t": 1.0,
		"dim_factor": 1.0,
		"last_reveal": -1.0,
		"last_opacity": -1.0,
		"last_head_t": -1.0,
		"last_head_alpha": -1.0,
		"badge_pos": arc_pts[arc_pts.size() / 2] + Vector3(0.0, 0.24, 0.0),
		"badge_label": EvoInteractionSpecs.format_badge_label(ev_type, ev, is_intention, _lang),
		"envoy": str(ev.get("envoy", "")),
		"priority": 25 if is_intention else EvoInteractionSpecs.event_priority(ev_type),
		"units": [] as Array[Dictionary],
		"rings": [] as Array[Dictionary],
		"sparks": [] as Array[Dictionary],
		"shield_dome": null,
		"catapults": [] as Array[Dictionary],
		"boulders": [] as Array[Dictionary],
		"flames": [] as Array[Dictionary]
	}

	if not is_intention:
		_attach_arc_kinetics(state, entry, ground_route, ev, actor_col, target_col, base_col, sec_col)

	return entry


func _attach_arrowheads(
	root: Node3D,
	ribbon_pts: PackedVector3Array,
	base_col: Color,
	is_dual: bool,
	is_intention: bool
) -> Array[Dictionary]:
	var heads: Array[Dictionary] = []
	var head_mesh := EvoInteractionMeshes.get_tactical_arrowhead_mesh()
	var sc := 0.86 if is_intention else 1.15

	var fwd_mat := _make_arrowhead_mat(base_col)
	var fwd_mi := MeshInstance3D.new()
	fwd_mi.mesh = head_mesh
	fwd_mi.material_override = fwd_mat
	fwd_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fwd_pos := EvoRouteGeometry.sample_polyline_pos(ribbon_pts, 1.0)
	var fwd_dir := EvoRouteGeometry.sample_polyline_dir(ribbon_pts, 1.0)
	fwd_mi.transform = Transform3D(EvoRouteGeometry.safe_looking_at(fwd_dir).scaled_local(Vector3.ONE * sc), fwd_pos)
	root.add_child(fwd_mi)
	heads.append({"node": fwd_mi, "mat": fwd_mat, "reverse": false, "base_scale": sc})

	if is_dual:
		var rev_mat := _make_arrowhead_mat(base_col)
		var rev_mi := MeshInstance3D.new()
		rev_mi.mesh = head_mesh
		rev_mi.material_override = rev_mat
		rev_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var rev_pos := EvoRouteGeometry.sample_polyline_pos(ribbon_pts, 0.0)
		var rev_dir := -EvoRouteGeometry.sample_polyline_dir(ribbon_pts, 0.0)
		rev_mi.transform = Transform3D(EvoRouteGeometry.safe_looking_at(rev_dir).scaled_local(Vector3.ONE * sc), rev_pos)
		root.add_child(rev_mi)
		heads.append({"node": rev_mi, "mat": rev_mat, "reverse": true, "base_scale": sc})

	return heads


func _create_solo_entry(
	state: EvoTypes.WorldState,
	ev: Dictionary,
	parent: Node3D,
	is_temp_spotlight: bool
) -> Dictionary:
	var ev_type := str(ev["type"])
	var raw_to := str(ev.get("to_hex", ""))
	var hex_id := raw_to if (raw_to != "" and state.cells.has(raw_to)) else str(ev["from_hex"])
	var from_deme := str(ev.get("from_deme", ""))
	var to_deme := str(ev.get("to_deme", from_deme))

	var root := Node3D.new()
	root.name = "Solo_%s_%s" % [ev_type, hex_id]
	parent.add_child(root)

	var base_pos := EvoWorldCoords.hex_id_to_world(state, hex_id, 0.04)
	var col := EvoUiStyle.get_interaction_color(ev_type)
	var sec_col := EvoInteractionSpecs.secondary_color(ev_type, col, ev)

	var aura_mat := _make_arc_shader_mat(col, sec_col, 4 if ev_type == "epidemic" else 1, 1.0, 0.34, 1.4, 0.56)
	var aura := MeshInstance3D.new()
	aura.mesh = EvoInteractionMeshes.get_solo_aura_mesh()
	aura.material_override = aura_mat
	aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	aura.position = base_pos
	root.add_child(aura)

	var ring_mat := _make_calm_fx_mat(col, 0.62, 0.72, true)
	var ring := MeshInstance3D.new()
	ring.mesh = EvoInteractionMeshes.get_interaction_ring_mesh()
	ring.material_override = ring_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position = base_pos + Vector3(0.0, 0.04, 0.0)
	root.add_child(ring)

	var mote_mat := _make_calm_fx_mat(sec_col, 0.55, 0.68, false)
	var orb_mesh := EvoInteractionMeshes.get_orb_mesh()
	var motes: Array[Dictionary] = []
	for i in range(3):
		var orb := MeshInstance3D.new()
		orb.mesh = orb_mesh
		orb.material_override = mote_mat
		orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		orb.scale = Vector3.ONE * 0.45
		root.add_child(orb)
		motes.append({"node": orb, "phase": float(i) / 3.0})

	var beat_win := EvoInteractionSpecs.beat_window(EvoInteractionSpecs.event_beat(ev_type))
	return {
		"is_arc": false,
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
		"temp_replay_t": 1.0,
		"dim_factor": 1.0,
		"last_reveal": -1.0,
		"badge_pos": base_pos + Vector3(0.0, 0.96, 0.0),
		"badge_label": EvoInteractionSpecs.format_badge_label(ev_type, ev, false, _lang),
		"envoy": str(ev.get("envoy", "")),
		"priority": EvoInteractionSpecs.event_priority(ev_type)
	}


# ============================================================================
# DATA-DRIVEN KINETICS BUILDERS (Hoisted Shared Materials, Grounded Catapults)
# ============================================================================

func _spawn_unit(
	root: Node3D,
	units: Array[Dictionary],
	mesh: ArrayMesh,
	mat: Material,
	mode: String,
	offset: float,
	lateral: float,
	speed: float,
	base_scale: float,
	reverse: bool = false,
	cast_shadow: bool = true
) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.scale = Vector3.ONE * base_scale
	if not cast_shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	units.append({
		"node": mi,
		"mode": mode,
		"offset": offset,
		"lateral": lateral,
		"speed": speed,
		"reverse": reverse,
		"base_scale": base_scale
	})


func _attach_arc_kinetics(
	state: EvoTypes.WorldState,
	entry: Dictionary,
	ground_route: Dictionary,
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
	var rough_mat := EvoGroundInfrastructure3D.get_rough_material()
	var metal_mat := EvoGroundInfrastructure3D.get_metal_material()

	match EvoInteractionSpecs.kinetics_kind(ev_type):
		"army":
			var soldier_mat := _make_tinted_unit_mat(actor_col.lightened(0.10), 0.14)
			_spawn_unit(root, units, EvoInteractionMeshes.get_standard_bearer_mesh(), soldier_mat, "ground_march", 0.0, 0.0, 0.44, 1.65)
			var wb_mesh := EvoInteractionMeshes.get_warband_unit_mesh()
			for i in range(2):
				_spawn_unit(root, units, wb_mesh, soldier_mat, "ground_march", 0.095 + float(i) * 0.02, -0.14 if i == 0 else 0.14, 0.44, 1.65)
			_add_impact_ring(root, rings, p1, base_col, 0.90, "shockwave")
			_add_spark_burst(root, sparks, p1 + Vector3(0.0, 0.16, 0.0), sec_col, 5, 0.44)

		"repelled":
			var is_war := ev_type == "war_repelled"
			var soldier_mat := _make_tinted_unit_mat(actor_col.lightened(0.10), 0.12)
			for i in range(2):
				var mesh := EvoInteractionMeshes.get_standard_bearer_mesh() if (is_war and i == 0) else (EvoInteractionMeshes.get_warband_unit_mesh() if is_war else EvoInteractionMeshes.get_raider_unit_mesh())
				_spawn_unit(root, units, mesh, soldier_mat, "rebound", float(i) * 0.08, -0.11 if i == 0 else 0.11, 0.52, 1.58)
			_attach_shield_dome(root, entry, p1)
			_add_impact_ring(root, rings, p1, Color("#38bdf8"), 0.92, "pulse")

		"raid":
			var raider_mat := _make_tinted_unit_mat(actor_col.lightened(0.12), 0.14)
			var raider_mesh := EvoInteractionMeshes.get_raider_unit_mesh()
			for i in range(2):
				_spawn_unit(root, units, raider_mesh, raider_mat, "ground_march", float(i) * 0.09, -0.12 if i == 0 else 0.12, 0.60, 1.60)
			_add_impact_ring(root, rings, p1, base_col, 0.78, "shockwave")
			_attach_raid_flames(root, entry["flames"], p1, ev_type == "pillage")

		"betrayal":
			var raider_mat := _make_tinted_unit_mat(actor_col.lightened(0.10), 0.14)
			var raider_mesh := EvoInteractionMeshes.get_raider_unit_mesh()
			for i in range(2):
				_spawn_unit(root, units, raider_mesh, raider_mat, "ground_march", float(i) * 0.09, -0.11 if i == 0 else 0.11, 0.56, 1.58)
			_add_impact_ring(root, rings, p1, base_col, 0.96, "shockwave")
			_add_spark_burst(root, sparks, p1 + Vector3(0.0, 0.18, 0.0), sec_col, 6, 0.48)

		"siege":
			_attach_siege_kinetics(state, root, entry, ground_route, p1, rough_mat)

		"ally_support":
			var ally_mat := _make_tinted_unit_mat(actor_col.lightened(0.12), 0.14)
			_spawn_unit(root, units, EvoInteractionMeshes.get_standard_bearer_mesh(), ally_mat, "ground_march", 0.0, 0.0, 0.48, 1.58)
			var wb_mesh := EvoInteractionMeshes.get_warband_unit_mesh()
			for i in range(2):
				_spawn_unit(root, units, wb_mesh, ally_mat, "ground_march", 0.09, -0.13 if i == 0 else 0.13, 0.48, 1.58)
			_add_impact_ring(root, rings, p1, sec_col, 0.84, "pulse")

		"trade":
			var is_mutual := bool(ev.get("mutual", false))
			var cart_mesh := EvoInteractionMeshes.get_caravan_cart_mesh()
			_spawn_unit(root, units, cart_mesh, rough_mat, "ground_cart", 0.22, 0.11 if is_mutual else 0.0, 0.28, 1.62, false)
			if is_mutual:
				_spawn_unit(root, units, cart_mesh, rough_mat, "ground_cart", 0.68, -0.11, 0.28, 1.62, true)

		"trade_blocked":
			_spawn_unit(root, units, EvoInteractionMeshes.get_caravan_cart_mesh(), rough_mat, "rebound", 0.0, 0.0, 0.42, 1.60)
			var bar_spot := EvoRouteGeometry.pick_land_sample(ground_route, 0.56)
			if bool(bar_spot["valid"]):
				var bdir: Vector3 = bar_spot["dir"]
				var bar := MeshInstance3D.new()
				bar.mesh = EvoInteractionMeshes.get_barricade_mesh()
				bar.material_override = rough_mat
				bar.transform = Transform3D(EvoRouteGeometry.safe_looking_at(Vector3(bdir.x, 0.0, bdir.z)).scaled_local(Vector3.ONE * 1.45), bar_spot["pos"])
				root.add_child(bar)

		"aid":
			var is_rescue := bool(ev.get("is_rescue", false))
			_spawn_unit(root, units, EvoInteractionMeshes.get_caravan_cart_mesh(), rough_mat, "ground_cart", 0.0, 0.0, 0.34 if is_rescue else 0.28, 1.62)
			_add_impact_ring(root, rings, p1, Color("#2dd4bf"), 0.88 if is_rescue else 0.76, "soothe")

		"herald_meet":
			var envoy_mesh := EvoInteractionMeshes.get_envoy_figure_mesh()
			_spawn_unit(root, units, envoy_mesh, _make_tinted_unit_mat(actor_col.lerp(Color.WHITE, 0.55), 0.10), "ground_meet", 0.0, 0.0, 0.34, 1.65, false)
			_spawn_unit(root, units, envoy_mesh, _make_tinted_unit_mat(target_col.lerp(Color.WHITE, 0.55), 0.10), "ground_meet", 0.0, 0.0, 0.34, 1.65, true)
			_add_impact_ring(root, rings, p1, base_col, 0.82, "soothe")

		"herald_march":
			_spawn_unit(root, units, EvoInteractionMeshes.get_envoy_figure_mesh(), _make_tinted_unit_mat(actor_col.lerp(Color.WHITE, 0.55), 0.10), "ground_march", 0.0, 0.0, 0.38, 1.65)
			_add_impact_ring(root, rings, p1, base_col, 0.78, "soothe")

		"herald_rebound":
			var is_cb := bool(ev.get("casus_belli", false))
			var rcol := Color("#e64553") if (is_cb or ev_type == "break_pact") else Color("#94a3b8")
			_spawn_unit(root, units, EvoInteractionMeshes.get_envoy_figure_mesh(), _make_tinted_unit_mat(actor_col.lerp(Color.WHITE, 0.55), 0.08), "rebound", 0.0, 0.0, 0.44, 1.65)
			var mid_g := EvoRouteGeometry.sample_polyline_pos(ground_pts, 0.56)
			_add_spark_burst(root, sparks, mid_g + Vector3(0.0, 0.24, 0.0), rcol, 5, 0.34)
			if ev_type == "break_pact":
				_add_impact_ring(root, rings, p1, Color("#fb923c"), 0.80, "shockwave")

		"tribute_group":
			if ev_type in ["tribute", "pay_tribute", "vassal"]:
				_spawn_unit(root, units, EvoInteractionMeshes.get_tribute_cart_mesh(), metal_mat, "ground_cart", 0.0, 0.0, 0.28, 1.62)
			if ev_type in ["demand_tribute", "vassal"]:
				var is_v := ev_type == "vassal"
				_spawn_unit(root, units, EvoInteractionMeshes.get_envoy_figure_mesh(), _make_tinted_unit_mat(actor_col.lerp(Color.WHITE, 0.50), 0.10), "ground_march", 0.16 if is_v else 0.0, 0.12 if is_v else 0.0, 0.36, 1.65)
			_add_impact_ring(root, rings, p1, base_col, 0.78, "pulse")

		"wagon":
			_spawn_unit(root, units, EvoInteractionMeshes.get_settler_wagon_mesh(), rough_mat, "ground_cart", 0.0, 0.0, 0.30, 1.65)
			_add_impact_ring(root, rings, p1, base_col, 0.82, "soothe")

		"epidemic":
			var spore_mat := _make_calm_fx_mat(sec_col, 0.45, 0.64, false)
			var orb_mesh := EvoInteractionMeshes.get_orb_mesh()
			for i in range(3):
				_spawn_unit(root, units, orb_mesh, spore_mat, "spore_orb", float(i) / 3.0, 0.0, 0.26, 0.48 + float(i % 2) * 0.18, false, false)
			_add_impact_ring(root, rings, p1, Color("#84cc16"), 0.88, "pulse")

		_:
			_spawn_unit(root, units, EvoInteractionMeshes.get_envoy_figure_mesh(), _make_tinted_unit_mat(actor_col.lerp(Color.WHITE, 0.55), 0.08), "ground_march", 0.0, 0.0, 0.36, 1.60)
			_add_impact_ring(root, rings, p1, base_col, 0.78, "soothe")


func _attach_shield_dome(root: Node3D, entry: Dictionary, p1: Vector3) -> void:
	var dome := MeshInstance3D.new()
	dome.mesh = EvoInteractionMeshes.get_shield_dome_mesh()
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


func _attach_raid_flames(root: Node3D, flames: Array[Dictionary], p1: Vector3, is_pillage: bool) -> void:
	var f_offsets: Array[Vector3] = [Vector3(-0.18, 0.0, 0.10), Vector3(0.14, 0.0, -0.12)]
	if not is_pillage:
		f_offsets = [Vector3(0.08, 0.0, 0.06)]
	var fl_mat := EvoMeshPrimitives.make_vertex_color_material(0.55, 0.0, true)
	fl_mat.emission_enabled = true
	fl_mat.emission = Color("#ea580c")
	fl_mat.emission_energy_multiplier = 0.85
	var smoke_mat := _make_calm_fx_mat(Color("#475569"), 0.18, 0.44, false)
	var flame_mesh := EvoInteractionMeshes.get_flame_mesh()
	var orb_mesh := EvoInteractionMeshes.get_orb_mesh()

	for fi in range(f_offsets.size()):
		var fpos := Vector3(p1.x, p1.y - 0.14, p1.z) + f_offsets[fi]
		var fl_mi := MeshInstance3D.new()
		fl_mi.mesh = flame_mesh
		fl_mi.material_override = fl_mat
		fl_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fl_mi.position = fpos
		root.add_child(fl_mi)
		flames.append({"node": fl_mi, "base_pos": fpos, "phase": float(fi) * 2.1, "is_smoke": false})

		var sm := MeshInstance3D.new()
		sm.mesh = orb_mesh
		sm.material_override = smoke_mat
		sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sm.position = fpos + Vector3(0.0, 0.24, 0.0)
		root.add_child(sm)
		flames.append({"node": sm, "base_pos": fpos, "phase": float(fi) * 1.9 + 0.4, "is_smoke": true})


func _attach_siege_kinetics(
	state: EvoTypes.WorldState,
	root: Node3D,
	entry: Dictionary,
	ground_route: Dictionary,
	p1: Vector3,
	rough_mat: StandardMaterial3D
) -> void:
	var catapults: Array[Dictionary] = entry["catapults"]
	var boulders: Array[Dictionary] = entry["boulders"]
	var rings: Array[Dictionary] = entry["rings"]
	var sparks: Array[Dictionary] = entry["sparks"]

	var aim_sample := EvoRouteGeometry.pick_land_sample(ground_route, 0.34)
	if bool(aim_sample["valid"]):
		var base_cat_pos: Vector3 = aim_sample["pos"]
		var cat_dir := Vector3(p1.x - base_cat_pos.x, 0.0, p1.z - base_cat_pos.z)
		cat_dir = cat_dir.normalized() if cat_dir.length_squared() > 1e-6 else Vector3.FORWARD
		var cat_right := Vector3(-cat_dir.z, 0.0, cat_dir.x).normalized()

		var boulder_mat := _make_tinted_unit_mat(Color("#574f48"), 0.22)
		boulder_mat.emission = Color("#d97706")
		var trail_mats: Array[StandardMaterial3D] = [
			_make_calm_fx_mat(Color("#f2ae2e"), 0.78, 0.52, false),
			_make_calm_fx_mat(Color("#d97706"), 0.78, 0.36, false)
		]
		var cat_mesh := EvoInteractionMeshes.get_catapult_mesh()
		var boulder_mesh := EvoInteractionMeshes.get_boulder_mesh()
		var orb_mesh := EvoInteractionMeshes.get_orb_mesh()

		for ci in range(2):
			var side_off := -0.28 if ci == 0 else 0.28
			var candidate := base_cat_pos + cat_right * side_off
			var ax := EvoWorldCoords.xz_to_axial(candidate.x, candidate.z)
			var hid := HexMath.make_id(ax.x, ax.y)
			var cpos := candidate
			if not state.cells.has(hid) or EvoWorldCoords.is_water_cell(state.cells[hid], state.sea_level):
				cpos = base_cat_pos + cat_right * (side_off * 0.25)
			else:
				cpos.y = EvoWorldCoords.cell_surface_y(state.cells[hid], state.sea_level) + 0.025

			var cat := MeshInstance3D.new()
			cat.mesh = cat_mesh
			cat.material_override = rough_mat
			var crot := EvoRouteGeometry.safe_looking_at(cat_dir)
			cat.transform = Transform3D(crot.scaled_local(Vector3.ONE * 1.70), cpos)
			root.add_child(cat)
			catapults.append({"node": cat, "base_pos": cpos, "base_rot": crot, "phase": float(ci) * 0.5})

			var bld := MeshInstance3D.new()
			bld.mesh = boulder_mesh
			bld.material_override = boulder_mat
			bld.scale = Vector3.ONE * 1.65
			root.add_child(bld)

			var trail_nodes: Array[Node3D] = []
			for ti in range(2):
				var tr_orb := MeshInstance3D.new()
				tr_orb.mesh = orb_mesh
				tr_orb.material_override = trail_mats[ti]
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

	_add_impact_ring(root, rings, p1, Color("#e64553"), 0.92, "shockwave")
	_add_spark_burst(root, sparks, p1 + Vector3(0.0, 0.14, 0.0), Color("#f2ae2e"), 5, 0.40)


func _add_impact_ring(
	parent: Node3D,
	rings: Array[Dictionary],
	pos: Vector3,
	col: Color,
	max_r: float,
	kind: String
) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = EvoInteractionMeshes.get_interaction_ring_mesh()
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
	var orb_mesh := EvoInteractionMeshes.get_orb_mesh()
	for i in range(count):
		var a := TAU * float(i) / float(count) + 0.3
		var sp := MeshInstance3D.new()
		sp.mesh = orb_mesh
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
	_layer1_root.update_movers(_anim_time, is_inside_tree())

	var norm_replay := clampf(_replay_elapsed / maxf(0.01, _effective_replay_dur), 0.0, 1.0)
	for entry in _arc_entries:
		_animate_arc_entry(entry, norm_replay)
	for solo in _solo_entries:
		_animate_solo_entry(solo, norm_replay)

	if not _temp_spotlight_entry.is_empty():
		var tr_t := minf(1.0, float(_temp_spotlight_entry["temp_replay_t"]) + delta / 1.15)
		_temp_spotlight_entry["temp_replay_t"] = tr_t
		if bool(_temp_spotlight_entry["is_arc"]):
			_animate_arc_entry(_temp_spotlight_entry, tr_t, true)
		else:
			_animate_solo_entry(_temp_spotlight_entry, tr_t, true)


func _animate_arc_entry(entry: Dictionary, norm_replay: float, force_local: bool = false) -> void:
	var root: Node3D = entry["root"]
	if not root.visible:
		return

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

	var dim_val := float(entry["dim_factor"])
	var is_spot := dim_val > 1.05 or bool(entry["is_temp_spotlight"])
	var settle_t := clampf(_post_replay_elapsed / 0.65, 0.0, 1.0) if (not force_local and local_t >= 0.999) else 0.0
	var opacity := 0.54 if is_intention else (0.78 if is_spot else lerpf(0.74, 0.42, settle_t))

	var ribbon_mat: ShaderMaterial = entry["ribbon_mat"]
	if absf(reveal - float(entry["last_reveal"])) > 0.0005:
		entry["last_reveal"] = reveal
		ribbon_mat.set_shader_parameter("progress_reveal", reveal)
	if absf(opacity - float(entry["last_opacity"])) > 0.0005:
		entry["last_opacity"] = opacity
		ribbon_mat.set_shader_parameter("opacity_scale", opacity)

	_update_arc_arrowheads(entry, reveal, dim_val, is_spot, is_intention, settle_t)
	if is_intention:
		return

	var active := reveal > 0.01
	var show_kinetics := active and dim_val >= 0.35
	var in_ambient := local_t >= 0.999

	_update_arc_units(entry, show_kinetics, in_ambient, local_t)
	_update_arc_fx(entry, active, show_kinetics, in_ambient, local_t, dim_val)


func _update_arc_arrowheads(
	entry: Dictionary,
	reveal: float,
	dim_val: float,
	is_spot: bool,
	is_intention: bool,
	settle_t: float
) -> void:
	var cur_t := 1.0 if is_intention else clampf(reveal, 0.05, 1.0)
	var h_alpha := 0.92 if is_spot else (0.24 if dim_val < 0.35 else (0.52 if is_intention else lerpf(0.88, 0.64, settle_t)))
	var pos_dirty := absf(cur_t - float(entry["last_head_t"])) > 0.0005
	var alpha_dirty := absf(h_alpha - float(entry["last_head_alpha"])) > 0.0005
	if not pos_dirty and not alpha_dirty:
		return

	entry["last_head_t"] = cur_t
	entry["last_head_alpha"] = h_alpha
	var ribbon_pts: PackedVector3Array = entry["ribbon_points"]
	var h_energy := 0.55 if is_spot else (0.12 if dim_val < 0.35 else 0.26)

	for h_info in (entry["arrowheads"] as Array[Dictionary]):
		var hnode: Node3D = h_info["node"]
		var hmat: StandardMaterial3D = h_info["mat"]
		var is_rev := bool(h_info["reverse"])
		if pos_dirty:
			if is_intention:
				hnode.visible = true
			elif is_rev:
				hnode.visible = reveal >= 0.10
			else:
				hnode.visible = reveal >= 0.05
				if hnode.visible:
					var hpos := EvoRouteGeometry.sample_polyline_pos(ribbon_pts, cur_t)
					var hdir := EvoRouteGeometry.sample_polyline_dir(ribbon_pts, cur_t)
					hnode.transform = Transform3D(EvoRouteGeometry.safe_looking_at(hdir).scaled_local(Vector3.ONE * float(h_info["base_scale"])), hpos)
		if alpha_dirty:
			hmat.albedo_color.a = h_alpha
			hmat.emission_energy_multiplier = h_energy


func _update_arc_units(entry: Dictionary, show_kinetics: bool, in_ambient: bool, local_t: float) -> void:
	var units: Array[Dictionary] = entry["units"]
	if units.is_empty():
		return
	var ground_pts: PackedVector3Array = entry["ground_points"]
	var arc_pts: PackedVector3Array = entry["arc_points"]

	for u_info in units:
		var u_node: Node3D = u_info["node"]
		u_node.visible = show_kinetics
		if not show_kinetics:
			continue
		var mode := str(u_info["mode"])
		var spd := float(u_info["speed"])
		var off := float(u_info["offset"])
		var cycle := fposmod(_anim_time * spd + off, 1.0) if in_ambient else clampf(local_t * 1.15 - off, 0.0, 1.0)
		var is_rev := bool(u_info["reverse"])
		var u_scale := float(u_info["base_scale"])

		if mode == "ground_march" or mode == "ground_cart":
			var t_u := (1.0 - cycle) if is_rev else cycle
			var pos := EvoRouteGeometry.sample_polyline_pos(ground_pts, t_u)
			var raw_dir := -EvoRouteGeometry.sample_polyline_dir(ground_pts, t_u) if is_rev else EvoRouteGeometry.sample_polyline_dir(ground_pts, t_u)
			var dir := Vector3(raw_dir.x, raw_dir.y * (0.45 if mode == "ground_cart" else 0.0), raw_dir.z)
			var right := Vector3(-raw_dir.z, 0.0, raw_dir.x).normalized()
			pos += right * float(u_info["lateral"])
			pos.y += absf(sin(_anim_time * (14.0 if mode == "ground_march" else 10.0) + off * 18.0)) * (0.042 if mode == "ground_march" else 0.014)
			u_node.transform = Transform3D(EvoRouteGeometry.safe_looking_at(dir).scaled_local(Vector3.ONE * u_scale), pos)

		elif mode == "ground_meet":
			var walk_t := clampf(cycle / 0.48, 0.0, 1.0)
			var t_u := lerpf(0.92, 0.56, walk_t) if is_rev else lerpf(0.08, 0.44, walk_t)
			var pos := EvoRouteGeometry.sample_polyline_pos(ground_pts, t_u)
			var raw_dir := -EvoRouteGeometry.sample_polyline_dir(ground_pts, t_u) if is_rev else EvoRouteGeometry.sample_polyline_dir(ground_pts, t_u)
			pos.y += absf(sin(_anim_time * 13.0)) * 0.036 if walk_t < 0.99 else sin(_anim_time * 3.2) * 0.012
			u_node.transform = Transform3D(EvoRouteGeometry.safe_looking_at(Vector3(raw_dir.x, 0.0, raw_dir.z)).scaled_local(Vector3.ONE * u_scale), pos)

		elif mode == "rebound":
			var t_u := (cycle / 0.56) * 0.66 if cycle <= 0.56 else lerpf(0.66, 0.20, (cycle - 0.56) / 0.44)
			var pos := EvoRouteGeometry.sample_polyline_pos(ground_pts, t_u)
			var sdir := EvoRouteGeometry.sample_polyline_dir(ground_pts, t_u)
			var fwd := Vector3(sdir.x, 0.0, sdir.z) * (1.0 if cycle <= 0.56 else -1.0)
			var right := Vector3(-sdir.z, 0.0, sdir.x).normalized()
			pos += right * float(u_info["lateral"])
			pos.y += sin(((cycle - 0.56) / 0.44) * PI) * 0.12 if cycle > 0.56 else absf(sin(_anim_time * 15.0 + off * 14.0)) * 0.042
			u_node.transform = Transform3D(EvoRouteGeometry.safe_looking_at(fwd).scaled_local(Vector3.ONE * u_scale), pos)

		elif mode == "spore_orb":
			var pos := EvoRouteGeometry.sample_polyline_pos(arc_pts, cycle)
			pos.y += sin(_anim_time * 3.2 + off * 9.0) * 0.08
			pos.x += cos(_anim_time * 2.4 + off * 7.0) * 0.06
			u_node.position = pos


func _update_arc_fx(
	entry: Dictionary,
	active: bool,
	show_kinetics: bool,
	in_ambient: bool,
	local_t: float,
	dim_val: float
) -> void:
	for cat_info in (entry["catapults"] as Array[Dictionary]):
		var cnode: Node3D = cat_info["node"]
		cnode.visible = show_kinetics
		if show_kinetics:
			var launch := fposmod(_anim_time * 0.55 + float(cat_info["phase"]), 1.0)
			var brot: Basis = cat_info["base_rot"]
			cnode.transform = Transform3D(brot.rotated(brot.x, exp(-launch * 14.0) * 0.14).scaled_local(Vector3.ONE * 1.70), cat_info["base_pos"])

	for b_info in (entry["boulders"] as Array[Dictionary]):
		var bnode: Node3D = b_info["node"]
		bnode.visible = show_kinetics
		var trails: Array[Node3D] = b_info["trails"]
		if show_kinetics:
			var b_t := fposmod(_anim_time * 0.55 + float(b_info["phase"]), 1.0) if in_ambient else clampf(local_t * 1.25 - float(b_info["phase"]) * 0.25, 0.0, 1.0)
			bnode.position = EvoWorldCoords.sample_arc(b_info["start"], b_info["end"], float(b_info["apex"]), b_t, 0.0)
			bnode.rotation = Vector3(_anim_time * 6.0, _anim_time * 4.5, 0.0)
			for ti in range(trails.size()):
				var tr_t := maxf(0.0, b_t - float(ti + 1) * 0.055)
				trails[ti].visible = b_t > 0.04
				trails[ti].position = EvoWorldCoords.sample_arc(b_info["start"], b_info["end"], float(b_info["apex"]), tr_t, 0.0)
		else:
			for tr_node in trails:
				tr_node.visible = false

	if entry["shield_dome"] != null:
		var sd: Dictionary = entry["shield_dome"]
		var dnode: Node3D = sd["node"]
		dnode.visible = show_kinetics
		if show_kinetics:
			var impact_pulse := 0.5 + 0.5 * sin(_anim_time * 4.4)
			dnode.scale = Vector3.ONE * (1.20 + 0.05 * impact_pulse)
			(sd["mat"] as StandardMaterial3D).emission_energy_multiplier = 0.44 + 0.22 * impact_pulse

	for fl_info in (entry["flames"] as Array[Dictionary]):
		var fnode: Node3D = fl_info["node"]
		fnode.visible = show_kinetics
		if not show_kinetics:
			continue
		var ph := float(fl_info["phase"])
		if bool(fl_info["is_smoke"]):
			var rise := fposmod(_anim_time * 0.52 + ph, 1.0)
			fnode.position = (fl_info["base_pos"] as Vector3) + Vector3(sin(_anim_time * 2.0 + ph) * 0.07, 0.14 + rise * 0.46, cos(_anim_time * 1.7 + ph) * 0.06)
			fnode.scale = Vector3.ONE * (0.40 + rise * 0.45)
		else:
			fnode.scale = Vector3(1.0, (0.88 + 0.24 * sin(_anim_time * 11.0 + ph)) * 1.08, 1.0)

	var ring_dim := 0.35 if dim_val < 0.35 else 1.0
	for r_info in (entry["rings"] as Array[Dictionary]):
		var rnode: Node3D = r_info["node"]
		var r_active := active and (in_ambient or local_t >= 0.45)
		rnode.visible = r_active
		if not r_active:
			continue
		var rmat: StandardMaterial3D = r_info["mat"]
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

	for sp_info in (entry["sparks"] as Array[Dictionary]):
		var snode: Node3D = sp_info["node"]
		var sp_active := show_kinetics and (in_ambient or local_t >= 0.45)
		snode.visible = sp_active
		if not sp_active:
			continue
		var p := fposmod(_anim_time * 0.95 + float(sp_info["phase"]), 1.0)
		snode.position = (sp_info["origin"] as Vector3) + (sp_info["dir"] as Vector3) * (float(sp_info["radius"]) * p) - Vector3(0.0, p * p * 0.22, 0.0)
		snode.scale = Vector3.ONE * (0.38 * (1.0 - p * 0.75))


func _animate_solo_entry(solo: Dictionary, norm_replay: float, force_local: bool = false) -> void:
	var root: Node3D = solo["root"]
	if not root.visible:
		return
	var reveal := clampf(norm_replay / 0.65, 0.0, 1.0) if force_local else (
		0.0 if norm_replay < float(solo["beat_start"]) else clampf((norm_replay - float(solo["beat_start"])) / maxf(0.01, (float(solo["beat_end"]) - float(solo["beat_start"])) * 0.7), 0.0, 1.0)
	)
	if absf(reveal - float(solo["last_reveal"])) > 0.0005:
		solo["last_reveal"] = reveal
		(solo["pillar_mat"] as ShaderMaterial).set_shader_parameter("progress_reveal", reveal)

	var solo_dim := 0.32 if float(solo["dim_factor"]) < 0.35 else 1.0
	var active := reveal > 0.02
	var ring: Node3D = solo["ring"]
	ring.visible = active
	if active:
		var wave := fposmod(_anim_time * 0.55, 1.0)
		var sc := lerpf(0.32, 0.92, wave)
		ring.scale = Vector3(sc, 1.0, sc)
		(solo["ring_mat"] as StandardMaterial3D).albedo_color.a = (1.0 - wave) * 0.72 * solo_dim

	var base_pos: Vector3 = solo["base_pos"]
	var show_motes := active and float(solo["dim_factor"]) >= 0.35
	for m in (solo["motes"] as Array[Dictionary]):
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

func _build_badge_record(entry: Dictionary, is_temp: bool) -> Dictionary:
	var prio := 120 if is_temp else (
		int(entry["priority"])
		+ (60 if (_selected_deme_id != "" and not _spotlight_active and _entry_involves_selected(entry)) else 0)
		+ (40 if _entry_matches_spotlight(entry) else 0)
	)
	return {
		"world_pos": entry["badge_pos"],
		"event_type": str(entry["event_type"]),
		"label": str(entry["badge_label"]),
		"color": entry["color"],
		"envoy": str(entry["envoy"]),
		"from_hex": str(entry["from_hex"]),
		"to_hex": str(entry["to_hex"]),
		"dim_factor": float(entry["dim_factor"]),
		"priority": prio
	}


func _is_entry_visible(entry: Dictionary) -> bool:
	return EvoUiStyle.matches_interaction_filter(str(entry["event_type"]), _active_filter)


func _raw_event_involves_deme(state: EvoTypes.WorldState, ev: Dictionary, deme_id: String) -> bool:
	if deme_id == "":
		return false
	if str(ev.get("from_deme", "")) == deme_id or str(ev.get("to_deme", "")) == deme_id:
		return true
	if state != null and state.demes.has(deme_id):
		var d: EvoTypes.Deme = state.demes[deme_id]
		var fh := str(ev.get("from_hex", ""))
		var th := str(ev.get("to_hex", ""))
		return d.hex_id == fh or d.hex_id == th or d.urban_hex_ids.has(fh) or d.urban_hex_ids.has(th)
	return false


func _entry_involves_selected(entry: Dictionary) -> bool:
	if _selected_deme_id == "":
		return true
	if str(entry["from_deme"]) == _selected_deme_id or str(entry["to_deme"]) == _selected_deme_id:
		return true
	if _state != null and _state.demes.has(_selected_deme_id):
		var d: EvoTypes.Deme = _state.demes[_selected_deme_id]
		var fh := str(entry["from_hex"])
		var th := str(entry["to_hex"])
		return d.hex_id == fh or d.hex_id == th or d.urban_hex_ids.has(fh) or d.urban_hex_ids.has(th)
	return false


func _entry_matches_spotlight(entry: Dictionary) -> bool:
	if not _spotlight_active:
		return false
	var ef := str(entry["from_hex"])
	var et := str(entry["to_hex"])
	var same_pair := (ef == _spotlight_from_hex and et == _spotlight_to_hex) or (ef == _spotlight_to_hex and et == _spotlight_from_hex)
	if not same_pair:
		return false
	return _spotlight_event_type == "" or str(entry["event_type"]) == _spotlight_event_type


func _clear_temp_spotlight() -> void:
	_clear_children(_spotlight_temp_root)
	_temp_spotlight_entry = {}


func _sync_spotlight_temp_arc(initial_t: float = 1.0) -> void:
	_clear_temp_spotlight()
	if not _spotlight_active or _state == null:
		return
	if _spotlight_event_dict.is_empty():
		for entry in _arc_entries:
			if _entry_matches_spotlight(entry):
				return
		for solo in _solo_entries:
			if _entry_matches_spotlight(solo):
				return
	if _spotlight_from_hex == "" or not _state.cells.has(_spotlight_from_hex):
		return
	var ev_data := _spotlight_event_dict if not _spotlight_event_dict.is_empty() else {
		"type": _spotlight_event_type if _spotlight_event_type != "" else "envoy",
		"from_hex": _spotlight_from_hex,
		"to_hex": _spotlight_to_hex
	}
	if _spotlight_from_hex != _spotlight_to_hex and _state.cells.has(_spotlight_to_hex):
		_temp_spotlight_entry = _create_arc_entry(_state, ev_data, 0, _spotlight_temp_root, false, true)
	else:
		_temp_spotlight_entry = _create_solo_entry(_state, ev_data, _spotlight_temp_root, true)
	_temp_spotlight_entry["temp_replay_t"] = initial_t


func _apply_filter_and_spotlight() -> void:
	_layer1_root.apply_filter(_active_filter)

	for entry in _arc_entries:
		var vis := _is_entry_visible(entry)
		(entry["root"] as Node3D).visible = vis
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
		entry["last_opacity"] = -1.0
		entry["last_head_alpha"] = -1.0
		(entry["ribbon_mat"] as ShaderMaterial).set_shader_parameter("dim_factor", dim)
		_sync_arrowhead_dim(entry, dim)

	for solo in _solo_entries:
		var vis := _is_entry_visible(solo)
		(solo["root"] as Node3D).visible = vis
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
		_temp_spotlight_entry["dim_factor"] = 1.4
		if bool(_temp_spotlight_entry["is_arc"]):
			_temp_spotlight_entry["last_opacity"] = -1.0
			_temp_spotlight_entry["last_head_alpha"] = -1.0
			(_temp_spotlight_entry["ribbon_mat"] as ShaderMaterial).set_shader_parameter("dim_factor", 1.4)
			_sync_arrowhead_dim(_temp_spotlight_entry, 1.4)
		else:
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
