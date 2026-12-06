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


func _step_sync(main: EvoMainController, count: int) -> void:
	for _g in range(count):
		EvoOllamaClient.clear_cache()
		main.step_generation()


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

	# 1. screenshot_rift_savanna.png (6 generations, village selected, default 3D diorama view)
	main.load_preset("preset-rift-savanna")
	_step_sync(main, 6)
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

	# 2. screenshot_four_realms_3d.png (4-Realms multipolar diorama with active 3D interactions & slight orbit)
	main.load_preset("preset-four-realms")
	_step_sync(main, 10)
	main.hud.banners_toasts._milestone_banner.visible = false
	main.hud.refresh(main.world_state)
	_select_largest_deme(main)
	main.hud.set_interaction_filter("all")
	main.camera.apply_preset("mid", true)
	main.camera.set_yaw(0.32, true)
	main.camera.fit_world(main.world_state, 348.0, true)
	await _wait_and_save(main, "screenshot_four_realms_3d.png")

	# 3. screenshot_diplomacy_modal.png (Obsidian Atlas 3-tab Diplomacy Ledger on 4-Realms)
	main.hud.open_diplomacy_modal()
	await _wait_and_save(main, "screenshot_diplomacy_modal.png")
	main.hud.diplomacy_modal.close_modal()

	# 4. screenshot_darwin_archipelago.png (5 generations, tactical overview of islands & depth-aware ocean)
	main.load_preset("preset-darwin-archipelago")
	_step_sync(main, 5)
	main.hud.refresh(main.world_state)
	main.camera.set_yaw(0.0, true)
	main.camera.apply_preset("tactical", true)
	main.camera.fit_world(main.world_state, 348.0, true)
	await _wait_and_save(main, "screenshot_darwin_archipelago.png")

	# 5. screenshot_finite_island.png (4 generations, health lens + dynamic legend open)
	main.load_preset("preset-finite-island")
	_step_sync(main, 4)
	main.hud.refresh(main.world_state)
	main.hud.hotbar_dock.set_lens("health", true)
	main.hud.hotbar_dock.set_legend_open(true)
	main.camera.apply_preset("mid", true)
	main.camera.fit_world(main.world_state, 348.0, true)
	await _wait_and_save(main, "screenshot_finite_island.png")

	main.hud.hotbar_dock.set_legend_open(false)
	main.hud.hotbar_dock.set_lens("biome", true)

	# Trigger Baldwin & innovation milestones for rich Chronicle & Tree captures
	_step_sync(main, 4)
	if not main.world_state.demes.is_empty():
		var first_d: EvoTypes.Deme = main.world_state.demes.values()[0]
		first_d.baldwin_counters["fortify"] = 8
		first_d.innovation_counter = 1.1
		EvoMilestonePhase.run_milestone_phase(main.world_state, main.lang)
		main.hud.refresh(main.world_state)

	# 6. screenshot_notebook_modal.png
	main.hud.open_notebook_modal()
	await _wait_and_save(main, "screenshot_notebook_modal.png")
	main.hud.notebook_modal.close_modal()

	# 7. screenshot_tree_modal.png (hierarchical speciation branch)
	main.load_preset("preset-darwin-archipelago")
	_step_sync(main, 4)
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

	# 8. screenshot_lab_modal.png (Forge with BipolarVectorChart & ThermoThresholdOverlay)
	main.hud.open_lab_modal()
	await _wait_and_save(main, "screenshot_lab_modal.png")
	main.hud.lab_modal.close_modal()

	# 9. screenshot_late_simulation.png (24 generations Rift Savanna, low scenic 3D angle)
	main.load_preset("preset-rift-savanna")
	_step_sync(main, 24)
	main.hud.banners_toasts._milestone_banner.visible = false
	main.hud.refresh(main.world_state)
	_select_largest_deme(main)
	main.camera.apply_preset("low", true)
	main.camera.set_yaw(-0.24, true)
	main.camera.fit_world(main.world_state, 348.0, true)
	await _wait_and_save(main, "screenshot_late_simulation.png")

	# 10. screenshot_lens_diplomacy.png (diplomacy lens + legend)
	main.camera.set_yaw(0.0, true)
	main.camera.apply_preset("tactical", true)
	main.camera.fit_world(main.world_state, 348.0, true)
	main.hud.hotbar_dock.set_lens("diplomacy", true)
	main.hud.hotbar_dock.set_legend_open(true)
	await _wait_and_save(main, "screenshot_lens_diplomacy.png")

	# 11. screenshot_lens_territory.png (territory lens)
	main.hud.hotbar_dock.set_lens("territory", true)
	await _wait_and_save(main, "screenshot_lens_territory.png")

	# 12. screenshot_lens_food.png (food lens)
	main.hud.hotbar_dock.set_lens("food", true)
	await _wait_and_save(main, "screenshot_lens_food.png")

	# 13. screenshot_stats_chart.png (biome lens + SparkChart history drawer open)
	main.hud.hotbar_dock.set_legend_open(false)
	main.hud.hotbar_dock.set_lens("biome", true)
	main.hud.stats_strip.set_chart_open(true)
	await _wait_and_save(main, "screenshot_stats_chart.png")
	main.hud.stats_strip.set_chart_open(false)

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
