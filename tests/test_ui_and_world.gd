class_name EvoTestUiAndWorld
extends RefCounted


static func run(r) -> void:
	_test_wave1_engine_telemetry_and_i18n(r)
	_test_3d_world_pipeline(r)
	_test_obsidian_atlas_hud_and_modals(r)
	_test_domain_regressions_and_stats(r)
	_test_clarity_and_stability_regressions(r)


static func _boot_main_scene(r) -> EvoMainController:
	var packed: PackedScene = load("res://scenes/main.tscn")
	r._assert(packed != null, "res://scenes/main.tscn loads as PackedScene")
	var main: EvoMainController = packed.instantiate() as EvoMainController
	main.quit_on_close_enabled = false
	r.root.add_child(main)
	if main.camera == null:
		main.get_node("WorldRenderer")._ready()
		main.get_node("CameraController")._ready()
		main.get_node("HudLayer/WorldLabelsOverlay")._ready()
		main.get_node("HudLayer/MainHud")._ready()
		main._ready()
	return main


static func _collect_label_texts(node: Node, out: Array[String]) -> void:
	if node is Label:
		out.append((node as Label).text)
	for child in node.get_children():
		_collect_label_texts(child, out)


static func _reset_savanna_board(state: EvoTypes.WorldState) -> void:
	for cid in state.cells.keys():
		var c: EvoTypes.HexCell = state.cells[cid]
		c.deme_ids.clear()
		c.owner_deme_id = ""
		c.land_use = "wild"
		c.has_ruins = false
		c.ruin_turns = 0


static func _place_deme(state: EvoTypes.WorldState, d: EvoTypes.Deme, hexes: Array[String], pop: int, res: float = 150.0) -> void:
	d.hex_id = hexes[0]
	d.urban_hex_ids.assign(hexes)
	d.population = pop
	d.energy_reserves = res
	for hid in hexes:
		var cell: EvoTypes.HexCell = state.cells[hid]
		cell.biome = "savanna"
		cell.altitude = 0.45
		cell.carrying_capacity = 500.0
		cell.carrying_capacity_max = 500.0
		cell.current_resources = 500.0
		cell.land_use = "urban"
		cell.deme_ids.assign([d.id])


static func _test_wave1_engine_telemetry_and_i18n(r) -> void:
	print("-- Testing Wave 1 Engine Telemetry, Enriched Events & Localized i18n --")

	# 1. Canonical EVENT_TYPES & localized event verbs
	for ev_id in [
		"offer_pact", "offer_union", "demand_tribute", "aid", "trade", "trade_blocked",
		"raid_repelled", "ally_support", "refugee_flight", "city_split", "envoy",
		"tragedy_of_commons", "walled_union", "symbiosis", "epidemic_spread"
	]:
		r._assert(ev_id in EvoTypes.EVENT_TYPES, "EvoTypes.EVENT_TYPES includes '%s'" % ev_id)
		var v_es := EvoI18n.event_verb(ev_id, "es")
		var v_en := EvoI18n.event_verb(ev_id, "en")
		r._assert(v_es != "" and v_es != ev_id and v_en != "" and v_en != ev_id, "EvoI18n.event_verb('%s') localized in ES & EN" % ev_id)

	# 2. Localized EvoRelations.reputation_word across all 5 bands in ES & EN
	var rep_es_seen: Dictionary = {}
	var rep_en_seen: Dictionary = {}
	for rep_val in [0.45, 0.20, 0.0, -0.25, -0.60]:
		var w_es := EvoRelations.reputation_word(rep_val, "es")
		var w_en := EvoRelations.reputation_word(rep_val, "en")
		r._assert(w_es != "" and not w_es.begins_with("reputation."), "reputation_word(%.2f, 'es') localized: %s" % [rep_val, w_es])
		r._assert(w_en != "" and not w_en.begins_with("reputation."), "reputation_word(%.2f, 'en') localized: %s" % [rep_val, w_en])
		rep_es_seen[w_es] = true
		rep_en_seen[w_en] = true
	r._assert(rep_es_seen.size() == 5 and rep_en_seen.size() == 5, "reputation_word returns 5 distinct localized tiers in ES and EN")

	# 3. actor_name / target_name preserved on erased demes + walled_union & absorption telemetry
	var st_union := EvoPresets.create_preset_world("preset-rift-savanna", "en", "strat-cooperation", "strat-cooperation")
	_reset_savanna_board(st_union)
	var host: EvoTypes.Deme = st_union.demes["deme-rift-west"]
	var joiner: EvoTypes.Deme = st_union.demes["deme-rift-east"]
	var joiner_id := joiner.id
	var joiner_name := joiner.name
	_place_deme(st_union, host, ["0,0"], 180, 180.0)
	_place_deme(st_union, joiner, ["1,0"], 140, 140.0)
	host.defense_tier = 1
	joiner.defense_tier = 1
	EvoTypes.push_event(st_union, "aid", "0,0", "1,0", host.id, joiner_id, 25.0, 0, {"is_rescue": true})
	var ev_before_erase: Dictionary = st_union.turn_events[-1]
	EvoUnionMerge.unite(host, joiner, st_union, "en")
	r._assert(not st_union.demes.has(joiner_id), "walled_union erases joined deme from state.demes")
	r._assert(str(ev_before_erase["actor_name"]) == host.name and str(ev_before_erase["target_name"]) == joiner_name, "push_event preserves actor_name and target_name after target deme is erased")
	var union_ev: Dictionary = {}
	for ev in st_union.turn_events:
		if str(ev["type"]) == "walled_union":
			union_ev = ev
			break
	r._assert(
		not union_ev.is_empty()
		and str(union_ev["to_deme"]) == joiner_id
		and str(union_ev["target_name"]) == joiner_name,
		"walled_union event records erased joiner in to_deme and target_name"
	)

	# 4. ally_support (flank & defend), siege_stage, raid_repelled & revolt won metadata
	var st_war := EvoPresets.create_preset_world("preset-rift-savanna", "en", "strat-war", "strat-cooperation")
	_reset_savanna_board(st_war)
	var att: EvoTypes.Deme = st_war.demes["deme-rift-west"]
	var def: EvoTypes.Deme = st_war.demes["deme-rift-east"]
	var ally: EvoTypes.Deme = def.duplicate_deme()
	ally.id = "deme-ally-shield"
	ally.name = "Shield Kin"
	st_war.demes[ally.id] = ally
	_place_deme(st_war, att, ["0,0"], 120, 140.0)
	_place_deme(st_war, def, ["1,0"], 200, 180.0)
	_place_deme(st_war, ally, ["1,-1"], 160, 160.0)
	var pact_rel := EvoRelations.record(st_war, def, ally, 0.7, "Defense pact")
	pact_rel.pact_turns = 4
	def.defense_tier = 2
	def.defense_posture = "mobilized_garrison"
	att.chosen_action = EvoActionMenu.option("conquer", def.id)
	def.chosen_action = EvoActionMenu.option("none")
	ally.chosen_action = EvoActionMenu.option("none")
	st_war.turn_events.clear()
	EvoBiophysPhase.run_biophysical_phase(st_war, "en")
	var has_siege_start := st_war.turn_events.any(func(ev: Dictionary) -> bool:
		return str(ev["type"]) == "siege" and str(ev.get("siege_stage", "")) == "start"
	)
	r._assert(has_siege_start, "Assaulting fortified city starts siege with siege_stage == 'start'")

	# Second turn: siege already active -> assault triggers ally_support & either conquest or siege_stage == 'assault_repelled'
	att.population = 90
	def.population = 260
	def.defense_tier = 2
	def.under_siege_turns = 1
	def.besieged_by_id = att.id
	att.chosen_action = EvoActionMenu.option("conquer", def.id)
	def.chosen_action = EvoActionMenu.option("none")
	ally.chosen_action = EvoActionMenu.option("none")
	st_war.turn_events.clear()
	EvoBiophysPhase.run_biophysical_phase(st_war, "en")
	var ally_ev: Dictionary = {}
	for ev in st_war.turn_events:
		if str(ev["type"]) == "ally_support":
			ally_ev = ev
			break
	r._assert(
		not ally_ev.is_empty()
		and str(ally_ev["from_deme"]) == ally.id
		and str(ally_ev.get("role", "")) == "defend"
		and str(ally_ev.get("supported_deme", "")) == def.id,
		"Combat with allied neighbor emits ally_support with role and supported_deme"
	)

	# Revolt emits 'revolt' with boolean 'won' metadata
	var st_rev := EvoPresets.create_preset_world("preset-rift-savanna", "en", "strat-war", "strat-cooperation")
	_reset_savanna_board(st_rev)
	var vas: EvoTypes.Deme = st_rev.demes["deme-rift-west"]
	var ovl: EvoTypes.Deme = st_rev.demes["deme-rift-east"]
	_place_deme(st_rev, vas, ["0,0"], 150, 150.0)
	_place_deme(st_rev, ovl, ["1,0"], 150, 150.0)
	var vrel := EvoRelationsStore.get_relation(st_rev, vas.id, ovl.id)
	vrel.vassal_of = ovl.id
	vrel.vassal_turns = 3
	vas.chosen_action = EvoActionMenu.option("revolt", ovl.id)
	ovl.chosen_action = EvoActionMenu.option("none")
	st_rev.turn_events.clear()
	EvoBiophysPhase.run_biophysical_phase(st_rev, "en")
	var has_revolt_won := st_rev.turn_events.any(func(ev: Dictionary) -> bool:
		return str(ev["type"]) == "revolt" and ev.has("won") and ev["won"] is bool
	)
	r._assert(has_revolt_won, "Revolt emits 'revolt' event carrying boolean 'won' metadata")

	# Defeated raid emits 'raid_repelled' flow and event instead of 'raid'
	var repel_state := EvoPresets.create_preset_world("preset-rift-savanna", "es", "strat-war", "strat-cooperation")
	_reset_savanna_board(repel_state)
	var raider: EvoTypes.Deme = repel_state.demes["deme-rift-west"]
	var guard: EvoTypes.Deme = repel_state.demes["deme-rift-east"]
	_place_deme(repel_state, raider, ["0,0"], 45, 100.0)
	_place_deme(repel_state, guard, ["1,0"], 260, 180.0)
	raider.defense_tier = 0
	guard.defense_tier = 3
	guard.defense_posture = "mobilized_garrison"
	raider.chosen_action = EvoActionMenu.option("raid", guard.id)
	guard.domestic_action = "forage"
	guard.chosen_action = EvoActionMenu.option("none")
	EvoBiophysPhase.run_biophysical_phase(repel_state, "es")
	var has_repel_flow := repel_state.active_flows.any(func(fl: EvoTypes.HexEdgeFlow) -> bool: return fl.flow_type == "raid_repelled")
	var has_raid_flow := repel_state.active_flows.any(func(fl: EvoTypes.HexEdgeFlow) -> bool: return fl.flow_type == "raid")
	var has_repel_ev := repel_state.turn_events.any(func(ev: Dictionary) -> bool: return str(ev["type"]) == "raid_repelled")
	var has_raid_ev := repel_state.turn_events.any(func(ev: Dictionary) -> bool: return str(ev["type"]) == "raid")
	r._assert(has_repel_flow and not has_raid_flow and has_repel_ev and not has_raid_ev, "Defeated raid emits 'raid_repelled' flow and event instead of 'raid'")

	# 5. trade (mutual & unilateral tariff) & trade_blocked (hostilities & low_trust) + aid (is_rescue)
	var st_eco := EvoPresets.create_preset_world("preset-rift-savanna", "en", "strat-trade", "strat-trade")
	_reset_savanna_board(st_eco)
	var t_a: EvoTypes.Deme = st_eco.demes["deme-rift-west"]
	var t_b: EvoTypes.Deme = st_eco.demes["deme-rift-east"]
	_place_deme(st_eco, t_a, ["0,0"], 140, 160.0)
	_place_deme(st_eco, t_b, ["1,0"], 140, 160.0)
	t_a.chosen_action = EvoActionMenu.option("trade", t_b.id)
	t_b.chosen_action = EvoActionMenu.option("trade", t_a.id)
	st_eco.turn_events.clear()
	EvoEconomyPhase.harvest(st_eco, "en", {})
	var mutual_ok := st_eco.turn_events.any(func(ev: Dictionary) -> bool:
		return str(ev["type"]) == "trade" and bool(ev.get("mutual", false))
	)
	r._assert(mutual_ok, "Mutual trade emits 'trade' event with mutual == true")

	var low_rel := EvoRelationsStore.get_relation(st_eco, t_a.id, t_b.id)
	low_rel.opinion_a_to_b = -0.8
	low_rel.opinion_b_to_a = -0.8
	low_rel.sync_trust()
	t_a.chosen_action = EvoActionMenu.option("trade", t_b.id)
	t_b.chosen_action = EvoActionMenu.option("none")
	st_eco.turn_events.clear()
	EvoEconomyPhase.harvest(st_eco, "en", {})
	var blocked_low := st_eco.turn_events.any(func(ev: Dictionary) -> bool:
		return str(ev["type"]) == "trade_blocked" and str(ev.get("cause", "")) == "low_trust"
	)
	r._assert(blocked_low, "Unilateral trade under low trust emits trade_blocked with cause == 'low_trust'")

	st_eco.turn_events.clear()
	var pk_ab := EvoRelationsStore.make_pair_key(t_a.id, t_b.id)
	EvoEconomyPhase.harvest(st_eco, "en", {pk_ab: true})
	var blocked_war := st_eco.turn_events.any(func(ev: Dictionary) -> bool:
		return str(ev["type"]) == "trade_blocked" and str(ev.get("cause", "")) == "hostilities"
	)
	r._assert(blocked_war, "Trade during active hostilities emits trade_blocked with cause == 'hostilities'")

	# Aid rescue metadata
	t_a.energy_reserves = 200.0
	t_b.energy_reserves = 2.0
	t_a.chosen_action = EvoActionMenu.option("aid", t_b.id)
	t_b.chosen_action = EvoActionMenu.option("none")
	st_eco.turn_events.clear()
	EvoDiplomacyPhase.resolve(st_eco, "en", {t_a.id: 90.0, t_b.id: 5.0})
	var aid_rescue_ok := st_eco.turn_events.any(func(ev: Dictionary) -> bool:
		return str(ev["type"]) == "aid" and bool(ev.get("is_rescue", false))
	)
	r._assert(aid_rescue_ok, "Emergency food aid emits 'aid' event with is_rescue == true")

	# 6. proposal_rejected with proposal_kind & casus_belli
	var st_prop := EvoPresets.create_preset_world("preset-rift-savanna", "en", "strat-war", "strat-cooperation")
	_reset_savanna_board(st_prop)
	var p_a: EvoTypes.Deme = st_prop.demes["deme-rift-west"]
	var p_b: EvoTypes.Deme = st_prop.demes["deme-rift-east"]
	_place_deme(st_prop, p_a, ["0,0"], 150, 150.0)
	_place_deme(st_prop, p_b, ["1,0"], 150, 150.0)
	st_prop.generation = 2
	EvoRelations.propose(st_prop, p_a, p_b, "tribute", 24.0)
	st_prop.generation = 3
	st_prop.turn_events.clear()
	EvoRelations.tick_timers(st_prop)
	EvoRelations.expire_proposals(st_prop, "en")
	var trib_rej := st_prop.turn_events.any(func(ev: Dictionary) -> bool:
		return str(ev["type"]) == "proposal_rejected" and str(ev.get("proposal_kind", "")) == "tribute" and bool(ev.get("casus_belli", false))
	)
	r._assert(trib_rej, "Refused tribute emits proposal_rejected with proposal_kind == 'tribute' and casus_belli == true")

	EvoRelations.propose(st_prop, p_a, p_b, "pact", 0.0)
	st_prop.generation = 5
	st_prop.turn_events.clear()
	EvoRelations.tick_timers(st_prop)
	EvoRelations.expire_proposals(st_prop, "en")
	var pact_rej := st_prop.turn_events.any(func(ev: Dictionary) -> bool:
		return str(ev["type"]) == "proposal_rejected" and str(ev.get("proposal_kind", "")) == "pact" and not bool(ev.get("casus_belli", true))
	)
	r._assert(pact_rej, "Declined pact emits proposal_rejected with proposal_kind == 'pact' and casus_belli == false")

	# 7. tragedy_of_commons, epidemic HexEdgeFlow, symbiosis HexEdgeFlow + trait_id, weather_phase, refugee_flight, city_split & standalone envoy
	var st_misc := EvoPresets.create_preset_world("preset-rift-savanna", "en", "strat-innovation", "strat-cooperation")
	_reset_savanna_board(st_misc)
	var m_a: EvoTypes.Deme = st_misc.demes["deme-rift-west"]
	var m_b: EvoTypes.Deme = st_misc.demes["deme-rift-east"]
	_place_deme(st_misc, m_a, ["0,0"], 180, 180.0)
	_place_deme(st_misc, m_b, ["1,0"], 180, 180.0)

	# tragedy_of_commons via intense degradation crossing below 60% K/K_max
	var cell_00: EvoTypes.HexCell = st_misc.cells["0,0"]
	cell_00.carrying_capacity_max = 400.0
	cell_00.carrying_capacity = 245.0
	m_a.domestic_action = "intensify"
	m_a.chosen_action = EvoActionMenu.option("none")
	m_b.domestic_action = "forage"
	m_b.chosen_action = EvoActionMenu.option("none")
	st_misc.turn_events.clear()
	EvoEconomyPhase.harvest(st_misc, "en", {})
	var has_tragedy := st_misc.turn_events.any(func(ev: Dictionary) -> bool: return str(ev["type"]) == "tragedy_of_commons")
	r._assert(has_tragedy, "Degrading carrying capacity below 60% emits tragedy_of_commons event")

	# symbiosis HexEdgeFlow & trait_id metadata
	m_a.cultural_trait_ids.assign(["cul-communal-conservation"])
	m_b.cultural_trait_ids.clear()
	if not m_b.biological_trait_ids.has("bio-encephalization"):
		m_b.biological_trait_ids.append("bio-encephalization")
	if not m_b.biological_trait_ids.has("bio-social-instinct"):
		m_b.biological_trait_ids.append("bio-social-instinct")
	var symb_rel := EvoRelations.record(st_misc, m_a, m_b, 0.70, "Trusted trade partners")
	symb_rel.trade_count = 4
	st_misc.turn_events.clear()
	st_misc.active_flows.clear()
	EvoCulture.diffuse(m_a, m_b, st_misc, "en")
	var has_symb_flow := st_misc.active_flows.any(func(fl: EvoTypes.HexEdgeFlow) -> bool: return fl.flow_type == "symbiosis")
	var has_symb_ev := st_misc.turn_events.any(func(ev: Dictionary) -> bool:
		return str(ev["type"]) == "symbiosis" and str(ev.get("trait_id", "")) == "cul-communal-conservation"
	)
	r._assert(has_symb_flow and has_symb_ev, "EvoCulture.diffuse emits 'symbiosis' HexEdgeFlow and event with trait_id metadata")

	# epidemic HexEdgeFlow on epidemic_spread
	m_a.infection_turns = 2
	m_b.infection_turns = 0
	m_b.immunity_turns = 0
	m_b.salubrity = 0.05
	st_misc.active_flows.clear()
	st_misc.turn_events.clear()
	var spread_flow := EvoTypes.HexEdgeFlow.new()
	spread_flow.from_hex_id = m_a.hex_id
	spread_flow.to_hex_id = m_b.hex_id
	spread_flow.from_deme_id = m_a.id
	spread_flow.to_deme_id = m_b.id
	spread_flow.flow_type = "exchange"
	st_misc.active_flows.append(spread_flow)
	var saw_epi_flow := false
	for _try in range(25):
		m_a.infection_turns = 2
		m_b.infection_turns = 0
		m_b.immunity_turns = 0
		m_b.salubrity = 0.05
		EvoEpidemicSalubrity.run_epidemic_phase(st_misc, "en")
		if st_misc.active_flows.any(func(fl: EvoTypes.HexEdgeFlow) -> bool: return fl.flow_type == "epidemic"):
			saw_epi_flow = true
			break
	r._assert(saw_epi_flow, "Epidemic contagion emits an 'epidemic' HexEdgeFlow")

	# weather_phase metadata when weather transitions via full run_environmental_phase
	st_misc.weather_turns_left = 1
	st_misc.next_weather_phase = "drought"
	EvoEnvPhase.run_environmental_phase(st_misc, "en")
	var has_weather_meta := st_misc.turn_events.any(func(ev: Dictionary) -> bool:
		return str(ev["type"]) == "weather" and str(ev.get("weather_phase", "")) == "drought"
	)
	r._assert(has_weather_meta, "EvoEnvPhase.run_environmental_phase preserves emitted 'weather' event with weather_phase metadata in turn_events")

	# refugee_flight & city_split
	st_misc.unlimited_pressure_mode = true
	for nid in HexMath.get_neighbor_ids(0, 0, st_misc.cells):
		var nc: EvoTypes.HexCell = st_misc.cells[nid]
		nc.biome = "ocean"
		nc.altitude = 0.05
	var esc_c: EvoTypes.HexCell = st_misc.cells["-1,0"]
	esc_c.biome = "savanna"
	esc_c.altitude = 0.45
	esc_c.current_resources = 400.0
	st_misc.turn_events.clear()
	EvoTurnEngine.apply_set_biome(st_misc, ["0,0"], "high_mountain", "en")
	var has_refugee := st_misc.turn_events.any(func(ev: Dictionary) -> bool: return str(ev["type"]) == "refugee_flight")
	r._assert(has_refugee, "Displacing settlement emits 'refugee_flight' event")

	_place_deme(st_misc, m_b, ["0,2", "1,2", "2,2"], 360, 210.0)
	st_misc.turn_events.clear()
	EvoTurnEngine.apply_set_biome(st_misc, ["1,2"], "high_mountain", "en")
	var has_split := st_misc.turn_events.any(func(ev: Dictionary) -> bool: return str(ev["type"]) == "city_split")
	r._assert(has_split, "Severing middle district of 3-hex city emits 'city_split' event")

	# Standalone envoy event when an envoy is sent without another interaction carrying that pair
	var st_env := EvoPresets.create_preset_world("preset-rift-savanna", "en", "strat-cooperation", "strat-trade")
	_reset_savanna_board(st_env)
	var e_a: EvoTypes.Deme = st_env.demes["deme-rift-west"]
	var e_b: EvoTypes.Deme = st_env.demes["deme-rift-east"]
	_place_deme(st_env, e_a, ["0,0"], 140, 140.0)
	_place_deme(st_env, e_b, ["1,0"], 140, 140.0)
	e_a.chosen_action = EvoActionMenu.option("none")
	e_a.chosen_action["target"] = e_b.id
	e_a.last_envoy_sent = "Greetings from across the rift!"
	e_a.last_reason = "Open dialogue with neighbors."
	e_b.chosen_action = EvoActionMenu.option("none")
	EvoOllamaClient.clear_cache()
	EvoTurnEngine.advance_generation(st_env, "en")
	var envoy_ev: Dictionary = {}
	for ev in st_env.turn_events:
		if str(ev["type"]) == "envoy":
			envoy_ev = ev
			break
	r._assert(
		not envoy_ev.is_empty()
		and str(envoy_ev.get("envoy", "")) == "Greetings from across the rift!"
		and str(envoy_ev["actor_name"]) == e_a.name
		and str(envoy_ev["target_name"]) == e_b.name,
		"Standalone envoy emits 'envoy' event with envoy quote, actor_name, and target_name"
	)


static func _test_3d_world_pipeline(r) -> void:
	print("-- Testing 3D Diorama World Pipeline (Coords, MeshKit, Shaders, Terrain, Flora, Settlements, Interactions, Labels) --")

	# 1. All 5 3D shaders load validly
	for shader_path in [
		"res://src/world/shaders/terrain_3d.gdshader",
		"res://src/world/shaders/water_3d.gdshader",
		"res://src/world/shaders/foliage_wind_3d.gdshader",
		"res://src/world/shaders/flag_wave_3d.gdshader",
		"res://src/world/shaders/interaction_arc_3d.gdshader"
	]:
		var sh := load(shader_path)
		r._assert(sh is Shader, "3D shader loads cleanly: %s" % shader_path)

	# 2. EvoWorldCoords math, elevation, paths, bridges & hex ray picking
	var coord_roundtrip_ok := true
	for q in range(-4, 5):
		for rr in range(-4, 5):
			if absi(q + rr) <= 4:
				var xz := EvoWorldCoords.hex_to_xz(q, rr)
				var ax := EvoWorldCoords.xz_to_axial(xz.x, xz.z)
				if ax.x != q or ax.y != rr:
					coord_roundtrip_ok = false
					break
	r._assert(coord_roundtrip_ok, "EvoWorldCoords hex_to_xz <-> xz_to_axial round-trips across radius 4")

	var st := EvoPresets.create_preset_world("preset-rift-savanna", "en", "strat-cooperation", "strat-war")
	var bounds := EvoWorldCoords.map_bounds_xz(st)
	r._assert(bounds.size() == 2 and bounds[1].x > bounds[0].x and bounds[1].z > bounds[0].z, "EvoWorldCoords.map_bounds_xz computes positive XZ map extent")

	var l0 := EvoWorldCoords.lane_offset("0,0", "1,0", 0)
	var l1 := EvoWorldCoords.lane_offset("1,0", "0,0", 0)
	r._assert(is_equal_approx(l0, -l1) and absf(l0) > 0.01, "EvoWorldCoords.lane_offset separates opposing traffic lanes symmetrically")

	# BUG-P1-31: 3D bidirectional sample_ground_path(A, B, 0.5) vs (B, A, 0.5) must separate cleanly in world space
	var p_a := EvoWorldCoords.hex_id_to_world(st, "-1,0", 0.04)
	var p_b := EvoWorldCoords.hex_id_to_world(st, "1,0", 0.04)
	var lat_ab := EvoWorldCoords.lane_offset("-1,0", "1,0", 0, 0.24)
	var lat_ba := EvoWorldCoords.lane_offset("1,0", "-1,0", 0, 0.24)
	var mid_ab := EvoWorldCoords.sample_ground_path(p_a, p_b, 0.5, st, lat_ab)
	var mid_ba := EvoWorldCoords.sample_ground_path(p_b, p_a, 0.5, st, lat_ba)
	var xz_sep := Vector2(mid_ab.x - mid_ba.x, mid_ab.z - mid_ba.z).length()
	r._assert(xz_sep >= 0.20, "BUG-P1-31: 3D sample_ground_path separates opposing lanes A->B vs B->A in XZ (sep=%.3f)" % xz_sep)

	var arc_mid := EvoWorldCoords.sample_arc(Vector3(0, 0.5, 0), Vector3(2, 0.5, 0), 1.4, 0.5)
	var cubic_mid := EvoWorldCoords.sample_cubic_arc(Vector3(0, 0.5, 0), Vector3(2, 0.5, 0), 1.4, 0.5)
	r._assert(arc_mid.y > 1.1 and cubic_mid.y > 1.4, "EvoWorldCoords sample_arc and sample_cubic_arc lift midpoint to elevated apex")

	var c0: EvoTypes.HexCell = st.cells["0,0"]
	c0.biome = "savanna"
	c0.altitude = 0.50
	var c0_world := EvoWorldCoords.cell_world_pos(c0, st.sea_level)
	var hit_id := EvoWorldCoords.pick_hex_from_ray(c0_world + Vector3(0.0, 10.0, 0.0), Vector3(0.0, -1.0, 0.0), st)
	r._assert(hit_id == "0,0", "EvoWorldCoords.pick_hex_from_ray hits hex (0,0) accurately")

	# 3. Procedural 3D mesh libraries & cache reset
	EvoMeshPrimitives.clear_cache()
	var sample_meshes: Array[ArrayMesh] = [
		EvoNatureMeshes.get_mountain_peak_mesh(0),
		EvoNatureMeshes.get_broadleaf_tree_mesh(0),
		EvoNatureMeshes.get_acacia_tree_mesh(),
		EvoNatureMeshes.get_pine_tree_mesh(0),
		EvoNatureMeshes.get_crop_patch_mesh(),
		EvoNatureMeshes.get_windmill_tower_mesh(),
		EvoNatureMeshes.get_windmill_blades_mesh(),
		EvoSettlementMeshes.get_tent_mesh(),
		EvoSettlementMeshes.get_cottage_mesh(),
		EvoSettlementMeshes.get_longhouse_mesh(),
		EvoSettlementMeshes.get_citadel_keep_mesh(),
		EvoSettlementMeshes.get_wall_segment_mesh(2),
		EvoSettlementMeshes.get_wall_gate_mesh(2),
		EvoSettlementMeshes.get_wall_tower_mesh(2),
		EvoInteractionMeshes.get_caravan_cart_mesh(),
		EvoInteractionMeshes.get_warband_unit_mesh(),
		EvoInteractionMeshes.get_catapult_mesh(),
		EvoInteractionMeshes.get_bridge_segment_mesh(),
		EvoInteractionMeshes.get_shield_dome_mesh(),
		EvoInteractionMeshes.get_orb_mesh()
	]
	var all_meshes_valid := true
	for m in sample_meshes:
		if m == null or m.get_surface_count() == 0:
			all_meshes_valid = false
			break
	r._assert(all_meshes_valid and EvoMeshPrimitives._cache.size() >= 18, "Procedural mesh kits generate and cache valid 3D meshes")

	# 4. EvoWorldAtmosphere3D climate presets
	var atmos := EvoWorldAtmosphere3D.new()
	atmos.apply_climate("wet_warm", "normal", true)
	var wind_normal := atmos.wind_strength
	var sun_normal := atmos.sun_light.light_energy
	atmos.apply_climate("wet_warm", "wet_bloom", true)
	var wind_bloom := atmos.wind_strength
	atmos.apply_climate("dry_cold", "drought", true)
	var sun_drought := atmos.sun_light.light_energy
	atmos.apply_climate("dry_cold", "frost", true)
	var fog_frost := atmos.environment.fog_density
	r._assert(wind_bloom > wind_normal and sun_drought > sun_normal and fog_frost > 0.01, "EvoWorldAtmosphere3D applies all climate lighting, fog, and wind presets")
	r._assert(
		atmos.environment.tonemap_mode == Environment.TONE_MAPPER_AGX
			and atmos.environment.ssil_enabled
			and atmos.sun_light.light_angular_distance > 0.0,
		"EvoWorldAtmosphere3D enables AgX tonemapping, SSIL bounce light, and PCSS sun shadows"
	)
	atmos.free()

	var tilt_cam := EvoCameraController.new()
	var tilt_attrs := tilt_cam.get_camera().attributes as CameraAttributesPractical
	r._assert(
		tilt_attrs.dof_blur_near_enabled
			and tilt_attrs.dof_blur_far_enabled
			and tilt_attrs.dof_blur_near_distance < tilt_cam.get_distance()
			and tilt_attrs.dof_blur_far_distance > tilt_cam.get_distance(),
		"EvoCameraController keeps the orbit target in focus between tilt-shift near and far blur planes"
	)
	tilt_cam.free()

	# 5. EvoHexTerrain3D across all 5 lenses + selection rings
	var terrain := EvoHexTerrain3D.new()
	terrain.rebuild(st, "biome", "0,0", "deme-rift-west", "")
	r._assert(terrain._terrain_mesh_inst.mesh != null and terrain._hex_data_img != null, "EvoHexTerrain3D builds sculpted 3D hex terrain mesh and shader data texture")
	for lens_id in ["food", "health", "diplomacy", "territory", "biome"]:
		terrain.update_lens(st, lens_id, "deme-rift-west", "")
		r._assert(terrain._active_lens == lens_id, "EvoHexTerrain3D updates lens cleanly to '%s'" % lens_id)
	terrain.update_selection(st, "0,0", "1,0", ["0,0", "1,0"])
	r._assert(terrain._selected_ring.visible and terrain._hover_ring.visible, "EvoHexTerrain3D updates selected and hovered hex rings")
	terrain.free()

	# 6. EvoFloraProps3D wild flora, rural farms, ruins & wind
	var flora := EvoFloraProps3D.new()
	(st.cells["0,1"] as EvoTypes.HexCell).biome = "savanna"
	(st.cells["0,1"] as EvoTypes.HexCell).altitude = 0.45
	(st.cells["0,1"] as EvoTypes.HexCell).land_use = "crops"
	(st.cells["0,1"] as EvoTypes.HexCell).owner_deme_id = "deme-rift-west"
	(st.cells["0,-1"] as EvoTypes.HexCell).has_ruins = true
	flora.set_wind_strength(0.8)
	flora.rebuild(st)
	flora._process(0.05)
	r._assert(flora.get_draw_call_count() > 0, "EvoFloraProps3D populates instanced 3D flora, crops, and ruins draw batches")
	flora.free()

	# 7. EvoSettlements3D: Tiers I-IV, multi-hex continuous curtain walls & crisis states (siege, epidemic, starving)
	var st_set := EvoPresets.create_preset_world("preset-four-realms", "en")
	_reset_savanna_board(st_set)
	var s_keys := st_set.demes.keys()
	var d_t1: EvoTypes.Deme = st_set.demes[s_keys[0]]
	var d_t2: EvoTypes.Deme = st_set.demes[s_keys[1]]
	var d_t3: EvoTypes.Deme = st_set.demes[s_keys[2]]
	var d_t4: EvoTypes.Deme = st_set.demes[s_keys[3]]
	_place_deme(st_set, d_t1, ["-2,0"], 65, 2.0) # Tier I + starving
	d_t1.last_food_intake = 2.0
	d_t1.last_food_need = 40.0
	_place_deme(st_set, d_t2, ["0,-2"], 140, 120.0) # Tier II + infected
	d_t2.defense_tier = 1
	d_t2.infection_turns = 2
	_place_deme(st_set, d_t3, ["2,0"], 260, 160.0) # Tier III + under siege
	d_t3.defense_tier = 2
	d_t3.under_siege_turns = 2
	d_t3.besieged_by_id = d_t4.id
	_place_deme(st_set, d_t4, ["0,0", "1,0"], 400, 220.0) # Tier IV 2-hex walled city
	d_t4.defense_tier = 3

	var settlements := EvoSettlements3D.new()
	settlements.rebuild(st_set, d_t4.id, d_t4.lineage_id)
	settlements._process(0.05)
	r._assert(
		settlements._static_batch.mesh != null
		and settlements._anchors.size() == 4
		and settlements.get_settlement_anchor_3d(d_t4.id).y > 1.0,
		"EvoSettlements3D builds Tiers I-IV settlements and single capital 3D anchors"
	)
	r._assert(not settlements._crisis_rings.is_empty() and not settlements._siege_smoke.is_empty(), "EvoSettlements3D builds crisis ring and siege smoke VFX for besieged city")
	r._assert(not settlements._miasma_rings.is_empty() and not settlements._miasma_orbs.is_empty(), "EvoSettlements3D builds toxic miasma rings and orbs for infected settlement")

	# Verify multi-hex exterior wall edge count is 10 (5 + 5) instead of 12
	var outer_edges := 0
	for uhid in d_t4.urban_hex_ids:
		var hc: EvoTypes.HexCell = st_set.cells[uhid]
		for e in range(6):
			var nb_id := EvoWorldCoords.neighbor_id(hc, EvoWorldCoords.EDGE_TO_DIR[e])
			if not d_t4.urban_hex_ids.has(nb_id):
				outer_edges += 1
	r._assert(outer_edges == 10, "Multi-hex 2-district city suppresses shared interior wall edge leaving 10 continuous exterior curtain segments")
	settlements.free()

	# 8. EvoInteractions3D: 3D bridges over water, vertical stratification, 5 semantic filters, spotlight & ambient persistence
	var st_int := EvoPresets.create_preset_world("preset-rift-savanna", "en", "strat-cooperation", "strat-war")
	_reset_savanna_board(st_int)
	var i_a: EvoTypes.Deme = st_int.demes["deme-rift-west"]
	var i_b: EvoTypes.Deme = st_int.demes["deme-rift-east"]
	_place_deme(st_int, i_a, ["-1,0"], 180, 160.0)
	_place_deme(st_int, i_b, ["1,0"], 180, 160.0)
	# Make middle hex (0,0) ocean to force 3D arched bridge construction across water
	var bridge_water: EvoTypes.HexCell = st_int.cells["0,0"]
	bridge_water.biome = "ocean"
	bridge_water.altitude = 0.02

	var bridge_route := EvoInteractions3D._sample_route_with_bridges(st_int, "-1,0", "1,0", 0.0, 0.34, 0.34)
	r._assert(not (bridge_route["bridges"] as Array).is_empty(), "EvoInteractions3D generates 3D arched bridge transforms across water spans")

	# Vertical stratification heights strictly ordered across low < mid < high < spire bands
	var h_low := EvoInteractions3D._arc_apex_height("trade", false)
	var h_mid := EvoInteractions3D._arc_apex_height("war", false)
	var h_high := EvoInteractions3D._arc_apex_height("pact", false)
	var h_spire := EvoInteractions3D._arc_apex_height("symbiosis", false)
	r._assert(h_low < h_mid and h_mid < h_high and h_high < h_spire, "EvoInteractions3D stratifies arc apexes cleanly: low (%.2f) < mid (%.2f) < high (%.2f) < spire (%.2f)" % [h_low, h_mid, h_high, h_spire])

	# Build Layer 1 + Layer 2 with events from all 4 semantic categories
	var ex_fl := EvoTypes.HexEdgeFlow.new()
	ex_fl.from_hex_id = "-1,0"
	ex_fl.to_hex_id = "1,0"
	ex_fl.from_deme_id = i_a.id
	ex_fl.to_deme_id = i_b.id
	ex_fl.flow_type = "exchange"
	st_int.active_flows.append(ex_fl)
	st_int.turn_events = [
		{"type": "offer_pact", "from_hex": "-1,0", "to_hex": "1,0", "from_deme": i_a.id, "to_deme": i_b.id, "actor_name": i_a.name, "target_name": i_b.name, "envoy": "Peace across the strait!"},
		{"type": "trade", "from_hex": "-1,0", "to_hex": "1,0", "from_deme": i_a.id, "to_deme": i_b.id, "actor_name": i_a.name, "target_name": i_b.name, "magnitude": 22.0, "mutual": true},
		{"type": "raid", "from_hex": "1,0", "to_hex": "-1,0", "from_deme": i_b.id, "to_deme": i_a.id, "actor_name": i_b.name, "target_name": i_a.name, "magnitude": 16.0},
		{"type": "cultural_schism", "from_hex": "-1,0", "to_hex": "-1,0", "from_deme": i_a.id, "to_deme": "", "actor_name": i_a.name, "target_name": ""}
	]
	st_int.last_turn_events = st_int.turn_events.duplicate(true)

	var inter := EvoInteractions3D.new()
	inter.replay_seconds = 1.0
	inter.rebuild(st_int, i_a.id, true)
	r._assert(not inter.is_turn_replay_complete() and inter.get_active_interaction_count() >= 4, "EvoInteractions3D stages 3-beat turn replay for multi-category interactions")

	# Advance past replay duration -> replay completes AND ambient persistence keeps all arcs & badges visible!
	inter._process(1.5)
	r._assert(inter.is_turn_replay_complete(), "EvoInteractions3D completes replay after replay duration")
	r._assert(inter.get_active_interaction_count() >= 4 and not inter.get_active_badges().is_empty(), "EvoInteractions3D keeps turn arcs and badges persistently visible in ambient loop after replay finishes")
	var first_arc_reveal := float((inter._arc_entries[0]["ribbon_mat"] as ShaderMaterial).get_shader_parameter("progress_reveal"))
	r._assert(is_equal_approx(first_arc_reveal, 1.0), "Ambient persistence holds completed arc progress_reveal at 1.0")

	# All 5 semantic filters
	for f_id in ["conflict", "diplomacy", "economy", "ecology", "all"]:
		inter.set_interaction_filter(f_id)
		var badges := inter.get_active_badges()
		if f_id == "all":
			r._assert(inter.get_active_interaction_count() >= 4, "Filter 'all' displays all 4 semantic categories")
		else:
			var all_match := true
			for b in badges:
				if not EvoUiStyle.matches_interaction_filter(str(b["event_type"]), f_id):
					all_match = false
					break
			r._assert(inter.get_active_interaction_count() >= 1 and all_match, "Semantic filter '%s' isolates only matching interaction arcs and ground layers" % f_id)

	# Spotlight dimming & single-event replay
	inter.set_spotlight_event("1,0", "-1,0", "raid")
	var matched_dim := -1.0
	var other_dim := -1.0
	for entry in inter._arc_entries:
		var d_val := float((entry["ribbon_mat"] as ShaderMaterial).get_shader_parameter("dim_factor"))
		if str(entry["event_type"]) == "raid":
			matched_dim = d_val
		elif not bool(entry["is_intention"]):
			other_dim = d_val
	r._assert(matched_dim > 1.2 and other_dim > 0.0 and other_dim < 0.25, "Spotlight brightens matched interaction (%.2f) and dims non-matching arcs (%.2f)" % [matched_dim, other_dim])
	inter.clear_spotlight_event()
	inter.replay_single_event({"type": "walled_union", "from_hex": "-1,0", "to_hex": "1,0", "actor_name": i_a.name, "target_name": i_b.name})
	r._assert(not inter._temp_spotlight_entry.is_empty(), "replay_single_event spawns immediate temporary spotlight arc")

	# Regression: vassal spotlight + clear_spotlight_event() + _process(0.1) leaks 0 temp nodes & reset_world_state() clears spotlight/replay (BUG-P1-30)
	for _vc in range(3):
		inter.set_spotlight_event("-1,0", "1,0", "vassal")
		inter._process(0.1)
		inter.clear_spotlight_event()
		inter._process(0.1)
	inter.replay_single_event({"type": "vassal", "from_hex": "-1,0", "to_hex": "1,0", "from_deme": i_a.id, "to_deme": i_b.id})
	inter._process(0.1)
	inter.clear_spotlight_event()
	inter._process(0.1)
	r._assert(
		inter._temp_spotlight_entry.is_empty() and inter._spotlight_temp_root.get_child_count() == 0,
		"Vassal spotlight + clear_spotlight_event + _process(0.1) leaves zero leaked spotlight nodes"
	)

	inter.set_spotlight_event("-1,0", "1,0", "raid")
	inter.reset_world_state()
	r._assert(
		not inter._spotlight_active and inter._last_replay_sig == "" and inter._temp_spotlight_entry.is_empty() and inter._arc_entries.is_empty(),
		"BUG-P1-30: EvoInteractions3D.reset_world_state() clears active spotlight, replay signature, and entries"
	)

	# Regression: bidirectional mutual trade pair deduplicates to 1 golden corridor (2 opposing carts, not 4)
	st_int.turn_events = [
		{"type": "trade", "from_hex": "-1,0", "to_hex": "1,0", "from_deme": i_a.id, "to_deme": i_b.id, "actor_name": i_a.name, "target_name": i_b.name, "magnitude": 20.0, "casualties": 0, "mutual": true},
		{"type": "trade", "from_hex": "1,0", "to_hex": "-1,0", "from_deme": i_b.id, "to_deme": i_a.id, "actor_name": i_b.name, "target_name": i_a.name, "magnitude": 20.0, "casualties": 0, "mutual": true}
	]
	st_int.last_turn_events = st_int.turn_events.duplicate(true)
	inter.rebuild(st_int, i_a.id, false)
	var trade_arcs := inter._arc_entries.filter(func(e: Dictionary) -> bool: return str(e["event_type"]) == "trade" and not bool(e["is_intention"]))
	r._assert(
		trade_arcs.size() == 1 and (trade_arcs[0]["units"] as Array).size() == 2,
		"Mutual trade A<->B deduplicates to 1 Layer-2 corridor with 2 opposing carts"
	)
	inter.free()

	# 9. Real scenes/main.tscn boot: EvoCameraController, EvoWorldRenderer & EvoWorldLabelsOverlay
	var main := _boot_main_scene(r)
	main.hud._set_startup_blocked(false)
	r._assert(main.camera is EvoCameraController and main.world_renderer is EvoWorldRenderer and main.labels_overlay is EvoWorldLabelsOverlay and main.hud is EvoMainHud, "scenes/main.tscn boots full 3D Diorama + LabelsOverlay + Obsidian Atlas HUD tree")
	main.camera.apply_preset("low", true)
	var p_low := main.camera.get_pitch_deg()
	main.camera.apply_preset("tactical", true)
	var p_tac := main.camera.get_pitch_deg()
	main.camera.set_yaw(0.6, true)
	main.camera.apply_preset("reset_orbit", true)
	main.camera.focus_world_pair(Vector3(-2.0, 0.5, 0.0), Vector3(2.0, 0.5, 0.0))
	r._assert(is_equal_approx(p_low, 30.0) and is_equal_approx(p_tac, 58.0) and is_equal_approx(main.camera.get_yaw(), EvoCameraController.DEFAULT_YAW), "EvoCameraController applies low/tactical/reset_orbit presets and focus_world_pair cleanly")
	var label_data := main.world_renderer.get_settlement_label_data()
	r._assert(label_data.size() == main.world_state.demes.size() and label_data[0].has("action_tag") and label_data[0].has("food_ratio"), "EvoWorldRenderer.get_settlement_label_data provides structured Layer 3 nameplate payloads")

	var rect_exp := main.labels_overlay._compute_safe_rect(Vector2(1600.0, 960.0))
	main.hud.inspector_panel.set_collapsed(true)
	var rect_col := main.labels_overlay._compute_safe_rect(Vector2(1600.0, 960.0))
	r._assert(rect_col.size.x > rect_exp.size.x + 250.0, "EvoWorldLabelsOverlay expands safe viewport rect when right inspector collapses")
	var placed_a := main.labels_overlay._place_non_overlapping(Vector2(400, 400), Vector2(150, 36), rect_col, [])
	var placed_b := main.labels_overlay._place_non_overlapping(Vector2(400, 400), Vector2(150, 36), rect_col, [placed_a.grow(4.0)])
	r._assert(placed_b.size != Vector2.ZERO and not placed_a.intersects(placed_b), "EvoWorldLabelsOverlay de-overlap algorithm separates colliding label rects cleanly")
	main.free()


static func _test_obsidian_atlas_hud_and_modals(r) -> void:
	print("-- Testing Obsidian Atlas HUD, Semantic Palette, Widgets, Zero Popup Overlap & Modals --")

	# 1. EvoVisualPalette 49+ semantic interaction palette coverage & EvoUiStyle delegation
	r._assert(EvoVisualPalette.INTERACTION_META.size() >= 49, "EvoVisualPalette.INTERACTION_META defines >= 49 semantic interaction types (has %d)" % EvoVisualPalette.INTERACTION_META.size())
	var all_events_styled := true
	for ev_type in EvoTypes.EVENT_TYPES:
		if not EvoVisualPalette.INTERACTION_META.has(ev_type) or EvoUiStyle.get_interaction_tag(ev_type) == "EVT":
			all_events_styled = false
			break
	r._assert(all_events_styled, "Every canonical event type in EvoTypes.EVENT_TYPES has explicit color, category, and 3-char tag in EvoVisualPalette/EvoUiStyle")

	# Defense posture & village tier formatting in ES & EN
	for p_case in [
		["open_harvest", "Cosecha abierta", "Open harvest"],
		["patrol_fields", "Patrullando cultivos", "Patrolling fields"],
		["mobilized_garrison", "Guarnición movilizada", "Mobilized garrison"]
	]:
		r._assert(
			EvoUiStyle.get_defense_posture_label(p_case[0], "es").contains(p_case[1])
			and EvoUiStyle.get_defense_posture_label(p_case[0], "en").contains(p_case[2]),
			"EvoUiStyle.get_defense_posture_label formats '%s' in ES & EN" % p_case[0]
		)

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
			"EvoUiStyle.get_village_tier_label matches Deme.get_village_tier() for tier %d" % int(tc["tier"])
		)

	# 2. All 6 EvoUiWidgets custom widgets
	var w_bipolar := EvoUiWidgets.BipolarBar.new()
	w_bipolar.set_data(0.65, "Trust", "+0.65")
	var w_pill := EvoUiWidgets.StatusPill.new()
	w_pill.set_status("PACT", EvoUiStyle.STATUS_OK, "diplomacy")
	var w_kpi := EvoUiWidgets.KpiCard.new()
	w_kpi.set_kpi("Population", "240", "+12", EvoUiStyle.STATUS_OK, 80.0, EvoUiStyle.ACCENT_BRASS, "III")
	var w_glyph := EvoUiWidgets.VectorGlyph.new("forge", EvoUiStyle.ACCENT_GOLD_BRIGHT, 18.0)
	var w_spark := EvoUiWidgets.SparkChart.new()
	w_spark.set_series([{"name": "A", "color": EvoUiStyle.STATUS_OK, "values": PackedFloat32Array([100.0, 140.0, 180.0])}], PackedStringArray(["G0", "G1", "G2"]))
	var w_vec := EvoUiWidgets.BipolarVectorChart.new()
	w_vec.set_vector(EvoTypes.BiophysicalVector.new(0.2, 0.4, -0.1, 0.3, 0.5, 0.25), "en")
	var w_icon_btn := EvoUiWidgets.make_icon_button("settings", "Settings", "ghost")
	EvoUiWidgets.set_icon_button_variant(w_icon_btn, "active")
	r._assert(
		is_equal_approx(w_bipolar.value, 0.65)
		and w_kpi.value_label.text == "240"
		and w_glyph.glyph_name == "forge"
		and w_spark.series.size() == 1
		and is_equal_approx(w_vec.vector.social_cohesion, 0.5),
		"All 6 EvoUiWidgets custom controls instantiate and bind state cleanly"
	)
	for wn in [w_bipolar, w_pill, w_kpi, w_glyph, w_spark, w_vec, w_icon_btn]:
		wn.free()

	# 3. Boot full app scene and verify all 27 EvoMainHud signals
	var main := _boot_main_scene(r)
	var hud: EvoMainHud = main.hud
	var expected_signals: Array[String] = [
		"preset_selected", "matchup_changed", "matchup_reset_requested", "state_imported",
		"play_pause_toggled", "step_generation_requested", "speed_changed", "follow_events_toggled",
		"intentions_toggled", "language_changed", "settings_changed",
		"cognitive_settings_changed", "camera_preset_requested", "tool_changed",
		"sea_level_change_requested", "lens_changed", "interaction_filter_changed",
		"deme_selected", "hex_jump_requested", "lineage_highlight_requested",
		"inject_trait_requested", "catalog_item_saved", "chronicle_entry_hovered",
		"chronicle_entry_unhovered", "chronicle_entry_clicked", "quit_requested"
	]
	var missing_sigs: Array[String] = []
	for sig in expected_signals:
		if not hud.has_signal(sig):
			missing_sigs.append(sig)
	r._assert(expected_signals.size() == 26 and missing_sigs.is_empty(), "EvoMainHud exposes all 26 canonical signals including interaction_filter_changed")

	# 4. Single-Model Ollama Settings & Blocking Popups
	EvoUserSettings.config_path_override = ""
	r._assert(EvoUserSettings.get_config_dir() == OS.get_user_data_dir(), "Default config dir points to OS.get_user_data_dir()")
	EvoUserSettings.config_path_override = r._suite_cfg_path
	r._assert(EvoUserSettings.model == EvoUserSettings.DEFAULT_MODEL, "Default Ollama model is gemma4:e4b-it-qat")

	var test_cfg_path := ProjectSettings.globalize_path("user://test_evolution_settings.json")
	EvoUserSettings.config_path_override = test_cfg_path
	EvoUserSettings.model = "custom-chat:4b"
	EvoUserSettings.save_settings()
	EvoUserSettings.model = EvoUserSettings.DEFAULT_MODEL
	EvoUserSettings.load_settings()
	r._assert(EvoUserSettings.model == "custom-chat:4b", "Settings JSON round-trip preserves active Ollama model")
	hud.settings_modals.apply_model_update(main.world_state)
	hud.set_language("en")
	hud.settings_modals.refresh_model_selector({
		"probed": true,
		"probe_running": false,
		"status_revision": 2,
		"connected": true,
		"ready": true,
		"model_tag": "custom-chat:4b",
		"chat_models": ["gemma4:e4b-it-qat", "custom-chat:4b"],
		"missing_models": []
	})
	r._assert(hud.settings_modals._model_opt.item_count == 2 and str(hud.settings_modals._model_opt.get_item_metadata(hud.settings_modals._model_opt.selected)) == "custom-chat:4b", "Settings model dropdown populates installed chat models and selects active model")
	r._assert("custom-chat:4b" in hud.settings_modals._models_diag_lbl.text, "Settings diagnostic readout reflects active Ollama model")
	r._assert("custom-chat:4b" in hud.top_bar.settings_button.tooltip_text, "Top bar settings tooltip reflects active Ollama model")

	# Ollama offline & missing models blocking popups
	var quit_signals: Array[int] = [0]
	hud.quit_requested.connect(func() -> void: quit_signals[0] += 1)
	hud.settings_modals.show_ollama_offline_popup()
	r._assert(hud.settings_modals.is_ollama_modal_visible() and hud.settings_modals.is_startup_blocked(), "Ollama offline popup is visible and blocks startup")
	r._assert(hud.hotbar_dock.play_button.disabled and hud.hotbar_dock.step_button.disabled, "Play and Step buttons disabled while Ollama is offline")
	r._assert(not hud.settings_modals._modal_download_btn.visible, "Download button hidden when Ollama is offline")
	var blocked_gen := main.world_state.generation
	main.step_generation()
	r._assert(main.world_state.generation == blocked_gen, "Simulation cannot advance generation while startup is blocked")
	hud.settings_modals.dismiss_ollama_modal()
	r._assert(not hud.settings_modals.is_ollama_modal_visible() and quit_signals[0] == 1, "Dismissing Ollama offline popup emits quit_requested")

	hud.settings_modals.show_missing_models_popup(["missing-chat:4b"])
	r._assert(hud.settings_modals.is_ollama_modal_visible() and "missing-chat:4b" in hud.settings_modals._modal_desc_lbl.text, "Missing models popup lists missing model tags")
	hud.settings_modals.dismiss_ollama_modal()
	r._assert(not hud.settings_modals.is_ollama_modal_visible() and quit_signals[0] == 2, "Dismissing missing models popup emits quit_requested")

	hud._set_startup_blocked(false)
	DirAccess.remove_absolute(test_cfg_path)
	EvoUserSettings.config_path_override = r._suite_cfg_path
	EvoUserSettings.model = EvoUserSettings.DEFAULT_MODEL
	hud.settings_modals.apply_model_update(main.world_state)

	# 5. Zero Popup Overlap invariant across all popovers & modals
	hud.top_bar.set_matchup_open(true)
	hud.top_bar.matchup_popover_toggled.emit(true)
	r._assert(hud.top_bar.is_matchup_open(), "Matchup popover opens")
	hud.stats_strip.set_chart_open(true)
	hud.stats_strip.chart_toggled.emit(true)
	r._assert(hud.stats_strip.is_chart_open() and not hud.top_bar.is_matchup_open(), "Zero Popup Overlap: opening chart drawer closes matchup popover")
	hud._on_settings_toggled()
	r._assert(hud.settings_modals.is_settings_open() and not hud.stats_strip.is_chart_open(), "Zero Popup Overlap: opening settings popover closes chart drawer")
	hud.hotbar_dock.set_legend_open(true)
	hud.hotbar_dock.legend_toggled.emit(true)
	r._assert(hud.hotbar_dock.is_legend_open() and not hud.settings_modals.is_settings_open(), "Zero Popup Overlap: opening legend popover closes settings popover")
	hud.open_diplomacy_modal()
	r._assert(hud.diplomacy_modal.visible and not hud.hotbar_dock.is_legend_open(), "Zero Popup Overlap: opening Diplomacy modal closes floating popovers")
	hud.open_notebook_modal()
	r._assert(hud.notebook_modal.visible and not hud.diplomacy_modal.visible, "Zero Popup Overlap: opening Notebook modal closes Diplomacy modal")
	r._assert(hud.close_top_modal() and not hud.notebook_modal.visible, "close_top_modal() dismisses active top modal cleanly")

	# 6. Playback, Speed Cycle, Follow Events, Lenses, Interaction Filters & Terraform Tools
	r._assert(main.speed_index == 1 and EvoMainController.STEP_INTERVALS == [4.0, 2.0, 0.6], "Default speed_index == 1 with STEP_INTERVALS == [4.0, 2.0, 0.6]")
	hud.hotbar_dock.cycle_speed()
	r._assert(main.speed_index == 2, "Speed cycle advances to index 2 (0.6s)")
	hud.hotbar_dock.cycle_speed()
	r._assert(main.speed_index == 0, "Speed cycle wraps to index 0 (4.0s)")
	hud.hotbar_dock.cycle_speed()
	r._assert(main.speed_index == 1, "Speed cycle returns to index 1 (2.0s)")

	r._assert(not main.follow_events_enabled, "follow_events_enabled defaults to false")
	hud.hotbar_dock.follow_events_button.button_pressed = true
	r._assert(main.follow_events_enabled, "Hotbar follow_events_button enables main.follow_events_enabled")
	hud.hotbar_dock.follow_events_button.button_pressed = false
	r._assert(not main.follow_events_enabled, "Hotbar follow_events_button disables main.follow_events_enabled")

	for lens_id in ["food", "health", "diplomacy", "territory", "biome"]:
		hud.hotbar_dock.set_lens(lens_id, true)
		r._assert(main.world_renderer.active_lens == lens_id, "Hotbar lens switch updates world_renderer.active_lens to '%s'" % lens_id)

	for filter_id in ["conflict", "diplomacy", "economy", "ecology", "all"]:
		hud.set_interaction_filter(filter_id)
		r._assert(main.world_renderer.interaction_filter == filter_id, "HUD interaction_filter_changed wires '%s' to EvoWorldRenderer" % filter_id)

	# Environmental tools via Hotbar Dock & MainController
	main.world_state.selective_pressure_points = 100
	hud.hotbar_dock.set_tool("set_biome", "tundra", true)
	main._on_world_hex_clicked("0,0", MOUSE_BUTTON_LEFT)
	r._assert((main.world_state.cells["0,0"] as EvoTypes.HexCell).biome == "tundra", "Terraform set_biome applies cleanly via hotbar dock + main controller")
	hud.hotbar_dock.set_tool("adjust_altitude", "raise", true)
	var alt_before := (main.world_state.cells["0,0"] as EvoTypes.HexCell).altitude
	main._on_world_hex_clicked("0,0", MOUSE_BUTTON_LEFT)
	r._assert((main.world_state.cells["0,0"] as EvoTypes.HexCell).altitude > alt_before, "Terraform adjust_altitude raises hex altitude")
	var sea_before := main.world_state.sea_level
	main._on_sea_level_change_requested(0.05)
	r._assert(is_equal_approx(main.world_state.sea_level, sea_before + 0.05), "Sea level adjustment applies cleanly")
	hud.hotbar_dock.select_hotbar_slot(0)

	# 7. Four-Realms Multipolar HUD + 4-Tab EvoHudInspectorPanel + Pooled Zero-Churn Refresh
	main.load_preset("preset-four-realms")
	hud.set_language("en")
	main._on_language_changed("en")
	var ws: EvoTypes.WorldState = main.world_state
	r._assert(ws.demes.size() == 4, "preset-four-realms spawns 4 active realms")
	r._assert(hud.top_bar._chip_four_box.visible and not hud.top_bar._chip_duel_box.visible, "4-Realms preset switches Top Bar matchup chip to multipolar mode")
	r._assert(hud.stats_strip.get_visible_slot_count() == 4, "Stats Strip renders all 4 active faction slots in 4-Realms")

	# Enrich two realms with multi-hex union, rural hinterland, bilateral opinions, proposals, siege, casus belli, ethos, inbox & memory
	var d_keys := ws.demes.keys()
	var d0: EvoTypes.Deme = ws.demes[d_keys[0]]
	var d1: EvoTypes.Deme = ws.demes[d_keys[1]]
	_reset_savanna_board(ws)
	_place_deme(ws, d0, ["0,0", "1,0"], 320, 190.0)
	_place_deme(ws, d1, ["0,2"], 220, 150.0)
	_place_deme(ws, ws.demes[d_keys[2]], ["-2,2"], 150, 120.0)
	_place_deme(ws, ws.demes[d_keys[3]], ["2,-2"], 150, 120.0)
	d0.defense_tier = 2
	d0.defense_posture = "patrol_fields"
	d0.under_siege_turns = 2
	d0.besieged_by_id = d1.id
	d0.ethos = {"martial": 0.45, "mercantile": 0.80, "communal": -0.25}
	d0.last_reason = "Secure central delta grain corridor before drought"
	d0.current_plan = "Build alliance with canopy neighbors"
	d0.last_outcome = "Defended frontier granaries"
	d0.last_envoy_sent = "Hold the river crossing!"
	d0.inbox = [{"from_id": d1.id, "from_name": d1.name, "text": "Let us share the river trade!", "turn": 1}]
	d0.social_memory = ["T2: Signed trade pact with " + d1.name, "T1: Repelled border raid"]
	(ws.cells["-1,0"] as EvoTypes.HexCell).biome = "savanna"
	(ws.cells["-1,0"] as EvoTypes.HexCell).altitude = 0.45
	(ws.cells["-1,0"] as EvoTypes.HexCell).owner_deme_id = d0.id
	(ws.cells["-1,0"] as EvoTypes.HexCell).land_use = "crops"

	var rel01 := EvoRelations.record(ws, d0, d1, 0.45, "Border trade and treaty talks")
	if rel01.id_a == d0.id:
		rel01.opinion_a_to_b = 0.55
		rel01.opinion_b_to_a = -0.35
	else:
		rel01.opinion_a_to_b = -0.35
		rel01.opinion_b_to_a = 0.55
	rel01.sync_trust()
	rel01.pact_turns = 3
	rel01.vassal_of = d0.id
	rel01.vassal_turns = 4
	rel01.proposal_kind = "union"
	rel01.proposal_from = d1.id
	rel01.proposal_gen = ws.generation
	d0.casus_belli[d1.id] = 2

	main.world_renderer.set_world_state(ws)
	hud.set_world_state(ws)
	hud.select_deme(d0.id)
	hud.refresh(ws)

	var insp: EvoHudInspectorPanel = hud.inspector_panel
	r._assert(insp.get_deme_selector().item_count == 4, "Inspector village selector lists all 4 living settlements")
	r._assert("0,0) · (1,0" in insp._coords_lbl.text, "Inspector header displays all districts of multi-hex city")

	# Tab 1: Overview (multi-district count, rural defense posture, crisis chips)
	insp.set_tab("overview")
	r._assert("2 united districts" in insp._union_v_lbl.text and "Patrolling fields" in insp._posture_pill._label.text, "Inspector Overview tab displays united districts and rural defense posture")

	# Tab 2: Relations (alerts for siege/proposal/casus-belli, bilateral opinions, inbox, sent envoy, social memory)
	insp.set_tab("relations")
	r._assert(insp._alerts_card.visible, "Inspector Relations tab surfaces pending proposal, siege & casus belli alerts")
	var rel_texts: Array[String] = []
	_collect_label_texts(insp._sheet_relations, rel_texts)
	var joined_rel := "\n".join(rel_texts)
	r._assert("river trade" in joined_rel and "Hold the river crossing" in joined_rel and "T2" in joined_rel, "Inspector Relations tab displays incoming inbox, outgoing envoy & newest-first social memory")
	var ncard0: Dictionary = insp._neighbor_cards[0]
	var bar_us: EvoUiWidgets.BipolarBar = ncard0["bar_us"]
	var bar_them: EvoUiWidgets.BipolarBar = ncard0["bar_them"]
	r._assert(is_equal_approx(bar_us.value, 0.55) and is_equal_approx(bar_them.value, -0.35), "Inspector Relations card renders asymmetric bilateral opinions (us +0.55 / them -0.35)")
	var city_rel_lines := EvoHudInspectorPanel.build_deme_relations_lines(ws, "en", d0)
	var self_listed := city_rel_lines.any(func(item: Dictionary) -> bool: return str(item["deme_id"]) == d0.id)
	r._assert(not self_listed, "Multi-hex city excludes its own districts from neighbor relations")

	# Tab 3: Economy & Rural Hinterland
	insp.set_tab("economy")
	r._assert(insp._rural_card.visible and "1 / " in insp._rural_quota_pill._label.text and insp._rural_chips[0].visible, "Inspector Economy tab displays claimed rural hinterland quota and clickable crop chips")

	# Tab 4: Mind & Agency (3-axis ethos BipolarBars, reason, plan, outcome)
	insp.set_tab("mind")
	r._assert(
		is_equal_approx(insp._ethos_martial.value, 0.45)
		and is_equal_approx(insp._ethos_mercantile.value, 0.80)
		and is_equal_approx(insp._ethos_communal.value, -0.25),
		"Inspector Mind tab updates 3-axis ethos BipolarBars accurately"
	)
	r._assert("Secure central delta" in insp._delib_reason_lbl.text and "Build alliance" in insp._delib_plan_v_lbl.text, "Inspector Mind tab displays last_reason and current_plan")

	# Clicking secondary urban hex selects owning multi-hex Deme; clicking empty hex switches inspector to Economy tab
	main._on_world_hex_clicked("1,0", MOUSE_BUTTON_LEFT)
	r._assert(main.world_renderer.selected_deme_id == d0.id and hud.get_selected_deme_id() == d0.id, "Clicking secondary urban district (1,0) selects owning multi-hex Deme")
	var empty_hid := ""
	for hid in ws.cells.keys():
		if (ws.cells[hid] as EvoTypes.HexCell).deme_ids.is_empty():
			empty_hid = str(hid)
			break
	main._on_world_hex_clicked(empty_hid, MOUSE_BUTTON_LEFT)
	r._assert(main.world_renderer.selected_deme_id == "" and hud.get_selected_deme_id() == "" and insp._active_tab == "economy", "Clicking empty hex clears selected deme and switches inspector to Economy habitat tab")
	hud.select_deme(d0.id)

	# 8. Structured Collapsible Chronicle Feed (EvoHudBannersToasts) + Zero Widget Churn + Fast Refresh
	var feed: EvoHudBannersToasts = hud.banners_toasts
	r._assert(feed._row_pool.size() == EvoHudBannersToasts.POOL_SIZE, "EvoHudBannersToasts pre-allocates 30 pooled chronicle rows")
	for i in range(45):
		var ce := EvoTypes.ChronicleEntry.new()
		ce.id = "ce-test-%d" % i
		ce.generation = (i / 5) + 1
		ce.event_type = "trade" if i % 3 == 0 else ("raid" if i % 3 == 1 else "cultural_schism")
		ce.hex_id = d0.hex_id
		ce.target_hex_id = d1.hex_id
		ce.deme_id = d0.id
		ce.target_deme_id = d1.id
		ce.actor_name = d0.name
		ce.target_name = d1.name
		ce.title = "Chronicle Event %d" % i
		ce.reason = "Strategic reason %d" % i
		ce.causal_explanation = "Causal trace %d" % i
		ws.chronicle.append(ce)
	ws.turn_events = [
		{"type": "raid", "from_hex": d0.hex_id, "to_hex": d1.hex_id, "from_deme": d0.id, "to_deme": d1.id, "actor_name": d0.name, "target_name": d1.name, "magnitude": 14.0, "casualties": 8}
	]
	ws.last_turn_events = ws.turn_events.duplicate(true)
	hud.refresh(ws)
	r._assert(feed.get_visible_entry_count() == EvoHudBannersToasts.POOL_SIZE, "Chronicle feed fills up to POOL_SIZE structured rows")

	feed.set_collapsed(true)
	r._assert(feed.is_collapsed() and not feed._feed_body_vbox.visible, "Chronicle feed collapses cleanly")
	feed.set_collapsed(false)
	r._assert(not feed.is_collapsed() and feed._feed_body_vbox.visible, "Chronicle feed expands cleanly")

	# Milestone banner shows once per macro_outcome_type and does not re-open when closed
	ws.macro_outcome_type = "ecological_equilibrium"
	ws.macro_outcome_title = "Equilibrium Reached"
	ws.macro_outcome_summary = "Populations stabilized."
	hud.refresh(ws)
	r._assert(feed._milestone_banner.visible, "Milestone banner appears when macro_outcome_type is first set")
	feed._milestone_banner.visible = false
	hud.refresh(ws)
	r._assert(not feed._milestone_banner.visible, "Dismissed milestone banner stays closed across subsequent refreshes")
	feed.show_toast("Test notification", EvoUiStyle.STATUS_OK)
	r._assert(feed._toast_pill.visible, "Toast pill displays notification cleanly")

	# Verify Zero Widget Churn & Fast Pooled hud.refresh()
	var pool0_id := (feed._row_pool[0]["panel"] as PanelContainer).get_instance_id()
	var ncard0_id := (insp._neighbor_cards[0]["panel"] as PanelContainer).get_instance_id()
	var t0 := Time.get_ticks_usec()
	for _ri in range(5):
		ws.generation += 1
		hud.refresh(ws)
	var avg_refresh_ms := float(Time.get_ticks_usec() - t0) / 5000.0
	r._assert((feed._row_pool[0]["panel"] as PanelContainer).get_instance_id() == pool0_id and (insp._neighbor_cards[0]["panel"] as PanelContainer).get_instance_id() == ncard0_id, "Pooled Chronicle & Inspector preserve exact widget instances across refreshes")
	r._assert(avg_refresh_ms < 15.0, "Pooled Obsidian Atlas hud.refresh() stays fast (< 15 ms headless; got %.2f ms)" % avg_refresh_ms)

	# 9. EvoDiplomacyModal (3 tabs, 5 matrix filters & focus/select signals)
	var dip_focus_hits: Array[int] = [0]
	var dip_select_hits: Array[int] = [0]
	hud.diplomacy_modal.focus_pair_requested.connect(func(_f, _t, _e, _rsn) -> void: dip_focus_hits[0] += 1)
	hud.diplomacy_modal.select_deme_requested.connect(func(_did, _hid) -> void: dip_select_hits[0] += 1)
	hud.open_diplomacy_modal()
	r._assert(hud.diplomacy_modal.visible and hud.diplomacy_modal._tab_bar.tab_count == 3, "EvoDiplomacyModal opens cleanly with 3 tabs")
	for mf in EvoDiplomacyModal.MATRIX_FILTERS:
		hud.diplomacy_modal.set_matrix_filter(mf)
		r._assert(hud.diplomacy_modal._matrix_filter == mf, "EvoDiplomacyModal switches Relations Matrix filter to '%s'" % mf)
	hud.diplomacy_modal.set_matrix_filter("all")
	r._assert(hud.diplomacy_modal._matrix_list_vbox.get_child_count() >= 1, "Diplomacy Matrix renders active bilateral relation rows")
	hud.diplomacy_modal.set_active_tab(1)
	r._assert(hud.diplomacy_modal._interactions_page.visible and hud.diplomacy_modal._interactions_list_vbox.get_child_count() >= 1, "Diplomacy Tab 2 renders active turn interactions")
	hud.diplomacy_modal.set_active_tab(2)
	r._assert(hud.diplomacy_modal._standings_page.visible and hud.diplomacy_modal._standings_vbox.get_child_count() >= 1, "Diplomacy Tab 3 renders faction standings")
	hud.diplomacy_modal._emit_focus_pair(d0.hex_id, d1.hex_id, "pact", "Inspect pact")
	r._assert(dip_focus_hits[0] == 1 and not hud.diplomacy_modal.visible, "EvoDiplomacyModal focus_pair_requested emits and closes modal")
	hud.open_diplomacy_modal()
	hud.diplomacy_modal._emit_select_deme(d1.id, d1.hex_id)
	r._assert(dip_select_hits[0] == 1 and not hud.diplomacy_modal.visible, "EvoDiplomacyModal select_deme_requested emits and closes modal")

	# Regression: KEY_D must not block WASD by opening diplomacy; KEY_G opens diplomacy
	var key_d := InputEventKey.new()
	key_d.keycode = KEY_D
	key_d.pressed = true
	main._unhandled_key_input(key_d)
	r._assert(not hud.diplomacy_modal.visible, "Bare KEY_D does not open Diplomacy modal (WASD camera panning preserved)")
	var key_g := InputEventKey.new()
	key_g.keycode = KEY_G
	key_g.pressed = true
	main._unhandled_key_input(key_g)
	r._assert(hud.diplomacy_modal.visible, "KEY_G opens Diplomacy modal cleanly")
	hud.diplomacy_modal.close_modal()

	# Regression: Spanish localization of rel.proposal_kind, Faction Standings non-truncated headers, and compact strategy tags
	hud.set_language("es")
	hud.open_diplomacy_modal()
	hud.diplomacy_modal.set_active_tab(0)
	var dip_es_texts: Array[String] = []
	_collect_label_texts(hud.diplomacy_modal._matrix_list_vbox, dip_es_texts)
	var joined_dip_es := "\n".join(dip_es_texts)
	r._assert(
		"Unión" in joined_dip_es and not ("(union)" in joined_dip_es),
		"EvoDiplomacyModal localizes rel.proposal_kind in Spanish ('Unión', not raw 'union')"
	)
	var prev_prop_kind := rel01.proposal_kind
	rel01.proposal_kind = "tribute"
	rel01.proposal_amount = 35.0
	hud.diplomacy_modal.refresh(ws, "es")
	var dip_trib_texts: Array[String] = []
	_collect_label_texts(hud.diplomacy_modal._matrix_list_vbox, dip_trib_texts)
	var joined_dip_trib := "\n".join(dip_trib_texts)
	r._assert(
		"Tributo" in joined_dip_trib and not ("(tribute)" in joined_dip_trib),
		"EvoDiplomacyModal localizes tribute proposal_kind in Spanish ('Tributo', not raw 'tribute')"
	)
	rel01.proposal_kind = prev_prop_kind
	hud.diplomacy_modal.set_active_tab(2)
	var standings_hdr := (hud.diplomacy_modal._standings_vbox.get_child(0) as PanelContainer).get_child(0) as HBoxContainer
	var any_hdr_clipped := false
	for ch in standings_hdr.get_children():
		var hl := ch as Label
		var f: Font = hl.get_theme_font("font")
		var fs: int = hl.get_theme_font_size("font_size")
		if f.get_string_size(hl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > hl.custom_minimum_size.x + 0.5:
			any_hdr_clipped = true
			break
	r._assert(not any_hdr_clipped, "Diplomacy Faction Standings headers fit cleanly without ellipsis truncation in Spanish")
	hud.diplomacy_modal.close_modal()
	r._assert(
		EvoHudStatsStrip._short_strategy_name("strat-cooperation", "Alianza Cooperativa", true, "es") == "Alian"
		and EvoHudStatsStrip._short_strategy_name("strat-expansion", "Expansión", true, "es") == "Expan"
		and EvoHudStatsStrip._short_strategy_name("strat-trade", "Mercaderes", true, "es") == "Merc"
		and EvoHudStatsStrip._short_strategy_name("strat-war", "Horda", true, "es") == "Horda"
		and EvoHudStatsStrip._short_strategy_name("strat-innovation", "Tecnocracia", true, "es") == "Tecno"
		and EvoHudStatsStrip._short_strategy_name("strat-cooperation", "Cooperative Alliance", true, "en") == "Coop"
		and EvoHudStatsStrip._short_strategy_name("strat-trade", "Mercantile Guild", true, "en") == "Trade",
		"EvoHudStatsStrip compact strategy tags localize cleanly in Spanish and English"
	)
	hud.set_language("en")

	# 10. Upgraded EvoNotebookModal (5 filters, live search, settlement filter, pagination & spotlight jump)
	var nb_clicks: Array[int] = [0]
	hud.notebook_modal.entry_clicked.connect(func(_f, _t, _e, _rsn) -> void: nb_clicks[0] += 1)
	hud.open_notebook_modal()
	r._assert(hud.notebook_modal.FILTER_KEYS == ["all", "conflict", "diplomacy", "economy", "ecology"], "EvoNotebookModal uses 5 Obsidian Atlas semantic category filters")
	# 45+ entries exceed PAGE_SIZE (40) -> Load More button present at end of _cards_vbox
	var has_load_more := hud.notebook_modal._cards_vbox.get_child_count() > 0 and hud.notebook_modal._cards_vbox.get_child(hud.notebook_modal._cards_vbox.get_child_count() - 1) is Button
	r._assert(has_load_more, "EvoNotebookModal paginates > PAGE_SIZE (40) entries with a Load More button")
	hud.notebook_modal._on_load_more_pressed()
	r._assert(hud.notebook_modal._display_limit == EvoNotebookModal.PAGE_SIZE * 2, "Load More increases Notebook display limit by PAGE_SIZE")
	hud.notebook_modal.set_filter("ecology")
	r._assert(hud.notebook_modal._cards_vbox.get_child_count() >= 1, "Notebook 'ecology' filter surfaces cultural_schism entries")
	hud.notebook_modal.set_search_query("Event 44")
	r._assert("1" in hud.notebook_modal._count_pill._label.text, "Notebook live search narrows chronicle results accurately")
	hud.notebook_modal.set_search_query("")
	hud.notebook_modal.set_filter("all")
	hud.notebook_modal.set_settlement_filter(d0.id)
	r._assert(hud.notebook_modal._cards_vbox.get_child_count() >= 1, "Notebook settlement filter narrows entries to selected deme")
	hud.notebook_modal._on_jump_pressed(d0.hex_id, d1.hex_id, d0.id, "raid", "Test jump")
	r._assert(nb_clicks[0] == 1 and not hud.notebook_modal.visible, "Notebook View-on-Map emits entry_clicked spotlight and closes modal")

	# 11. Zoomable EvoTreeModal (zoom presets, fit_to_view, cultural_schism & village jump)
	var schism_lin := EvoTypes.LineageNode.new()
	schism_lin.id = "lin-obsidian-schism"
	schism_lin.name = "Schism Branch"
	schism_lin.parent_id = d0.lineage_id
	schism_lin.founded_generation = 9
	schism_lin.founder_hex_id = d0.hex_id
	schism_lin.divergence_reason = "cultural_schism"
	schism_lin.color = "#a855f7"
	ws.lineage_tree[schism_lin.id] = schism_lin
	var tree_jumps: Array[int] = [0]
	hud.tree_modal.jump_to_hex_requested.connect(func(_h, _d) -> void: tree_jumps[0] += 1)
	# Regression: transient tiny layout size must not prematurely lock zoom at 0.45; realistic settled size centers cleanly at >= 0.70
	hud.tree_modal._ready()
	hud.tree_modal._canvas.size = Vector2.ZERO
	hud.open_tree_modal(d0.lineage_id)
	r._assert(hud.tree_modal._canvas._pending_fit, "EvoTreeModal defers auto-fit when canvas size is not yet laid out")
	hud.tree_modal._canvas.size = Vector2(60.0, 50.0)
	r._assert(hud.tree_modal._canvas._pending_fit, "EvoTreeModal ignores transient tiny resize (< 200x150) instead of locking at 45% zoom")
	hud.tree_modal._canvas.size = Vector2(700.0, 597.0)
	hud.tree_modal._fit_after_layout()
	var tree_center_scr: Vector2 = hud.tree_modal._canvas._content_bounds().get_center() * hud.tree_modal._canvas.zoom + hud.tree_modal._canvas.pan_offset
	r._assert(
		hud.tree_modal._canvas.zoom >= 0.70 and hud.tree_modal._canvas.zoom <= 1.25
		and tree_center_scr.distance_to(hud.tree_modal._canvas.size * 0.5) < 1.0,
		"EvoTreeModal.open_modal() frames lineage tree centered at reasonable zoom (%.2f)" % hud.tree_modal._canvas.zoom
	)
	hud.tree_modal.set_zoom(1.25)
	r._assert(is_equal_approx(hud.tree_modal._canvas.zoom, 1.25), "EvoTreeModal zoom preset updates canvas zoom to 1.25")
	hud.tree_modal.set_zoom(0.75)
	r._assert(is_equal_approx(hud.tree_modal._canvas.zoom, 0.75), "EvoTreeModal zoom preset updates canvas zoom to 0.75")
	var has_village_btn := false
	for child in hud.tree_modal._detail_vbox.get_children():
		if child is Button and d0.name in (child as Button).text:
			has_village_btn = true
			break
	r._assert(has_village_btn, "EvoTreeModal renders active villages as clickable jump buttons")
	hud.tree_modal._on_village_jump_pressed(d0.hex_id, d0.id)
	r._assert(tree_jumps[0] == 1 and not hud.tree_modal.visible, "EvoTreeModal village jump emits jump_to_hex_requested and closes modal")

	# 12. Upgraded EvoLabModal (BipolarVectorChart, preserved trait checks & ThermoThresholdOverlay C_req)
	hud.open_lab_modal()
	var lab: EvoLabModal = hud.lab_modal
	lab._switch_tab("strategy")
	lab._start_new_item()
	(lab.strategy_trait_checks["bio-thermal-tolerance"] as CheckBox).button_pressed = true
	(lab.strategy_trait_checks["bio-social-instinct"] as CheckBox).button_pressed = true
	lab.refresh(ws)
	r._assert(
		(lab.strategy_trait_checks["bio-thermal-tolerance"] as CheckBox).button_pressed
		and (lab.strategy_trait_checks["bio-social-instinct"] as CheckBox).button_pressed,
		"EvoLabModal.refresh() preserves checked strategy traits"
	)
	r._assert(lab.strategy_vector_chart != null and lab.strategy_vector_chart is EvoUiWidgets.BipolarVectorChart, "EvoLabModal strategy tab embeds BipolarVectorChart preview")

	lab._switch_tab("biological")
	lab._start_new_item()
	(lab.sliders["extraction_efficiency"] as HSlider).value = 0.90
	(lab.sliders["spatial_mobility"] as HSlider).value = 0.80
	(lab.sliders["metabolic_cost"] as HSlider).value = 0.0
	lab._update_thermodynamics_preview()
	var thermo_ov: EvoLabTraitTab.ThermoThresholdOverlay = lab._thermo_overlay as EvoLabTraitTab.ThermoThresholdOverlay
	r._assert(thermo_ov != null and thermo_ov.c_req > 0.5 and not thermo_ov.is_balanced, "EvoLabModal ThermoThresholdOverlay tracks C_req threshold and detects thermodynamic deficit")
	lab._auto_balance_vector()
	r._assert(thermo_ov.is_balanced and thermo_ov.c_actual >= thermo_ov.c_req - 0.01, "EvoLabModal auto-balance raises C_actual to meet C_req threshold")
	lab.close_modal()

	main.free()


static func _test_domain_regressions_and_stats(r) -> void:
	print("-- Testing Domain Regressions, Disused Connections, Rural Quota, Stats History & Sprites --")

	# 1. All 10 Hotbar VectorGlyph tool icons render cleanly with zero legacy pixel_art_gen / assets/sprites dependencies (BUG-P0-01 + BUG-P1-23)
	var hotbar_check := EvoHudHotbarDock.new()
	hotbar_check.setup("en")
	var expected_tool_glyphs: Array[String] = [
		"tool_inspect", "tool_tropical", "tool_savanna", "tool_arid", "tool_tundra",
		"tool_raise", "tool_lower", "tool_enrich", "tool_deplete", "tool_sealevel"
	]
	var seen_glyphs: Dictionary = {}
	for i in range(hotbar_check._slot_glyphs.size()):
		var g: EvoUiWidgets.VectorGlyph = hotbar_check._slot_glyphs[i]
		if g != null and g.glyph_name == expected_tool_glyphs[i]:
			seen_glyphs[g.glyph_name] = true
	r._assert(
		hotbar_check._slot_glyphs.size() == 10 and seen_glyphs.size() == 10,
		"All 10 hotbar slots render distinct EvoUiWidgets.VectorGlyph tool icons (BUG-P1-23)"
	)
	r._assert(
		not FileAccess.file_exists(ProjectSettings.globalize_path("res://src/world/pixel_art_gen.gd"))
		and not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("res://assets/sprites")),
		"Legacy 2D sprite generator and res://assets/sprites/ directory are completely retired (BUG-P0-01)"
	)
	hotbar_check.free()

	# 2. Core utility & thermodynamic regressions
	r._assert(EvoTypes.strip_migration_suffix("deme-rift-west") == "deme-rift-west", "strip_migration_suffix preserves root ID")
	r._assert(EvoTypes.strip_migration_suffix("deme-rift-west-m3-0_0") == "deme-rift-west", "strip_migration_suffix strips migration suffix")
	r._assert(EvoTypes.strip_migration_suffix("deme-rift-west-w2") == "deme-rift-west", "strip_migration_suffix strips warband suffix")

	var mountain_cell := EvoTypes.HexCell.new()
	mountain_cell.id = "0,1"
	mountain_cell.biome = "mountain"
	mountain_cell.altitude = 0.88
	mountain_cell.carrying_capacity = 100.0
	r._assert(not EvoActionMenu.is_passable(mountain_cell), "EvoActionMenu.is_passable rejects mountain barrier > 0.85")

	var high_vec := EvoTypes.BiophysicalVector.new(0.0, 1.0, 0.30, 1.0, 1.0, 0.0)
	var balanced_high := EvoThermodynamics.validate_and_balance_thermodynamics(high_vec, false)
	var balanced_eval := EvoThermodynamics.evaluate_thermodynamics(balanced_high)
	r._assert(
		is_equal_approx(balanced_high.metabolic_cost, 1.0)
		and is_equal_approx(balanced_high.ecological_impact, -0.20)
		and bool(balanced_eval["is_balanced"]),
		"validate_and_balance_thermodynamics caps metabolic_cost at 1.0 and sets ecological_impact == -0.20 with is_balanced == true"
	)

	# 3. Disused connections aging lifecycle
	var life_state := EvoPresets.create_preset_world("preset-finite-island", "es")
	var ld1: EvoTypes.Deme = life_state.demes["deme-island-1"]
	var ld2: EvoTypes.Deme = life_state.demes["deme-island-2"]
	_reset_savanna_board(life_state)
	_place_deme(life_state, ld1, ["0,0"], 120, 120.0)
	_place_deme(life_state, ld2, ["1,0"], 120, 120.0)
	var coop_fl := EvoTypes.HexEdgeFlow.new()
	coop_fl.from_hex_id = "0,0"
	coop_fl.to_hex_id = "1,0"
	coop_fl.flow_type = "cooperate"
	coop_fl.from_deme_id = ld1.id
	coop_fl.to_deme_id = ld2.id
	life_state.active_flows.append(coop_fl)
	EvoEnvPhase.run_environmental_phase(life_state, "es")
	r._assert(life_state.disused_connections.size() == 1 and int(life_state.disused_connections[0].get("age", -1)) == 0, "Active friendly flow recorded into disused_connections with age 0")
	ld1.chosen_action = EvoActionMenu.option("raid", ld2.id)
	ld2.domestic_action = "forage"
	ld2.chosen_action = EvoActionMenu.option("none")
	EvoBiophysPhase.run_biophysical_phase(life_state, "es")
	r._assert(life_state.disused_connections.size() == 1 and int(life_state.disused_connections[0].get("age", 0)) == 1, "Severed friendly flow ages to 1 in biophys_phase")

	# 4. max_rural quota drop enforcement & rural preservation on settle
	var st_quota := EvoPresets.create_preset_world("preset-rift-savanna", "en")
	_reset_savanna_board(st_quota)
	var q_d: EvoTypes.Deme = st_quota.demes["deme-rift-west"]
	var q_o: EvoTypes.Deme = st_quota.demes["deme-rift-east"]
	_place_deme(st_quota, q_d, ["0,0"], 400, 200.0)
	_place_deme(st_quota, q_o, ["0,4"], 120, 120.0)
	q_d.defense_tier = 2
	for nid in HexMath.get_neighbor_ids(0, 0, st_quota.cells):
		var nc: EvoTypes.HexCell = st_quota.cells[nid]
		nc.biome = "savanna"
		nc.altitude = 0.45
		nc.current_resources = 500.0
	EvoRuralHinterland.claim_hinterlands(st_quota)
	var count_t4 := HexMath.get_neighbor_ids(0, 0, st_quota.cells).filter(func(nid: String) -> bool: return (st_quota.cells[nid] as EvoTypes.HexCell).owner_deme_id == q_d.id).size()
	r._assert(count_t4 == 4, "Tier 4 deme claims 4 rural hinterland hexes")
	q_d.population = 180
	q_d.defense_tier = 1
	EvoRuralHinterland.claim_hinterlands(st_quota)
	var count_t3 := HexMath.get_neighbor_ids(0, 0, st_quota.cells).filter(func(nid: String) -> bool: return (st_quota.cells[nid] as EvoTypes.HexCell).owner_deme_id == q_d.id).size()
	r._assert(q_d.get_village_tier() == 3 and count_t3 == 2, "Dropping to Tier 3 releases excess rural hexes down to 2")
	q_d.population = 70
	q_d.defense_tier = 0
	EvoRuralHinterland.claim_hinterlands(st_quota)
	var count_t1 := HexMath.get_neighbor_ids(0, 0, st_quota.cells).filter(func(nid: String) -> bool: return (st_quota.cells[nid] as EvoTypes.HexCell).owner_deme_id == q_d.id).size()
	r._assert(q_d.get_village_tier() == 1 and count_t1 == 0, "Dropping to Tier 1 releases all rural hexes")

	# 5. Seeded Ollama evaluation
	var st_pf := EvoPresets.create_preset_world("preset-rift-savanna", "es")
	EvoOllamaClient.clear_cache()
	var pf_w: EvoTypes.Deme = st_pf.demes["deme-rift-west"]
	pf_w.population = 150
	var pf_ext_key := "none"
	for opt in EvoActionMenu.build(pf_w, st_pf):
		if str(opt["key"]) != "none":
			pf_ext_key = str(opt["key"])
			break
	EvoOllamaClient.seed_deme_result(pf_w.id, {
		"chosen_action_key": pf_ext_key,
		"domestic_action": "intensify",
		"defense_posture": "patrol_fields",
		"reason": "Boost harvest while guarding borders.",
		"envoy": "",
		"plan": "Stabilize reserves."
	})
	EvoDecisionModel.evaluate_all_demes(st_pf, "es", false)
	r._assert(
		pf_w.last_reason == "Boost harvest while guarding borders."
		and pf_w.defense_posture == "patrol_fields"
		and pf_w.domestic_action == "intensify"
		and str(pf_w.chosen_action.get("key", "")) == pf_ext_key,
		"evaluate_all_demes applies seeded Ollama external action, domestic_action, posture & reason"
	)
	EvoOllamaClient.clear_cache()

	# 6. Multi-turn events validity, STATS_HISTORY_LIMIT cap & JSON round-trip
	var st_hist := EvoPresets.create_preset_world("preset-rift-savanna", "en", "strat-war", "strat-cooperation")
	var total_events := 0
	var all_valid := true
	for g_i in range(6):
		EvoOllamaClient.clear_cache()
		if g_i == 0 and st_hist.demes.has("deme-rift-west"):
			var dw: EvoTypes.Deme = st_hist.demes["deme-rift-west"]
			dw.energy_reserves = 200.0
			dw.domestic_action = "fortify"
			dw.chosen_action = EvoActionMenu.option("none")
		EvoTurnEngine.advance_generation(st_hist, "en")
		total_events += st_hist.turn_events.size()
		for ev in st_hist.turn_events:
			if not (str(ev["type"]) in EvoTypes.EVENT_TYPES) or not st_hist.cells.has(str(ev["from_hex"])) or not st_hist.cells.has(str(ev["to_hex"])):
				all_valid = false
				break
	r._assert(total_events > 0 and all_valid and st_hist.stats_history.size() == 6, "Multi-turn advance_generation emits valid turn_events and stats_history snapshots")

	for g_idx in range(20, 20 + EvoTypes.STATS_HISTORY_LIMIT + 15):
		st_hist.generation = g_idx
		EvoWorldStats.record_turn_stats(st_hist)
	r._assert(st_hist.stats_history.size() == EvoTypes.STATS_HISTORY_LIMIT, "record_turn_stats caps stats_history at STATS_HISTORY_LIMIT")

	var sd: EvoTypes.Deme = st_hist.demes.values()[0]
	sd.infection_turns = 2
	sd.immunity_turns = 5
	sd.last_food_intake = 42.5
	sd.last_food_need = 36.25
	sd.last_population_delta = -7
	var restored := EvoTypes.WorldState.from_dict(JSON.parse_string(JSON.stringify(st_hist.to_dict())) as Dictionary)
	var rd: EvoTypes.Deme = restored.demes[sd.id]
	r._assert(
		restored.stats_history.size() == st_hist.stats_history.size()
		and rd.infection_turns == 2
		and rd.immunity_turns == 5
		and is_equal_approx(rd.last_food_intake, 42.5)
		and is_equal_approx(rd.last_food_need, 36.25)
		and rd.last_population_delta == -7,
		"WorldState JSON round-trip preserves stats_history and Deme health/vital fields"
	)


static func _mesh_has_valid_outward_normals(mesh: ArrayMesh) -> bool:
	if mesh == null or mesh.get_surface_count() == 0:
		return false
	var arrays := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	if verts.size() < 3 or verts.size() != norms.size():
		return false
	for n in norms:
		if not n.is_finite() or n.length() < 0.9:
			return false
	var center := mesh.get_aabb().get_center()
	var outward_flux := 0.0
	for i in range(0, verts.size() - 2, 3):
		var v0 := verts[i]
		var v1 := verts[i + 1]
		var v2 := verts[i + 2]
		var cw_area_n := (v2 - v0).cross(v1 - v0)
		var centroid := (v0 + v1 + v2) / 3.0
		outward_flux += (centroid - center).dot(cw_area_n)
	return outward_flux > 0.0


static func _test_clarity_and_stability_regressions(r) -> void:
	print("-- Testing Rift Framing, Climate/Flora Stability, Tactical 3D Interactions & Clarity Cues --")

	# 1. Rift Valley visibility & camera framing
	var rift_yaw := EvoCameraController.get_scenario_default_yaw("preset-rift-savanna")
	var realms_yaw := EvoCameraController.get_scenario_default_yaw("preset-four-realms")
	var darwin_yaw := EvoCameraController.get_scenario_default_yaw("preset-darwin-archipelago")
	r._assert(
		absf(rift_yaw - 0.5236) < 0.001
		and is_equal_approx(realms_yaw, 0.18)
		and is_equal_approx(darwin_yaw, 0.0),
		"EvoCameraController scenario default yaws frame Rift (+30 deg), Four Realms (0.18), and Darwin (0.0)"
	)
	r._assert(
		is_equal_approx(EvoCameraController.DEFAULT_PITCH_DEG, 55.0),
		"EvoCameraController.DEFAULT_PITCH_DEG is locked at 55.0"
	)

	var hm_cell := EvoTypes.HexCell.new()
	hm_cell.biome = "high_mountain"
	hm_cell.altitude = 0.88
	var hm_y := EvoWorldCoords.cell_top_y(hm_cell, 0.15)
	r._assert(
		hm_y >= 0.68 and hm_y <= 0.88 and hm_y < 0.90,
		"EvoWorldCoords.cell_top_y for high_mountain (alt=0.88) stays in zero-occlusion range 0.68..0.88 (< 0.90; got %.3f)" % hm_y
	)

	# 2. Wobble & climate stability
	var atmos := EvoWorldAtmosphere3D.new()
	var climate_cases := [
		["normal_wet_warm", "wet_warm", "normal"],
		["normal_dry_cold", "dry_cold", "normal"],
		["wet_bloom", "wet_warm", "wet_bloom"],
		["drought", "dry_cold", "drought"],
		["frost", "dry_cold", "frost"]
	]
	atmos.apply_climate("wet_warm", "normal", true)
	var base_sun_rot := atmos.sun_light.rotation_degrees
	var sun_rot_stable := true
	for cc in climate_cases:
		var season_id := str(cc[1])
		var weather_id := str(cc[2])
		atmos.apply_climate(season_id, weather_id, true)
		if atmos._resolve_preset_key(season_id, weather_id) != str(cc[0]) \
				or not atmos.sun_light.rotation_degrees.is_equal_approx(base_sun_rot):
			sun_rot_stable = false
			break
	r._assert(sun_rot_stable, "EvoWorldAtmosphere3D keeps sun_light.rotation_degrees identical across all 5 climate presets")

	atmos.apply_climate("dry_cold", "drought", true)
	r._assert(
		atmos.fill_light.light_color.b > atmos.fill_light.light_color.r
		and atmos.environment.fog_light_color.b > atmos.environment.fog_light_color.r,
		"EvoWorldAtmosphere3D drought fill and fog colors remain cool blue (b > r)"
	)
	atmos.free()

	var flora := EvoFloraProps3D.new()
	var crop_mmi := flora._mm_nodes["crop_patch"] as MultiMeshInstance3D
	var reeds_mmi := flora._mm_nodes["coastal_reeds"] as MultiMeshInstance3D
	var pasture_mmi := flora._mm_nodes["pasture_pen"] as MultiMeshInstance3D
	r._assert(
		crop_mmi.material_override == flora._rigid_mat and not (crop_mmi.material_override is ShaderMaterial),
		"EvoFloraProps3D assigns rigid material (not wind shader) to crop_patch"
	)
	r._assert(
		reeds_mmi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		and crop_mmi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		and pasture_mmi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		"EvoFloraProps3D disables shadow casting on low ground props (reeds, crops, pasture)"
	)
	flora.free()

	# 3. Calm tactical 3D interactions & new actor meshes
	EvoMeshPrimitives.clear_cache()
	r._assert(
		_mesh_has_valid_outward_normals(EvoInteractionMeshes.get_tactical_arrowhead_mesh())
		and _mesh_has_valid_outward_normals(EvoInteractionMeshes.get_envoy_figure_mesh())
		and _mesh_has_valid_outward_normals(EvoInteractionMeshes.get_standard_bearer_mesh()),
		"EvoInteractionMeshes builds valid non-empty outward-normal ArrayMeshes for arrowhead, envoy figure, and standard bearer"
	)

	var apex_low := EvoInteractions3D._arc_apex_height("trade", false)
	var apex_mid := EvoInteractions3D._arc_apex_height("war", false)
	var apex_high := EvoInteractions3D._arc_apex_height("pact", false)
	var apex_spire := EvoInteractions3D._arc_apex_height("symbiosis", false)
	r._assert(
		is_equal_approx(apex_low, 0.30)
		and is_equal_approx(apex_mid, 0.44)
		and is_equal_approx(apex_high, 0.58)
		and is_equal_approx(apex_spire, 0.72)
		and apex_low < apex_mid and apex_mid < apex_high and apex_high < apex_spire,
		"EvoInteractions3D stratifies low tactical arc apex clearances at 0.30 < 0.44 < 0.58 < 0.72"
	)

	var st_tac := EvoPresets.create_preset_world("preset-four-realms", "en")
	_reset_savanna_board(st_tac)
	var dk := st_tac.demes.keys()
	var td0: EvoTypes.Deme = st_tac.demes[dk[0]]
	var td1: EvoTypes.Deme = st_tac.demes[dk[1]]
	var td2: EvoTypes.Deme = st_tac.demes[dk[2]]
	var td3: EvoTypes.Deme = st_tac.demes[dk[3]]
	_place_deme(st_tac, td0, ["-2,0"], 180, 160.0)
	_place_deme(st_tac, td1, ["0,0"], 180, 160.0)
	_place_deme(st_tac, td2, ["2,0"], 180, 160.0)
	_place_deme(st_tac, td3, ["2,-2"], 180, 160.0)
	td0.chosen_action = EvoActionMenu.option("trade", td1.id)
	st_tac.turn_events = [
		{"type": "pact", "from_hex": td0.hex_id, "to_hex": td1.hex_id, "from_deme": td0.id, "to_deme": td1.id, "actor_name": td0.name, "target_name": td1.name},
		{"type": "vassal", "from_hex": td0.hex_id, "to_hex": td1.hex_id, "from_deme": td0.id, "to_deme": td1.id, "actor_name": td0.name, "target_name": td1.name},
		{"type": "symbiosis", "from_hex": td0.hex_id, "to_hex": td1.hex_id, "from_deme": td0.id, "to_deme": td1.id, "actor_name": td0.name, "target_name": td1.name},
		{"type": "colonize", "from_hex": td0.hex_id, "to_hex": "-1,0", "from_deme": td0.id, "to_deme": "", "actor_name": td0.name, "target_name": ""},
		{"type": "war", "from_hex": td2.hex_id, "to_hex": td3.hex_id, "from_deme": td2.id, "to_deme": td3.id, "actor_name": td2.name, "target_name": td3.name, "casualties": 14},
		{"type": "raid", "from_hex": td2.hex_id, "to_hex": td3.hex_id, "from_deme": td2.id, "to_deme": td3.id, "actor_name": td2.name, "target_name": td3.name, "magnitude": 12.0}
	]
	st_tac.last_turn_events = st_tac.turn_events.duplicate(true)

	var inter := EvoInteractions3D.new()
	inter.rebuild(st_tac, td0.id, false, "es")
	inter._process(3.0)
	var selected_dim := -1.0
	var unrelated_dim := -1.0
	var selected_units_visible := true
	var unrelated_units_hidden := true
	var saw_selected_unit := false
	var saw_unrelated_unit := false
	for entry in inter._arc_entries:
		if bool(entry["is_intention"]):
			continue
		var shader_dim := float((entry["ribbon_mat"] as ShaderMaterial).get_shader_parameter("dim_factor"))
		var ev_t := str(entry["event_type"])
		if ev_t == "pact":
			selected_dim = shader_dim
		elif ev_t == "raid":
			unrelated_dim = shader_dim
		var units: Array[Dictionary] = entry["units"]
		if ev_t in ["pact", "vassal", "symbiosis", "colonize"]:
			for u_info in units:
				saw_selected_unit = true
				if not (u_info["node"] as Node3D).visible:
					selected_units_visible = false
		elif ev_t in ["war", "raid"]:
			for u_info in units:
				saw_unrelated_unit = true
				if (u_info["node"] as Node3D).visible:
					unrelated_units_hidden = false
	r._assert(
		is_equal_approx(selected_dim, 1.0) and absf(unrelated_dim - 0.28) < 0.02,
		"EvoInteractions3D applies selection-scoped dimming (selected=%.2f, unrelated=%.2f)" % [selected_dim, unrelated_dim]
	)
	r._assert(
		saw_selected_unit and selected_units_visible and saw_unrelated_unit and unrelated_units_hidden,
		"Selection-scoped focus keeps selected Layer-2 units visible and hides unrelated dimmed 3D units"
	)

	var cryptic_tags := ["PCT", "VAS", "SYM", "PLAN"]
	var badges_es := inter.get_active_badges()
	var es_joined := ""
	var es_has_cryptic := false
	var min_sel_prio := 999
	var max_unrel_prio := -1
	var sel_badge_dim_ok := true
	var unrel_badge_dim_ok := true
	for b in badges_es:
		var lbl := str(b["label"])
		es_joined += lbl + " | "
		for tag in cryptic_tags:
			if tag in lbl:
				es_has_cryptic = true
		var b_type := str(b["event_type"])
		var b_dim := float(b["dim_factor"])
		var b_prio := int(b["priority"])
		if b_type in ["pact", "vassal", "symbiosis", "colonize"]:
			min_sel_prio = mini(min_sel_prio, b_prio)
			if not is_equal_approx(b_dim, 1.0):
				sel_badge_dim_ok = false
		elif b_type in ["war", "raid"]:
			max_unrel_prio = maxi(max_unrel_prio, b_prio)
			if b_dim >= 0.35:
				unrel_badge_dim_ok = false
	r._assert(
		sel_badge_dim_ok and unrel_badge_dim_ok and min_sel_prio > max_unrel_prio and min_sel_prio >= 118 and max_unrel_prio == 92,
		"Selected deme badges carry dim_factor==1.0 and outrank unrelated war/raid (min_sel=%d > max_unrel=%d)" % [min_sel_prio, max_unrel_prio]
	)
	r._assert(
		not es_has_cryptic
		and "Pacto" in es_joined
		and "Vasallo" in es_joined
		and "Simbiosis" in es_joined
		and "→ ⚖ Comercio" in es_joined,
		"EvoInteractions3D rebuild(..., 'es') emits plain Spanish badges with zero cryptic acronyms"
	)

	# Deselection and spotlight clear restore unrelated Layer-2 3D unit visibility immediately
	inter.rebuild(st_tac, "", false, "es")
	var restored_after_deselect := true
	for entry in inter._arc_entries:
		if str(entry["event_type"]) in ["war", "raid"]:
			for u_info in (entry["units"] as Array[Dictionary]):
				if not (u_info["node"] as Node3D).visible:
					restored_after_deselect = false
	inter.set_spotlight_event(td0.hex_id, td1.hex_id, "pact")
	var hidden_during_spot := true
	for entry in inter._arc_entries:
		if str(entry["event_type"]) in ["war", "raid"]:
			for u_info in (entry["units"] as Array[Dictionary]):
				if (u_info["node"] as Node3D).visible:
					hidden_during_spot = false
	inter.clear_spotlight_event()
	var restored_after_spot := true
	for entry in inter._arc_entries:
		if str(entry["event_type"]) in ["war", "raid"]:
			for u_info in (entry["units"] as Array[Dictionary]):
				if not (u_info["node"] as Node3D).visible:
					restored_after_spot = false
	r._assert(
		restored_after_deselect and hidden_during_spot and restored_after_spot,
		"Layer-2 3D unit visibility hides during spotlight and restores immediately on deselection / spotlight clear"
	)

	inter.rebuild(st_tac, td0.id, false, "en")
	var badges_en := inter.get_active_badges()
	var en_joined := ""
	var en_has_cryptic := false
	for b in badges_en:
		var lbl := str(b["label"])
		en_joined += lbl + " | "
		for tag in cryptic_tags:
			if tag in lbl:
				en_has_cryptic = true
	r._assert(
		not en_has_cryptic
		and "Pact" in en_joined
		and "Vassal" in en_joined
		and "Symbiosis" in en_joined
		and "→ ⚖ Trade" in en_joined,
		"EvoInteractions3D rebuild(..., 'en') emits plain English badges with zero cryptic acronyms"
	)
	inter.free()

	# 4. Plain-language UX & explained visual cues
	var callout_types := [
		"war", "raid", "siege", "pact", "offer_pact", "aid", "vassal",
		"walled_union", "trade", "tribute", "symbiosis", "colonize",
		"epidemic_spread", "cultural_innovation", "envoy"
	]
	var callouts_valid := true
	for ev_type in callout_types:
		var c_es := EvoUiStyle.get_interaction_callout(ev_type, "es")
		var c_en := EvoUiStyle.get_interaction_callout(ev_type, "en")
		var p_es := EvoUiStyle.format_interaction_pill(ev_type, "es")
		var p_en := EvoUiStyle.format_interaction_pill(ev_type, "en")
		if str(c_es["icon"]).is_empty() or str(c_es["label"]).is_empty() \
				or str(c_en["icon"]).is_empty() or str(c_en["label"]).is_empty() \
				or not (str(c_es["icon"]) in p_es and str(c_es["label"]) in p_es) \
				or not (str(c_en["icon"]) in p_en and str(c_en["label"]) in p_en):
			callouts_valid = false
			break
	r._assert(
		callouts_valid
		and EvoUiStyle.get_interaction_callout("trade", "es")["label"] == "Comercio"
		and EvoUiStyle.get_interaction_callout("trade", "en")["label"] == "Trade"
		and EvoUiStyle.get_interaction_callout("raid", "es")["label"] == "Saqueo"
		and EvoUiStyle.get_interaction_callout("raid", "en")["label"] == "Raid",
		"EvoUiStyle.get_interaction_callout and format_interaction_pill return icon + localized ES/EN labels"
	)

	r._assert(
		not EvoUserSettings.show_intentions_overlay,
		"EvoUserSettings.show_intentions_overlay defaults to false"
	)

	var main := _boot_main_scene(r)
	var hud: EvoMainHud = main.hud
	var dock: EvoHudHotbarDock = hud.hotbar_dock
	var top_bar: EvoHudTopBar = hud.top_bar

	r._assert(
		absf(main.camera.get_yaw() - 0.5236) < 0.001 and is_equal_approx(main.camera.get_pitch_deg(), 55.0),
		"Default preset-rift-savanna boots camera at +30 deg yaw and 55 deg pitch"
	)

	dock.set_lens("biome", true)
	r._assert(not dock._lens_banner.visible, "EvoHudHotbarDock hides Active Lens Banner on 'biome' lens")
	var all_non_biome_banners_ok := true
	for lens_id in ["food", "health", "diplomacy", "territory"]:
		dock.set_lens(lens_id, true)
		if not dock._lens_banner.visible or not dock.is_status_banner_visible() or dock._lens_swatches_row.get_child_count() == 0:
			all_non_biome_banners_ok = false
			break
	r._assert(
		all_non_biome_banners_ok,
		"EvoHudHotbarDock shows Active Lens Banner with swatches for every non-biome lens"
	)
	dock.set_lens("biome", true)
	r._assert(not dock._lens_banner.visible, "EvoHudHotbarDock hides Active Lens Banner again when reset to 'biome'")

	r._assert(not dock._lineage_chip.visible, "EvoHudHotbarDock hides Active Lineage Highlight chip when no lineage is highlighted")
	var first_lin_id := str(main.world_state.lineage_tree.keys()[0])
	main._on_lineage_highlight_requested(first_lin_id)
	r._assert(
		dock._lineage_chip.visible and dock.is_status_banner_visible() and not dock._lineage_chip_lbl.text.is_empty(),
		"EvoHudHotbarDock displays Active Lineage Highlight chip when highlighted_lineage_id != ''"
	)
	main._on_lineage_highlight_requested("")
	r._assert(not dock._lineage_chip.visible, "EvoHudHotbarDock hides Active Lineage Highlight chip when cleared")

	main.world_state.weather_phase = "normal"
	top_bar.refresh(main.world_state, "es")
	r._assert(not top_bar._weather_phase_lbl.visible, "EvoHudTopBar hides special weather text on 'normal' weather")

	main.world_state.weather_phase = "drought"
	main.world_state.weather_turns_left = 3
	top_bar.refresh(main.world_state, "es")
	var pill_es_texts: Array[String] = []
	_collect_label_texts(top_bar._weather_pill, pill_es_texts)
	r._assert(
		top_bar._weather_phase_lbl.visible and "Sequía" in " ".join(pill_es_texts),
		"EvoHudTopBar displays localized Spanish weather text ('Sequía') inside _weather_pill"
	)

	top_bar.refresh(main.world_state, "en")
	var pill_en_texts: Array[String] = []
	_collect_label_texts(top_bar._weather_pill, pill_en_texts)
	r._assert(
		top_bar._weather_phase_lbl.visible and "Drought" in " ".join(pill_en_texts),
		"EvoHudTopBar displays localized English weather text ('Drought') inside _weather_pill"
	)

	# 5. Transient banners/toasts clear immediately on clear_transient_banners() and load_preset(), and Food Legend syncs to < 60%
	hud.banners_toasts.show_toast("☀ Sequía (2t) · -35% regeneración", EvoUiStyle.STATUS_WARN)
	hud.show_milestone_banner("Milestone", "Transient summary")
	r._assert(
		hud.banners_toasts._toast_pill.visible and hud.banners_toasts._milestone_banner.visible,
		"Active toast and milestone banner show before clear_transient_banners()"
	)
	hud.clear_transient_banners()
	r._assert(
		not hud.banners_toasts._toast_pill.visible
		and not hud.banners_toasts._milestone_banner.visible
		and is_equal_approx(hud.banners_toasts._toast_timer, 0.0)
		and is_equal_approx(hud.banners_toasts._milestone_timer, 0.0),
		"hud.clear_transient_banners() hides active toast and milestone and zeroes timers immediately"
	)

	hud.banners_toasts.show_toast("☀ Sequía (2t) · -35% regeneración", EvoUiStyle.STATUS_WARN)
	r._assert(hud.banners_toasts._toast_pill.visible, "Toast active before scenario switch")
	main.load_preset("preset-four-realms")
	r._assert(
		not hud.banners_toasts._toast_pill.visible and is_equal_approx(hud.banners_toasts._toast_timer, 0.0),
		"main.load_preset() clears active transient toast immediately"
	)

	dock.set_lens("food", true)
	dock.set_legend_open(true)
	var food_legend_texts: Array[String] = []
	_collect_label_texts(dock._legend_vbox, food_legend_texts)
	var joined_food_legend := " ".join(food_legend_texts)
	r._assert(
		"K/Kmax < 60%" in joined_food_legend and not ("K/Kmax < 65%" in joined_food_legend),
		"Food Legend red-rim threshold text matches 3D shader 0.60 ('K/Kmax < 60%')"
	)
	main.free()

	# 6. Color hierarchy & contrast invariants (single source of truth, biome vs faction separation, parchment WCAG AA)
	var all_biomes_synced := true
	var max_land_sat := 0.0
	for b_id in EvoTypes.BIOMES:
		if not EvoUiStyle.BIOME_COLORS.has(b_id) or EvoUiStyle.get_biome_color(b_id) != (EvoUiStyle.BIOME_COLORS[b_id] as Color):
			all_biomes_synced = false
		elif b_id != "ocean":
			max_land_sat = maxf(max_land_sat, (EvoUiStyle.BIOME_COLORS[b_id] as Color).s)
	r._assert(all_biomes_synced, "EvoUiStyle.BIOME_COLORS covers all 7 biomes as single source of truth")

	var min_faction_sat := 1.0
	for s_id in EvoCatalog.STRATEGY_COLORS.keys():
		min_faction_sat = minf(min_faction_sat, Color(str(EvoCatalog.STRATEGY_COLORS[s_id])).s)
	var forest_h := (EvoUiStyle.BIOME_COLORS["tropical_forest"] as Color).h
	var coop_h := Color(EvoCatalog.COLOR_COOPERATION).h
	var hue_sep := minf(absf(coop_h - forest_h), 1.0 - absf(coop_h - forest_h))
	r._assert(
		max_land_sat <= 0.48 and min_faction_sat >= 0.65 and hue_sep >= 0.05,
		"Naturalistic land biomes (max_s=%.2f) stay calmer than heraldic factions (min_s=%.2f) and forest/coop separate in hue (%.2f)" % [max_land_sat, min_faction_sat, hue_sep]
	)

	var bg_lin := EvoUiStyle.BG_MSG_PARCHMENT.srgb_to_linear()
	var bg_lum := 0.2126 * bg_lin.r + 0.7152 * bg_lin.g + 0.0722 * bg_lin.b
	var min_contrast := 99.0
	for ev_k in EvoVisualPalette.INTERACTION_META.keys():
		var ink := EvoUiStyle.get_parchment_ink_color(EvoVisualPalette.get_interaction_color(str(ev_k)))
		var fg_lin := ink.srgb_to_linear()
		var fg_lum := 0.2126 * fg_lin.r + 0.7152 * fg_lin.g + 0.0722 * fg_lin.b
		var cr := (bg_lum + 0.05) / (fg_lum + 0.05)
		min_contrast = minf(min_contrast, cr)
	r._assert(
		min_contrast >= 4.5,
		"EvoUiStyle.get_parchment_ink_color meets WCAG AA (>=4.5:1) over parchment for all interactions (min=%.2f:1)" % min_contrast
	)

	var hearth_candidates: Array[Dictionary] = []
	var s_rng := RandomNumberGenerator.new()
	s_rng.seed = 42
	var s3d := EvoSettlements3D.new()
	s3d._register_hearth(Vector3.ZERO, false, true, 1, s_rng, hearth_candidates)
	s3d._register_hearth(Vector3.ZERO, false, false, 2, s_rng, hearth_candidates)
	var max_hearth_energy := 0.0
	for hc in hearth_candidates:
		max_hearth_energy = maxf(max_hearth_energy, float(hc["energy"]))
	r._assert(
		not hearth_candidates.is_empty() and max_hearth_energy <= 0.55,
		"Urban hearth lights remain non-blowout (max_energy=%.2f <= 0.55)" % max_hearth_energy
	)
	s3d.free()

	_test_v1_integration_regressions(r)


static func _test_v1_integration_regressions(r) -> void:
	print("-- Testing v1.0 Integration, UI, Wiring & Release Hygiene Regressions --")

	# 1. BUG-P1-28: make_button_style(border_left) isolates cache keys without mutating shared entries
	var sty_base := EvoUiStyle.make_button_style(EvoUiStyle.BG_ELEVATED, EvoUiStyle.BORDER_DEFAULT, 1, 10, 6)
	var sty_accent := EvoUiStyle.make_button_style(EvoUiStyle.BG_ELEVATED, EvoUiStyle.BORDER_DEFAULT, 1, 10, 6, 4)
	r._assert(
		sty_base != sty_accent and sty_base.border_width_left == 1 and sty_accent.border_width_left == 4,
		"BUG-P1-28: EvoUiStyle.make_button_style(border_left=4) caches cleanly without mutating default style"
	)

	# 2. BUG-P2-21: EN short_toast_actor strips English Hominids/Clan suffixes
	r._assert(
		EvoHudBannersToasts.short_toast_actor("Western Forest Hominids") == "Western Forest"
		and EvoHudBannersToasts.short_toast_actor("Northern Quarry Clan") == "Northern Quarry",
		"BUG-P2-21: EvoHudBannersToasts.short_toast_actor strips English suffixes cleanly"
	)

	var main := _boot_main_scene(r)
	main.hud._set_startup_blocked(false)
	var hud: EvoMainHud = main.hud
	var dock: EvoHudHotbarDock = hud.hotbar_dock

	# 3. BUG-P2-20: Health legend thresholds aligned to 70% / 48%
	dock.set_lens("health", true)
	dock.set_legend_open(true)
	var health_legend_texts: Array[String] = []
	_collect_label_texts(dock._legend_vbox, health_legend_texts)
	var joined_health := " ".join(health_legend_texts)
	r._assert(
		"70%" in joined_health and "48–69%" in joined_health and "< 48%" in joined_health,
		"BUG-P2-20: Health legend salubrity thresholds align to simulation 0.48 / 0.70"
	)
	dock.set_legend_open(false)
	dock.set_lens("biome", true)

	# 4. BUG-P1-21: English Forge built-in strategy stays non-dirty and retains origin == 'base'
	main._on_language_changed("en")
	hud.open_lab_modal()
	var lab: EvoLabModal = hud.lab_modal
	lab._switch_tab("strategy")
	lab._on_catalog_strategy_clicked("strat-cooperation")
	var coop_def: EvoTypes.StrategyDef = main.world_state.strategies_catalog["strat-cooperation"]
	var en_dirty := lab._strategy_tab.is_form_dirty(
		coop_def,
		lab.id_edit.text.strip_edges(),
		lab.name_edit.text.strip_edges(),
		lab.desc_edit.text.strip_edges(),
		main.world_state,
		"en"
	)
	r._assert(not en_dirty, "BUG-P1-21: Built-in strategy in English Forge is NOT marked dirty")
	lab._on_use_strategy_slot_pressed("a")
	var coop_after: EvoTypes.StrategyDef = main.world_state.strategies_catalog["strat-cooperation"]
	r._assert(
		coop_after.origin == "base" and EvoI18n.strategy_name("es", coop_after) != EvoI18n.strategy_name("en", coop_after),
		"BUG-P1-21: Clicking Use as Strategy A in EN preserves built-in origin=='base' and ES/EN localization"
	)
	lab.close_modal()

	# 5. BUG-P1-29: Four Realms disables Forge Use as A/B buttons and guards Gen-0 slot matching
	main.load_preset("preset-four-realms")
	var fr_strat_b := (main.world_state.demes["deme-realm-steppe"] as EvoTypes.Deme).strategy_id
	hud.open_lab_modal()
	lab._switch_tab("strategy")
	r._assert(
		lab.use_strategy_a_button.disabled and lab.use_strategy_b_button.disabled,
		"BUG-P1-29: Four Realms preset disables Forge Use as Strategy A/B buttons"
	)
	main._on_catalog_item_saved("strategy", {"id": "strat-cooperation"})
	r._assert(
		(main.world_state.demes["deme-realm-steppe"] as EvoTypes.Deme).strategy_id == fr_strat_b,
		"BUG-P1-29: Saving a strategy at Gen 0 on Four Realms does not overwrite other realms"
	)
	lab.close_modal()

	# 6. BUG-P1-26: TreeModal diff badges render +N overflow pill for 4+ new traits without dropping 3rd+
	var root_lin_id := str(main.world_state.lineage_tree.keys()[0])
	var parent_lin: EvoTypes.LineageNode = main.world_state.lineage_tree[root_lin_id]
	var child_lin := EvoTypes.LineageNode.new()
	child_lin.id = "lin-overflow-test"
	child_lin.name = "Overflow Clade"
	child_lin.parent_id = root_lin_id
	child_lin.founded_generation = 4
	child_lin.founder_hex_id = parent_lin.founder_hex_id
	child_lin.divergence_reason = "cultural_schism"
	child_lin.color = "#a855f7"
	child_lin.biological_trait_ids.assign(parent_lin.biological_trait_ids)
	child_lin.cultural_trait_ids.assign(parent_lin.cultural_trait_ids)
	for extra_t in ["bio-thermal-tolerance", "bio-digestive-spec", "cul-fire-processing", "cul-extraction-tools"]:
		if not child_lin.biological_trait_ids.has(extra_t) and not child_lin.cultural_trait_ids.has(extra_t):
			if extra_t.begins_with("bio-"):
				child_lin.biological_trait_ids.append(extra_t)
			else:
				child_lin.cultural_trait_ids.append(extra_t)
	main.world_state.lineage_tree[child_lin.id] = child_lin
	hud.open_tree_modal(child_lin.id)
	var diffs_for_child: Array = hud.tree_modal._canvas.diff_traits_map.get(child_lin.id, [])
	# Simulate _draw_diff_badges overflow rule at zoom=1.0 on a 240px card
	var sim_labels: Array[String] = []
	var sim_shown := 0
	for d_idx in range(diffs_for_child.size()):
		var rem := diffs_for_child.size() - d_idx
		var is_ov := (sim_shown >= 2 and rem > 1)
		sim_labels.append(("+%d" % rem) if is_ov else ("+" + str(diffs_for_child[d_idx])))
		sim_shown += 1
		if is_ov:
			break
	r._assert(
		diffs_for_child.size() >= 3 and sim_labels.size() == 3 and sim_labels[2] == ("+%d" % (diffs_for_child.size() - 2)),
		"BUG-P1-26: TreeModal diff badges display 2 trait pills + reachable '+N' overflow pill (%s)" % str(sim_labels)
	)
	hud.tree_modal.close_modal()

	# 7. BUG-P1-27: KEY_0 activates slot 9 (sea_level) and does NOT trigger camera Fit Map
	main.camera.zoom_by(-0.35)
	for _zi in range(25):
		main.camera._process(0.05)
	var dist_before_key0 := main.camera.get_distance()
	var ev_k0 := InputEventKey.new()
	ev_k0.keycode = KEY_0
	ev_k0.pressed = true
	hud._unhandled_key_input(ev_k0)
	main.camera._unhandled_input(ev_k0)
	main.camera._process(0.05)
	r._assert(
		hud.get_active_tool() == "sea_level" and is_equal_approx(main.camera.get_distance(), dist_before_key0),
		"BUG-P1-27: KEY_0 equips Sea Level tool without triggering camera Fit Map"
	)
	dock.select_hotbar_slot(0)

	# 8. BUG-P1-24 & BUG-P1-25: Lineage highlight clears on load_preset; empty hex jump syncs selected_deme_id
	main._on_lineage_highlight_requested(root_lin_id)
	hud._highlighted_lineage_id = root_lin_id
	main.load_preset("preset-rift-savanna")
	r._assert(
		hud._highlighted_lineage_id == "" and not dock._lineage_chip.visible,
		"BUG-P1-24: load_preset resets HUD _highlighted_lineage_id and hides lineage chip"
	)
	var empty_h := ""
	for hid in main.world_state.cells.keys():
		if (main.world_state.cells[hid] as EvoTypes.HexCell).deme_ids.is_empty():
			empty_h = str(hid)
			break
	hud._on_modal_jump_to_hex(empty_h, "")
	r._assert(
		main.world_renderer.selected_deme_id == "" and main.world_renderer.selected_hex_id == empty_h,
		"BUG-P1-25: Jumping to uninhabited hex clears world_renderer.selected_deme_id"
	)

	# 9. BUG-P2-15: JSON Export/Import error surfacing, round-trip & transient state reset
	var bad_export_ok := main.export_world_json("/nonexistent_evo_dir_v1/world.json")
	r._assert(
		not bad_export_ok and hud.banners_toasts._toast_dot.color == EvoUiStyle.STATUS_DANGER,
		"BUG-P2-15: Failed JSON export returns false and surfaces STATUS_DANGER toast (not STATUS_OK)"
	)
	var tmp_json := "/tmp/evo_v1_roundtrip_%d.json" % Time.get_ticks_usec()
	main.world_state.generation = 7
	var good_export_ok := main.export_world_json(tmp_json)
	r._assert(good_export_ok and FileAccess.file_exists(tmp_json), "BUG-P2-15: Valid JSON export writes world state cleanly")
	main._brush_dirty_eval = true
	main._last_progress_sig = Vector3i(2, 4, 1)
	main.world_state.generation = 0
	var good_import_ok := main.import_world_json(tmp_json)
	r._assert(
		good_import_ok
		and main.world_state.generation == 7
		and not main._brush_dirty_eval
		and main._last_progress_sig == Vector3i(-1, -1, 0),
		"BUG-P2-15: Valid JSON import restores world state and resets _brush_dirty_eval & _last_progress_sig"
	)
	var bad_f := FileAccess.open(tmp_json, FileAccess.WRITE)
	bad_f.store_string("{corrupt_json_payload!!!")
	bad_f.close()
	var bad_import_ok := main.import_world_json(tmp_json)
	r._assert(
		not bad_import_ok and main.world_state.generation == 7 and hud.banners_toasts._toast_dot.color == EvoUiStyle.STATUS_DANGER,
		"BUG-P2-15: Corrupt JSON import surfaces error toast without altering current world_state"
	)
	DirAccess.remove_absolute(tmp_json)

	# 10. BUG-P1-20 & BUG-P2-17: Ollama status_revision/probe_running gating & empty download unblock
	var sm := hud.settings_modals
	sm.show_ollama_offline_popup()
	sm._last_status = {"probed": true, "connected": false, "ready": false, "model_tag": EvoUserSettings.DEFAULT_MODEL, "status_revision": 3, "probe_running": false, "chat_models": [], "missing_models": []}
	sm._on_retry_ollama_pressed()
	# Stale revision 3 (or probe_running == true) must NOT re-open offline popup prematurely
	sm.apply_ollama_snapshot(main.world_state, {"probed": true, "connected": false, "ready": false, "model_tag": EvoUserSettings.DEFAULT_MODEL, "status_revision": 3, "probe_running": true, "chat_models": [], "missing_models": []})
	r._assert(not sm._startup_models_checked, "BUG-P1-20: Retry connection waits for fresh status_revision > awaiting and probe_running == false")
	sm.apply_ollama_snapshot(main.world_state, {"probed": true, "connected": true, "ready": true, "model_tag": "gemma4:e4b-it-qat", "status_revision": 4, "probe_running": false, "chat_models": ["gemma4:e4b-it-qat"], "missing_models": []})
	r._assert(sm._startup_models_checked and not sm.is_ollama_modal_visible() and not sm.is_startup_blocked(), "BUG-P1-20: Fresh connected probe settles retry and unblocks startup")
	sm.show_missing_models_popup(["missing:1b"])
	sm._pending_missing_models.clear()
	sm._on_download_models_pressed()
	r._assert(not sm.is_ollama_modal_visible() and not sm.is_startup_blocked(), "BUG-P2-17: Empty download list unblocks startup via set_startup_blocked(false)")

	# 11. Perf Rank #6: world_labels_overlay dirty-gate skips idle redraws when stationary
	main.world_renderer.interactions._process(5.0)
	var first_sync := main.labels_overlay.sync_dirty_state()
	var idle_sync := main.labels_overlay.sync_dirty_state()
	main.world_renderer.refresh_selection(main.world_state)
	var after_change_sync := main.labels_overlay.sync_dirty_state()
	r._assert(
		first_sync and not idle_sync and after_change_sync and not main.labels_overlay._cached_settlement_entries.is_empty(),
		"Perf #6: EvoWorldLabelsOverlay caches measured settlement payloads and skips idle redraws when unchanged"
	)

	# 12. HUD popovers & blocking Ollama modal sit above persistent chrome in tree order (hit-testing)
	var hit_sv := SubViewport.new()
	hit_sv.size = Vector2i(1600, 960)
	hit_sv.gui_disable_input = false
	r.root.add_child(hit_sv)
	var hit_hud := EvoMainHud.new()
	hit_sv.add_child(hit_hud)
	hit_hud.setup(main.world_state, "es")
	r._assert(
		hit_hud.inspector_panel.get_index() < hit_hud.banners_toasts.get_index()
		and hit_hud.banners_toasts.get_index() < hit_hud.hotbar_dock.get_index()
		and hit_hud.hotbar_dock.get_index() < hit_hud.top_bar.get_index()
		and hit_hud.top_bar.get_index() < hit_hud.stats_strip.get_chart_drawer().get_index()
		and hit_hud.stats_strip.get_chart_drawer().get_index() < hit_hud.top_bar.get_matchup_popover().get_index()
		and hit_hud.top_bar.get_matchup_popover().get_index() < hit_hud.settings_modals.get_index()
		and hit_hud.settings_modals.get_index() < hit_hud.notebook_modal.get_index(),
		"HUD tree order matches back-to-front visual stacking for GUI hit-testing"
	)

	var probe_motion := InputEventMouseMotion.new()
	hit_hud.settings_modals.set_settings_open(true)
	probe_motion.position = Vector2(1420.0, 280.0)
	probe_motion.global_position = probe_motion.position
	hit_sv.push_input(probe_motion)
	var settings_hit := hit_sv.gui_get_hovered_control()
	r._assert(
		settings_hit != null and hit_hud.settings_modals.is_ancestor_of(settings_hit),
		"Settings popover captures pointer input over expanded right Inspector panel"
	)

	hit_hud.settings_modals.set_settings_open(false)
	hit_hud.banners_toasts.show_milestone("Hit Test", "Overlap check")
	hit_hud.stats_strip.set_chart_open(true)
	probe_motion.position = Vector2(580.0, 90.0)
	probe_motion.global_position = probe_motion.position
	hit_sv.push_input(probe_motion)
	var chart_hit := hit_sv.gui_get_hovered_control()
	var chart_drawer := hit_hud.stats_strip.get_chart_drawer()
	r._assert(
		chart_hit != null and (chart_hit == chart_drawer or chart_drawer.is_ancestor_of(chart_hit)),
		"Chart drawer captures pointer input over active Milestone banner"
	)

	hit_hud.stats_strip.set_chart_open(false)
	hit_hud.banners_toasts.clear_transient_banners()
	hit_hud.settings_modals.show_ollama_offline_popup()
	probe_motion.position = Vector2(1420.0, 480.0)
	probe_motion.global_position = probe_motion.position
	hit_sv.push_input(probe_motion)
	var ollama_hit := hit_sv.gui_get_hovered_control()
	r._assert(
		ollama_hit != null and hit_hud.settings_modals.is_ancestor_of(ollama_hit),
		"Blocking Ollama modal intercepts pointer input over right Inspector panel"
	)
	hit_sv.free()

	main.free()
