extends SceneTree

const TARGET_SIZE := Vector2i(1600, 960)
var _output_dir: String = ""
var _tmp_cfg_dir: String = ""


func _init() -> void:
	var env_dir := OS.get_environment("EVO_CAPTURE_DIR").strip_edges()
	_output_dir = env_dir if env_dir != "" else ProjectSettings.globalize_path("res://gh-pages/assets/img")
	_tmp_cfg_dir = "/tmp/evolution_visual_capture_%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(_tmp_cfg_dir)
	EvoUserSettings.config_path_override = _tmp_cfg_dir.path_join("settings.json")
	call_deferred("_run_captures")


func _wait_and_save(main: EvoMainController, filename: String) -> void:
	if main.hud.settings_modals.is_ollama_modal_visible():
		main.hud.settings_modals._ollama_modal.visible = false
	main.world_renderer.refresh()
	main.world_renderer.interactions._process(0.85)
	for _i in range(8):
		await process_frame
	RenderingServer.force_draw(false)
	await process_frame
	var img: Image = root.get_texture().get_image()
	if img == null or img.is_empty():
		printerr("[CAPTURE FAIL] %s (empty viewport image)" % filename)
		return
	var full_path: String = _output_dir.path_join(filename)
	var err: Error = img.save_png(full_path)
	if err == OK:
		print("[CAPTURE OK] %s (%dx%d)" % [full_path, img.get_width(), img.get_height()])
	else:
		printerr("[CAPTURE FAIL] %s (err=%d)" % [full_path, err])


var _ollama_live: bool = false


func _wait_status_probe() -> Dictionary:
	EvoDecisionModel.check_ollama_status(true)
	var deadline := Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < deadline:
		var st := EvoDecisionModel.check_ollama_status(false)
		if bool(st.get("probed", false)):
			return st
		await process_frame
	return EvoDecisionModel.check_ollama_status(false)


func _wait_live_eval(main: EvoMainController) -> void:
	if not _ollama_live:
		return
	var deadline := Time.get_ticks_msec() + 30000
	while EvoDecisionModel.has_pending_jobs() and Time.get_ticks_msec() < deadline:
		await process_frame
	EvoDecisionModel.apply_completed_live_results(main.world_state, main.lang, -1)
	main.hud.refresh(main.world_state)


func _step_sync(main: EvoMainController, count: int) -> void:
	for _g in range(count):
		if _ollama_live:
			await _wait_live_eval(main)
		else:
			EvoOllamaClient.clear_cache()
		main.step_generation()
	await _wait_live_eval(main)


func _select_largest_deme(main: EvoMainController) -> void:
	var best_did: String = ""
	var best_pop: int = -1
	for d_id in main.world_state.demes.keys():
		var d: EvoTypes.Deme = main.world_state.demes[d_id]
		if d.population > best_pop:
			best_pop = d.population
			best_did = str(d_id)
	if best_did != "":
		main.hud.select_deme(best_did)
		main.world_renderer.selected_deme_id = best_did
		main.world_renderer.selected_hex_id = (main.world_state.demes[best_did] as EvoTypes.Deme).hex_id


func _run_captures() -> void:
	DirAccess.make_dir_recursive_absolute(_output_dir)
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_size(TARGET_SIZE)
	root.size = TARGET_SIZE

	var packed: PackedScene = load("res://scenes/main.tscn")
	var main: EvoMainController = packed.instantiate() as EvoMainController
	main.quit_on_close_enabled = false
	root.add_child(main)
	for _i in range(6):
		await process_frame

	main.hud.settings_modals._startup_models_checked = true
	main.hud._set_startup_blocked(false)
	if main.hud.settings_modals.is_ollama_modal_visible():
		main.hud.settings_modals._ollama_modal.visible = false
	main.hud.set_language("en")
	main._on_language_changed("en")

	var ollama_status := await _wait_status_probe()
	_ollama_live = (
		OS.get_environment("EVO_CAPTURE_OFFLINE") != "1"
		and bool(ollama_status.get("both_ready", false))
	)
	print("[CAPTURE MODE] ollama_live=%s mode=%s model=%s" % [
		str(_ollama_live), EvoUserSettings.cognitive_mode, EvoUserSettings.get_active_model("A")
	])

	# 1. screenshot_rift_savanna.png (5 live generations, village selected, default 3D diorama view)
	main.load_preset("preset-rift-savanna")
	await _step_sync(main, 5)
	main.hud.banners_toasts._milestone_banner.visible = false
	main.hud.refresh(main.world_state)
	if main.world_state.demes.has("deme-rift-east"):
		main.hud.select_deme("deme-rift-east")
		main.world_renderer.selected_deme_id = "deme-rift-east"
		main.world_renderer.selected_hex_id = (main.world_state.demes["deme-rift-east"] as EvoTypes.Deme).hex_id
	else:
		_select_largest_deme(main)
	main.camera.apply_preset("mid", true)
	main.camera.fit_world(main.world_state, 348.0, true)
	await _wait_and_save(main, "screenshot_rift_savanna.png")

	# 2. screenshot_late_simulation.png (continue Rift Savanna to Gen 14, low scenic 3D angle)
	await _step_sync(main, 9)
	main.hud.banners_toasts._milestone_banner.visible = false
	main.hud.refresh(main.world_state)
	_select_largest_deme(main)
	main.camera.apply_preset("low", true)
	main.camera.set_yaw(-0.24, true)
	main.camera.fit_world(main.world_state, 348.0, true)
	await _wait_and_save(main, "screenshot_late_simulation.png")

	# 3. screenshot_settlement_tiers_hinterlands.png (close-up 3D fortified settlements & rural hinterlands)
	var focus_did := main.world_renderer.selected_deme_id
	if focus_did != "" and main.world_state.demes.has(focus_did):
		var anchor := main.world_renderer.settlements.get_settlement_anchor_3d(focus_did)
		main.camera.apply_preset("low", true)
		main.camera.set_yaw(0.35, true)
		main.camera.focus_world_pos(anchor, 9.0, true)
	main.hud.inspector_panel.set_collapsed(true)
	await _wait_and_save(main, "screenshot_settlement_tiers_hinterlands.png")
	main.hud.inspector_panel.set_collapsed(false)

	# 4. screenshot_inspector_mind.png (4-tab Inspector on Mind tab: ethos, AI reasoning & policy bars)
	main.camera.apply_preset("mid", true)
	main.camera.set_yaw(0.45, true)
	main.camera.fit_world(main.world_state, 348.0, true)
	main.hud.inspector_panel.set_tab("mind")
	await _wait_and_save(main, "screenshot_inspector_mind.png")
	main.hud.inspector_panel.set_tab("overview")

	# 5. screenshot_settings_popover.png (Settings & AI Engine popover)
	main.hud.settings_modals.apply_ollama_snapshot(main.world_state, EvoDecisionModel.check_ollama_status(false))
	main.hud.settings_modals.set_settings_open(true)
	await _wait_and_save(main, "screenshot_settings_popover.png")
	main.hud.settings_modals.set_settings_open(false)

	# 6. screenshot_terraform_tray.png (10-slot Terraform Tray open on Tides & Coasts sub-bar)
	main.hud.hotbar_dock.select_hotbar_slot(9)
	main.hud.hotbar_dock.set_tray_open(true)
	await _wait_and_save(main, "screenshot_terraform_tray.png")
	main.hud.hotbar_dock.set_tray_open(false)
	main.hud.hotbar_dock.select_hotbar_slot(0)

	# 7. screenshot_lens_territory.png (territory lens + legend)
	main.camera.set_yaw(0.0, true)
	main.camera.apply_preset("tactical", true)
	main.camera.fit_world(main.world_state, 348.0, true)
	main.hud.hotbar_dock.set_lens("territory", true)
	main.hud.hotbar_dock.set_legend_open(true)
	await _wait_and_save(main, "screenshot_lens_territory.png")

	# 8. screenshot_lens_food.png (food lens + legend)
	main.hud.hotbar_dock.set_lens("food", true)
	await _wait_and_save(main, "screenshot_lens_food.png")

	# 9. screenshot_stats_chart.png (biome lens + SparkChart history drawer open)
	main.hud.hotbar_dock.set_legend_open(false)
	main.hud.hotbar_dock.set_lens("biome", true)
	main.hud.stats_strip.set_chart_open(true)
	await _wait_and_save(main, "screenshot_stats_chart.png")
	main.hud.stats_strip.set_chart_open(false)

	# 10. screenshot_four_realms_3d.png (4-Realms multipolar diorama with live 3D interactions)
	main.load_preset("preset-four-realms")
	await _step_sync(main, 7)
	main.hud.banners_toasts._milestone_banner.visible = false
	main.hud.refresh(main.world_state)
	_select_largest_deme(main)
	main.hud.set_interaction_filter("all")
	main.camera.apply_preset("mid", true)
	main.camera.set_yaw(0.32, true)
	main.camera.fit_world(main.world_state, 348.0, true)
	await _wait_and_save(main, "screenshot_four_realms_3d.png")

	# 11. screenshot_lens_diplomacy.png (diplomacy lens + legend on live 4-Realms)
	main.camera.set_yaw(0.18, true)
	main.camera.apply_preset("tactical", true)
	main.camera.fit_world(main.world_state, 348.0, true)
	main.hud.hotbar_dock.set_lens("diplomacy", true)
	main.hud.hotbar_dock.set_legend_open(true)
	await _wait_and_save(main, "screenshot_lens_diplomacy.png")
	main.hud.hotbar_dock.set_legend_open(false)
	main.hud.hotbar_dock.set_lens("biome", true)

	# 12. screenshot_diplomacy_modal.png (Obsidian Atlas 3-tab Diplomacy Ledger — Relations Matrix)
	main.hud.open_diplomacy_modal()
	main.hud.diplomacy_modal.set_active_tab(0)
	await _wait_and_save(main, "screenshot_diplomacy_modal.png")

	# 13. screenshot_diplomacy_standings.png (Diplomacy Ledger — 4-Realms Faction Standings & Ethos)
	main.hud.diplomacy_modal.set_active_tab(2)
	await _wait_and_save(main, "screenshot_diplomacy_standings.png")
	main.hud.diplomacy_modal.close_modal()

	# 14. screenshot_notebook_modal.png (rich live Chronicle + Baldwin & Innovation milestones)
	if not main.world_state.demes.is_empty():
		var first_d: EvoTypes.Deme = main.world_state.demes.values()[0]
		first_d.baldwin_counters["fortify"] = 8
		first_d.innovation_counter = 1.1
		EvoMilestonePhase.run_milestone_phase(main.world_state, main.lang)
		main.hud.refresh(main.world_state)
	main.hud.open_notebook_modal()
	await _wait_and_save(main, "screenshot_notebook_modal.png")
	main.hud.notebook_modal.close_modal()

	# 15. screenshot_darwin_archipelago.png (4 live generations, tactical overview of islands & ocean)
	main.load_preset("preset-darwin-archipelago")
	await _step_sync(main, 4)
	main.hud.banners_toasts._milestone_banner.visible = false
	main.hud.refresh(main.world_state)
	main.camera.set_yaw(0.0, true)
	main.camera.apply_preset("tactical", true)
	main.camera.fit_world(main.world_state, 348.0, true)
	await _wait_and_save(main, "screenshot_darwin_archipelago.png")

	# 16. screenshot_tree_modal.png (hierarchical speciation branch)
	if main.world_state.demes.has("deme-darwin-founder"):
		var f_deme: EvoTypes.Deme = main.world_state.demes["deme-darwin-founder"]
		if main.world_state.cells.has(f_deme.hex_id):
			(main.world_state.cells[f_deme.hex_id] as EvoTypes.HexCell).deme_ids.erase(f_deme.id)
		f_deme.hex_id = "0,-2"
		f_deme.urban_hex_ids = ["0,-2"]
		(main.world_state.cells["0,-2"] as EvoTypes.HexCell).deme_ids.append(f_deme.id)
		f_deme.isolation_turns = 10
		EvoMilestonePhase.run_milestone_phase(main.world_state, main.lang)
	main.hud.open_tree_modal()
	await _wait_and_save(main, "screenshot_tree_modal.png")
	main.hud.tree_modal.close_modal()

	# 17. screenshot_lab_modal.png (Forge — Strategies tab with BipolarVectorChart)
	main.hud.open_lab_modal()
	main.hud.lab_modal._switch_tab("strategy")
	main.hud.lab_modal._on_catalog_strategy_clicked("strat-cooperation")
	await _wait_and_save(main, "screenshot_lab_modal.png")

	# 18. screenshot_lab_thermo.png (Forge — Biological Traits tab with ThermoThresholdOverlay)
	main.hud.lab_modal._switch_tab("biological")
	main.hud.lab_modal._on_catalog_trait_clicked("bio-encephalization")
	await _wait_and_save(main, "screenshot_lab_thermo.png")
	main.hud.lab_modal.close_modal()

	# 19. screenshot_finite_island.png (4 live generations, health lens + dynamic legend open)
	main.load_preset("preset-finite-island")
	await _step_sync(main, 4)
	main.hud.banners_toasts._milestone_banner.visible = false
	main.hud.refresh(main.world_state)
	main.hud.hotbar_dock.set_lens("health", true)
	main.hud.hotbar_dock.set_legend_open(true)
	main.camera.set_yaw(0.0, true)
	main.camera.apply_preset("mid", true)
	main.camera.fit_world(main.world_state, 348.0, true)
	await _wait_and_save(main, "screenshot_finite_island.png")
	main.hud.hotbar_dock.set_legend_open(false)
	main.hud.hotbar_dock.set_lens("biome", true)

	main.free()
	EvoDecisionModel.wait_for_workers()
	var cat_path := _tmp_cfg_dir.path_join("user_catalog.json")
	if FileAccess.file_exists(cat_path):
		DirAccess.remove_absolute(cat_path)
	var cfg_path := _tmp_cfg_dir.path_join("settings.json")
	if FileAccess.file_exists(cfg_path):
		DirAccess.remove_absolute(cfg_path)
	if DirAccess.dir_exists_absolute(_tmp_cfg_dir):
		DirAccess.remove_absolute(_tmp_cfg_dir)
	EvoUserSettings.config_path_override = ""
	quit(0)
