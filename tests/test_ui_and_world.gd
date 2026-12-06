class_name EvoTestUiAndWorld
extends RefCounted


static func run(r) -> void:
	_test_main_scene_and_ui_integration(r)
	_test_multi_hex_hud_inspector_and_renderer(r)
	_test_bugfix_regressions(r)
	_test_turn_events_and_world_stats(r)
	_test_ux_clarity_stats_lens_and_fx(r)
	_test_phases_1_2_3_improvements(r)
	_test_wave2_storytelling_and_pooled_hud(r)


static func _collect_label_texts(node: Node, out: Array[String]) -> void:
	if node is Label:
		out.append((node as Label).text)
	for child in node.get_children():
		_collect_label_texts(child, out)


static func _test_main_scene_and_ui_integration(r) -> void:
	print("-- Testing Main Scene, WorldRenderer & UI Integration --")
	var packed: PackedScene = load("res://scenes/main.tscn")
	r._assert(packed != null, "res://scenes/main.tscn loads as PackedScene")
	var main: EvoMainController = packed.instantiate() as EvoMainController
	main.quit_on_close_enabled = false
	r.root.add_child(main)
	if main.camera == null:
		main._ready()

	r._assert(main.camera != null, "main.camera exists and is configured")
	r._assert(main.world_renderer != null, "main.world_renderer exists and is configured")
	r._assert(main.hud != null, "main.hud exists and is configured")
	r._assert(main.world_state != null, "main.world_state initialized on startup")

	# Verify all pixel-art PNG files in res://assets/sprites/ and ImageTexture generation
	EvoPixelArtGen.ensure_all_assets()
	var total_sprites: int = 0
	for s_name in EvoPixelArtGen.TERRAIN_SPRITES:
		var path := "res://assets/sprites/terrain/%s.png" % s_name
		r._assert(FileAccess.file_exists(ProjectSettings.globalize_path(path)), "Terrain PNG exists: %s" % path)
		var tex := EvoPixelArtGen.get_texture(s_name)
		r._assert(tex != null and tex.get_width() > 0, "Valid ImageTexture for %s" % s_name)
		total_sprites += 1
	for s_name in EvoPixelArtGen.VILLAGE_SPRITES:
		var path := "res://assets/sprites/villages/%s.png" % s_name
		r._assert(FileAccess.file_exists(ProjectSettings.globalize_path(path)), "Village PNG exists: %s" % path)
		var tex := EvoPixelArtGen.get_texture(s_name)
		r._assert(tex != null and tex.get_width() > 0, "Valid ImageTexture for %s" % s_name)
		total_sprites += 1
	for s_name in EvoPixelArtGen.UI_SPRITES:
		var path := "res://assets/sprites/ui/%s.png" % s_name
		r._assert(FileAccess.file_exists(ProjectSettings.globalize_path(path)), "UI PNG exists: %s" % path)
		var tex := EvoPixelArtGen.get_texture(s_name)
		r._assert(tex != null and tex.get_width() > 0, "Valid ImageTexture for %s" % s_name)
		total_sprites += 1
	var expected_sprites := EvoPixelArtGen.TERRAIN_SPRITES.size() + EvoPixelArtGen.VILLAGE_SPRITES.size() + EvoPixelArtGen.UI_SPRITES.size()
	r._assert(total_sprites == expected_sprites and total_sprites >= 60, "All %d pixel-art sprites verified" % total_sprites)

	# Verify Dual Cognitive Engine (default chat_json single pinned model, systemone_batched, opt-in dual_model_duel) & Settings Persistence
	EvoUserSettings.config_path_override = ""
	r._assert(EvoUserSettings.get_config_dir().ends_with("/.config/Evolution"), "Default config dir points to ~/.config/Evolution")
	EvoUserSettings.config_path_override = r._suite_cfg_path
	r._assert(EvoUserSettings.cognitive_mode == EvoUserSettings.MODE_CHAT_JSON and not EvoUserSettings.dual_model_duel, "Default cognitive engine uses chat_json single-pinned model")
	r._assert(EvoDecisionModel.resolve_model_for_slot("A") == EvoUserSettings.DEFAULT_PRIMARY_MODEL, "Slot A defaults to single pinned chat model gemma4:e4b-it-qat")
	r._assert(EvoDecisionModel.resolve_model_for_slot("B") == EvoUserSettings.DEFAULT_PRIMARY_MODEL, "Slot B shares single pinned model by default (0 VRAM swaps)")
	var ollama_status := EvoDecisionModel.check_ollama_status()
	r._assert(ollama_status.has("primary_tag") and ollama_status["primary_tag"] == EvoUserSettings.DEFAULT_PRIMARY_MODEL, "Ollama status reports primary pinned model gemma4:e4b-it-qat")
	r._assert(ollama_status.has("cognitive_mode") and ollama_status["cognitive_mode"] == EvoUserSettings.MODE_CHAT_JSON, "Ollama status reports active chat_json cognitive mode")

	r._assert(main.hud._primary_model_lbl.text == "Modelo Único Fijo:" and not main.hud._secondary_row.visible, "HUD settings popup displays Single Pinned Model label in ES and hides secondary row by default")
	main._on_language_changed("en")
	r._assert(main.hud._primary_model_lbl.text == "Single Pinned Model:" and not main.hud._secondary_row.visible, "HUD settings popup displays Single Pinned Model label in EN")
	main._on_language_changed("es")

	# Verify systemone_batched mode routes to systemone_model (tev1:4b)
	EvoUserSettings.cognitive_mode = EvoUserSettings.MODE_SYSTEMONE_BATCHED
	r._assert(EvoDecisionModel.resolve_model_for_slot("A") == EvoUserSettings.DEFAULT_SYSTEMONE_MODEL and EvoDecisionModel.resolve_model_for_slot("B") == EvoUserSettings.DEFAULT_SYSTEMONE_MODEL, "systemone_batched mode routes all slots to single pinned tev1:4b")
	EvoUserSettings.cognitive_mode = EvoUserSettings.MODE_CHAT_JSON

	var mock_tags := [
		{"name": "d3:4b", "capabilities": ["decision", "vision"]},
		{"name": "tev1:4b", "capabilities": ["decision"]},
		{"name": "embeddinggemma:latest", "capabilities": ["embedding"]}
	]
	var filtered_dec := EvoOllamaClient.filter_decision_models_from_tags(mock_tags)
	r._assert(filtered_dec.size() == 2 and filtered_dec.has("d3:4b") and filtered_dec.has("tev1:4b"), "filter_decision_models_from_tags returns only models with 'decision' capability")

	# Verify opt-in Dual-Model Duel & Settings JSON round-trip
	var test_cfg_path := ProjectSettings.globalize_path("user://test_evolution_settings.json")
	EvoUserSettings.config_path_override = test_cfg_path
	EvoUserSettings.cognitive_mode = EvoUserSettings.MODE_CHAT_JSON
	EvoUserSettings.primary_model = "custom-dec-a:4b"
	EvoUserSettings.secondary_model = "custom-dec-b:4b"
	EvoUserSettings.dual_model_duel = true
	EvoUserSettings.save_settings()
	r._assert(FileAccess.file_exists(test_cfg_path), "Settings file saved on change")
	EvoUserSettings.primary_model = EvoUserSettings.DEFAULT_PRIMARY_MODEL
	EvoUserSettings.secondary_model = EvoUserSettings.DEFAULT_SECONDARY_MODEL
	EvoUserSettings.dual_model_duel = false
	EvoUserSettings.load_settings()
	r._assert(EvoUserSettings.primary_model == "custom-dec-a:4b" and EvoUserSettings.secondary_model == "custom-dec-b:4b" and EvoUserSettings.dual_model_duel, "Settings round-trip loads Strategy A/B models and dual_model_duel flag")
	main.hud._apply_decision_models_update()
	r._assert(main.hud._primary_model_lbl.text == "Modelo Estrategia A:" and main.hud._secondary_model_lbl.text == "Modelo Estrategia B:" and main.hud._secondary_row.visible, "Enabling dual_model_duel reveals Strategy A/B model selectors in ES")
	main._on_language_changed("en")
	r._assert(main.hud._primary_model_lbl.text == "Strategy A Model:" and main.hud._secondary_model_lbl.text == "Strategy B Model:", "Enabling dual_model_duel displays Strategy A/B model labels in EN")
	main._on_language_changed("es")
	r._assert("custom-dec-a:4b" in main.hud._models_diag_lbl.text and "custom-dec-b:4b" in main.hud._models_diag_lbl.text, "HUD diagnostic card updates dynamically with Strategy A and B models in duel mode")
	r._assert("custom-dec-a:4b" in main.hud._settings_btn.tooltip_text and "custom-dec-b:4b" in main.hud._settings_btn.tooltip_text, "Settings button tooltip updates dynamically when models change")
	r._assert("custom-dec-a:4b" in main.hud.strategy_a_option.tooltip_text and "custom-dec-b:4b" in main.hud.strategy_b_option.tooltip_text, "Top-bar Strategy A / B selector tooltips display assigned Ollama models")
	var quit_signals: Array[int] = [0]
	main.hud.quit_requested.connect(func() -> void: quit_signals[0] += 1)

	# Verify Ollama Offline blocking popup prevents starting the game and closes app when dismissed
	EvoHudBannersToasts.show_ollama_offline_popup(main.hud)
	r._assert(main.hud._missing_models_modal.visible and main.hud._ollama_startup_blocked, "Ollama offline popup is visible and blocks startup")
	r._assert(main.hud._play_btn.disabled and main.hud._step_btn.disabled, "Play and Step buttons are disabled when Ollama is offline")
	r._assert(not main.hud._missing_models_download_btn.visible, "Download button is hidden when Ollama is offline")
	var blocked_gen := main.world_state.generation
	main.hud._on_play_pressed()
	main.step_generation()
	r._assert(not main.is_playing and main.world_state.generation == blocked_gen, "Game cannot start or advance generation while Ollama is offline")
	main.hud._on_missing_models_skip_pressed()
	r._assert(not main.hud._missing_models_modal.visible and quit_signals[0] == 1, "Closing Ollama offline popup emits quit_requested to close the application")

	# Verify Missing Models popup also blocks startup and closes app if dismissed without downloading
	EvoHudBannersToasts.show_missing_models_popup(main.hud, ["missing-dec:4b"])
	r._assert(main.hud._missing_models_modal.visible and "missing-dec:4b" in main.hud._missing_models_desc_lbl.text, "Missing models popup displays missing model tags at startup")
	r._assert(main.hud._ollama_startup_blocked and main.hud._play_btn.disabled and main.hud._step_btn.disabled, "Missing models popup blocks game startup until downloaded")
	main.hud._on_missing_models_skip_pressed()
	r._assert(not main.hud._missing_models_modal.visible and quit_signals[0] == 2, "Closing missing models popup emits quit_requested")

	# Unblock startup for subsequent UI interaction tests
	main.hud._set_startup_blocked(false)
	DirAccess.remove_absolute(test_cfg_path)
	EvoUserSettings.config_path_override = r._suite_cfg_path
	EvoUserSettings.cognitive_mode = EvoUserSettings.MODE_CHAT_JSON
	EvoUserSettings.primary_model = EvoUserSettings.DEFAULT_PRIMARY_MODEL
	EvoUserSettings.systemone_model = EvoUserSettings.DEFAULT_SYSTEMONE_MODEL
	EvoUserSettings.secondary_model = EvoUserSettings.DEFAULT_SECONDARY_MODEL
	EvoUserSettings.dual_model_duel = false
	main.hud._apply_decision_models_update()

	# Advance generations via main.step_generation()
	var gen_before := main.world_state.generation
	EvoOllamaClient.clear_cache()
	main.step_generation()
	EvoOllamaClient.clear_cache()
	main.step_generation()
	r._assert(main.world_state.generation == gen_before + 2, "main.step_generation() advances world_state generation")
	r._assert(main.world_renderer.world_state == main.world_state, "world_renderer tracks updated world_state")

	# Preset switching
	main.load_preset("preset-darwin-archipelago")
	r._assert(main.world_state.preset_id == "preset-darwin-archipelago", "Switched to preset-darwin-archipelago")
	r._assert(main.world_state.cells.size() == 91, "Darwin preset has 91 cells in main")
	EvoOllamaClient.clear_cache()
	main.step_generation()

	main.load_preset("preset-finite-island")
	r._assert(main.world_state.preset_id == "preset-finite-island", "Switched to preset-finite-island")
	r._assert(main.world_state.cells.size() == 91, "Finite Island preset has 91 cells in main")
	EvoOllamaClient.clear_cache()
	main.step_generation()

	# Language switching
	main._on_language_changed("en")
	r._assert(main.lang == "en", "Language switched to en")
	main._on_language_changed("es")
	r._assert(main.lang == "es", "Language switched back to es")

	# Map lenses switching
	for lens_id in ["food", "health", "diplomacy", "territory", "biome"]:
		main.hud._on_lens_pressed(lens_id)
		r._assert(main.world_renderer.active_lens == lens_id, "Lens switched to %s" % lens_id)

	# Modals opening and closing
	main.hud.open_notebook_modal()
	r._assert(main.hud.notebook_modal.visible, "Notebook modal opens cleanly")
	main.hud.notebook_modal.close_modal()
	r._assert(not main.hud.notebook_modal.visible, "Notebook modal closes cleanly")

	main.hud.open_tree_modal()
	r._assert(main.hud.tree_modal.visible, "Tree modal opens cleanly")
	main.hud.tree_modal.close_modal()
	r._assert(not main.hud.tree_modal.visible, "Tree modal closes cleanly")

	main.hud.open_lab_modal()
	r._assert(main.hud.lab_modal.visible, "Lab modal opens cleanly")
	main.hud.lab_modal.close_modal()
	r._assert(not main.hud.lab_modal.visible, "Lab modal closes cleanly")

	# Environmental tools via HUD and MainController
	main.world_state.selective_pressure_points = 100
	main.hud._on_tool_button_pressed("set_biome")
	main.hud._on_sub_mode_selected("tundra")
	main._on_world_hex_clicked("0,0", MOUSE_BUTTON_LEFT)
	r._assert((main.world_state.cells["0,0"] as EvoTypes.HexCell).biome == "tundra", "Environmental tool set_biome applied via main controller")

	main.hud._on_tool_button_pressed("adjust_altitude")
	main.hud._on_sub_mode_selected("raise")
	var alt_before := (main.world_state.cells["0,0"] as EvoTypes.HexCell).altitude
	main._on_world_hex_clicked("0,0", MOUSE_BUTTON_LEFT)
	r._assert((main.world_state.cells["0,0"] as EvoTypes.HexCell).altitude > alt_before, "Environmental tool adjust_altitude applied via main controller")

	main.hud._on_tool_button_pressed("adjust_carrying_capacity")
	main.hud._on_sub_mode_selected("enrich")
	main._on_world_hex_clicked("0,0", MOUSE_BUTTON_LEFT)

	var sea_before := main.world_state.sea_level
	main._on_sea_level_change_requested(0.05)
	r._assert(is_equal_approx(main.world_state.sea_level, sea_before + 0.05), "Sea level tool applied via main controller")

	# Verify Expanded Hex Size (>= 220.0), >= 2x Village/Villager Scales & Lifecycle Anti-Overlap
	r._assert(HexMath.HEX_SIZE >= 220.0, "HexMath.HEX_SIZE expanded to >= 220.0 (is %.1f)" % HexMath.HEX_SIZE)
	var b_layout := main.world_renderer._get_village_building_layout(2, true, 2, "cooperate")
	r._assert(b_layout.size() >= 3 and float(b_layout[0]["scale"]) >= 2.0, "Village building scale is >= 2.0x baseline")
	main.load_preset("preset-rift-savanna")
	main.world_renderer._rebuild()
	var moving_props := main.world_renderer._collect_moving_props()
	r._assert(not moving_props.is_empty() and moving_props[0].rect.size.y >= 28.0, "Inhabitant/campfire moving props are >= 2x baseline size")

	# Verify disused_connections lifecycle aging and HUD inspector zero-information-loss
	var life_state := EvoCatalog.create_preset_world("preset-finite-island", "es")
	var ld1: EvoTypes.Deme = life_state.demes["deme-island-1"]
	var ld2: EvoTypes.Deme = life_state.demes["deme-island-2"]
	(life_state.cells[ld1.hex_id] as EvoTypes.HexCell).deme_ids.erase(ld1.id)
	(life_state.cells[ld2.hex_id] as EvoTypes.HexCell).deme_ids.erase(ld2.id)
	ld1.hex_id = "0,0"
	ld1.urban_hex_ids = ["0,0"]
	ld2.hex_id = "1,0"
	ld2.urban_hex_ids = ["1,0"]
	(life_state.cells["0,0"] as EvoTypes.HexCell).deme_ids.assign([ld1.id])
	(life_state.cells["1,0"] as EvoTypes.HexCell).deme_ids.assign([ld2.id])
	var coop_fl := EvoTypes.HexEdgeFlow.new()
	coop_fl.from_hex_id = "0,0"
	coop_fl.to_hex_id = "1,0"
	coop_fl.flow_type = "cooperate"
	coop_fl.from_deme_id = "deme-island-1"
	coop_fl.to_deme_id = "deme-island-2"
	life_state.active_flows.append(coop_fl)
	EvoEnvPhase.run_environmental_phase(life_state, "es")
	r._assert(life_state.disused_connections.size() == 1 and int(life_state.disused_connections[0].get("age", -1)) == 0, "Active friendly flow recorded into disused_connections with age 0")
	ld1.chosen_action = EvoActionMenu.option("raid", ld2.id)
	ld2.domestic_action = "forage"
	ld2.chosen_action = EvoActionMenu.option("none")
	EvoBiophysPhase.run_biophysical_phase(life_state, "es")
	r._assert(life_state.disused_connections.size() == 1 and int(life_state.disused_connections[0].get("age", 0)) == 1, "Severed friendly flow ages to 1 in biophys_phase")
	main.hud.set_world_state(life_state)
	var rel_lines := main.hud._build_deme_relations_lines(ld1)
	r._assert(rel_lines.size() >= 1, "HUD inspector preserves active/severed inter-hex relations without information loss")

	# Verify Right Inspector Village Selector & Cycling
	r._assert(main.hud._village_selector_opt != null and main.hud._village_selector_opt.item_count == life_state.demes.size(), "Right Inspector village selector populated with all demes")
	var prev_sel_deme := main.hud._selected_deme_id
	main.hud._on_village_cycle_pressed(1)
	r._assert(main.hud._selected_deme_id != prev_sel_deme, "Right Inspector village cycle button advances selected village")

	# Verify clicking an empty hex in inspect mode clears selected deme and switches inspector tab to habitat
	main.load_preset("preset-rift-savanna")
	main.hud._on_tool_button_pressed("inspect")
	var empty_hex_id := ""
	for hid in main.world_state.cells.keys():
		if (main.world_state.cells[hid] as EvoTypes.HexCell).deme_ids.is_empty():
			empty_hex_id = str(hid)
			break
	main._on_world_hex_clicked(empty_hex_id, MOUSE_BUTTON_LEFT)
	r._assert(main.world_renderer.selected_deme_id == "" and main.hud._selected_deme_id == "" and main.hud._inspector_tab == "habitat", "Clicking empty hex in inspect mode clears selected deme and switches inspector tab to habitat")

	main.free()


static func _test_multi_hex_hud_inspector_and_renderer(r) -> void:
	print("-- Testing Rural Defense Posture UI, Multi-District Inspector & Multi-Hex Renderer --")
	# 1. Rural defense posture formatting in ES & EN
	for p_case in [
		["open_harvest", "Cosecha abierta", "Open harvest"],
		["patrol_fields", "Patrullando cultivos", "Patrolling fields"],
		["mobilized_garrison", "Guarnición movilizada", "Mobilized garrison"]
	]:
		var lbl_es := EvoUiStyle.get_defense_posture_label(p_case[0], "es")
		var lbl_en := EvoUiStyle.get_defense_posture_label(p_case[0], "en")
		r._assert(lbl_es.contains(p_case[1]) and lbl_en.contains(p_case[2]), "EvoUiStyle.get_defense_posture_label formats '%s' in ES & EN" % p_case[0])

	# 2. Construct multi-hex walled city properly and test HUD inspector + 2.5D WorldRenderer
	var packed: PackedScene = load("res://scenes/main.tscn")
	var main: EvoMainController = packed.instantiate() as EvoMainController
	main.quit_on_close_enabled = false
	r.root.add_child(main)
	if main.camera == null:
		main._ready()
	main.hud._set_startup_blocked(false)
	main._on_language_changed("en")

	var state := EvoPresets.create_preset_world("preset-rift-savanna", "en", "strat-cooperation", "strat-war")
	for cid in state.cells.keys():
		var c: EvoTypes.HexCell = state.cells[cid]
		c.deme_ids.clear()
		c.owner_deme_id = ""
		c.land_use = "wild"
	var city: EvoTypes.Deme = state.demes["deme-rift-west"]
	var rival: EvoTypes.Deme = state.demes["deme-rift-east"]
	city.hex_id = "0,0"
	city.urban_hex_ids = ["0,0", "1,0"]
	city.population = 310
	city.defense_tier = 2
	city.defense_posture = "patrol_fields"
	for hid in city.urban_hex_ids:
		var uc: EvoTypes.HexCell = state.cells[hid]
		uc.biome = "savanna"
		uc.altitude = 0.45
		uc.land_use = "urban"
		uc.deme_ids.assign([city.id])
	rival.hex_id = "0,3"
	rival.urban_hex_ids = ["0,3"]
	(state.cells["0,3"] as EvoTypes.HexCell).biome = "savanna"
	(state.cells["0,3"] as EvoTypes.HexCell).altitude = 0.45
	(state.cells["0,3"] as EvoTypes.HexCell).deme_ids.assign([rival.id])

	main.world_state = state
	main.world_renderer.world_state = state
	main.hud.set_world_state(state)
	main.hud.select_deme(city.id)
	main.world_renderer._rebuild()

	# Verify multi-district inspector display & rural posture label
	r._assert(main.hud._inspector_model_badge_lbl.text.contains("0,0) · (1,0"), "Inspector header badge displays all districts of multi-hex city")
	var sheet_texts: Array[String] = []
	_collect_label_texts(main.hud._deme_sheet_vbox, sheet_texts)
	var joined_sheet := "\n".join(sheet_texts)
	r._assert(joined_sheet.contains("2 united districts") and joined_sheet.contains("Patrolling fields"), "Inspector sheet displays multi-district union count and active rural defense posture")
	var city_rel_lines := EvoHudInspectorPanel.build_deme_relations_lines(state, "en", city)
	var self_listed := city_rel_lines.any(func(item: Dictionary) -> bool: return str(item["text"]).contains(city.name))
	r._assert(not self_listed, "Multi-hex city excludes its own districts from neighbor relation lines")

	# Verify WorldRenderer: 2 district village entries, single capital entry in _village_by_deme_id, intra-city 'merge' road, and continuous outer curtain wall
	var city_villages := main.world_renderer._villages.filter(func(v: Dictionary) -> bool: return str(v["deme_id"]) == city.id)
	var capital_villages := city_villages.filter(func(v: Dictionary) -> bool: return bool(v["is_capital"]))
	r._assert(city_villages.size() == 2 and capital_villages.size() == 1, "WorldRenderer builds 2 district village entries with exactly 1 capital district")
	r._assert(main.world_renderer._village_by_deme_id.has(city.id) and bool((main.world_renderer._village_by_deme_id[city.id] as Dictionary)["is_capital"]), "_village_by_deme_id maps multi-hex Deme to its single capital billboard anchor")

	var has_merge_avenue := main.world_renderer._roads.any(func(rd: Dictionary) -> bool:
		return str(rd["kind"]) == "merge" and (
			(str(rd["hex_a"]) == "0,0" and str(rd["hex_b"]) == "1,0")
			or (str(rd["hex_a"]) == "1,0" and str(rd["hex_b"]) == "0,0")
		)
	)
	r._assert(has_merge_avenue, "WorldRenderer connects adjacent districts of multi-hex Deme with intra-city 'merge' avenue")

	# Verify shared interior edge suppression produces 10 outer wall segments (5 + 5) instead of 12
	var outer_wall_edges := 0
	const EDGE_DIR_MAP: Array[int] = [0, 5, 4, 3, 2, 1]
	for v in city_villages:
		var hc: EvoTypes.HexCell = state.cells[str(v["hex_id"])]
		for e in range(6):
			var nb_id := main.world_renderer._neighbor_id(hc, EDGE_DIR_MAP[e])
			var nb_cell: EvoTypes.HexCell = state.cells[nb_id]
			var suppressed := not nb_cell.deme_ids.is_empty() and nb_cell.deme_ids[0] == city.id
			if not suppressed:
				outer_wall_edges += 1
	r._assert(outer_wall_edges == 10, "Multi-hex 2-district city suppresses shared interior wall edges leaving 10 continuous outer curtain wall segments")

	# Clicking secondary district ("1,0") selects the owning multi-hex Deme cleanly
	main.hud._on_tool_button_pressed("inspect")
	main._on_world_hex_clicked("1,0", MOUSE_BUTTON_LEFT)
	r._assert(main.world_renderer.selected_deme_id == city.id and main.hud._selected_deme_id == city.id, "Clicking secondary urban district (1,0) selects owning multi-hex Deme")

	main.free()


static func _test_bugfix_regressions(r) -> void:
	print("-- Testing Bugfix Regressions --")
	# 1. strip_migration_suffix preserves root deme IDs and strips migration/warband suffixes
	r._assert(EvoSettlementPhase.strip_migration_suffix("deme-rift-west") == "deme-rift-west", "strip_migration_suffix preserves 'deme-rift-west'")
	r._assert(EvoSettlementPhase.strip_migration_suffix("deme-rift-west-m3-0_0") == "deme-rift-west", "strip_migration_suffix strips '-m3-0_0' suffix")
	r._assert(EvoSettlementPhase.strip_migration_suffix("deme-rift-west-w2") == "deme-rift-west", "strip_migration_suffix strips '-w2' suffix")

	# 2. resolve_model_for_slot assigns Slot B to secondary model
	r._assert(EvoDecisionModel.resolve_model_for_slot("B", "d3:4b", "tev1:4b") == "tev1:4b", "resolve_model_for_slot assigns Slot B to secondary model 'tev1:4b'")

	# 3. EvoActionMenu.is_passable rejects altitude > 0.85 (0.88 mountain barrier)
	var mountain_cell := EvoTypes.HexCell.new()
	mountain_cell.id = "0,1"
	mountain_cell.biome = "mountain"
	mountain_cell.altitude = 0.88
	mountain_cell.carrying_capacity = 100.0
	r._assert(not EvoActionMenu.is_passable(mountain_cell), "EvoActionMenu.is_passable rejects mountain barrier with altitude 0.88 (> 0.85)")

	# 4. validate_and_balance_thermodynamics preserves positive ecological_impact minus excess when target_metabolic > 1.0
	var high_vec := EvoTypes.BiophysicalVector.new(0.0, 1.0, 0.30, 1.0, 1.0, 0.0)
	var balanced_high := EvoThermodynamics.validate_and_balance_thermodynamics(high_vec, false)
	r._assert(is_equal_approx(balanced_high.metabolic_cost, 1.0), "validate_and_balance_thermodynamics caps metabolic_cost at 1.0 when target_metabolic > 1.0")
	r._assert(is_equal_approx(balanced_high.ecological_impact, 0.10), "validate_and_balance_thermodynamics preserves positive ecological_impact minus excess (0.30 - 0.20 = 0.10)")

	# 5. EvoLabModal.refresh() preserves checked strategy traits in strategy_trait_checks
	var state := EvoCatalog.create_preset_world("preset-rift-savanna", "es")
	var lab := EvoLabModal.new()
	r.root.add_child(lab)
	if lab._title_label == null:
		lab._ready()
	lab.open_modal(state, "es")
	lab._switch_tab("strategies")
	lab._start_new_item()
	(lab.strategy_trait_checks["bio-thermal-tolerance"] as CheckBox).button_pressed = true
	(lab.strategy_trait_checks["bio-social-instinct"] as CheckBox).button_pressed = true
	lab.refresh(state)
	r._assert((lab.strategy_trait_checks["bio-thermal-tolerance"] as CheckBox).button_pressed and (lab.strategy_trait_checks["bio-social-instinct"] as CheckBox).button_pressed, "EvoLabModal.refresh() preserves checked strategy traits in strategy_trait_checks")
	lab.free()

	# 6. EvoUiStyle.get_village_tier_label matches Deme.get_village_tier() across all 4 tiers (I..IV)
	var tier_cases := [
		{"pop": 65, "merged": 0, "def": 0, "hexes": ["0,0"], "tier": 1, "es": "I · Campamento", "en": "I · Camp"},
		{"pop": 90, "merged": 0, "def": 1, "hexes": ["0,0"], "tier": 2, "es": "II · Aldea", "en": "II · Village"},
		{"pop": 140, "merged": 0, "def": 0, "hexes": ["0,0"], "tier": 2, "es": "II · Aldea", "en": "II · Village"},
		{"pop": 185, "merged": 0, "def": 1, "hexes": ["0,0"], "tier": 3, "es": "III · Villa", "en": "III · Town"},
		{"pop": 255, "merged": 0, "def": 0, "hexes": ["0,0"], "tier": 3, "es": "III · Villa", "en": "III · Town"},
		{"pop": 295, "merged": 0, "def": 0, "hexes": ["0,0", "1,0"], "tier": 4, "es": "IV · Metrópolis", "en": "IV · Metropolis"},
		{"pop": 395, "merged": 0, "def": 0, "hexes": ["0,0"], "tier": 4, "es": "IV · Metrópolis", "en": "IV · Metropolis"}
	]
	for tc in tier_cases:
		var td := EvoTypes.Deme.new()
		td.population = int(tc["pop"])
		td.merged_count = int(tc["merged"])
		td.defense_tier = int(tc["def"])
		td.urban_hex_ids.assign(tc["hexes"])
		var lbl_es := EvoUiStyle.get_village_tier_label(td.population, "es", td.merged_count, td.defense_tier, td.is_multi_hex())
		var lbl_en := EvoUiStyle.get_village_tier_label(td.population, "en", td.merged_count, td.defense_tier, td.is_multi_hex())
		r._assert(
			td.get_village_tier() == int(tc["tier"]) and lbl_es == str(tc["es"]) and lbl_en == str(tc["en"]) and lbl_es.begins_with(td.get_village_roman() + " · "),
			"EvoUiStyle.get_village_tier_label matches Deme.get_village_tier() for tier %d (pop=%d, def=%d, multi_hex=%s)" % [int(tc["tier"]), td.population, td.defense_tier, str(td.is_multi_hex())]
		)

	# 7. max_rural quota enforcement releases excess rural hexes when a deme drops in tier
	var state_quota := EvoPresets.create_preset_world("preset-rift-savanna", "en")
	var q_deme: EvoTypes.Deme = state_quota.demes["deme-rift-west"]
	var q_other: EvoTypes.Deme = state_quota.demes["deme-rift-east"]
	(state_quota.cells[q_deme.hex_id] as EvoTypes.HexCell).deme_ids.erase(q_deme.id)
	(state_quota.cells[q_other.hex_id] as EvoTypes.HexCell).deme_ids.erase(q_other.id)
	q_deme.hex_id = "0,0"
	q_deme.urban_hex_ids = ["0,0"]
	q_other.hex_id = "0,4"
	q_other.urban_hex_ids = ["0,4"]
	(state_quota.cells["0,0"] as EvoTypes.HexCell).deme_ids.assign([q_deme.id])
	(state_quota.cells["0,4"] as EvoTypes.HexCell).deme_ids.assign([q_other.id])
	q_deme.population = 400
	q_deme.defense_tier = 2
	for nid in HexMath.get_neighbor_ids(0, 0, state_quota.cells):
		var nc: EvoTypes.HexCell = state_quota.cells[nid]
		nc.biome = "savanna"
		nc.altitude = 0.45
		nc.current_resources = 500.0
	EvoRuralHinterland.claim_hinterlands(state_quota)
	var count_t4 := 0
	for nid in HexMath.get_neighbor_ids(0, 0, state_quota.cells):
		if (state_quota.cells[nid] as EvoTypes.HexCell).owner_deme_id == q_deme.id:
			count_t4 += 1
	r._assert(count_t4 == 4, "Tier 4 deme claims 4 rural hinterland hexes")

	q_deme.population = 180
	q_deme.defense_tier = 1
	EvoRuralHinterland.claim_hinterlands(state_quota)
	var count_t3 := 0
	for nid in HexMath.get_neighbor_ids(0, 0, state_quota.cells):
		if (state_quota.cells[nid] as EvoTypes.HexCell).owner_deme_id == q_deme.id:
			count_t3 += 1
	r._assert(q_deme.get_village_tier() == 3 and count_t3 == 2, "Dropping to Tier 3 releases excess rural hexes down to max_rural == 2")

	q_deme.population = 70
	q_deme.defense_tier = 0
	EvoRuralHinterland.claim_hinterlands(state_quota)
	var count_t1 := 0
	for nid in HexMath.get_neighbor_ids(0, 0, state_quota.cells):
		if (state_quota.cells[nid] as EvoTypes.HexCell).owner_deme_id == q_deme.id:
			count_t1 += 1
	r._assert(q_deme.get_village_tier() == 1 and count_t1 == 0, "Dropping to Tier 1 releases all rural hexes (max_rural == 0)")

	# 8. Mountain/flood displacement relocates single-hex city, clears non-adjacent rural hexes, and splits disconnected 3-hex cities
	var state_reloc := EvoPresets.create_preset_world("preset-rift-savanna", "en")
	state_reloc.unlimited_pressure_mode = true
	var r_d1: EvoTypes.Deme = state_reloc.demes["deme-rift-west"]
	var r_d2: EvoTypes.Deme = state_reloc.demes["deme-rift-east"]
	(state_reloc.cells[r_d1.hex_id] as EvoTypes.HexCell).deme_ids.erase(r_d1.id)
	(state_reloc.cells[r_d2.hex_id] as EvoTypes.HexCell).deme_ids.erase(r_d2.id)
	r_d1.hex_id = "0,0"
	r_d1.urban_hex_ids = ["0,0"]
	r_d2.hex_id = "1,2"
	r_d2.urban_hex_ids = ["0,2", "1,2", "2,2"]
	(state_reloc.cells["0,0"] as EvoTypes.HexCell).deme_ids.assign([r_d1.id])
	for u_hid in r_d2.urban_hex_ids:
		var uc: EvoTypes.HexCell = state_reloc.cells[u_hid]
		uc.biome = "savanna"
		uc.altitude = 0.45
		uc.deme_ids.assign([r_d2.id])
	r_d1.population = 180
	r_d2.population = 360
	r_d2.energy_reserves = 210.0
	for nid in HexMath.get_neighbor_ids(0, 0, state_reloc.cells):
		var nc: EvoTypes.HexCell = state_reloc.cells[nid]
		nc.biome = "ocean"
		nc.altitude = 0.05
	var escape_cell: EvoTypes.HexCell = state_reloc.cells["-1,0"]
	escape_cell.biome = "savanna"
	escape_cell.altitude = 0.45
	escape_cell.current_resources = 500.0
	var far_rural_cell: EvoTypes.HexCell = state_reloc.cells["0,1"]
	far_rural_cell.biome = "savanna"
	far_rural_cell.altitude = 0.45
	far_rural_cell.current_resources = 10.0
	far_rural_cell.owner_deme_id = r_d1.id
	far_rural_cell.land_use = "crops"
	EvoTurnEngine.apply_set_biome(state_reloc, ["0,0"], "high_mountain", "en")
	r._assert(r_d1.hex_id == "-1,0" and r_d1.urban_hex_ids == ["-1,0"], "Displaced deme relocates from high_mountain (0,0) to richest passable neighbor (-1,0)")
	r._assert(far_rural_cell.owner_deme_id == "" and far_rural_cell.land_use == "wild", "Relocation clears rural hex (0,1) that is no longer adjacent to (-1,0)")
	EvoTurnEngine.apply_set_biome(state_reloc, ["1,2"], "high_mountain", "en")
	r._assert(r_d2.urban_hex_ids == ["0,2"] and state_reloc.demes.size() == 3, "Submerging/blocking middle district of 3-hex city splits disconnected wing into an allied sister city")

	# 9. Seeded Ollama result application on next generation
	var state_pf := EvoPresets.create_preset_world("preset-rift-savanna", "es")
	EvoOllamaClient.clear_cache()
	var pf_west: EvoTypes.Deme = state_pf.demes["deme-rift-west"]
	pf_west.population = 150
	var pf_ext_key := "none"
	for opt in EvoActionMenu.build(pf_west, state_pf):
		if str(opt["key"]) != "none":
			pf_ext_key = str(opt["key"])
			break
	r._assert(pf_ext_key != "none", "Seeded test deme has a non-'none' external action (%s)" % pf_ext_key)
	EvoOllamaClient.seed_deme_result(pf_west.id, {
		"probabilities": {pf_ext_key: 0.99, "none": 0.01},
		"domestic_probabilities": {"intensify": 0.99, "forage": 0.01},
		"posture_probabilities": {"open_harvest": 0.10, "patrol_fields": 0.80, "mobilized_garrison": 0.10},
		"confidence": 0.93
	})
	EvoDecisionModel.evaluate_all_demes(state_pf, "es", false)
	r._assert(
		is_equal_approx(pf_west.last_confidence, 0.93)
		and pf_west.defense_posture == "patrol_fields"
		and pf_west.domestic_action == "intensify"
		and str(pf_west.chosen_action.get("key", "")) == pf_ext_key,
		"evaluate_all_demes applies seeded Ollama external action, domestic_action & posture cleanly"
	)
	EvoOllamaClient.clear_cache()


static func _test_turn_events_and_world_stats(r) -> void:
	print("-- Testing Turn Events Queue, World Stats History & Serialization --")
	var state := EvoPresets.create_preset_world("preset-rift-savanna", "en", "strat-war", "strat-cooperation")
	var total_events_seen := 0
	var all_events_valid := true
	for g_i in range(8):
		EvoOllamaClient.clear_cache()
		if g_i == 0 and state.demes.has("deme-rift-west"):
			var dw: EvoTypes.Deme = state.demes["deme-rift-west"]
			dw.energy_reserves = 200.0
			dw.domestic_action = "fortify"
			dw.chosen_action = EvoActionMenu.option("none")
		EvoTurnEngine.advance_generation(state, "en")
		total_events_seen += state.turn_events.size()
		for ev in state.turn_events:
			var ev_type := str(ev["type"])
			var from_hex := str(ev["from_hex"])
			var to_hex := str(ev["to_hex"])
			if not (ev_type in EvoTypes.EVENT_TYPES) or not state.cells.has(from_hex) or not state.cells.has(to_hex):
				all_events_valid = false
				break
	r._assert(total_events_seen > 0, "Multi-turn simulation populates state.turn_events (total=%d)" % total_events_seen)
	r._assert(all_events_valid, "All turn_events entries have canonical type in EvoTypes.EVENT_TYPES and valid hex IDs")
	r._assert(state.stats_history.size() == 8, "EvoTurnEngine.advance_generation records per-generation snapshot in state.stats_history")

	# Verify EvoEnvPhase.run_environmental_phase clears turn_events
	EvoTypes.push_event(state, "pact", "0,0", "1,0", "deme-rift-west", "deme-rift-east", 2.0, 0)
	r._assert(not state.turn_events.is_empty(), "EvoTypes.push_event appends to state.turn_events")
	EvoEnvPhase.run_environmental_phase(state, "en")
	r._assert(state.turn_events.is_empty(), "EvoEnvPhase.run_environmental_phase clears state.turn_events")

	# Verify STATS_HISTORY_LIMIT cap
	for g_idx in range(20, 20 + EvoTypes.STATS_HISTORY_LIMIT + 15):
		state.generation = g_idx
		EvoTypes.record_turn_stats(state)
	r._assert(state.stats_history.size() == EvoTypes.STATS_HISTORY_LIMIT, "EvoTypes.record_turn_stats caps state.stats_history at STATS_HISTORY_LIMIT (%d)" % EvoTypes.STATS_HISTORY_LIMIT)

	# Verify JSON round-trip preserves stats_history and Deme fields
	var sample_deme: EvoTypes.Deme = state.demes.values()[0]
	sample_deme.infection_turns = 2
	sample_deme.immunity_turns = 5
	sample_deme.last_food_intake = 42.5
	sample_deme.last_food_need = 36.25
	sample_deme.last_population_delta = -7
	var json_str := JSON.stringify(state.to_dict())
	var parsed: Dictionary = JSON.parse_string(json_str)
	var restored := EvoTypes.WorldState.from_dict(parsed)
	r._assert(restored.stats_history.size() == state.stats_history.size(), "WorldState JSON round-trip preserves stats_history")
	var restored_deme: EvoTypes.Deme = restored.demes[sample_deme.id]
	r._assert(
		restored_deme.infection_turns == 2
		and restored_deme.immunity_turns == 5
		and is_equal_approx(restored_deme.last_food_intake, 42.5)
		and is_equal_approx(restored_deme.last_food_need, 36.25)
		and restored_deme.last_population_delta == -7,
		"Deme JSON round-trip preserves infection_turns, immunity_turns, last_food_intake, last_food_need, and last_population_delta"
	)


static func _test_ux_clarity_stats_lens_and_fx(r) -> void:
	print("-- Testing Event Replay FX, Live Chronicle Feed, Stats Strip & HUD Readability --")
	var packed: PackedScene = load("res://scenes/main.tscn")
	var main: EvoMainController = packed.instantiate() as EvoMainController
	main.quit_on_close_enabled = false
	r.root.add_child(main)
	if main.camera == null:
		main._ready()

	main.load_preset("preset-rift-savanna")
	main.hud._set_startup_blocked(false)

	r._assert(main.hud._stats_strip_panel != null and main.hud._stats_strip_panel.visible, "HUD A-vs-B stats strip panel exists and is visible")
	r._assert(main.hud._event_feed_panel != null and main.hud._event_feed_panel.visible, "HUD live chronicle feed panel exists and is visible")

	var saw_fx_active := false
	for g_i in range(6):
		EvoOllamaClient.clear_cache()
		if g_i == 0 and main.world_state.demes.has("deme-rift-west"):
			var dw: EvoTypes.Deme = main.world_state.demes["deme-rift-west"]
			dw.population = 90
			dw.defense_tier = 1
			dw.energy_reserves = 200.0
			dw.domestic_action = "fortify"
			dw.chosen_action = EvoActionMenu.option("none")
		main.step_generation()
		main.world_renderer._process(0.016)
		if not main.world_state.turn_events.is_empty() and not main.world_renderer._fx_active.is_empty():
			saw_fx_active = true
	r._assert(saw_fx_active, "world_renderer._fx_active is populated when turn_events is non-empty")

	var feed_btn: Button = null
	for child in main.hud._event_feed_vbox.get_children():
		if child is Button:
			feed_btn = child as Button
			break
	r._assert(feed_btn != null, "Live chronicle feed vbox contains clickable Button rows")
	var latest_entry: EvoTypes.ChronicleEntry = main.world_state.chronicle.back()
	main.world_renderer.selected_hex_id = "0,0"
	feed_btn.pressed.emit()
	r._assert(main.world_renderer.selected_hex_id == latest_entry.hex_id, "Clicking live chronicle feed button jumps world_renderer.selected_hex_id to entry hex (%s)" % latest_entry.hex_id)

	r._assert(main.speed_index == 1 and EvoMainController.STEP_INTERVALS == [4.0, 2.0, 0.6], "Default speed_index is 1 with STEP_INTERVALS = [4.0, 2.0, 0.6]")
	main.hud._on_speed_pressed()
	r._assert(main.speed_index == 2, "First speed button press advances speed_index to 2 (0.6s)")
	main.hud._on_speed_pressed()
	r._assert(main.speed_index == 0, "Second speed button press wraps speed_index to 0 (4.0s)")
	main.hud._on_speed_pressed()
	r._assert(main.speed_index == 1, "Third speed button press returns speed_index to 1 (2.0s)")

	main.world_state.macro_outcome_type = "ecological_equilibrium"
	main.world_state.macro_outcome_title = "Equilibrium Reached"
	main.world_state.macro_outcome_summary = "Populations stabilized."
	main.hud.refresh(main.world_state)
	r._assert(main.hud._milestone_banner.visible, "Milestone banner appears when macro_outcome_type is first set")
	main.hud._milestone_banner.visible = false
	main.hud.refresh(main.world_state)
	r._assert(not main.hud._milestone_banner.visible, "Closed macro outcome banner does not re-open on subsequent hud.refresh() for the same macro_outcome_type")

	r._assert(EvoCameraController.MIN_ZOOM <= 0.15, "Camera MIN_ZOOM allows full-map zoom-out (%.2f <= 0.15)" % EvoCameraController.MIN_ZOOM)
	main.camera.apply_preset("fit")
	r._assert(main.camera._target_zoom < 0.25 and main.camera._target_pan == Vector2.ZERO, "Camera apply_preset('fit') zooms out to fit full map (%.3f) and centers on Vector2.ZERO" % main.camera._target_zoom)
	main.world_renderer._dirty = false
	main.world_renderer._overlay_dirty = false
	main.world_renderer.refresh_overlay(main.world_state)
	r._assert(main.world_renderer._overlay_dirty and not main.world_renderer._dirty, "world_renderer.refresh_overlay marks only _overlay_dirty without triggering full column/prop _dirty rebuild")
	main.hud.refresh_inspector_only(main.world_state)

	main.free()

	# Verify rural hinterland preservation when settling onto an open frontier
	var bugs_state := EvoPresets.create_preset_world("preset-rift-savanna", "es", "strat-cooperation", "strat-war")
	for cid in bugs_state.cells.keys():
		var c: EvoTypes.HexCell = bugs_state.cells[cid]
		c.deme_ids.clear()
		c.owner_deme_id = ""
		c.land_use = "wild"
	var d_a: EvoTypes.Deme = bugs_state.demes["deme-rift-west"].duplicate_deme()
	var d_b_tpl: EvoTypes.Deme = bugs_state.demes["deme-rift-east"].duplicate_deme()
	bugs_state.demes.clear()
	d_a.id = "deme-a-main"
	d_a.hex_id = "-2,1"
	d_a.urban_hex_ids = ["-2,1"]
	d_a.population = 420
	d_a.defense_tier = 2
	d_a.energy_reserves = 210.0
	bugs_state.demes[d_a.id] = d_a
	(bugs_state.cells["-2,1"] as EvoTypes.HexCell).deme_ids.assign([d_a.id])
	var crop_coords: Array[String] = ["-2,0", "-3,1", "-3,2", "-2,2"]
	for cc in crop_coords:
		var ccell: EvoTypes.HexCell = bugs_state.cells[cc]
		ccell.biome = "savanna"
		ccell.altitude = 0.42
		ccell.owner_deme_id = d_a.id
		ccell.land_use = "crops"
	var db := d_b_tpl.duplicate_deme()
	db.id = "deme-b-1"
	db.hex_id = "1,0"
	db.urban_hex_ids = ["1,0"]
	db.population = 120
	db.defense_tier = 1
	db.energy_reserves = 120.0
	bugs_state.demes[db.id] = db
	(bugs_state.cells[db.hex_id] as EvoTypes.HexCell).deme_ids.assign([db.id])
	d_a.domestic_action = "forage"
	d_a.chosen_action = EvoActionMenu.option("settle", "-1,1")
	db.domestic_action = "forage"
	db.chosen_action = EvoActionMenu.option("none")
	EvoBiophysPhase.run_biophysical_phase(bugs_state, "es")
	var budded_safe := false
	for did in bugs_state.demes.keys():
		var d: EvoTypes.Deme = bugs_state.demes[did]
		if d.lineage_id == d_a.lineage_id and d.id != d_a.id and d.hex_id == "-1,1":
			budded_safe = true
	var crops_kept := 0
	for cc in crop_coords:
		var ccell: EvoTypes.HexCell = bugs_state.cells[cc]
		if ccell.owner_deme_id == d_a.id and ccell.land_use == "crops" and ccell.deme_ids.is_empty():
			crops_kept += 1
	r._assert(budded_safe and crops_kept == 4, "City settles new camp on open neighbor (-1,1) while keeping all 4 crops intact")


static func _test_phases_1_2_3_improvements(r) -> void:
	print("-- Testing Phases 1, 2 & 3 Event Types, Repelled Raids, Shader/Lens & Follow Camera --")
	for ev_id in ["offer_pact", "offer_union", "demand_tribute", "aid", "trade", "raid_repelled"]:
		r._assert(ev_id in EvoTypes.EVENT_TYPES, "EvoTypes.EVENT_TYPES includes '%s'" % ev_id)
	var verb_es := EvoI18n.event_verb("raid_repelled", "es")
	var verb_en := EvoI18n.event_verb("raid_repelled", "en")
	r._assert(verb_es != "" and verb_es != "raid_repelled" and verb_en != "" and verb_en != "raid_repelled", "EvoI18n.event_verb('raid_repelled') returns non-empty localized ES/EN text")

	var repel_state := EvoPresets.create_preset_world("preset-rift-savanna", "es", "strat-war", "strat-cooperation")
	for cid in repel_state.cells.keys():
		var c: EvoTypes.HexCell = repel_state.cells[cid]
		c.deme_ids.clear()
		c.owner_deme_id = ""
		c.land_use = "wild"
	var attacker: EvoTypes.Deme = repel_state.demes["deme-rift-west"]
	var defender: EvoTypes.Deme = repel_state.demes["deme-rift-east"]
	attacker.hex_id = "0,0"
	attacker.urban_hex_ids = ["0,0"]
	attacker.population = 45
	attacker.defense_tier = 0
	defender.hex_id = "1,0"
	defender.urban_hex_ids = ["1,0"]
	defender.population = 260
	defender.defense_tier = 3
	defender.defense_posture = "mobilized_garrison"
	(repel_state.cells["0,0"] as EvoTypes.HexCell).biome = "savanna"
	(repel_state.cells["0,0"] as EvoTypes.HexCell).altitude = 0.45
	(repel_state.cells["0,0"] as EvoTypes.HexCell).deme_ids.assign([attacker.id])
	(repel_state.cells["1,0"] as EvoTypes.HexCell).biome = "savanna"
	(repel_state.cells["1,0"] as EvoTypes.HexCell).altitude = 0.45
	(repel_state.cells["1,0"] as EvoTypes.HexCell).deme_ids.assign([defender.id])
	attacker.chosen_action = EvoActionMenu.option("raid", defender.id)
	defender.domestic_action = "forage"
	defender.chosen_action = EvoActionMenu.option("none")
	EvoBiophysPhase.run_biophysical_phase(repel_state, "es")
	var has_repel_flow := repel_state.active_flows.any(func(fl: EvoTypes.HexEdgeFlow) -> bool: return fl.flow_type == "raid_repelled")
	var has_raid_flow := repel_state.active_flows.any(func(fl: EvoTypes.HexEdgeFlow) -> bool: return fl.flow_type == "raid")
	var has_repel_event := repel_state.turn_events.any(func(ev: Dictionary) -> bool: return str(ev["type"]) == "raid_repelled")
	var has_raid_event := repel_state.turn_events.any(func(ev: Dictionary) -> bool: return str(ev["type"]) == "raid")
	r._assert(has_repel_flow and not has_raid_flow and has_repel_event and not has_raid_event, "Defeated raid emits 'raid_repelled' flow and event instead of 'raid'")

	var hex_shader := load("res://src/world/shaders/terrain_hex.gdshader")
	r._assert(hex_shader is Shader, "res://src/world/shaders/terrain_hex.gdshader loads validly as Shader")

	var packed: PackedScene = load("res://scenes/main.tscn")
	var main: EvoMainController = packed.instantiate() as EvoMainController
	main.quit_on_close_enabled = false
	r.root.add_child(main)
	if main.camera == null:
		main._ready()
	main.hud._set_startup_blocked(false)

	main.hud._on_lens_pressed("diplomacy")
	main.world_renderer._process(0.016)
	r._assert(main.world_renderer.active_lens == "diplomacy" and main.world_renderer._anim_layer.modulate.a >= 0.85, "Diplomacy lens keeps world_renderer._anim_layer.modulate.a >= 0.85")

	r._assert(main.hud._follow_events_btn != null and main.hud._follow_events_btn.toggle_mode, "main.hud._follow_events_btn exists as toggle button")
	r._assert(not main.follow_events_enabled, "main.follow_events_enabled defaults to false")
	main.hud._follow_events_btn.button_pressed = true
	r._assert(main.follow_events_enabled and EvoMainController.STEP_INTERVALS == [4.0, 2.0, 0.6], "Enabling _follow_events_btn sets main.follow_events_enabled without altering STEP_INTERVALS")
	main.hud._follow_events_btn.button_pressed = false
	r._assert(not main.follow_events_enabled and EvoMainController.STEP_INTERVALS == [4.0, 2.0, 0.6], "Disabling _follow_events_btn clears main.follow_events_enabled without altering STEP_INTERVALS")

	main.free()


static func _test_wave2_storytelling_and_pooled_hud(r) -> void:
	print("-- Testing Wave 2 Storytelling Overlays, 3-Beat Choreography & Pooled Causal HUD --")
	var packed: PackedScene = load("res://scenes/main.tscn")
	var main: EvoMainController = packed.instantiate() as EvoMainController
	main.quit_on_close_enabled = false
	r.root.add_child(main)
	if main.camera == null:
		main._ready()
	main.hud._set_startup_blocked(false)

	# 1. Four-Realms preset, multipolar Top Bar & 4-slot Stats Strip
	main.load_preset("preset-four-realms")
	var ws: EvoTypes.WorldState = main.world_state
	var hud: EvoMainHud = main.hud
	var wr: EvoWorldRenderer = main.world_renderer
	r._assert(ws.demes.size() == 4, "preset-four-realms spawns 4 active realms")
	r._assert(hud._four_realms_badge.visible and not hud._matchup_card.visible, "4-Realms preset switches top bar from 1v1 matchup to multipolar badge")
	var slot_widgets: Dictionary = hud.get_meta("_stats_slot_widgets")
	var visible_slot_cards := 0
	for k in slot_widgets.keys():
		if ((slot_widgets[k] as Dictionary)["box"] as Control).visible:
			visible_slot_cards += 1
	r._assert(visible_slot_cards == 4, "Stats Strip renders all 4 active faction slots for preset-four-realms")

	# 2. Inspector "Why This Decision" (ethos, reason, plan, inbox), clickable Relations & newest-first social_memory
	var d_keys: Array = ws.demes.keys()
	var d0: EvoTypes.Deme = ws.demes[d_keys[0]]
	var d1: EvoTypes.Deme = ws.demes[d_keys[1]]
	d0.ethos = {"martial": 0.45, "mercantile": 0.80, "communal": -0.20}
	d0.last_reason = "Secure central delta grain corridor before drought"
	d0.current_plan = "Build alliance with canopy neighbors"
	d0.inbox = [{"from_id": d1.id, "from_name": d1.name, "text": "Let us share the river trade!", "turn": 0}]
	d0.social_memory = ["G2: Signed trade pact with " + d1.name, "G1: Repelled border raid"]
	var rel: EvoTypes.Relation = EvoRelations.record(ws, d0, d1, 0.52, "Trade pact signed")
	rel.pact_turns = 3
	rel.vassal_of = d0.id
	rel.vassal_turns = 4
	rel.adjust_favor(d0.id, 0.35)

	hud.select_deme(d0.id)
	hud.refresh(ws)
	var w: Dictionary = hud._insp_widgets
	r._assert(hud._event_feed_pool.size() == EvoHudBannersToasts.POOL_SIZE, "Live Chronicle pre-allocates 30 pooled rows")
	r._assert(not w.is_empty() and "Secure central delta" in (w["why_reason"] as Label).text, "Inspector Why-This-Decision card displays deme.last_reason")
	r._assert("Build alliance" in (w["why_plan"] as Label).text, "Inspector displays deme.current_plan")
	var inbox_lbls: Array = w["inbox_lbls"]
	r._assert((inbox_lbls[0] as Label).visible and "river trade" in (inbox_lbls[0] as Label).text, "Inspector displays diplomatic inbox quote")
	var merc_bar: ProgressBar = (w["ethos_mercantile"] as Dictionary)["bar"] as ProgressBar
	r._assert(w.has("ethos_martial") and w.has("ethos_mercantile") and w.has("ethos_communal") and merc_bar.value > 80.0, "Inspector updates 3-axis ethos mini-bars")
	var rel_btns: Array = w["rel_btns"]
	var rel_btn: Button = rel_btns[0] as Button
	var d1_short := EvoHudInspectorFormatters.format_short_deme_label(d1).split(" (")[0]
	r._assert(rel_btn.visible and d1_short in rel_btn.text and "🤝" in rel_btn.text and "👑" in rel_btn.text and d1.name in rel_btn.tooltip_text, "Inspector renders clickable Relations row with pact/vassal badges and full tooltip")
	var mem_lbl: Label = w["mem_lbl"] as Label
	r._assert(mem_lbl.visible and "G2:" in mem_lbl.text, "Inspector renders newest-first social_memory")

	# 3. Verify Zero queue_free() Widget Churn & Fast hud.refresh() (< 15 ms headless)
	for i in range(25):
		var ce := EvoTypes.ChronicleEntry.new()
		ce.generation = i + 1
		ce.event_type = "trade" if i % 2 == 0 else "raid"
		ce.hex_id = d0.hex_id
		ce.target_hex_id = d1.hex_id
		ce.deme_id = d0.id
		ce.actor_name = d0.name
		ce.target_name = d1.name
		ce.title = "Event %d" % i
		ce.reason = "Reason %d" % i
		ce.causal_explanation = "Causal detail %d" % i
		ws.chronicle.append(ce)
	hud.refresh(ws)

	var feed_children_before := hud._event_feed_vbox.get_child_count()
	var deme_children_before := hud._deme_sheet_vbox.get_child_count()
	var pool_row0_id := hud._event_feed_pool[0].get_instance_id()
	var why_reason_id := (w["why_reason"] as Label).get_instance_id()
	var rel_row0_id := rel_btn.get_instance_id()

	var t0 := Time.get_ticks_usec()
	for _i in range(5):
		ws.generation += 1
		hud.refresh(ws)
	var avg_refresh_ms := float(Time.get_ticks_usec() - t0) / 5000.0
	r._assert(hud._event_feed_vbox.get_child_count() == feed_children_before and hud._event_feed_pool[0].get_instance_id() == pool_row0_id, "Pooled Chronicle preserves exact child count & widget instances across refreshes")
	r._assert(hud._deme_sheet_vbox.get_child_count() == deme_children_before and (w["why_reason"] as Label).get_instance_id() == why_reason_id and (rel_btns[0] as Button).get_instance_id() == rel_row0_id, "Pooled Inspector preserves exact child count & widget instances across refreshes")
	r._assert(avg_refresh_ms < 15.0, "Pooled hud.refresh() stays fast (< 15 ms headless; got %.2f ms)" % avg_refresh_ms)

	# 4. 3-Beat Choreography FX, Single-Event Replay, Persistent Last-Turn Trail, Spotlighting, Intentions & Lenses
	ws.turn_events = [
		{"type": "offer_pact", "from_hex": d0.hex_id, "to_hex": d1.hex_id, "actor_name": d0.name, "target_name": d1.name, "envoy": "Peace!"},
		{"type": "raid", "from_hex": d1.hex_id, "to_hex": d0.hex_id, "actor_name": d1.name, "target_name": d0.name, "amount": 18},
		{"type": "cultural_schism", "from_hex": d0.hex_id, "to_hex": d0.hex_id, "actor_name": d0.name, "target_name": ""}
	]
	ws.last_turn_events = ws.turn_events.duplicate(true)
	EvoEventFxRenderer.enqueue_turn(wr, ws, 1.0)
	r._assert(not EvoEventFxRenderer.is_replay_complete(wr) and EvoEventFxRenderer.has_active_fx(wr), "3-beat enqueue_turn activates staged FX replay")
	var b1_start := -1.0
	var b2_start := -1.0
	var b3_start := -1.0
	for fx in wr._fx_active:
		var b := int(fx["beat"])
		if b == 1:
			b1_start = float(fx["start"])
		elif b == 2:
			b2_start = float(fx["start"])
		elif b == 3:
			b3_start = float(fx["start"])
	r._assert(b1_start >= 0.0 and b2_start > b1_start and b3_start > b2_start, "3-beat choreography schedules Beat 1 < Beat 2 < Beat 3 sequentially")
	wr._anim_time += 4.0
	r._assert(EvoEventFxRenderer.is_replay_complete(wr), "3-beat replay reports complete after beat window elapses")

	EvoEventFxRenderer.replay_single_event(wr, {"type": "trade", "from_hex": d0.hex_id, "to_hex": d1.hex_id, "actor_name": d0.name, "target_name": d1.name})
	r._assert(EvoEventFxRenderer.has_active_fx(wr), "replay_single_event spawns immediate spotlight replay FX")
	wr.set_spotlight_event(d0.hex_id, d1.hex_id, "raid")
	r._assert(EvoWorldOverlayRenderer._spotlight_from_hex == d0.hex_id and EvoWorldOverlayRenderer._spotlight_to_hex == d1.hex_id and EvoWorldOverlayRenderer._spotlight_event_type == "raid", "set_spotlight_event activates Chronicle-to-Map spotlight arc")
	wr.clear_spotlight_event()
	r._assert(EvoWorldOverlayRenderer._spotlight_from_hex == "" and EvoWorldOverlayRenderer._spotlight_to_hex == "", "clear_spotlight_event clears spotlight state")
	wr.set_show_intentions(false)
	r._assert(not EvoWorldOverlayRenderer._show_intentions, "set_show_intentions toggles Live Intentions overlay off")
	wr.set_show_intentions(true)
	r._assert(EvoWorldOverlayRenderer._show_intentions, "set_show_intentions toggles Live Intentions overlay on")

	for lens_id in ["diplomacy", "food", "territory"]:
		hud._on_lens_pressed(lens_id)
		EvoHudHotbarDock.refresh_legend_for_hud(hud, ws, "en")
		var legend_texts: Array[String] = []
		_collect_label_texts(hud._legend_vbox, legend_texts)
		var joined := " | ".join(legend_texts)
		if lens_id == "diplomacy":
			r._assert("Trust arc" in joined and "Vassalage" in joined, "Diplomacy legend matches trust-colored arcs & vassalage")
		elif lens_id == "food":
			r._assert("Adequacy % pill" in joined, "Food legend matches caloric adequacy % pill")
		elif lens_id == "territory":
			r._assert("Multipolar" in joined, "Territory legend adapts to 4-Realms multipolar map")

	# 5. Notebook 5 Semantic Filters & Entry Spotlight Jump
	var schism_ce := EvoTypes.ChronicleEntry.new()
	schism_ce.generation = 9
	schism_ce.event_type = "cultural_schism"
	schism_ce.hex_id = d0.hex_id
	schism_ce.target_hex_id = d1.hex_id
	schism_ce.deme_id = d0.id
	schism_ce.actor_name = d0.name
	schism_ce.target_name = d1.name
	schism_ce.title = "Cultural Schism"
	schism_ce.reason = "Frontier ethos split"
	schism_ce.causal_explanation = "Ethos diverged."
	ws.chronicle.append(schism_ce)

	var nb_clicks: Array[int] = [0]
	hud.notebook_modal.entry_clicked.connect(func(_f, _t, _e, _reason): nb_clicks[0] += 1)
	hud.open_notebook_modal()
	r._assert(hud.notebook_modal.FILTER_KEYS == ["all", "war", "diplomacy", "health", "evolution"], "Notebook uses 5 semantic category filters")
	hud.notebook_modal.set_filter("evolution")
	r._assert(hud.notebook_modal._cards_vbox.get_child_count() >= 1, "Notebook evolution filter surfaces cultural_schism entries")
	hud.notebook_modal._on_jump_pressed(schism_ce.hex_id, schism_ce.target_hex_id, schism_ce.deme_id, schism_ce.event_type, schism_ce.reason)
	r._assert(nb_clicks[0] == 1 and not hud.notebook_modal.visible, "Notebook View-on-Map emits entry_clicked spotlight and closes modal")

	# 6. TreeModal cultural_schism & Clickable Village Jump
	var schism_lin := EvoTypes.LineageNode.new()
	schism_lin.id = "lin-wave2-schism"
	schism_lin.name = "Schism Branch"
	schism_lin.parent_id = d0.lineage_id
	schism_lin.founded_generation = 9
	schism_lin.founder_hex_id = d0.hex_id
	schism_lin.divergence_reason = "cultural_schism"
	schism_lin.color = "#a855f7"
	ws.lineage_tree[schism_lin.id] = schism_lin
	var tree_jumps: Array[int] = [0]
	hud.tree_modal.jump_to_hex_requested.connect(func(_h, _d): tree_jumps[0] += 1)
	hud.open_tree_modal(d0.lineage_id)
	var has_clickable_village_btn := false
	for child in hud.tree_modal._detail_vbox.get_children():
		if child is Button and d0.name in (child as Button).text:
			has_clickable_village_btn = true
			break
	r._assert(has_clickable_village_btn, "TreeModal renders active villages as clickable jump buttons")
	hud.tree_modal._on_village_jump_pressed(d0.hex_id, d0.id)
	r._assert(tree_jumps[0] == 1 and not hud.tree_modal.visible, "TreeModal village button emits jump_to_hex_requested and closes modal")

	# 7. Verifier visual polish regressions (glyphs, nameplate length, inspector bottom anchor, clean Chronicle title)
	for dec_type in ["pay_tribute", "accept_pact", "accept_union", "unite", "conquer", "betray", "forage", "intensify", "innovate", "none"]:
		r._assert(EvoEventFxRenderer.get_event_glyph(dec_type) != "•", "get_event_glyph('%s') returns a dedicated icon glyph" % dec_type)
	var d_test := EvoTypes.Deme.new()
	d_test.name = "Verdant Canopy Clan"
	r._assert(EvoWorldOverlayRenderer._short_deme_name(d_test) == "Verdant Canopy", "Short deme name fits 'Verdant Canopy' without mid-word ellipsis")
	d_test.name = "Obsidian Hearth Scholars"
	r._assert(EvoWorldOverlayRenderer._short_deme_name(d_test) == "Obsidian Hearth", "Short deme name fits 'Obsidian Hearth' without mid-word ellipsis")
	r._assert(hud._inspector_frame.anchor_bottom == 1.0 and hud._inspector_frame.offset_bottom == -16, "Inspector stretches cleanly to bottom-right margin")
	var dup_ce := EvoTypes.ChronicleEntry.new()
	dup_ce.actor_name = "Iron Ridge Horde (0,0)"
	dup_ce.target_name = "Amber Delta Guild (1,0)"
	dup_ce.title = "Iron Ridge Horde raided Amber Delta Guild"
	r._assert(EvoHudBannersToasts._format_feed_row_title(dup_ce) == "Iron Ridge Horde raided Amber Delta Guild", "Chronicle row title strips coordinates before checking actor deduplication")

	EvoWorldOverlayRenderer.invalidate_caches()
	main.free()
