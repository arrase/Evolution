class_name EvoWorldRenderer
extends Node3D

signal hex_clicked(hex_id: String, button_index: int)
signal hex_dragged(hex_id: String)
signal brush_drag_ended()
signal deme_clicked(deme_id: String, hex_id: String)

const DRAG_THRESHOLD_PX: float = 6.0
const BRUSH_TOOLS: Array[String] = ["set_biome", "adjust_altitude", "adjust_carrying_capacity"]

var atmosphere: EvoWorldAtmosphere3D
var terrain: EvoHexTerrain3D
var flora: EvoFloraProps3D
var settlements: EvoSettlements3D
var interactions: EvoInteractions3D

var lang: String = "es"
var world_state: EvoTypes.WorldState = null
var camera: EvoCameraController = null
var is_input_blocked: Callable = Callable()
var active_lens: String = "biome"
var active_tool: String = "inspect"
var brush_radius: int = 1
var selected_hex_id: String = ""
var selected_deme_id: String = ""
var highlighted_lineage_id: String = ""
var hovered_hex_id: String = ""
var hovered_deme_id: String = ""
var interaction_filter: String = "all"
var show_intentions: bool = false
var replay_seconds: float = 2.0
var replay_speed_scale: float = 1.0
var visual_revision: int = 0

var _is_left_down: bool = false
var _did_drag: bool = false
var _press_pos: Vector2 = Vector2.ZERO
var _last_dragged_hex_id: String = ""
var _last_wind: float = -1.0
var _last_cam_target: Vector3 = Vector3(INF, INF, INF)
var _climate_initialized: bool = false


func _init() -> void:
	atmosphere = EvoWorldAtmosphere3D.new()
	atmosphere.name = "WorldAtmosphere3D"
	add_child(atmosphere)

	terrain = EvoHexTerrain3D.new()
	terrain.name = "HexTerrain3D"
	add_child(terrain)

	flora = EvoFloraProps3D.new()
	flora.name = "FloraProps3D"
	add_child(flora)

	settlements = EvoSettlements3D.new()
	settlements.name = "Settlements3D"
	add_child(settlements)

	interactions = EvoInteractions3D.new()
	interactions.name = "Interactions3D"
	add_child(interactions)


func _ready() -> void:
	set_process(true)
	set_process_unhandled_input(true)


func _process(_delta: float) -> void:
	if absf(atmosphere.wind_strength - _last_wind) > 0.001:
		_last_wind = atmosphere.wind_strength
		flora.set_wind_strength(_last_wind)
		settlements.set_wind_strength(_last_wind)

	if camera != null:
		var cam_target := camera.get_target_pos()
		if cam_target != _last_cam_target:
			_last_cam_target = cam_target
			atmosphere.follow_camera_target(cam_target)

	if interactions.replay_seconds != replay_seconds:
		interactions.replay_seconds = replay_seconds
	if interactions.replay_speed_scale != replay_speed_scale:
		interactions.replay_speed_scale = replay_speed_scale


func _unhandled_input(event: InputEvent) -> void:
	if world_state == null or camera == null:
		return
	if _is_input_blocked():
		_reset_pointer_state()
		return

	if event is InputEventMouseMotion:
		if camera.is_dragging() and not _is_brush_tool():
			if hovered_hex_id != "" or hovered_deme_id != "":
				_update_hover("")
			return
		var mm := event as InputEventMouseMotion
		var hit_hex := _pick_hex(mm.position)
		_update_hover(hit_hex)
		if _is_left_down:
			if not _did_drag and mm.position.distance_to(_press_pos) >= DRAG_THRESHOLD_PX:
				_did_drag = true
			if _is_brush_tool() and hit_hex != "" and hit_hex != _last_dragged_hex_id:
				_did_drag = true
				_last_dragged_hex_id = hit_hex
				hex_dragged.emit(hit_hex)

	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			if Input.is_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_ALT):
				return
			_is_left_down = true
			_press_pos = mb.position
			_did_drag = false
			_last_dragged_hex_id = ""
			if _is_brush_tool():
				var hit_hex := _pick_hex(mb.position)
				_update_hover(hit_hex)
				if hit_hex != "":
					_last_dragged_hex_id = hit_hex
					hex_clicked.emit(hit_hex, MOUSE_BUTTON_LEFT)
		else:
			var was_left := _is_left_down
			var was_drag := _did_drag
			_is_left_down = false
			_did_drag = false
			_last_dragged_hex_id = ""
			if not was_left:
				return
			if active_tool == "inspect":
				if not was_drag:
					var hit_hex := _pick_hex(mb.position)
					_update_hover(hit_hex)
					if hit_hex != "" and world_state.cells.has(hit_hex):
						var living_deme_id := EvoWorldCoords.find_living_deme_on_hex(world_state, hit_hex)
						if living_deme_id != "":
							deme_clicked.emit(living_deme_id, hit_hex)
						hex_clicked.emit(hit_hex, MOUSE_BUTTON_LEFT)
			elif _is_brush_tool():
				brush_drag_ended.emit()


func set_camera(cam: EvoCameraController) -> void:
	camera = cam
	if camera != null:
		_last_cam_target = camera.get_target_pos()
		atmosphere.follow_camera_target(_last_cam_target)


func set_world_state(state: EvoTypes.WorldState) -> void:
	world_state = state
	hovered_hex_id = ""
	hovered_deme_id = ""
	_climate_initialized = false
	_reset_pointer_state()
	interactions.reset_world_state()
	visual_revision += 1
	if world_state != null:
		refresh()


func set_show_intentions(enabled: bool) -> void:
	show_intentions = enabled
	visual_revision += 1
	if world_state != null:
		interactions.update_selection(world_state, selected_deme_id, show_intentions, lang)
		interactions.set_interaction_filter(interaction_filter)


func set_interaction_filter(filter_id: String) -> void:
	interaction_filter = filter_id if filter_id != "" else "all"
	visual_revision += 1
	interactions.set_interaction_filter(interaction_filter)


func set_active_lens(lens_id: String) -> void:
	active_lens = lens_id if lens_id != "" else "biome"
	if world_state != null:
		terrain.update_lens(world_state, active_lens, selected_deme_id, highlighted_lineage_id)


func refresh() -> void:
	if world_state == null:
		return
	visual_revision += 1

	interactions.replay_seconds = replay_seconds
	interactions.replay_speed_scale = replay_speed_scale

	atmosphere.apply_climate(world_state.season, world_state.weather_phase, not _climate_initialized)
	_climate_initialized = true
	_last_wind = atmosphere.wind_strength
	flora.set_wind_strength(_last_wind)
	settlements.set_wind_strength(_last_wind)

	terrain.rebuild(
		world_state,
		active_lens,
		selected_hex_id,
		selected_deme_id,
		highlighted_lineage_id,
		hovered_hex_id,
		_brush_hexes_for(hovered_hex_id)
	)
	flora.rebuild(world_state)
	settlements.rebuild(world_state, selected_deme_id, highlighted_lineage_id)
	interactions.rebuild(world_state, selected_deme_id, show_intentions, lang)
	interactions.set_interaction_filter(interaction_filter)


func refresh_selection(state: EvoTypes.WorldState = null) -> void:
	if state != null:
		world_state = state
	if world_state == null:
		return
	visual_revision += 1
	terrain.update_lens(world_state, active_lens, selected_deme_id, highlighted_lineage_id)
	terrain.update_selection(world_state, selected_hex_id, hovered_hex_id, _brush_hexes_for(hovered_hex_id))
	settlements.update_highlights(world_state, selected_deme_id, highlighted_lineage_id)
	interactions.update_selection(world_state, selected_deme_id, show_intentions, lang)
	interactions.set_interaction_filter(interaction_filter)


func refresh_tool_preview() -> void:
	if world_state == null:
		return
	terrain.update_selection(world_state, selected_hex_id, hovered_hex_id, _brush_hexes_for(hovered_hex_id))


func refresh_overlay(state: EvoTypes.WorldState = null) -> void:
	refresh_selection(state)


func refresh_village_decisions() -> void:
	if world_state == null:
		return
	visual_revision += 1
	interactions.update_selection(world_state, selected_deme_id, show_intentions, lang)
	interactions.set_interaction_filter(interaction_filter)


func is_turn_replay_complete() -> bool:
	return interactions.is_turn_replay_complete()


func get_hex_world_pos(hex_id: String) -> Vector3:
	if world_state == null or not world_state.cells.has(hex_id):
		return Vector3.ZERO
	return EvoWorldCoords.hex_id_to_world(world_state, hex_id)


func set_spotlight_event(from_hex: String, to_hex: String, event_type: String) -> void:
	visual_revision += 1
	interactions.set_spotlight_event(from_hex, to_hex, event_type)


func clear_spotlight_event() -> void:
	visual_revision += 1
	interactions.clear_spotlight_event()


func replay_single_event(ev: Dictionary) -> void:
	visual_revision += 1
	interactions.replay_single_event(ev)


func is_pointer_dragging() -> bool:
	return _is_left_down


func get_interaction_badges() -> Array[Dictionary]:
	return interactions.get_active_badges()


func get_settlement_label_data() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if world_state == null:
		return result

	var pact_counts: Dictionary = {}
	for rel: EvoTypes.Relation in world_state.relations.values():
		if rel.pact_turns > 0:
			pact_counts[rel.id_a] = int(pact_counts.get(rel.id_a, 0)) + 1
			pact_counts[rel.id_b] = int(pact_counts.get(rel.id_b, 0)) + 1

	for deme: EvoTypes.Deme in world_state.demes.values():
		if deme.population <= 0:
			continue
		var cap_hex := deme.hex_id
		if not world_state.cells.has(cap_hex):
			if deme.urban_hex_ids.is_empty() or not world_state.cells.has(deme.urban_hex_ids[0]):
				continue
			cap_hex = deme.urban_hex_ids[0]

		var base_pos := EvoWorldCoords.hex_id_to_world(world_state, cap_hex, 0.0)
		var top_pos := settlements.get_settlement_anchor_3d(deme.id)
		if top_pos == Vector3.ZERO:
			top_pos = base_pos + Vector3(0.0, 0.85, 0.0)

		var food_ratio := (
			clampf(deme.last_food_intake / deme.last_food_need, 0.0, 1.0)
			if deme.last_food_need > 0.0
			else clampf(deme.energy_reserves / 120.0, 0.0, 1.0)
		)
		var reserves_ratio := clampf(deme.energy_reserves / 160.0, 0.0, 1.0)
		var ext_type := str(deme.chosen_action.get("type", "none"))
		var act_key := ext_type if (ext_type != "" and ext_type != "none") else deme.domestic_action
		var is_sel := deme.id == selected_deme_id
		var is_hov := deme.id == hovered_deme_id or (hovered_hex_id != "" and deme.urban_hex_ids.has(hovered_hex_id))

		result.append({
			"deme_id": deme.id,
			"hex_id": cap_hex,
			"name": deme.name,
			"roman": deme.get_village_roman(),
			"tier": deme.get_village_tier(),
			"population": deme.population,
			"pop_delta": deme.last_population_delta,
			"color": EvoWorldCoords.resolve_deme_color(world_state, deme),
			"base_world_pos": base_pos,
			"top_world_pos": top_pos,
			"food_ratio": food_ratio,
			"reserves_ratio": reserves_ratio,
			"salubrity": clampf(deme.salubrity, 0.0, 1.0),
			"is_selected": is_sel,
			"is_hovered": is_hov,
			"is_lineage_hl": highlighted_lineage_id != "" and deme.lineage_id == highlighted_lineage_id,
			"is_besieged": deme.under_siege_turns > 0,
			"is_infected": deme.infection_turns > 0,
			"is_starving": deme.get_vital_status() == "starving",
			"pact_count": int(pact_counts.get(deme.id, 0)),
			"action_type": act_key,
			"action_tag": EvoVisualPalette.get_interaction_tag(act_key),
			"action_label": str(EvoVisualPalette.get_interaction_callout(act_key, lang)["label"]),
			"action_color": EvoVisualPalette.get_interaction_color(act_key)
		})

	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var pa := (10000 if bool(a["is_selected"]) else 0) + (5000 if bool(a["is_hovered"]) else 0) + int(a["population"])
		var pb := (10000 if bool(b["is_selected"]) else 0) + (5000 if bool(b["is_hovered"]) else 0) + int(b["population"])
		return pa > pb
	)
	return result


func _is_brush_tool() -> bool:
	return active_tool in BRUSH_TOOLS


func _is_input_blocked() -> bool:
	return is_input_blocked.is_valid() and bool(is_input_blocked.call())


func _reset_pointer_state() -> void:
	_is_left_down = false
	_did_drag = false
	_last_dragged_hex_id = ""


func _pick_hex(screen_pos: Vector2) -> String:
	var ray := camera.project_ray(screen_pos)
	return EvoWorldCoords.pick_hex_from_ray(ray["origin"], ray["dir"], world_state)


func _update_hover(hit_hex: String) -> void:
	var next_deme := EvoWorldCoords.find_living_deme_on_hex(world_state, hit_hex) if hit_hex != "" else ""
	if hit_hex == hovered_hex_id and next_deme == hovered_deme_id:
		return
	hovered_hex_id = hit_hex
	hovered_deme_id = next_deme
	visual_revision += 1
	terrain.update_selection(world_state, selected_hex_id, hovered_hex_id, _brush_hexes_for(hovered_hex_id))


func _brush_hexes_for(center_hex: String) -> Array[String]:
	if not _is_brush_tool() or center_hex == "" or world_state == null:
		return []
	return HexMath.get_brush_hex_ids(center_hex, brush_radius, world_state.cells)
