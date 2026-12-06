class_name EvoMainController
extends Node

const STEP_INTERVALS: Array[float] = [4.0, 2.0, 0.6]
const REPLAY_SPEED_SCALES: Array[float] = [0.75, 1.0, 1.8]

var world_state: EvoTypes.WorldState
var camera: EvoCameraController
var world_renderer: EvoWorldRenderer
var labels_overlay: EvoWorldLabelsOverlay
var ui_layer: CanvasLayer
var hud: EvoMainHud

var lang: String = "es"

var is_playing: bool = false
var speed_index: int = 1
var follow_events_enabled: bool = false
var quit_on_close_enabled: bool = true

var _initialized: bool = false
var _play_timer: float = 0.0
var _last_model_revision: int = 0
var _pending_manual_step: bool = false
var _brush_dirty_eval: bool = false
var _last_progress_sig: Vector3i = Vector3i(-1, -1, 0)


func _ready() -> void:
	if _initialized:
		return
	_initialized = true

	EvoUserSettings.load_settings()
	EvoDecisionModel.check_ollama_status(true)

	_bind_scene_nodes()
	_connect_signals()
	load_preset("preset-rift-savanna")
	set_process(true)
	set_process_unhandled_key_input(true)


func _bind_scene_nodes() -> void:
	world_renderer = get_node_or_null("WorldRenderer") as EvoWorldRenderer
	if world_renderer == null:
		world_renderer = EvoWorldRenderer.new()
		world_renderer.name = "WorldRenderer"
		add_child(world_renderer)
	world_renderer.lang = lang

	camera = get_node_or_null("CameraController") as EvoCameraController
	if camera == null:
		camera = EvoCameraController.new()
		camera.name = "CameraController"
		add_child(camera)

	world_renderer.set_camera(camera)
	world_renderer.set_show_intentions(EvoUserSettings.show_intentions_overlay)

	ui_layer = get_node_or_null("HudLayer") as CanvasLayer
	if ui_layer == null:
		ui_layer = CanvasLayer.new()
		ui_layer.name = "HudLayer"
		ui_layer.layer = 10
		add_child(ui_layer)

	labels_overlay = ui_layer.get_node_or_null("WorldLabelsOverlay") as EvoWorldLabelsOverlay
	if labels_overlay == null:
		labels_overlay = EvoWorldLabelsOverlay.new()
		labels_overlay.name = "WorldLabelsOverlay"
		ui_layer.add_child(labels_overlay)

	hud = ui_layer.get_node_or_null("MainHud") as EvoMainHud
	if hud == null:
		hud = EvoMainHud.new()
		hud.name = "MainHud"
		ui_layer.add_child(hud)

	labels_overlay.setup(world_renderer, camera, hud)


func _exit_tree() -> void:
	EvoOllamaClient.clear_cache()


func _process(delta: float) -> void:
	if world_state == null:
		return
	var async_res := EvoDecisionModel.apply_completed_live_results(world_state, lang, _last_model_revision)
	_last_model_revision = int(async_res["revision"])
	if bool(async_res["updated"]):
		var completed_ids: Array[String] = EvoDecisionModel.get_last_completed_deme_ids()
		var sel_deme: String = hud.get_selected_deme_id()
		if sel_deme != "" and completed_ids.has(sel_deme):
			hud.refresh_inspector_only(world_state)
		world_renderer.refresh_village_decisions()
		if bool(async_res["dom_changed"]):
			world_renderer.refresh_overlay(world_state)

	var prog: Dictionary = EvoDecisionModel.get_eval_progress()
	var prog_sig := Vector3i(int(prog["done"]), int(prog["total"]), 1 if bool(prog["pending"]) else 0)
	if prog_sig != _last_progress_sig:
		_last_progress_sig = prog_sig
		hud.set_thinking_progress(prog_sig.x, prog_sig.y, prog_sig.z == 1)

	if _pending_manual_step and not EvoDecisionModel.has_pending_jobs():
		_pending_manual_step = false
		step_generation()
		return

	if not is_playing:
		return
	var interval: float = STEP_INTERVALS[clampi(speed_index, 0, STEP_INTERVALS.size() - 1)]
	_play_timer += delta
	if _play_timer >= interval:
		if not world_renderer.is_turn_replay_complete() or EvoDecisionModel.has_pending_jobs():
			return
		_play_timer = 0.0
		step_generation()


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var ke := event as InputEventKey
	if not ke.pressed or ke.echo:
		return
	if get_viewport() != null:
		var focus_owner := get_viewport().gui_get_focus_owner()
		if focus_owner is LineEdit or focus_owner is TextEdit:
			return

	if ke.keycode == KEY_ESCAPE:
		hud.close_top_modal()
		get_viewport().set_input_as_handled()
		return

	if hud.has_blocking_modal():
		return

	if ke.keycode == KEY_SPACE:
		_on_play_pause_toggled(not is_playing)
		hud.set_playing_state(is_playing)
		get_viewport().set_input_as_handled()
	elif ke.keycode == KEY_D and not ke.ctrl_pressed and not ke.alt_pressed and not ke.meta_pressed and not ke.shift_pressed:
		hud.open_diplomacy_modal()
		get_viewport().set_input_as_handled()


func _connect_signals() -> void:
	world_renderer.hex_clicked.connect(_on_world_hex_clicked)
	world_renderer.hex_dragged.connect(_on_world_hex_dragged)
	world_renderer.brush_drag_ended.connect(_on_world_brush_drag_ended)
	world_renderer.deme_clicked.connect(_on_world_deme_clicked)

	hud.preset_selected.connect(func(pid: String) -> void: load_preset(pid))
	hud.matchup_changed.connect(_on_matchup_changed)
	hud.matchup_reset_requested.connect(reset_matchup)
	hud.state_imported.connect(_on_state_imported)
	hud.play_pause_toggled.connect(_on_play_pause_toggled)
	hud.step_generation_requested.connect(step_generation)
	hud.speed_changed.connect(_on_speed_changed)
	hud.follow_events_toggled.connect(_on_follow_events_toggled)
	hud.language_changed.connect(_on_language_changed)
	hud.settings_changed.connect(_on_settings_changed)
	hud.decision_models_changed.connect(_on_decision_models_changed)
	hud.cognitive_settings_changed.connect(_on_cognitive_settings_changed)
	hud.intentions_toggled.connect(_on_intentions_toggled)
	hud.interaction_filter_changed.connect(_on_interaction_filter_changed)
	hud.chronicle_entry_hovered.connect(_on_chronicle_entry_hovered)
	hud.chronicle_entry_unhovered.connect(_on_chronicle_entry_unhovered)
	hud.chronicle_entry_clicked.connect(_on_chronicle_entry_clicked)
	hud.camera_preset_requested.connect(_on_camera_preset_requested)
	hud.tool_changed.connect(_on_tool_changed)
	hud.sea_level_change_requested.connect(_on_sea_level_change_requested)
	hud.lens_changed.connect(_on_lens_changed)
	hud.deme_selected.connect(_on_hud_deme_selected)
	hud.hex_jump_requested.connect(_on_hud_hex_jump_requested)
	hud.lineage_highlight_requested.connect(_on_lineage_highlight_requested)
	hud.inject_trait_requested.connect(_on_inject_trait_requested)
	hud.catalog_item_saved.connect(_on_catalog_item_saved)
	hud.quit_requested.connect(_on_quit_requested)

	if hud.lab_modal != null:
		if hud.lab_modal.has_signal("strategy_saved"):
			hud.lab_modal.connect("strategy_saved", _on_strategy_saved)
		if hud.lab_modal.has_signal("strategy_assigned"):
			hud.lab_modal.connect("strategy_assigned", _on_strategy_assigned)


func load_preset(preset_id: String, strategy_a_id: String = "", strategy_b_id: String = "") -> void:
	is_playing = false
	_play_timer = 0.0
	_pending_manual_step = false
	_brush_dirty_eval = false
	_last_progress_sig = Vector3i(-1, -1, 0)
	EvoOllamaClient.clear_cache()

	var preserved_traits: Dictionary = {}
	var preserved_strategies: Dictionary = {}
	if world_state != null:
		for tid in world_state.traits_catalog.keys():
			var tr: EvoTypes.TraitDef = world_state.traits_catalog[tid]
			if tr.origin in ["user", "custom"]:
				preserved_traits[tid] = tr.duplicate_trait()
		for sid in world_state.strategies_catalog.keys():
			var strat: EvoTypes.StrategyDef = world_state.strategies_catalog[sid]
			if strat.origin in ["user", "custom"]:
				preserved_strategies[sid] = strat.duplicate_strategy()

	var strat_a := strategy_a_id
	if strat_a == "":
		strat_a = world_state.strategy_a_id if world_state != null and world_state.strategy_a_id != "" else EvoCatalog.DEFAULT_STRATEGY_A_ID
	var strat_b := strategy_b_id
	if strat_b == "":
		strat_b = world_state.strategy_b_id if world_state != null and world_state.strategy_b_id != "" else EvoCatalog.DEFAULT_STRATEGY_B_ID

	world_state = EvoCatalog.create_preset_world(preset_id, lang, strat_a, strat_b)

	var needs_reapply := false
	for tid in preserved_traits.keys():
		if not world_state.traits_catalog.has(tid):
			world_state.traits_catalog[tid] = preserved_traits[tid]
	for sid in preserved_strategies.keys():
		if not world_state.strategies_catalog.has(sid):
			world_state.strategies_catalog[sid] = preserved_strategies[sid]

	if world_state.strategies_catalog.has(strat_a) and world_state.strategy_a_id != strat_a:
		world_state.strategy_a_id = strat_a
		needs_reapply = true
	if world_state.strategies_catalog.has(strat_b) and world_state.strategy_b_id != strat_b:
		world_state.strategy_b_id = strat_b
		needs_reapply = true

	if needs_reapply:
		_reapply_starting_strategies()

	world_renderer.highlighted_lineage_id = ""
	if not world_state.demes.is_empty():
		var first_deme_id := str(world_state.demes.keys()[0])
		var first_deme: EvoTypes.Deme = world_state.demes[first_deme_id]
		world_renderer.selected_deme_id = first_deme_id
		world_renderer.selected_hex_id = first_deme.hex_id
	else:
		world_renderer.selected_deme_id = ""
		world_renderer.selected_hex_id = "0,0"

	hud.set_playing_state(false)
	hud.sync_selection(world_renderer.selected_deme_id, world_renderer.selected_hex_id)
	hud.setup(world_state, lang)
	world_renderer.set_interaction_filter(hud.get_interaction_filter())
	world_renderer.set_world_state(world_state)

	camera.reset_camera(true)
	_fit_camera_to_world(true)


func set_matchup_strategies(strategy_a_id: String, strategy_b_id: String) -> void:
	var target_preset := world_state.preset_id if world_state != null and world_state.preset_id != "" else "preset-rift-savanna"
	load_preset(target_preset, strategy_a_id, strategy_b_id)


func reset_matchup() -> void:
	if world_state == null:
		load_preset("preset-rift-savanna")
		return
	load_preset(world_state.preset_id, world_state.strategy_a_id, world_state.strategy_b_id)


func _on_matchup_changed(strategy_a_id: String, strategy_b_id: String) -> void:
	set_matchup_strategies(strategy_a_id, strategy_b_id)


func _reapply_starting_strategies() -> void:
	if world_state == null:
		return
	for d: EvoTypes.Deme in world_state.demes.values():
		if d.faction_slot == "A":
			EvoCatalog.apply_strategy_to_deme(world_state, d, world_state.strategy_a_id)
		elif d.faction_slot == "B":
			EvoCatalog.apply_strategy_to_deme(world_state, d, world_state.strategy_b_id)
	EvoDecisionModel.evaluate_all_demes(world_state, lang)


func _on_strategy_saved(strategy_id: String) -> void:
	if world_state == null:
		return
	EvoUserSettings.save_user_catalog(world_state)
	EvoOllamaClient.clear_cache()
	if world_state.generation == 0 and (strategy_id == world_state.strategy_a_id or strategy_id == world_state.strategy_b_id):
		for d: EvoTypes.Deme in world_state.demes.values():
			var matches_slot := (
				(strategy_id == world_state.strategy_a_id and d.faction_slot == "A")
				or (strategy_id == world_state.strategy_b_id and d.faction_slot == "B")
				or d.strategy_id == strategy_id
			)
			if matches_slot:
				EvoCatalog.apply_strategy_to_deme(world_state, d, strategy_id)
		EvoDecisionModel.evaluate_all_demes(world_state, lang)
	elif world_state.strategies_catalog.has(strategy_id):
		var strat: EvoTypes.StrategyDef = world_state.strategies_catalog[strategy_id]
		for did in world_state.demes.keys():
			var d: EvoTypes.Deme = world_state.demes[did]
			if d.strategy_id == strategy_id:
				d.color = strat.color
				if world_state.lineage_tree.has(d.lineage_id):
					var lin: EvoTypes.LineageNode = world_state.lineage_tree[d.lineage_id]
					if lin.divergence_reason != "allopatric_speciation":
						lin.color = strat.color
		EvoDecisionModel.evaluate_all_demes(world_state, lang)
	hud.refresh(world_state)
	world_renderer.refresh()


func _on_strategy_assigned(slot: String, strategy_id: String) -> void:
	if world_state == null or strategy_id == "":
		return
	var strat_a := world_state.strategy_a_id
	var strat_b := world_state.strategy_b_id
	if slot.to_lower() == "a":
		strat_a = strategy_id
	elif slot.to_lower() == "b":
		strat_b = strategy_id
	set_matchup_strategies(strat_a, strat_b)


func _sync_selection_after_world_mutation() -> void:
	if world_state == null:
		return
	if world_renderer.selected_deme_id != "" and world_state.demes.has(world_renderer.selected_deme_id):
		var d: EvoTypes.Deme = world_state.demes[world_renderer.selected_deme_id]
		if not d.urban_hex_ids.has(world_renderer.selected_hex_id):
			world_renderer.selected_hex_id = d.hex_id
	else:
		if world_state.cells.has(world_renderer.selected_hex_id):
			var cell: EvoTypes.HexCell = world_state.cells[world_renderer.selected_hex_id]
			world_renderer.selected_deme_id = cell.deme_ids[0] if not cell.deme_ids.is_empty() else ""
		else:
			world_renderer.selected_deme_id = ""
	hud.sync_selection(world_renderer.selected_deme_id, world_renderer.selected_hex_id)


func step_generation() -> void:
	_play_timer = 0.0
	if world_state == null:
		return
	if hud.has_blocking_modal():
		return
	if EvoDecisionModel.has_pending_jobs():
		_pending_manual_step = true
		return
	_pending_manual_step = false
	var res := EvoTurnEngine.advance_generation(world_state, lang)
	_sync_selection_after_world_mutation()

	if bool(res["has_macro_outcome"]) or (world_state.auto_pause_on_milestone and bool(res["has_milestone"])):
		is_playing = false
		hud.set_playing_state(false)

	hud.refresh(world_state)
	var spd_idx := clampi(speed_index, 0, STEP_INTERVALS.size() - 1)
	world_renderer.replay_seconds = STEP_INTERVALS[spd_idx]
	world_renderer.replay_speed_scale = REPLAY_SPEED_SCALES[spd_idx]
	world_renderer.refresh()
	if follow_events_enabled and not world_state.turn_events.is_empty():
		_focus_camera_on_priority_turn_event()


func _get_right_inset_px() -> float:
	if hud != null and hud.inspector_panel != null and not bool(hud.inspector_panel.is_collapsed()):
		return 348.0
	return 0.0


func _fit_camera_to_world(immediate: bool = false) -> void:
	if world_state == null:
		camera.reset_camera(immediate)
		return
	var bounds := EvoWorldCoords.map_bounds_xz(world_state)
	camera.fit_map_bounds(bounds[0], bounds[1], _get_right_inset_px(), immediate)


func _focus_camera_on_hex_or_pair(from_hex: String, to_hex: String) -> void:
	if world_state == null:
		return
	var has_from := from_hex != "" and world_state.cells.has(from_hex)
	var has_to := to_hex != "" and world_state.cells.has(to_hex)
	if has_from and has_to and from_hex != to_hex:
		camera.focus_world_pair(
			world_renderer.get_hex_world_pos(from_hex),
			world_renderer.get_hex_world_pos(to_hex)
		)
	elif has_to:
		var cell_to: EvoTypes.HexCell = world_state.cells[to_hex]
		camera.focus_on_hex(cell_to.q, cell_to.r, EvoWorldCoords.cell_surface_y(cell_to, world_state.sea_level))
	elif has_from:
		var cell_from: EvoTypes.HexCell = world_state.cells[from_hex]
		camera.focus_on_hex(cell_from.q, cell_from.r, EvoWorldCoords.cell_surface_y(cell_from, world_state.sea_level))


func _focus_camera_on_priority_turn_event() -> void:
	var best_event: Dictionary = world_state.turn_events[0]
	var best_rank := _turn_event_priority(str(best_event["type"]))
	for i in range(1, world_state.turn_events.size()):
		var candidate: Dictionary = world_state.turn_events[i]
		var rank := _turn_event_priority(str(candidate["type"]))
		if rank < best_rank:
			best_rank = rank
			best_event = candidate
	var f_hex := str(best_event["from_hex"]) if best_event.has("from_hex") else ""
	var t_hex := str(best_event["to_hex"]) if best_event.has("to_hex") else ""
	_focus_camera_on_hex_or_pair(f_hex, t_hex)


static func _turn_event_priority(ev_type: String) -> int:
	match ev_type:
		"extinction", "total_extinction":
			return 0
		"speciation", "allopatric_speciation", "cultural_schism":
			return 1
		"union", "walled_union", "absorption", "merge":
			return 2
		"betrayal", "revolt":
			return 3
		"war":
			return 4
		"siege":
			return 5
		"raid":
			return 6
		"raid_repelled", "war_repelled":
			return 7
		"vassal", "pact", "break_pact":
			return 8
	return 99


func _apply_brush_at_hex(hex_id: String, defer_eval: bool = false) -> void:
	if world_state == null or not world_state.cells.has(hex_id):
		return
	var tool_id := hud.get_active_tool()
	var sub_mode := hud.get_active_sub_mode()
	var rad := hud.get_brush_radius()
	var target_hexes := HexMath.get_brush_hex_ids(hex_id, rad, world_state.cells)
	var reeval := not defer_eval

	var applied := false
	if tool_id == "set_biome":
		applied = EvoTurnEngine.apply_set_biome(world_state, target_hexes, sub_mode, lang, reeval)
	elif tool_id == "adjust_altitude":
		var delta_alt := 0.18 if sub_mode == "raise" else -0.18
		applied = EvoTurnEngine.apply_adjust_altitude(world_state, target_hexes, delta_alt, lang, reeval)
	elif tool_id == "adjust_carrying_capacity":
		var delta_k := 0.25 if sub_mode == "enrich" else -0.25
		applied = EvoTurnEngine.apply_adjust_carrying_capacity(world_state, target_hexes, delta_k, lang, reeval)

	if applied:
		if world_renderer.selected_deme_id != "" and world_state.demes.has(world_renderer.selected_deme_id) and not (world_state.demes[world_renderer.selected_deme_id] as EvoTypes.Deme).urban_hex_ids.has(hex_id):
			_sync_selection_after_world_mutation()
		else:
			world_renderer.selected_hex_id = hex_id
			hud.select_hex(hex_id)
			world_renderer.selected_deme_id = hud.get_selected_deme_id()
			_sync_selection_after_world_mutation()
		if defer_eval:
			_brush_dirty_eval = true
		else:
			hud.refresh(world_state)
		world_renderer.refresh()


func _on_world_hex_clicked(hex_id: String, button_index: int) -> void:
	if button_index != MOUSE_BUTTON_LEFT:
		return
	var tool_id := hud.get_active_tool()
	if tool_id == "inspect":
		if (
			world_renderer.selected_hex_id == hex_id
			and world_renderer.selected_deme_id != ""
			and world_state != null
			and world_state.cells.has(hex_id)
			and (world_state.cells[hex_id] as EvoTypes.HexCell).deme_ids.has(world_renderer.selected_deme_id)
		):
			return
		world_renderer.selected_hex_id = hex_id
		if world_state != null and world_state.cells.has(hex_id):
			var c: EvoTypes.HexCell = world_state.cells[hex_id]
			world_renderer.selected_deme_id = c.deme_ids[0] if not c.deme_ids.is_empty() else ""
		hud.select_hex(hex_id)
		world_renderer.refresh_overlay(world_state)
	elif tool_id in ["set_biome", "adjust_altitude", "adjust_carrying_capacity"]:
		_apply_brush_at_hex(hex_id, world_renderer.is_pointer_dragging())


func _on_world_hex_dragged(hex_id: String) -> void:
	var tool_id := hud.get_active_tool()
	if tool_id in ["set_biome", "adjust_altitude", "adjust_carrying_capacity"]:
		_apply_brush_at_hex(hex_id, true)


func _on_world_brush_drag_ended() -> void:
	if not _brush_dirty_eval or world_state == null:
		return
	_brush_dirty_eval = false
	EvoDecisionModel.evaluate_all_demes(world_state, lang, true)
	_sync_selection_after_world_mutation()
	hud.refresh(world_state)
	world_renderer.refresh()


func _on_world_deme_clicked(deme_id: String, hex_id: String) -> void:
	world_renderer.selected_deme_id = deme_id
	world_renderer.selected_hex_id = hex_id
	hud.sync_selection(deme_id, hex_id)
	hud.select_deme(deme_id)
	world_renderer.refresh_overlay(world_state)


func _on_state_imported(new_state: EvoTypes.WorldState) -> void:
	is_playing = false
	_play_timer = 0.0
	_pending_manual_step = false
	world_state = new_state
	hud.set_playing_state(false)
	hud.set_world_state(world_state)

	var sel_deme := hud.get_selected_deme_id()
	if not world_state.demes.has(sel_deme):
		sel_deme = str(world_state.demes.keys()[0]) if not world_state.demes.is_empty() else ""
	var sel_hex := ""
	if world_state.demes.has(sel_deme):
		sel_hex = (world_state.demes[sel_deme] as EvoTypes.Deme).hex_id
	elif world_state.cells.has("0,0"):
		sel_hex = "0,0"
	elif not world_state.cells.is_empty():
		sel_hex = str(world_state.cells.keys()[0])

	EvoOllamaClient.clear_cache()
	world_renderer.selected_deme_id = sel_deme
	world_renderer.selected_hex_id = sel_hex
	world_renderer.highlighted_lineage_id = ""
	hud.sync_selection(sel_deme, sel_hex)
	EvoDecisionModel.evaluate_all_demes(world_state, lang)
	world_renderer.set_world_state(world_state)
	hud.refresh(world_state)
	_fit_camera_to_world(true)


func _on_play_pause_toggled(p_playing: bool) -> void:
	if p_playing and hud.has_blocking_modal():
		is_playing = false
		hud.set_playing_state(false)
		return
	is_playing = p_playing
	_play_timer = 0.0


func _on_quit_requested() -> void:
	is_playing = false
	_pending_manual_step = false
	EvoOllamaClient.clear_cache()
	if quit_on_close_enabled and get_tree() != null:
		get_tree().quit()


func _on_speed_changed(p_speed_index: int) -> void:
	speed_index = p_speed_index
	_play_timer = 0.0
	var spd_idx := clampi(speed_index, 0, STEP_INTERVALS.size() - 1)
	world_renderer.replay_seconds = STEP_INTERVALS[spd_idx]
	world_renderer.replay_speed_scale = REPLAY_SPEED_SCALES[spd_idx]


func _on_follow_events_toggled(enabled: bool) -> void:
	follow_events_enabled = enabled


func _on_intentions_toggled(enabled: bool) -> void:
	EvoUserSettings.show_intentions_overlay = enabled
	EvoUserSettings.save_settings()
	world_renderer.set_show_intentions(enabled)


func _on_interaction_filter_changed(filter_id: String) -> void:
	world_renderer.set_interaction_filter(filter_id)


func _on_chronicle_entry_hovered(from_hex: String, to_hex: String, event_type: String) -> void:
	world_renderer.set_spotlight_event(from_hex, to_hex, event_type)


func _on_chronicle_entry_unhovered() -> void:
	world_renderer.clear_spotlight_event()


func _on_chronicle_entry_clicked(from_hex: String, to_hex: String, event_type: String, reason: String) -> void:
	_focus_camera_on_hex_or_pair(from_hex, to_hex)
	world_renderer.set_spotlight_event(from_hex, to_hex, event_type)
	world_renderer.replay_single_event({
		"type": event_type,
		"from_hex": from_hex,
		"to_hex": to_hex,
		"reason": reason
	})


func _on_language_changed(new_lang: String) -> void:
	lang = new_lang
	world_renderer.lang = lang
	if world_state != null:
		EvoI18n.localize_world_state(world_state, lang)
		EvoDecisionModel.evaluate_all_demes(world_state, lang)
		hud.refresh(world_state)
		world_renderer.refresh()


func _on_settings_changed(auto_pause: bool, unlimited_pressure: bool, free_sandbox: bool) -> void:
	if world_state != null:
		world_state.auto_pause_on_milestone = auto_pause
		world_state.unlimited_pressure_mode = unlimited_pressure
		world_state.free_sandbox_mode = free_sandbox
		hud.refresh(world_state)


func _on_decision_models_changed() -> void:
	world_renderer.refresh_village_decisions()
	world_renderer.refresh()


func _on_cognitive_settings_changed() -> void:
	if world_state == null:
		return
	EvoOllamaClient.clear_cache()
	EvoDecisionModel.check_ollama_status(true)
	EvoDecisionModel.reassign_world_models(world_state)
	EvoDecisionModel.evaluate_all_demes(world_state, lang, true)
	hud.refresh(world_state)
	world_renderer.refresh_village_decisions()
	world_renderer.refresh()


func _on_camera_preset_requested(action: String, value: float) -> void:
	if action == "pitch":
		camera.set_pitch_preset(value)
	elif action == "fit":
		_fit_camera_to_world(false)
	elif action == "reset":
		camera.reset_camera(false)
		_fit_camera_to_world(false)
	else:
		camera.apply_preset(action)


func _on_tool_changed(tool_id: String, _sub_mode: String, brush_radius: int) -> void:
	camera.active_tool = tool_id
	world_renderer.active_tool = tool_id
	world_renderer.brush_radius = brush_radius
	world_renderer.refresh_overlay(world_state)


func _on_sea_level_change_requested(delta: float) -> void:
	if world_state == null:
		return
	if EvoTurnEngine.apply_adjust_sea_level(world_state, delta, lang):
		_sync_selection_after_world_mutation()
		hud.refresh(world_state)
		world_renderer.refresh()


func _on_lens_changed(lens_id: String) -> void:
	world_renderer.set_active_lens(lens_id)


func _on_hud_deme_selected(deme_id: String, hex_id: String) -> void:
	world_renderer.selected_deme_id = deme_id
	world_renderer.selected_hex_id = hex_id
	if world_state != null and world_state.cells.has(hex_id):
		var c: EvoTypes.HexCell = world_state.cells[hex_id]
		camera.focus_on_hex(c.q, c.r, EvoWorldCoords.cell_surface_y(c, world_state.sea_level))
	world_renderer.refresh_overlay(world_state)


func _on_hud_hex_jump_requested(hex_id: String, deme_id: String) -> void:
	world_renderer.selected_hex_id = hex_id
	if deme_id != "" and world_state != null and world_state.demes.has(deme_id):
		world_renderer.selected_deme_id = deme_id
	if world_state != null and world_state.cells.has(hex_id):
		var c: EvoTypes.HexCell = world_state.cells[hex_id]
		camera.focus_on_hex(c.q, c.r, EvoWorldCoords.cell_surface_y(c, world_state.sea_level))
	world_renderer.refresh_overlay(world_state)


func _on_lineage_highlight_requested(lineage_id: String) -> void:
	world_renderer.highlighted_lineage_id = lineage_id
	world_renderer.refresh_overlay(world_state)


func _on_inject_trait_requested(_deme_id: String, _trait_id: String) -> void:
	if world_state != null:
		EvoDecisionModel.evaluate_all_demes(world_state, lang)
		hud.refresh(world_state)
	world_renderer.refresh()


func _on_catalog_item_saved(item_type: String, item_data: Variant = null) -> void:
	if world_state != null:
		EvoUserSettings.save_user_catalog(world_state)
		if item_type == "strategy" and item_data is Dictionary and (item_data as Dictionary).has("id"):
			_on_strategy_saved(str((item_data as Dictionary)["id"]))
			return
		EvoOllamaClient.clear_cache()
		EvoDecisionModel.evaluate_all_demes(world_state, lang)
		hud.refresh(world_state)
		world_renderer.refresh()
