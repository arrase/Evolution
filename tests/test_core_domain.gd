class_name EvoTestCoreDomain
extends RefCounted


static func run(r) -> void:
	_test_thermodynamics(r)
	_test_catalog_and_presets(r)
	_test_strategy_duel_and_forge(r)
	_test_serialization(r)


static func _test_thermodynamics(r) -> void:
	print("-- Testing Thermodynamics --")
	var balanced_vec := EvoTypes.BiophysicalVector.new(0.10, 0.25, 0.05, 0.20, 0.10, 0.15)
	var m1 := EvoThermodynamics.evaluate_thermodynamics(balanced_vec)
	r._assert(is_equal_approx(float(m1["positive_advantages"]), 0.55), "Balanced positive advantages == 0.55")
	r._assert(is_equal_approx(float(m1["required_cost"]), 0.0), "No required cost below 0.60 budget")
	r._assert(bool(m1["is_balanced"]), "Vector within 0.60 budget is balanced")

	var unbalanced_vec := EvoTypes.BiophysicalVector.new(0.0, 0.80, 0.10, 0.50, 0.50, 0.20)
	var m2 := EvoThermodynamics.evaluate_thermodynamics(unbalanced_vec)
	# A+ = 1.80 -> C_req = 0.5 * (1.80 - 0.60) = 0.60
	r._assert(is_equal_approx(float(m2["positive_advantages"]), 1.80), "Positive advantages == 1.80")
	r._assert(is_equal_approx(float(m2["required_cost"]), 0.60), "Required cost == 0.60")
	r._assert(not bool(m2["is_balanced"]), "Uncompensated vector is not balanced")

	var fixed_vec := EvoThermodynamics.validate_and_balance_thermodynamics(unbalanced_vec, false)
	var m2_after := EvoThermodynamics.evaluate_thermodynamics(fixed_vec)
	r._assert(bool(m2_after["is_balanced"]), "Validated vector is balanced")
	r._assert(is_equal_approx(fixed_vec.metabolic_cost, 0.60), "Adjusted metabolic cost == 0.60")

	var sandbox_vec := EvoThermodynamics.validate_and_balance_thermodynamics(unbalanced_vec, true)
	r._assert(is_equal_approx(sandbox_vec.metabolic_cost, 0.0), "Free sandbox preserves uncompensated cost")


static func _test_catalog_and_presets(r) -> void:
	print("-- Testing Catalog & Scientific Presets --")
	var rift := EvoCatalog.create_preset_world("preset-rift-savanna", "es")
	r._assert(rift.map_radius == 5 and rift.cells.size() == 91, "Rift Savanna radius 5 has 91 cells")
	r._assert(
		rift.demes.size() == 2
		and rift.demes.has("deme-rift-west")
		and rift.demes.has("deme-rift-east"),
		"Rift Savanna starts with 2 autonomous founding clans (1 Slot A, 1 Slot B)"
	)
	r._assert(rift.traits_catalog.size() == 11, "Base catalog has 11 traits (6 bio + 5 cul)")
	r._assert(
		rift.decisions_catalog.size() == 19
		and rift.decisions_catalog.has("none")
		and rift.decisions_catalog.has("break_pact")
		and rift.decisions_catalog.has("revolt"),
		"Base catalog has 19 decisions including 'none', 'break_pact', and 'revolt'"
	)
	var all_traits_balanced := true
	for tid in rift.traits_catalog.keys():
		var tr: EvoTypes.TraitDef = rift.traits_catalog[tid]
		if not bool(EvoThermodynamics.evaluate_thermodynamics(tr.vector)["is_balanced"]):
			all_traits_balanced = false
	r._assert(all_traits_balanced, "All 11 base catalog traits satisfy thermodynamic conservation law")
	var cul_war: EvoTypes.TraitDef = rift.traits_catalog["cul-warrior-expansion"]
	var cul_cons: EvoTypes.TraitDef = rift.traits_catalog["cul-communal-conservation"]
	r._assert(
		cul_war.mutually_exclusive_with.has("cul-communal-conservation")
		and cul_cons.mutually_exclusive_with.has("cul-warrior-expansion"),
		"Opposing cultural traits cul-warrior-expansion and cul-communal-conservation are mutually exclusive"
	)

	var darwin := EvoCatalog.create_preset_world("preset-darwin-archipelago", "en")
	r._assert(darwin.map_radius == 5 and darwin.cells.size() == 91, "Darwin Archipelago radius 5 has 91 cells")
	r._assert(
		darwin.demes.size() == 2
		and darwin.demes.has("deme-darwin-founder")
		and darwin.demes.has("deme-darwin-rival"),
		"Darwin Archipelago starts with 2 autonomous founding clans (1 Slot A, 1 Slot B)"
	)
	r._assert(darwin.glacial_sea_level_cycle, "Darwin Archipelago has glacial sea level cycle enabled")

	var island := EvoCatalog.create_preset_world("preset-finite-island", "es")
	r._assert(island.map_radius == 5 and island.cells.size() == 91, "Finite Island radius 5 has 91 cells")
	r._assert(
		island.demes.size() == 2
		and island.demes.has("deme-island-1")
		and island.demes.has("deme-island-2"),
		"Finite Island starts with 2 autonomous founding clans (1 Slot A, 1 Slot B)"
	)

	var four_realms := EvoCatalog.create_preset_world("preset-four-realms", "en")
	r._assert(EvoCatalog.PRESET_IDS.has("preset-four-realms"), "PRESET_IDS includes preset-four-realms")
	r._assert(four_realms.map_radius == 5 and four_realms.cells.size() == 91, "Crossroads Basin (preset-four-realms) radius 5 has 91 cells")
	r._assert(four_realms.demes.size() == 4 and four_realms.lineage_tree.size() == 4, "preset-four-realms spawns 4 founding societies and 4 distinct lineages")
	var fr_slots: Dictionary = {}
	var fr_strats: Dictionary = {}
	var fr_ethos_ok := true
	for did in four_realms.demes.keys():
		var d: EvoTypes.Deme = four_realms.demes[did]
		fr_slots[d.faction_slot] = true
		fr_strats[d.strategy_id] = true
		var expected_ethos := EvoCatalog.get_strategy_initial_ethos(d.strategy_id)
		if not is_equal_approx(float(d.ethos["martial"]), float(expected_ethos["martial"])) or not is_equal_approx(float(d.ethos["communal"]), float(expected_ethos["communal"])):
			fr_ethos_ok = false
	r._assert(fr_slots.size() == 4 and fr_strats.size() == 4 and fr_ethos_ok, "preset-four-realms assigns 4 distinct slots (A/B/C/D), 4 distinct strategies, and initialized ethos")

	for preset_spec in [
		[rift, ["deme-rift-west"], ["deme-rift-east"]],
		[darwin, ["deme-darwin-founder"], ["deme-darwin-rival"]],
		[island, ["deme-island-1"], ["deme-island-2"]]
	]:
		var pw: EvoTypes.WorldState = preset_spec[0]
		var slot_a_ids: Array = preset_spec[1]
		var slot_b_ids: Array = preset_spec[2]
		r._assert(pw.next_deme_seq == 1, "Preset %s initializes next_deme_seq == 1" % pw.preset_id)
		r._assert(pw.lineage_tree.size() == 2, "Preset %s initializes 2 distinct founding lineages" % pw.preset_id)
		var lin_set: Dictionary = {}
		for did in slot_a_ids:
			var da: EvoTypes.Deme = pw.demes[did]
			lin_set[da.lineage_id] = true
			r._assert(da.faction_slot == "A", "Preset %s deme %s assigned to faction_slot A" % [pw.preset_id, did])
			r._assert(da.urban_hex_ids == [da.hex_id] and not da.is_multi_hex(), "Preset %s deme %s starts single-hex" % [pw.preset_id, did])
			r._assert(da.defense_posture == "open_harvest" and da.domestic_action == "forage" and str(da.chosen_action["key"]) == "none", "Preset %s deme %s defaults to open_harvest, forage, and none" % [pw.preset_id, did])
		for did in slot_b_ids:
			var db: EvoTypes.Deme = pw.demes[did]
			lin_set[db.lineage_id] = true
			r._assert(db.faction_slot == "B", "Preset %s deme %s assigned to faction_slot B" % [pw.preset_id, did])
			r._assert(db.urban_hex_ids == [db.hex_id] and not db.is_multi_hex(), "Preset %s deme %s starts single-hex" % [pw.preset_id, did])
			r._assert(db.defense_posture == "open_harvest" and db.domestic_action == "forage" and str(db.chosen_action["key"]) == "none", "Preset %s deme %s defaults to open_harvest, forage, and none" % [pw.preset_id, did])
		r._assert(lin_set.size() == 2, "Preset %s assigns 2 distinct lineage_ids across founders" % pw.preset_id)

	var perim_single := EvoTypes.urban_perimeter_hex_ids(island.demes["deme-island-1"], island)
	var test_city := EvoTypes.Deme.new()
	test_city.id = "deme-perim-check"
	test_city.hex_id = "0,0"
	test_city.urban_hex_ids = ["0,0"]
	r._assert(EvoTypes.urban_perimeter_hex_ids(test_city, island).size() == 6, "urban_perimeter_hex_ids returns 6 exterior neighbors for interior 1-hex city")
	test_city.urban_hex_ids = ["0,0", "1,0"]
	var perim_two := EvoTypes.urban_perimeter_hex_ids(test_city, island)
	r._assert(perim_two.size() == 8 and not perim_two.has("0,0") and not perim_two.has("1,0"), "urban_perimeter_hex_ids returns 8 exterior neighbors for 2-hex city and excludes own districts")
	r._assert(test_city.is_multi_hex() and perim_single.size() > 0, "Deme.is_multi_hex() reflects urban_hex_ids.size() > 1")
	test_city.population = 320
	test_city.defense_tier = 2
	r._assert(test_city.get_village_tier() == 4, "Multi-hex Tier II+ city with >= 280 pop reaches Tier IV Metropolis")

	var west: EvoTypes.Deme = rift.demes["deme-rift-west"]
	r._assert(EvoCatalog.deme_has_cultural_capacity(west, rift.traits_catalog), "West deme has cultural capacity via bio-social-instinct")
	var injected := EvoCatalog.inject_trait_into_deme(rift, "deme-rift-west", "bio-r-strategy")
	r._assert(injected, "Injecting bio-r-strategy succeeds")
	r._assert(west.biological_trait_ids.has("bio-r-strategy"), "West deme now has bio-r-strategy")
	r._assert(not west.biological_trait_ids.has("bio-k-strategy"), "Mutually exclusive bio-k-strategy was removed")


static func _test_strategy_duel_and_forge(r) -> void:
	print("-- Testing 1v1 Strategy Duel, Inheritance, Persistence & Forge UI --")
	# 1. Base strategies catalog & vector computation
	var base_strats := EvoCatalog.create_base_strategies_catalog("es")
	var base_traits := EvoCatalog.create_base_traits_catalog("es")
	var expected_strat_ids: Array[String] = [
		"strat-cooperation",
		"strat-expansion",
		"strat-trade",
		"strat-war",
		"strat-innovation"
	]
	r._assert(base_strats.size() == 5, "Base strategies catalog has 5 default strategies")
	for sid in expected_strat_ids:
		r._assert(base_strats.has(sid), "Base strategies catalog includes %s" % sid)
		var s: EvoTypes.StrategyDef = base_strats[sid]
		var vec := EvoCatalog.compute_strategy_vector(s, base_traits)
		r._assert(
			vec != null and vec.extraction_efficiency > 0.0 and vec.extraction_efficiency < 0.85 and vec.social_cohesion < 0.85 and s.doctrine != "",
			"Strategy %s computes desaturated biophysical vector (extract=%.2f, coh=%.2f) and doctrine" % [sid, vec.extraction_efficiency, vec.social_cohesion]
		)

	# 2. 1v1 strategy matchup initialization in create_preset_world
	var duel_world := EvoCatalog.create_preset_world("preset-rift-savanna", "en", "strat-trade", "strat-innovation")
	r._assert(duel_world.strategy_a_id == "strat-trade" and duel_world.strategy_b_id == "strat-innovation", "Preset world records strategy_a_id and strategy_b_id")
	var west: EvoTypes.Deme = duel_world.demes["deme-rift-west"]
	var east: EvoTypes.Deme = duel_world.demes["deme-rift-east"]
	var strat_trade: EvoTypes.StrategyDef = duel_world.strategies_catalog["strat-trade"]
	var strat_innov: EvoTypes.StrategyDef = duel_world.strategies_catalog["strat-innovation"]
	r._assert(west.strategy_id == "strat-trade" and west.color == strat_trade.color, "Slot A deme receives strat-trade id and color")
	r._assert(west.biological_trait_ids == strat_trade.biological_trait_ids and west.cultural_trait_ids == strat_trade.cultural_trait_ids, "Slot A deme receives strat-trade biological and cultural traits")
	r._assert(east.strategy_id == "strat-innovation" and east.color == strat_innov.color, "Slot B deme receives strat-innovation id and color")
	r._assert(east.biological_trait_ids == strat_innov.biological_trait_ids and east.cultural_trait_ids == strat_innov.cultural_trait_ids, "Slot B deme receives strat-innovation biological and cultural traits")
	var lin_w: EvoTypes.LineageNode = duel_world.lineage_tree[west.lineage_id]
	var lin_e: EvoTypes.LineageNode = duel_world.lineage_tree[east.lineage_id]
	r._assert(lin_w.strategy_id == "strat-trade" and lin_w.color == strat_trade.color and lin_w.biological_trait_ids == strat_trade.biological_trait_ids, "Slot A lineage node synchronized with strat-trade")
	r._assert(lin_e.strategy_id == "strat-innovation" and lin_e.color == strat_innov.color and lin_e.biological_trait_ids == strat_innov.biological_trait_ids, "Slot B lineage node synchronized with strat-innovation")

	# 3. Strategy inheritance across colonist budding migration and allopatric speciation
	west.population = 175
	west.energy_reserves = 220.0
	var settle_hex := EvoActionMenu.settle_targets(west, duel_world)[0].id
	west.domestic_action = "forage"
	west.chosen_action = EvoActionMenu.option("settle", settle_hex)
	east.domestic_action = "forage"
	east.chosen_action = EvoActionMenu.option("none")
	EvoBiophysPhase.run_biophysical_phase(duel_world, "en")
	var budded_daughter: EvoTypes.Deme = null
	for did in duel_world.demes.keys():
		if did != "deme-rift-west" and did != "deme-rift-east":
			budded_daughter = duel_world.demes[did]
			break
	r._assert(budded_daughter != null and budded_daughter.strategy_id == "strat-trade" and budded_daughter.faction_slot == "A", "Colonist budding migration preserves parent strategy_id and faction_slot")
	r._assert(duel_world.next_deme_seq == 2 and budded_daughter != null and budded_daughter.urban_hex_ids == [budded_daughter.hex_id], "Colonist budding increments next_deme_seq and initializes daughter urban_hex_ids")

	var spec_world := EvoCatalog.create_preset_world("preset-darwin-archipelago", "en", "strat-expansion", "strat-war")
	spec_world.generation = 12
	var darwin_founder: EvoTypes.Deme = spec_world.demes["deme-darwin-founder"]
	(spec_world.cells[darwin_founder.hex_id] as EvoTypes.HexCell).deme_ids.erase(darwin_founder.id)
	darwin_founder.hex_id = "0,-4"
	darwin_founder.urban_hex_ids = ["0,-4"]
	(spec_world.cells["0,-4"] as EvoTypes.HexCell).deme_ids.append(darwin_founder.id)
	darwin_founder.isolation_turns = 10
	var spec_entries := EvoMilestonePhase.run_milestone_phase(spec_world, "en")
	r._assert(not spec_entries.is_empty() and darwin_founder.strategy_id == "strat-expansion", "Allopatric speciation preserves deme strategy_id")
	r._assert((spec_world.lineage_tree[darwin_founder.lineage_id] as EvoTypes.LineageNode).strategy_id == "strat-expansion", "Allopatric speciation child lineage preserves strategy_id")
	r._assert(spec_world.lineage_tree.size() == 3, "Darwin allopatric speciation expands lineage_tree from 2 initial lineages to 3 nodes")

	# 4. JSON persistence of custom user strategies and traits via EvoUserSettings
	var tmp_dir := "/tmp/evolution_test_catalog_%d" % Time.get_ticks_usec()
	var tmp_settings_path := tmp_dir.path_join("settings.json")
	EvoUserSettings.config_path_override = tmp_settings_path

	var custom_tr := EvoTypes.TraitDef.new()
	custom_tr.id = "bio-custom-carapace"
	custom_tr.name = "Chitinous Carapace"
	custom_tr.category = "biological"
	custom_tr.origin = "user"
	custom_tr.description = "Custom defensive adaptation."
	custom_tr.vector = EvoTypes.BiophysicalVector.new(0.15, 0.25, 0.05, 0.10, 0.20, 0.20)
	duel_world.traits_catalog[custom_tr.id] = custom_tr

	var custom_st := EvoTypes.StrategyDef.new()
	custom_st.id = "strat-custom-fortress"
	custom_st.name = "Fortress Doctrine"
	custom_st.description = "Custom defensive strategy."
	custom_st.doctrine = "Fortify every border and never yield."
	custom_st.icon = "🛡️"
	custom_st.color = "#14B8A6"
	custom_st.origin = "user"
	custom_st.biological_trait_ids = ["bio-k-strategy", "bio-social-instinct", "bio-custom-carapace"]
	custom_st.cultural_trait_ids = ["cul-communal-conservation"]
	duel_world.strategies_catalog[custom_st.id] = custom_st

	EvoUserSettings.save_user_catalog(duel_world)
	var catalog_json_path := EvoUserSettings.get_user_catalog_path()
	r._assert(FileAccess.file_exists(catalog_json_path), "EvoUserSettings.save_user_catalog writes user_catalog.json")

	var fresh_state := EvoTypes.WorldState.new()
	fresh_state.traits_catalog = EvoCatalog.create_base_traits_catalog("en")
	fresh_state.decisions_catalog = EvoCatalog.create_base_decisions_catalog("en")
	fresh_state.strategies_catalog = EvoCatalog.create_base_strategies_catalog("en")
	EvoUserSettings.load_user_catalog_into(fresh_state)
	r._assert(fresh_state.traits_catalog.has("bio-custom-carapace"), "load_user_catalog_into restores custom user trait")
	r._assert(fresh_state.strategies_catalog.has("strat-custom-fortress"), "load_user_catalog_into restores custom user strategy")
	var restored_st: EvoTypes.StrategyDef = fresh_state.strategies_catalog["strat-custom-fortress"]
	r._assert(restored_st.name == "Fortress Doctrine" and restored_st.doctrine == "Fortify every border and never yield.", "Restored custom user strategy preserves name, doctrine and metadata")

	# 5. UI integration in EvoMainController, EvoMainHud & EvoLabModal
	var packed: PackedScene = load("res://scenes/main.tscn")
	var main: EvoMainController = packed.instantiate() as EvoMainController
	main.quit_on_close_enabled = false
	r.root.add_child(main)
	if main.camera == null:
		main.get_node("WorldRenderer")._ready()
		main.get_node("CameraController")._ready()
		main.get_node("HudLayer/WorldLabelsOverlay")._ready()
		main.get_node("HudLayer/MainHud")._ready()
		main._ready()
	main.hud._set_startup_blocked(false)

	var opt_a := main.hud.strategy_a_option
	var opt_b := main.hud.strategy_b_option
	r._assert(opt_a != null and opt_b != null and opt_a.item_count >= 5 and opt_b.item_count >= 5, "HUD strategy_a_option and strategy_b_option populated with strategies")
	r._assert(str(opt_a.get_item_metadata(opt_a.selected)) == main.world_state.strategy_a_id, "strategy_a_option selection reflects world_state.strategy_a_id")
	r._assert(str(opt_b.get_item_metadata(opt_b.selected)) == main.world_state.strategy_b_id, "strategy_b_option selection reflects world_state.strategy_b_id")

	main.hud.open_lab_modal()
	var lab := main.hud.lab_modal
	lab._switch_tab("strategy")
	lab._start_new_item()
	var cb_k: CheckBox = lab.strategy_trait_checks["bio-k-strategy"]
	var cb_r: CheckBox = lab.strategy_trait_checks["bio-r-strategy"]
	cb_k.button_pressed = true
	cb_r.button_pressed = true
	r._assert(cb_r.button_pressed and not cb_k.button_pressed, "Lab strategy trait checkboxes enforce mutual exclusion between bio-r-strategy and bio-k-strategy")

	lab.id_edit.text = "strat-custom-duelist"
	lab.name_edit.text = "Duelist Doctrine"
	lab.doctrine_edit.text = "Strike swiftly and claim high ground."
	lab._save_current_item()
	lab.close_modal()
	r._assert(main.world_state.strategies_catalog.has("strat-custom-duelist"), "Saving custom strategy in Lab Modal adds it to strategies_catalog")
	r._assert((main.world_state.strategies_catalog["strat-custom-duelist"] as EvoTypes.StrategyDef).doctrine == "Strike swiftly and claim high ground.", "Saving custom strategy in Lab Modal persists doctrine text")

	main.set_matchup_strategies("strat-custom-duelist", "strat-trade")
	r._assert(main.world_state.generation == 0 and main.world_state.strategy_a_id == "strat-custom-duelist" and main.world_state.strategy_b_id == "strat-trade", "set_matchup_strategies resets to Generation 0 with selected strategies")
	r._assert((main.world_state.demes["deme-rift-west"] as EvoTypes.Deme).strategy_id == "strat-custom-duelist", "Founder deme A updated with custom strategy")

	EvoOllamaClient.clear_cache()
	main.step_generation()
	r._assert(main.world_state.generation == 1, "Generation advances before reset_matchup")
	main.reset_matchup()
	r._assert(main.world_state.generation == 0 and main.world_state.strategies_catalog.has("strat-custom-duelist") and main.world_state.strategy_a_id == "strat-custom-duelist", "reset_matchup resets to Generation 0 and preserves custom user strategies")

	main.hud.select_deme("deme-rift-west")
	r._assert(main.hud.deme_strategy_label != null and "Duelist Doctrine" in main.hud.deme_strategy_label.text, "Inspector deme_strategy_label displays selected village strategy")

	main.free()
	if FileAccess.file_exists(catalog_json_path):
		DirAccess.remove_absolute(catalog_json_path)
	if FileAccess.file_exists(tmp_settings_path):
		DirAccess.remove_absolute(tmp_settings_path)
	if DirAccess.dir_exists_absolute(tmp_dir):
		DirAccess.remove_absolute(tmp_dir)
	EvoUserSettings.config_path_override = r._suite_cfg_path


static func _test_serialization(r) -> void:
	print("-- Testing JSON Serialization Round-Trip --")
	var state := EvoCatalog.create_preset_world("preset-rift-savanna", "es")
	EvoTurnEngine.advance_generation(state, "es")
	state.recent_extinction_hexes.assign(["1,-1"])
	state.disused_connections.append({
		"from_hex_id": "-1,0",
		"to_hex_id": "1,0",
		"from_deme_id": "deme-rift-west",
		"to_deme_id": "deme-rift-east",
		"flow_type": "exchange",
		"age": 2
	})
	state.previous_populations["deme-rift-west"] = 177
	state.next_deme_seq = 9
	var w_deme: EvoTypes.Deme = state.demes["deme-rift-west"]
	var adj_hex := ""
	for nid in EvoTypes.urban_perimeter_hex_ids(w_deme, state):
		var c_adj: EvoTypes.HexCell = state.cells[nid]
		if c_adj.deme_ids.is_empty() and EvoActionMenu.is_passable(c_adj):
			adj_hex = nid
			break
	w_deme.urban_hex_ids.append(adj_hex)
	(state.cells[adj_hex] as EvoTypes.HexCell).deme_ids.assign([w_deme.id])
	w_deme.domestic_action = "fortify"
	w_deme.domestic_probabilities = {"forage": 0.20, "intensify": 0.10, "fortify": 0.70}
	w_deme.domestic_forecasts = {"forage": "Forage", "intensify": "Intensify", "fortify": "Build palisade"}
	w_deme.chosen_action = EvoActionMenu.option("trade", "deme-rift-east")
	w_deme.defense_posture = "patrol_fields"
	w_deme.posture_probabilities = {"open_harvest": 0.15, "patrol_fields": 0.65, "mobilized_garrison": 0.20}
	w_deme.posture_forecasts = {"open_harvest": "100% harvest", "patrol_fields": "90% harvest", "mobilized_garrison": "78% harvest"}
	w_deme.ethos = {"martial": 0.42, "mercantile": -0.15, "communal": 0.65}
	w_deme.social_memory.assign(["T1: Sealed alliance with East"])
	w_deme.current_plan = "Secure central pass and trade grain"
	w_deme.last_reason = "Peaceful trade yields surplus food"
	w_deme.last_envoy_sent = "Let our caravans cross safely"
	w_deme.inbox.assign([{"from_id": "deme-rift-east", "from_name": "East", "text": "Agreed!", "turn": 1}])
	w_deme.under_siege_turns = 1
	w_deme.besieged_by_id = "deme-rift-east"
	w_deme.casus_belli = {"deme-rift-east": 2}
	var s_rel := EvoTypes.get_relation(state, "deme-rift-west", "deme-rift-east")
	s_rel.adjust_opinion("deme-rift-west", 0.35)
	s_rel.adjust_opinion("deme-rift-east", -0.25)
	s_rel.adjust_grievance("deme-rift-east", 0.40)
	s_rel.adjust_favor("deme-rift-west", 0.30)
	s_rel.vassal_of = "deme-rift-west"
	s_rel.vassal_turns = 3
	s_rel.trade_count = 4
	state.weather_phase = "drought"
	state.weather_turns_left = 2
	state.next_weather_phase = "wet_bloom"
	var ruin_cell: EvoTypes.HexCell = state.cells["0,0"]
	ruin_cell.ruin_turns = 2
	ruin_cell.has_ruins = true
	var deme_dict := w_deme.to_dict()
	r._assert(str(deme_dict["domesticAction"]) == "fortify" and deme_dict.has("domesticProbabilities") and deme_dict.has("domesticForecasts"), "Deme.to_dict serializes domesticAction, domesticProbabilities, and domesticForecasts")
	var json_str := JSON.stringify(state.to_dict())
	var parsed: Variant = JSON.parse_string(json_str)
	r._assert(typeof(parsed) == TYPE_DICTIONARY, "Serialized state parses back as Dictionary")
	var restored := EvoTypes.WorldState.from_dict(parsed as Dictionary)
	r._assert(restored.generation == state.generation, "Restored generation matches")
	r._assert(restored.next_deme_seq == 9, "Restored next_deme_seq matches")
	r._assert(restored.cells.size() == state.cells.size(), "Restored cells count matches")
	r._assert(restored.demes.size() == state.demes.size(), "Restored demes count matches")
	r._assert(restored.recent_extinction_hexes == state.recent_extinction_hexes, "Restored recent_extinction_hexes matches")
	r._assert(restored.disused_connections.size() == 1 and int(restored.disused_connections[0]["age"]) == 2, "Restored disused_connections matches")
	r._assert(int(restored.previous_populations.get("deme-rift-west", 0)) == 177, "Restored previous_populations matches")
	var rw_deme: EvoTypes.Deme = restored.demes["deme-rift-west"]
	r._assert(rw_deme.faction_slot == "A" and rw_deme.is_multi_hex() and rw_deme.urban_hex_ids == [w_deme.hex_id, adj_hex], "Restored multi-hex Deme preserves faction_slot and urban_hex_ids")
	r._assert((restored.cells[w_deme.hex_id] as EvoTypes.HexCell).deme_ids == ["deme-rift-west"] and (restored.cells[adj_hex] as EvoTypes.HexCell).deme_ids == ["deme-rift-west"], "WorldState.from_dict syncs cell.deme_ids across all multi-hex city districts")
	r._assert(rw_deme.domestic_action == "fortify" and is_equal_approx(float(rw_deme.domestic_probabilities["fortify"]), 0.70) and rw_deme.domestic_forecasts.size() == 3, "Restored Deme preserves domestic_action, domestic_probabilities and domestic_forecasts")
	r._assert(str(rw_deme.chosen_action["key"]) == "trade:deme-rift-east", "Restored Deme preserves chosen_action")
	r._assert(rw_deme.defense_posture == "patrol_fields" and is_equal_approx(float(rw_deme.posture_probabilities["patrol_fields"]), 0.65) and rw_deme.posture_forecasts.size() == 3, "Restored Deme preserves defense_posture, posture_probabilities and posture_forecasts")
	var r_ruin_cell: EvoTypes.HexCell = restored.cells["0,0"]
	r._assert(r_ruin_cell.ruin_turns == 2 and r_ruin_cell.has_ruins, "Restored HexCell preserves ruin_turns > 0 and has_ruins")
	r._assert(
		is_equal_approx(float(rw_deme.ethos["martial"]), 0.42)
		and rw_deme.social_memory == ["T1: Sealed alliance with East"]
		and rw_deme.current_plan == "Secure central pass and trade grain"
		and rw_deme.last_reason == "Peaceful trade yields surplus food"
		and rw_deme.last_envoy_sent == "Let our caravans cross safely"
		and rw_deme.inbox.size() == 1
		and rw_deme.under_siege_turns == 1
		and rw_deme.besieged_by_id == "deme-rift-east"
		and int(rw_deme.casus_belli["deme-rift-east"]) == 2,
		"Restored Deme preserves ethos, social_memory, plan, reason, envoy, inbox, siege, and casus_belli"
	)
	var r_rel := EvoTypes.get_relation(restored, "deme-rift-west", "deme-rift-east")
	r._assert(
		is_equal_approx(r_rel.get_opinion_from("deme-rift-west"), 0.35)
		and is_equal_approx(r_rel.get_opinion_from("deme-rift-east"), -0.25)
		and is_equal_approx(r_rel.get_grievance("deme-rift-east"), 0.40)
		and is_equal_approx(r_rel.get_favor("deme-rift-west"), 0.30)
		and r_rel.vassal_of == "deme-rift-west"
		and r_rel.vassal_turns == 3
		and r_rel.trade_count == 4,
		"Restored Relation preserves asymmetric opinions, grievances, favors, vassalage, and trade_count"
	)
	r._assert(
		restored.weather_phase == "drought"
		and restored.weather_turns_left == 2
		and restored.next_weather_phase == "wet_bloom",
		"Restored WorldState preserves weather_phase, weather_turns_left, and next_weather_phase"
	)
