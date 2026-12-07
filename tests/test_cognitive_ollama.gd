class_name EvoTestCognitiveOllama
extends RefCounted


static func run(r) -> void:
	_test_decision_model_and_systemone_payload(r)
	_test_slot_routing_and_deterministic_turn_sampling(r)
	_test_ollama_reliability_and_parsers(r)
	_test_nonblocking_async_decision_and_smooth_panning(r)


static func _test_decision_model_and_systemone_payload(r) -> void:
	print("-- Testing Decision Model, /v1/systemone Payload, Normative Instructions & Situation Report --")
	var ids: Array[String] = ["forage", "intensify", "settle:-1,1"]
	var raw := {"forage": 0.52, "intensify": 0.31, "settle:-1,1": 0.17}
	var probs := EvoOllamaClient.normalize_probabilities(raw, ids)
	var sum_p: float = 0.0
	for k in probs.keys():
		sum_p += float(probs[k])
	r._assert(is_equal_approx(sum_p, 1.0), "Normalized probabilities sum to 1.0000")
	r._assert(is_equal_approx(float(probs["forage"]), 0.52), "Normalized probability for forage is 0.52")

	var dm_inst := EvoDecisionModel.new()
	r._assert(not dm_inst.has_method("evaluate_deme_heuristic"), "EvoDecisionModel has no evaluate_deme_heuristic fallback")

	var rift := EvoPresets.create_preset_world("preset-rift-savanna", "en", "strat-cooperation", "strat-war")
	var west: EvoTypes.Deme = rift.demes["deme-rift-west"]
	var east: EvoTypes.Deme = rift.demes["deme-rift-east"]

	r._assert(EvoActionMenu.MAX_NEIGHBORS == 4 and EvoActionMenu.MAX_SETTLE_OPTIONS == 3 and EvoActionMenu.MAX_OPTIONS == 18, "EvoActionMenu caps are MAX_NEIGHBORS=4, MAX_SETTLE_OPTIONS=3, MAX_OPTIONS=18")

	var dom_menu := EvoActionMenu.build_domestic(west, rift)
	r._assert(dom_menu.has("forage") and dom_menu.has("intensify") and dom_menu.has("fortify") and dom_menu.has("innovate"), "EvoActionMenu.build_domestic includes forage, intensify, plus fortify and innovate when eligible")
	var dom_criteria := EvoOutcomeForecast.describe_domestic_menu(west, dom_menu, rift)
	r._assert(dom_criteria.size() == dom_menu.size() and str(dom_criteria["innovate"]).contains(str(int(EvoPayoffs.INNOVATE_COST_RESERVES))) and EvoOutcomeForecast.describe_domestic(west, "innovate", rift) == str(dom_criteria["innovate"]), "EvoOutcomeForecast.describe_domestic_menu and describe_domestic quantify domestic options including innovate cost (%d food)" % int(EvoPayoffs.INNOVATE_COST_RESERVES))
	var neutral_posture := EvoOutcomeForecast._describe_posture_formatted("open_harvest", 100.0, 105.0, 60.0, 1, 2, 1)
	r._assert(not neutral_posture.contains("unnecessarily") and not neutral_posture.contains("HIGH RISK!"), "EvoOutcomeForecast._describe_posture_formatted uses neutral quantitative wording")

	# Generation-0 immediate dist-2 social contact across all 4 presets (3 1v1 + 1 four-realms)
	for pid in EvoCatalog.PRESET_IDS:
		var pw := EvoPresets.create_preset_world(pid, "en", "strat-cooperation", "strat-war")
		var expected_demes := 4 if pid == "preset-four-realms" else 2
		r._assert(pw.demes.size() == expected_demes, "Preset %s initializes with %d demes at Generation 0" % [pid, expected_demes])
		for did in pw.demes.keys():
			var d: EvoTypes.Deme = pw.demes[did]
			r._assert(not EvoActionMenu.contact_demes(d, pw).is_empty(), "Preset %s founder %s has immediate Generation-0 dist-2 contact_demes" % [pid, did])
			var gen0_menu := EvoActionMenu.build(d, pw)
			r._assert(gen0_menu.size() >= 2 and gen0_menu.size() <= EvoActionMenu.MAX_OPTIONS, "Preset %s founder %s exposes bounded Generation-0 external actions (%d)" % [pid, did, gen0_menu.size()])
			r._assert(gen0_menu.any(func(o: Dictionary) -> bool: return str(o["type"]) == "trade"), "Preset %s founder %s unlocks trade at Generation 0" % [pid, did])
			if d.biological_trait_ids.has("bio-r-strategy") and d.population >= EvoPayoffs.settle_min_pop(d):
				r._assert(gen0_menu.any(func(o: Dictionary) -> bool: return str(o["type"]) == "settle"), "Preset %s r-strategy founder %s unlocks settle at Generation 0" % [pid, did])

	var east_menu := EvoActionMenu.build(east, rift)
	r._assert(east_menu.size() >= 2 and east_menu.size() <= EvoActionMenu.MAX_OPTIONS, "EvoActionMenu.build generates bounded feasible external menu for r-strategy founder (%d options)" % east_menu.size())
	var has_none := false
	var has_domestic_in_external := false
	var all_forecasts_nonempty := true
	for opt in east_menu:
		var k := str(opt["key"])
		if k == "none":
			has_none = true
		if k in ["forage", "intensify", "fortify", "innovate"]:
			has_domestic_in_external = true
		var fc := EvoOutcomeForecast.describe(east, opt, rift)
		if fc.strip_edges() == "":
			all_forecasts_nonempty = false
	r._assert(has_none and not has_domestic_in_external, "External action menu includes 'none' and excludes domestic actions")
	r._assert(all_forecasts_nonempty, "EvoOutcomeForecast.describe produces quantified payoff text for every feasible option")

	# Unclaimed wilderness vs. physical border contact (distance-2 and distance-3)
	var border_world := EvoPresets.create_preset_world("preset-rift-savanna", "en", "strat-war", "strat-cooperation")
	for cid in border_world.cells.keys():
		var c: EvoTypes.HexCell = border_world.cells[cid]
		c.deme_ids.clear()
		c.owner_deme_id = ""
		c.land_use = "wild"
		c.biome = "savanna"
		c.altitude = 0.45
		c.current_resources = 220.0
	var bw_a: EvoTypes.Deme = border_world.demes["deme-rift-west"]
	var bw_b: EvoTypes.Deme = border_world.demes["deme-rift-east"]
	bw_a.hex_id = "0,0"
	bw_a.urban_hex_ids = ["0,0"]
	bw_a.population = 180
	bw_a.energy_reserves = 140.0
	bw_b.hex_id = "2,0"
	bw_b.urban_hex_ids = ["2,0"]
	bw_b.population = 120
	bw_b.energy_reserves = 140.0
	(border_world.cells["0,0"] as EvoTypes.HexCell).deme_ids.assign([bw_a.id])
	(border_world.cells["2,0"] as EvoTypes.HexCell).deme_ids.assign([bw_b.id])

	# Verify '- isolated' and solitaire menu when a settlement has no passable perimeter neighbors or contacts
	for nid in HexMath.get_neighbor_ids(0, 0, border_world.cells):
		(border_world.cells[nid] as EvoTypes.HexCell).biome = "ocean"
	var isolated_menu := EvoActionMenu.build(bw_a, border_world)
	r._assert(isolated_menu.size() == 1 and str(isolated_menu[0]["key"]) == "none", "Isolated ocean-surrounded settlement external menu contains only 'none'")
	var isolated_report := EvoSituationReport.build(bw_a, border_world)
	r._assert(isolated_report.contains("Neighbors & borders:\n- isolated"), "EvoSituationReport reports '- isolated' when settlement has no passable neighbors")
	for nid in HexMath.get_neighbor_ids(0, 0, border_world.cells):
		(border_world.cells[nid] as EvoTypes.HexCell).biome = "savanna"

	# Distance-2 passable corridor grants social contact without conquest; claiming "1,0" as crops unlocks conquest
	r._assert(
		(border_world.cells["1,0"] as EvoTypes.HexCell).owner_deme_id == ""
		and EvoActionMenu.has_social_contact(bw_a, bw_b, border_world)
		and not EvoActionMenu.can_reach_for_conquest(bw_a, bw_b, border_world),
		"Distance-2 passable corridor grants has_social_contact == true while keeping can_reach_for_conquest == false until borders touch"
	)
	(border_world.cells["1,0"] as EvoTypes.HexCell).owner_deme_id = bw_a.id
	(border_world.cells["1,0"] as EvoTypes.HexCell).land_use = "crops"
	r._assert(
		EvoActionMenu.has_social_contact(bw_a, bw_b, border_world)
		and EvoActionMenu.can_reach_for_conquest(bw_a, bw_b, border_world),
		"Claiming intervening field (1,0) as crops establishes distance-2 social and conquest contact"
	)
	var d2_menu := EvoActionMenu.build(bw_a, border_world)
	r._assert(
		d2_menu.size() >= 2 and d2_menu.size() <= EvoActionMenu.MAX_OPTIONS
		and d2_menu.any(func(o: Dictionary) -> bool: return str(o["type"]) == "offer_pact" and str(o["target"]) == bw_b.id)
		and d2_menu.any(func(o: Dictionary) -> bool: return str(o["type"]) == "conquer" and str(o["target"]) == bw_b.id),
		"Distance-2 border contact unlocks offer_pact and urban conquer in bounded EvoActionMenu"
	)
	var d2_report := EvoSituationReport.build(bw_a, border_world)
	r._assert(d2_report.contains("Neighbors & borders:") and d2_report.contains(bw_b.name), "EvoSituationReport includes contact neighbor details under Neighbors & borders")

	# Distance-3 territorial contact: touching rural fields allow social contact, border raid & tribute without urban conquer or unite
	(border_world.cells["2,0"] as EvoTypes.HexCell).deme_ids.clear()
	bw_b.hex_id = "3,0"
	bw_b.urban_hex_ids = ["3,0"]
	(border_world.cells["3,0"] as EvoTypes.HexCell).deme_ids.assign([bw_b.id])
	(border_world.cells["2,0"] as EvoTypes.HexCell).owner_deme_id = bw_b.id
	(border_world.cells["2,0"] as EvoTypes.HexCell).land_use = "crops"
	r._assert(EvoPayoffs.min_urban_distance(bw_a, bw_b, border_world) == 3 and EvoActionMenu.has_territorial_contact(bw_a, bw_b, border_world) and EvoActionMenu.has_social_contact(bw_a, bw_b, border_world), "Distance-3 touching rural fields establish territorial and social contact")
	r._assert(not EvoActionMenu.can_reach_for_conquest(bw_a, bw_b, border_world), "Distance-3 territorial contact does not unlock urban conquest")
	var bw_menu := EvoActionMenu.build(bw_a, border_world)
	r._assert(
		bw_menu.any(func(o: Dictionary) -> bool: return str(o["type"]) == "raid" and str(o["target"]) == bw_b.id)
		and bw_menu.any(func(o: Dictionary) -> bool: return str(o["type"]) == "demand_tribute" and str(o["target"]) == bw_b.id)
		and not bw_menu.any(func(o: Dictionary) -> bool: return str(o["type"]) in ["conquer", "unite"] and str(o["target"]) == bw_b.id),
		"Distance-3 territorial contact unlocks border raid and demand_tribute without urban conquer or unite"
	)

	# Balanced category quotas with 4 adjacent peaceful neighbors (never truncates raid/conquer/demand_tribute) + break_pact & revolt
	var quad_world := EvoPresets.create_preset_world("preset-four-realms", "en")
	var hub: EvoTypes.Deme = quad_world.demes["deme-realm-forest"]
	hub.hex_id = "0,0"
	hub.urban_hex_ids = ["0,0"]
	hub.population = 180
	hub.energy_reserves = 160.0
	for cid in quad_world.cells.keys():
		var qc: EvoTypes.HexCell = quad_world.cells[cid]
		qc.deme_ids.clear()
		qc.owner_deme_id = ""
		qc.land_use = "wild"
		qc.biome = "savanna"
		qc.altitude = 0.45
		qc.current_resources = 200.0
	(quad_world.cells["0,0"] as EvoTypes.HexCell).deme_ids.assign([hub.id])
	var ring_hexes: Array[String] = ["1,0", "0,1", "-1,1", "-1,0"]
	var other_ids: Array[String] = ["deme-realm-steppe", "deme-realm-delta", "deme-realm-hills"]
	var extra_d := EvoTypes.Deme.new()
	extra_d.id = "deme-realm-extra"
	extra_d.name = "Extra Neighbour"
	extra_d.lineage_id = "lineage-extra"
	extra_d.strategy_id = "strat-trade"
	extra_d.population = 100
	extra_d.energy_reserves = 90.0
	quad_world.demes[extra_d.id] = extra_d
	other_ids.append(extra_d.id)
	for i in range(4):
		var od: EvoTypes.Deme = quad_world.demes[other_ids[i]]
		od.hex_id = ring_hexes[i]
		od.urban_hex_ids = [ring_hexes[i]]
		od.population = 100
		od.energy_reserves = 90.0
		(quad_world.cells[ring_hexes[i]] as EvoTypes.HexCell).deme_ids.assign([od.id])
	var quad_menu := EvoActionMenu.build(hub, quad_world)
	r._assert(
		quad_menu.size() <= EvoActionMenu.MAX_OPTIONS
		and quad_menu.any(func(o: Dictionary) -> bool: return str(o["type"]) == "trade")
		and quad_menu.any(func(o: Dictionary) -> bool: return str(o["type"]) == "raid")
		and quad_menu.any(func(o: Dictionary) -> bool: return str(o["type"]) == "conquer")
		and quad_menu.any(func(o: Dictionary) -> bool: return str(o["type"]) == "demand_tribute"),
		"EvoActionMenu balanced category quotas preserve raid, conquer, and demand_tribute alongside diplomacy with 4 peaceful neighbors"
	)

	var ally_rel := EvoTypes.Relation.new()
	ally_rel.pact_turns = 2
	ally_rel.trust = 0.40
	quad_world.relations[EvoRelationsStore.make_pair_key(hub.id, other_ids[0])] = ally_rel
	var vassal_rel := EvoTypes.Relation.new()
	vassal_rel.vassal_turns = 3
	vassal_rel.vassal_of = other_ids[1]
	quad_world.relations[EvoRelationsStore.make_pair_key(hub.id, other_ids[1])] = vassal_rel
	var treaty_menu := EvoActionMenu.build(hub, quad_world)
	r._assert(
		treaty_menu.any(func(o: Dictionary) -> bool: return str(o["key"]) == "break_pact:" + other_ids[0])
		and treaty_menu.any(func(o: Dictionary) -> bool: return str(o["key"]) == "revolt:" + other_ids[1])
		and not treaty_menu.any(func(o: Dictionary) -> bool: return str(o["type"]) in ["raid", "conquer", "demand_tribute"] and str(o["target"]) == other_ids[1]),
		"EvoActionMenu exposes break_pact for allies and revolt (without standard raid/conquer/tribute) against overlord"
	)

	# Prepare /v1/systemone, batched /v1/systemone, and KV-cached /api/chat payloads
	var job := EvoActionPolicy.prepare_deme_menu(west, rift)
	var payload := EvoOllamaClient.build_payload(job, "tev1:4b")
	r._assert(typeof(payload["state"]) == TYPE_STRING and str(payload["state"]) != "", "/v1/systemone payload['state'] is a non-empty plain String")
	r._assert(not payload.has("options") and str(payload["keep_alive"]) == "30m", "/v1/systemone payload omits options override and sets keep_alive='30m'")
	var questions: Dictionary = payload["questions"]
	r._assert(questions.size() == 3 and questions.has("posture") and questions.has("domestic") and questions.has("decision"), "/v1/systemone payload['questions'] has exact 3 entries: 'posture', 'domestic', and 'decision'")
	var q_posture: Dictionary = questions["posture"]
	var q_domestic: Dictionary = questions["domestic"]
	var q_decision: Dictionary = questions["decision"]
	r._assert(str(q_posture["type"]) == "choice" and (q_posture["criteria"] as Dictionary).size() == 3, "'posture' question is type 'choice' with 3 defense posture criteria")
	r._assert(str(q_domestic["type"]) == "choice" and (q_domestic["criteria"] as Dictionary).size() == dom_menu.size(), "'domestic' question is type 'choice' with domestic priority criteria")
	r._assert(str(q_decision["type"]) == "choice" and not (q_decision["criteria"] as Dictionary).is_empty(), "'decision' question is type 'choice' with external action forecast criteria")

	# KV-cached /api/chat payload contract
	r._assert(EvoActionPolicy.CHAT_SYSTEM_PROMPT.length() >= 2200, "CHAT_SYSTEM_PROMPT is long enough (>= 2200 chars / >= 512 tokens) to pin KV-cache Checkpoint 1")
	r._assert(int(EvoActionPolicy.CHAT_OPTIONS["num_predict"]) >= 192, "CHAT_OPTIONS['num_predict'] >= 192 prevents mid-JSON truncation")
	var chat_payload := EvoOllamaClient.build_chat_payload(job, "gemma4:e4b-it-qat")
	var chat_msgs: Array = chat_payload["messages"]
	var chat_fmt: Dictionary = chat_payload["format"]
	var chat_props: Dictionary = chat_fmt["properties"]
	var sys_es := str((chat_msgs[0] as Dictionary)["content"])
	var usr_es := str((chat_msgs[1] as Dictionary)["content"])
	r._assert(
		str(chat_payload["model"]) == "gemma4:e4b-it-qat"
		and bool(chat_payload["stream"]) == false
		and bool(chat_payload["think"]) == false
		and str(chat_payload["keep_alive"]) == "30m"
		and chat_payload["options"] == EvoActionPolicy.CHAT_OPTIONS,
		"build_chat_payload sets fixed CHAT_OPTIONS, stream=false, think=false, keep_alive='30m'"
	)
	r._assert(
		chat_msgs.size() == 2
		and str((chat_msgs[0] as Dictionary)["role"]) == "system"
		and sys_es == EvoActionPolicy.chat_system_prompt("es")
		and sys_es.begins_with(EvoActionPolicy.CHAT_SYSTEM_PROMPT)
		and sys_es.contains(EvoI18n.language_name("es"))
		and str((chat_msgs[1] as Dictionary)["role"]) == "user"
		and usr_es.contains(EvoI18n.language_name("es"))
		and usr_es.length() > 80
		and usr_es.length() < 2400,
		"build_chat_payload uses per-language immutable system prompt prefix and compact user turn with UI language instruction"
	)
	var job_en := EvoActionPolicy.prepare_deme_menu(west, rift, {}, EvoUserSettings.MODE_CHAT_JSON, "en")
	var chat_payload_en := EvoOllamaClient.build_chat_payload(job_en, "gemma4:e4b-it-qat")
	var chat_msgs_en: Array = chat_payload_en["messages"]
	var sys_en := str((chat_msgs_en[0] as Dictionary)["content"])
	var usr_en := str((chat_msgs_en[1] as Dictionary)["content"])
	r._assert(
		sys_en == EvoActionPolicy.chat_system_prompt("en")
		and sys_en != sys_es
		and sys_en.contains(EvoI18n.language_name("en"))
		and usr_en.contains(EvoI18n.language_name("en")),
		"build_chat_payload switches system and user output-language directives when UI lang is 'en'"
	)
	r._assert(
		(chat_props["posture"] as Dictionary)["enum"] == west.posture_forecasts.keys()
		and (chat_props["domestic"] as Dictionary)["enum"] == west.domestic_forecasts.keys()
		and (chat_props["action"] as Dictionary)["enum"] == west.action_forecasts.keys()
		and (chat_props["envoy"] as Dictionary)["type"] == ["string", "null"]
		and (chat_fmt["required"] as Array).has("reason")
		and (chat_fmt["required"] as Array).has("envoy")
		and (chat_fmt["required"] as Array).has("plan"),
		"build_chat_payload JSON schema enums match legal posture/domestic/action menus, allow nullable envoy, and require reason/envoy/plan"
	)

	# Batched /v1/systemone shared-state multi-deme payload
	var four_realms := EvoPresets.create_preset_world("preset-four-realms", "en")
	var fr_demes: Array[EvoTypes.Deme] = []
	var fr_jobs: Array[Dictionary] = []
	for did in ["deme-realm-forest", "deme-realm-steppe"]:
		var d_fr: EvoTypes.Deme = four_realms.demes[did]
		fr_demes.append(d_fr)
		fr_jobs.append(EvoActionPolicy.prepare_deme_menu(d_fr, four_realms))
	var shared_state := EvoSituationReport.build_shared_world_state(four_realms, fr_demes)
	var batched := EvoOllamaClient.build_batched_systemone_payload(fr_jobs, shared_state, "tev1:4b")
	var bq: Dictionary = batched["questions"]
	r._assert(
		str(batched["model"]) == "tev1:4b"
		and str(batched["keep_alive"]) == "30m"
		and str(batched["state"]) == shared_state
		and bq.has("deme-realm-forest__posture") and bq.has("deme-realm-forest__domestic") and bq.has("deme-realm-forest__decision")
		and bq.has("deme-realm-steppe__posture") and bq.has("deme-realm-steppe__domestic") and bq.has("deme-realm-steppe__decision"),
		"build_batched_systemone_payload shares one world state across namespaced multi-deme questions"
	)

	# Purified ethos/doctrine instructions (zero raw biophysical float dumps or numeric if-rules)
	var instr := EvoActionPolicy.build_instructions(west, rift)
	r._assert(instr.contains(EvoSituationReport.doctrine_of(west, rift)) and instr.contains("Cooperative Alliance") and instr.contains("Ethos:"), "EvoActionPolicy.build_instructions embeds doctrine, culture name, and evolving ethos")
	for raw_axis in ["social_cohesion", "spatial_mobility", "innovation_rate", "ecological_impact", "transmission_threshold"]:
		r._assert(not instr.contains(raw_axis), "EvoActionPolicy.build_instructions excludes raw biophysical float label '%s'" % raw_axis)
	r._assert(not instr.contains("if "), "EvoActionPolicy.build_instructions contains no hardcoded if/then rules")

	# Situation report: stable-to-volatile blocks, Horizons, Neighbors & borders, Regional radar (3-4 hexes), scorched ruins, Recent history
	var perim_ids := EvoTypes.urban_perimeter_hex_ids(west, rift)
	for nid in perim_ids:
		var pc: EvoTypes.HexCell = rift.cells[nid]
		if EvoActionMenu.is_passable(pc) and pc.deme_ids.is_empty():
			pc.ruin_turns = 2
			pc.has_ruins = true
			break
	EvoOllamaClient.clear_cache()
	west.domestic_action = "forage"
	west.chosen_action = EvoActionMenu.option("none")
	east.domestic_action = "intensify"
	east.chosen_action = EvoActionMenu.option("none")
	EvoTurnEngine.advance_generation(rift, "en")
	r._assert(not west.memory.is_empty() and not east.memory.is_empty(), "EvoTurnEngine records domestic economic actions in deme.memory when external action is 'none'")

	var report := EvoSituationReport.build(west, rift)
	r._assert(report.contains("IDENTITY:") and report.contains("DOCTRINE:") and report.contains("ETHOS:") and report.contains("Horizons:"), "EvoSituationReport.build includes stable identity, doctrine, ethos, and Horizons blocks")
	r._assert(report.contains("Neighbors & borders:"), "EvoSituationReport.build includes Neighbors & borders")
	r._assert(report.contains("domestic forage, posture open harvest"), "EvoSituationReport.build includes active domestic focus and rural defense posture")
	r._assert(report.contains("scorched ruins 1 turns to recover"), "EvoSituationReport.build reports nearby ruined fields and recovery countdown")
	r._assert(report.contains("Recent history:") and report.contains("foraged"), "EvoSituationReport.build includes Recent history with deme's own past turn actions")
	var fr_report := EvoSituationReport.build(four_realms.demes["deme-realm-forest"], four_realms)
	r._assert(fr_report.contains("Regional radar (3-4 hexes):"), "EvoSituationReport.build reports Regional radar (3-4 hexes) for 3-4 hex distant realms")


static func _test_slot_routing_and_deterministic_turn_sampling(r) -> void:
	print("-- Testing Faction Slot Routing, Control Mode & Deterministic TEMPERATURE=0.45 Turn Sampling --")
	r._assert(is_equal_approx(EvoActionPolicy.TEMPERATURE, 0.45), "EvoActionPolicy.TEMPERATURE is 0.45")

	var prev_mode := EvoUserSettings.cognitive_mode
	var prev_p := EvoUserSettings.primary_model
	var prev_s := EvoUserSettings.secondary_model
	var prev_so := EvoUserSettings.systemone_model
	var prev_duel := EvoUserSettings.dual_model_duel

	# 1. Single-pinned default model routing (zero VRAM swap) + opt-in dual_model_duel A/B routing
	EvoUserSettings.cognitive_mode = EvoUserSettings.MODE_CHAT_JSON
	EvoUserSettings.primary_model = "gemma4:e4b-it-qat"
	EvoUserSettings.secondary_model = "ornith-1.5:9b"
	EvoUserSettings.dual_model_duel = false
	r._assert(
		EvoDecisionModel.resolve_model_for_slot("A") == "gemma4:e4b-it-qat"
		and EvoDecisionModel.resolve_model_for_slot("B") == "gemma4:e4b-it-qat",
		"Single-pinned default (dual_model_duel=false) routes all slots to primary active model"
	)

	var world := EvoPresets.create_preset_world("preset-rift-savanna", "en", "strat-expansion", "strat-trade")
	var da: EvoTypes.Deme = world.demes["deme-rift-west"]
	var db: EvoTypes.Deme = world.demes["deme-rift-east"]
	EvoDecisionModel.reassign_world_models(world)
	r._assert(da.decision_model_tag == "gemma4:e4b-it-qat" and db.decision_model_tag == "gemma4:e4b-it-qat", "reassign_world_models pins single active model across all demes by default")

	EvoUserSettings.dual_model_duel = true
	EvoDecisionModel.reassign_world_models(world)
	r._assert(da.decision_model_tag == "gemma4:e4b-it-qat" and db.decision_model_tag == "ornith-1.5:9b", "Opt-in dual_model_duel=true assigns distinct models by faction_slot")

	EvoUserSettings.cognitive_mode = EvoUserSettings.MODE_SYSTEMONE_BATCHED
	EvoUserSettings.systemone_model = "tev1:4b"
	EvoUserSettings.dual_model_duel = false
	EvoDecisionModel.reassign_world_models(world)
	r._assert(da.decision_model_tag == "tev1:4b" and db.decision_model_tag == "tev1:4b", "systemone_batched mode pins single decision model across all slots")

	# Mode-switch status race safety: stale status from opposite mode still resolves active mode's model pool
	var stale_chat_status := {
		"cognitive_mode": EvoUserSettings.MODE_CHAT_JSON,
		"primary_tag": "gemma4:e4b-it-qat",
		"secondary_tag": "gemma4:e4b-it-qat",
		"primary_ready": true,
		"secondary_ready": true,
		"chat_models": ["gemma4:e4b-it-qat"],
		"decision_models": ["tev1:4b", "d3:4b"]
	}
	r._assert(
		EvoOllamaClient._resolve_ollama_model_for_tag("tev1:4b", stale_chat_status) == "tev1:4b",
		"Mode switch chat_json -> systemone_batched resolves decision model 'tev1:4b' even with stale chat_json status"
	)
	EvoUserSettings.cognitive_mode = EvoUserSettings.MODE_CHAT_JSON
	var stale_s1_status := {
		"cognitive_mode": EvoUserSettings.MODE_SYSTEMONE_BATCHED,
		"primary_tag": "tev1:4b",
		"secondary_tag": "tev1:4b",
		"primary_ready": true,
		"secondary_ready": true,
		"chat_models": ["gemma4:e4b-it-qat"],
		"decision_models": ["tev1:4b", "d3:4b"]
	}
	r._assert(
		EvoOllamaClient._resolve_ollama_model_for_tag("gemma4:e4b-it-qat", stale_s1_status) == "gemma4:e4b-it-qat",
		"Mode switch systemone_batched -> chat_json resolves chat model 'gemma4:e4b-it-qat' even with stale systemone status"
	)

	EvoUserSettings.cognitive_mode = prev_mode
	EvoUserSettings.primary_model = prev_p
	EvoUserSettings.secondary_model = prev_s
	EvoUserSettings.systemone_model = prev_so
	EvoUserSettings.dual_model_duel = prev_duel

	# 2. Flat per-option Boltzmann sharpening at TEMPERATURE=0.45 (no multi-target category inflation)
	var single_sharp := EvoActionPolicy._sharpen_and_normalize({"forage": 0.55, "intensify": 0.45}, ["forage", "intensify"])
	r._assert(float(single_sharp["forage"]) > 0.55, "TEMPERATURE=0.45 sharpens singleton raw probability 0.55 upward (%.4f)" % float(single_sharp["forage"]))
	var multi_keys: Array = ["none", "trade:b", "trade:c", "trade:d"]
	var multi_raw := {"none": 0.25, "trade:b": 0.15, "trade:c": 0.15, "trade:d": 0.15}
	var multi_sharp := EvoActionPolicy._sharpen_and_normalize(multi_raw, multi_keys)
	r._assert(
		float(multi_sharp["none"]) > 0.45
		and float(multi_sharp["none"]) > float(multi_sharp["trade:b"]) * 2.5,
		"Flat Boltzmann sharpening preserves stronger singleton 'none' (%.4f) without N^2.22 multi-target inflation (each trade=%.4f)" % [float(multi_sharp["none"]), float(multi_sharp["trade:b"])]
	)

	# 3. apply_live_result sets deterministic argmax preview on action, domestic, and posture WITHOUT consuming state.rng
	db.population = 150
	db.energy_reserves = 120.0
	EvoActionPolicy.prepare_deme_menu(da, world)
	EvoActionPolicy.prepare_deme_menu(db, world)
	var ext_key_a := ""
	for k in da.action_forecasts.keys():
		if str(k) != "none":
			ext_key_a = str(k)
			break
	var ext_key_b := ""
	for k in db.action_forecasts.keys():
		if str(k) != "none":
			ext_key_b = str(k)
			break
	r._assert(ext_key_a != "" and ext_key_b != "", "Both test demes expose non-'none' external actions for live evaluation sampling")
	world.rng.seed = 202611
	var rng_state_before := world.rng.state
	var live_entry_a := {
		"probabilities": {ext_key_a: 0.55, "none": 0.45},
		"domestic_probabilities": {"forage": 0.55, "intensify": 0.45},
		"posture_probabilities": {"open_harvest": 0.25, "patrol_fields": 0.60, "mobilized_garrison": 0.15},
		"confidence": 0.88
	}
	var live_entry_b := {
		"probabilities": {"none": 0.56, ext_key_b: 0.44},
		"domestic_probabilities": {"intensify": 0.58, "forage": 0.42},
		"posture_probabilities": {"open_harvest": 0.20, "patrol_fields": 0.25, "mobilized_garrison": 0.55},
		"confidence": 0.91
	}
	EvoActionPolicy.apply_live_result(da, live_entry_a)
	EvoActionPolicy.apply_live_result(db, live_entry_b)
	r._assert(world.rng.state == rng_state_before, "EvoActionPolicy.apply_live_result does NOT consume state.rng")
	r._assert(
		str(da.chosen_action["key"]) == ext_key_a
		and da.domestic_action == "forage"
		and da.defense_posture == "patrol_fields",
		"apply_live_result sets deterministic argmax preview on external action, domestic_action, and defense_posture"
	)
	r._assert(float(da.domestic_probabilities["forage"]) > 0.55, "TEMPERATURE=0.45 sharpens domestic probability 0.55 upward (%.4f)" % float(da.domestic_probabilities["forage"]))

	# 4. finalize_turn_decisions samples stochastically from state.rng in sorted deme_id order and is 100% seed-reproducible
	var world_clone := EvoTypes.WorldState.from_dict(world.to_dict())
	var clone_da: EvoTypes.Deme = world_clone.demes["deme-rift-west"]
	var clone_db: EvoTypes.Deme = world_clone.demes["deme-rift-east"]
	EvoActionPolicy.prepare_deme_menu(clone_da, world_clone)
	EvoActionPolicy.prepare_deme_menu(clone_db, world_clone)
	# Apply in reverse arrival order on clone to prove finalize_turn_decisions sorts deme_ids deterministically
	EvoActionPolicy.apply_live_result(clone_db, live_entry_b)
	EvoActionPolicy.apply_live_result(clone_da, live_entry_a)

	world.rng.seed = 987654
	world_clone.rng.seed = 987654
	EvoDecisionModel.finalize_turn_decisions(world)
	EvoDecisionModel.finalize_turn_decisions(world_clone)
	r._assert(world.rng.state != rng_state_before and da.pending_raw_eval.is_empty() and db.pending_raw_eval.is_empty(), "finalize_turn_decisions consumes state.rng and clears pending_raw_eval")
	r._assert(
		str(da.chosen_action["key"]) == str(clone_da.chosen_action["key"])
		and str(db.chosen_action["key"]) == str(clone_db.chosen_action["key"])
		and da.domestic_action == clone_da.domestic_action
		and db.domestic_action == clone_db.domestic_action
		and da.defense_posture == clone_da.defense_posture
		and db.defense_posture == clone_db.defense_posture
		and world.rng.state == world_clone.rng.state,
		"finalize_turn_decisions samples identically in sorted deme_id order regardless of async worker completion order"
	)

	# Verify non-argmax outcome occurs across repeated rolls (true stochastic sampling, not frozen argmax)
	var saw_intensify := false
	var saw_none := false
	var test_rng := RandomNumberGenerator.new()
	test_rng.seed = 12345
	for _i in range(40):
		EvoActionPolicy.sample_turn_decisions(da, test_rng)
		if da.domestic_action == "intensify":
			saw_intensify = true
		if str(da.chosen_action["key"]) == "none":
			saw_none = true
		if saw_intensify and saw_none:
			break
	r._assert(saw_intensify and saw_none, "sample_turn_decisions samples non-dominant domestic and external options proportionally at TEMPERATURE=0.45")

	# 5. Dual-mode chat_json apply_live_result: populates reason/plan/envoy and clears envoy for non-deme targets
	var chat_trade_key := "trade:" + db.id
	var chat_entry := {
		"mode": EvoUserSettings.MODE_CHAT_JSON,
		"chosen_action_key": chat_trade_key,
		"domestic_action": "forage",
		"defense_posture": "patrol_fields",
		"reason": "Trade strengthens our commercial ties safely.",
		"envoy": "Let our caravans prosper together.",
		"plan": "Build trust toward a formal alliance.",
		"confidence": 0.88
	}
	EvoActionPolicy.apply_live_result(da, chat_entry, world)
	r._assert(
		str(da.chosen_action["key"]) == chat_trade_key
		and da.domestic_action == "forage"
		and da.defense_posture == "patrol_fields"
		and da.last_reason == "Trade strengthens our commercial ties safely."
		and da.current_plan == "Build trust toward a formal alliance."
		and da.last_envoy_sent == "Let our caravans prosper together.",
		"chat_json apply_live_result populates action, posture, domestic, last_reason, current_plan, and last_envoy_sent"
	)
	EvoActionPolicy.sample_turn_decisions(da, test_rng)
	r._assert(str(da.chosen_action["key"]) == chat_trade_key and da.domestic_action == "forage", "sample_turn_decisions preserves coherent chat_json choice without overriding LLM reasoning")

	var settle_key := ""
	for k in da.action_forecasts.keys():
		if str(k).begins_with("settle:"):
			settle_key = str(k)
			break
	var chat_non_deme := {
		"mode": EvoUserSettings.MODE_CHAT_JSON,
		"chosen_action_key": settle_key if settle_key != "" else "none",
		"domestic_action": "forage",
		"defense_posture": "open_harvest",
		"reason": "Expanding onto fertile frontier land.",
		"envoy": "This envoy should be cleared for hex targets.",
		"plan": "Establish new frontier outpost.",
		"confidence": 0.88
	}
	EvoActionPolicy.apply_live_result(da, chat_non_deme, world)
	r._assert(da.last_envoy_sent == "", "chat_json apply_live_result clears last_envoy_sent on non-deme targets (settle/none)")

	var chat_null_envoy := {
		"mode": EvoUserSettings.MODE_CHAT_JSON,
		"chosen_action_key": chat_trade_key,
		"domestic_action": "forage",
		"defense_posture": "patrol_fields",
		"reason": "",
		"envoy": null,
		"plan": "Asegurar reservas antes de la sequía.",
		"confidence": 0.88
	}
	EvoActionPolicy.apply_live_result(da, chat_null_envoy, world, "es")
	r._assert(
		da.last_envoy_sent == "" and da.last_reason.contains("eligió"),
		"chat_json apply_live_result maps null envoy to empty string and localizes fallback reason in 'es'"
	)
	EvoActionPolicy.apply_live_result(da, chat_null_envoy, world, "en")
	r._assert(
		da.last_envoy_sent == "" and da.last_reason.contains("chose"),
		"chat_json apply_live_result localizes fallback reason in 'en'"
	)

	da.current_plan = ""
	EvoActionPolicy.apply_solitaire_decision(da, world, "es")
	r._assert(
		da.last_reason.contains("Asentamiento aislado") and da.current_plan.contains("Crecer población"),
		"apply_solitaire_decision localizes reason and plan via EvoI18n in 'es'"
	)
	da.current_plan = ""
	EvoActionPolicy.apply_solitaire_decision(da, world, "en")
	r._assert(
		da.last_reason.contains("Isolated settlement") and da.current_plan.contains("Grow population"),
		"apply_solitaire_decision localizes reason and plan via EvoI18n in 'en'"
	)
	EvoOllamaClient.clear_cache()


static func _test_ollama_reliability_and_parsers(r) -> void:
	print("-- Testing Ollama Monotonic Revisions, Malformed JSON Resilience, NDJSON Pulls, Status Revisions & Upstream Tags --")
	EvoOllamaClient.wait_for_workers()

	# 1. BUG-P0-02: clear_cache() keeps _completed_revision strictly monotonic and pop_newly_completed() never wipes batches
	EvoOllamaClient.clear_cache()
	var rev_c1 := int(EvoOllamaClient.pop_newly_completed(-1)["revision"])
	EvoOllamaClient.clear_cache()
	var rev_c2 := int(EvoOllamaClient.pop_newly_completed(-1)["revision"])
	r._assert(rev_c1 > 0 and rev_c2 > rev_c1, "clear_cache() increments _completed_revision monotonically instead of resetting to 0 (%d -> %d)" % [rev_c1, rev_c2])

	# Simulate Turn 1 publish -> pop -> Turn 2 clear_cache() -> fast publish -> pop with Turn 1 revision
	EvoOllamaClient._publish_results(EvoOllamaClient._cache_epoch, {
		"deme-turn1": {"mode": EvoUserSettings.MODE_CHAT_JSON, "chosen_action_key": "none", "confidence": 0.88}
	})
	var pop_t1 := EvoOllamaClient.pop_newly_completed(-1)
	var rev_t1 := int(pop_t1["revision"])
	r._assert(
		rev_t1 > rev_c2 and (pop_t1["newly_completed"] as Dictionary).has("deme-turn1"),
		"Turn 1 pop_newly_completed returns published batch and advances revision"
	)

	EvoOllamaClient.clear_cache()
	var stale_epoch := EvoOllamaClient._cache_epoch - 1
	EvoOllamaClient._publish_results(stale_epoch, {
		"deme-stale": {"mode": EvoUserSettings.MODE_CHAT_JSON, "chosen_action_key": "none", "confidence": 0.5}
	})
	r._assert(
		(EvoOllamaClient.pop_newly_completed(rev_t1)["newly_completed"] as Dictionary).is_empty(),
		"Stale epoch results are discarded after clear_cache()"
	)

	EvoOllamaClient._publish_results(EvoOllamaClient._cache_epoch, {
		"deme-turn2": {"mode": EvoUserSettings.MODE_CHAT_JSON, "chosen_action_key": "trade:b", "confidence": 0.88}
	})
	var rev_t2_now := EvoOllamaClient._completed_revision
	# Passing exact current revision (the old P0 destructive-wipe condition) must STILL return the batch
	var pop_same_rev := EvoOllamaClient.pop_newly_completed(rev_t2_now)
	r._assert(
		int(pop_same_rev["revision"]) > rev_t1
		and (pop_same_rev["newly_completed"] as Dictionary).has("deme-turn2"),
		"pop_newly_completed never discards non-empty queue even when last_seen_rev matches current revision"
	)
	var pop_after_drain := EvoOllamaClient.pop_newly_completed(rev_t2_now)
	r._assert(
		(pop_after_drain["newly_completed"] as Dictionary).is_empty(),
		"pop_newly_completed returns empty dictionary once queue has been drained"
	)
	EvoOllamaClient.clear_cache()

	# 2. BUG-P1-15: Malformed & partial Ollama JSON parser resilience (zero crashes)
	r._assert(EvoOllamaClient.parse_chat_response({}).is_empty(), "parse_chat_response rejects empty response")
	r._assert(EvoOllamaClient.parse_chat_response({"message": null}).is_empty(), "parse_chat_response rejects null message")
	r._assert(EvoOllamaClient.parse_chat_response({"message": ["bad"]}).is_empty(), "parse_chat_response rejects array message")
	r._assert(EvoOllamaClient.parse_chat_response({"message": {"content": null}}).is_empty(), "parse_chat_response rejects null content")
	r._assert(EvoOllamaClient.parse_chat_response({"message": {"content": 42}}).is_empty(), "parse_chat_response rejects non-string content")
	r._assert(EvoOllamaClient.parse_chat_response({"message": {"content": "{\"action\":\"none\""}}).is_empty(), "parse_chat_response rejects truncated JSON content")
	r._assert(EvoOllamaClient.parse_chat_response({"message": {"content": "[1, 2, 3]"}}).is_empty(), "parse_chat_response rejects JSON array content")
	r._assert(EvoOllamaClient.parse_chat_response({"message": {"content": "{\"action\":\"none\",\"domestic\":\"forage\"}"}}).is_empty(), "parse_chat_response rejects missing posture field")
	r._assert(EvoOllamaClient.parse_chat_response({"message": {"content": "{\"action\":null,\"domestic\":\"forage\",\"posture\":\"open_harvest\"}"}}).is_empty(), "parse_chat_response rejects null action field")
	r._assert(EvoOllamaClient.parse_chat_response({"message": {"content": "{\"action\":[\"none\"],\"domestic\":\"forage\",\"posture\":\"open_harvest\"}"}}).is_empty(), "parse_chat_response rejects non-string action field")

	var chat_ok := EvoOllamaClient.parse_chat_response({
		"message": {
			"content": JSON.stringify({
				"action": " trade:deme-b ",
				"domestic": "forage",
				"posture": "patrol_fields",
				"reason": "Secure surplus grain.",
				"envoy": "null",
				"plan": 123
			})
		}
	})
	r._assert(
		str(chat_ok["chosen_action_key"]) == "trade:deme-b"
		and str(chat_ok["domestic_action"]) == "forage"
		and str(chat_ok["defense_posture"]) == "patrol_fields"
		and str(chat_ok["envoy"]) == ""
		and str(chat_ok["plan"]) == "",
		"parse_chat_response trims valid fields, strips string 'null' envoy, and safely defaults non-string optional fields"
	)

	var dirty_probs := EvoOllamaClient.normalize_probabilities(
		{"forage": null, "intensify": "bad", "fortify": 0.6, "innovate": [1], "bad_nan": NAN, "neg": -2.0},
		["forage", "intensify", "fortify", "innovate", "bad_nan", "neg"]
	)
	r._assert(
		is_equal_approx(float(dirty_probs["fortify"]), 1.0) and is_equal_approx(float(dirty_probs["forage"]), 0.0),
		"normalize_probabilities ignores null/string/array/NaN/negative entries without crashing"
	)
	r._assert(
		EvoOllamaClient.normalize_probabilities({"forage": null, "intensify": "bad"}, ["forage", "intensify"]).is_empty(),
		"normalize_probabilities returns empty dictionary when no valid positive probability exists"
	)

	var s1_chunk: Array[Dictionary] = [
		{
			"deme_id": "deme-ok",
			"posture_criteria": {"open_harvest": "a", "patrol_fields": "b"},
			"domestic_criteria": {"forage": "a", "intensify": "b"},
			"criteria": {"none": "a", "trade:b": "b"}
		},
		{
			"deme_id": "deme-bad",
			"posture_criteria": {"open_harvest": "a", "patrol_fields": "b"},
			"domestic_criteria": {"forage": "a", "intensify": "b"},
			"criteria": {"none": "a", "trade:b": "b"}
		},
		{
			"deme_id": "deme-solo",
			"posture_criteria": {"open_harvest": "a"},
			"domestic_criteria": {"forage": "a"},
			"criteria": {"none": "a"}
		}
	]
	r._assert(EvoOllamaClient.parse_systemone_response({}, s1_chunk).is_empty(), "parse_systemone_response rejects empty dict")
	r._assert(EvoOllamaClient.parse_systemone_response({"answers": null}, s1_chunk).is_empty(), "parse_systemone_response rejects null answers")
	r._assert(EvoOllamaClient.parse_systemone_response({"answers": ["bad"]}, s1_chunk).is_empty(), "parse_systemone_response rejects array answers")

	var partial_s1 := EvoOllamaClient.parse_systemone_response({
		"answers": {
			"deme-ok__posture": {"probabilities": {"open_harvest": 0.7, "patrol_fields": 0.3}, "confidence": 0.8},
			"deme-ok__domestic": {"probabilities": {"forage": 0.6, "intensify": 0.4}, "confidence": 0.75},
			"deme-ok__decision": {"probabilities": {"none": 0.2, "trade:b": 0.8}, "confidence": 1.4},
			"deme-bad__posture": null,
			"deme-bad__domestic": {"probabilities": "not-a-dict"},
			"deme-bad__decision": {"probabilities": {"none": null, "trade:b": []}},
			"deme-solo__posture": {"probabilities": {"open_harvest": 1.0}},
			"deme-solo__domestic": {"probabilities": {"forage": 1.0}, "confidence": "invalid"}
		}
	}, s1_chunk)
	r._assert(
		partial_s1.has("deme-ok")
		and not partial_s1.has("deme-bad")
		and partial_s1.has("deme-solo")
		and is_equal_approx(float((partial_s1["deme-ok"] as Dictionary)["confidence"]), 1.0)
		and is_equal_approx(float((partial_s1["deme-solo"] as Dictionary)["confidence"]), 0.5),
		"parse_systemone_response keeps valid and solo demes while safely skipping malformed entries and clamping/defaulting confidence"
	)

	# 3. BUG-P1-16: NDJSON pull stream mid-disconnect failure & trailing-buffer parsing
	var pull_disconnect := EvoOllamaRegistry.evaluate_pull_chunks(
		["{\"status\":\"pulling manifest\"}\n{\"status\":\"downloading\",\"completed\":35,\"total\":100}\n"],
		"gemma4:e4b-it-qat"
	)
	r._assert(
		not bool(pull_disconnect["ok"])
		and not bool(pull_disconnect["saw_success"])
		and not bool(pull_disconnect["had_error"])
		and is_equal_approx(float(pull_disconnect["percent"]), 35.0),
		"NDJSON pull stream mid-disconnect at 35% without 'success' reports failure"
	)

	var pull_trailing_err := EvoOllamaRegistry.evaluate_pull_chunks(
		["{\"status\":\"pulling manifest\"}\n{\"error\":\"pull model manifest: file does not exist\"}"],
		"missing:latest"
	)
	r._assert(
		not bool(pull_trailing_err["ok"])
		and bool(pull_trailing_err["had_error"])
		and str(pull_trailing_err["error_text"]).contains("file does not exist"),
		"NDJSON pull stream parses trailing non-newline {\"error\": ...} chunk as failure"
	)

	var pull_trailing_ok := EvoOllamaRegistry.evaluate_pull_chunks(
		["{\"status\":\"downloading\",\"completed\":100,\"total\":100}\n{\"status\":\"success\"}"],
		"gemma4:e4b-it-qat"
	)
	r._assert(
		bool(pull_trailing_ok["ok"])
		and bool(pull_trailing_ok["saw_success"])
		and is_equal_approx(float(pull_trailing_ok["percent"]), 100.0),
		"NDJSON pull stream parses trailing non-newline {\"status\":\"success\"} chunk as success"
	)

	var pull_split := EvoOllamaRegistry.evaluate_pull_chunks(
		["{\"status\":\"down", "loading\",\"completed\":50,\"total\":100}\n{\"status\":\"suc", "cess\"}\n"],
		"gemma4:e4b-it-qat"
	)
	r._assert(
		bool(pull_split["ok"]) and bool(pull_split["saw_success"]),
		"NDJSON pull stream reassembles lines split across TCP chunks"
	)

	var pull_err_after_ok := EvoOllamaRegistry.evaluate_pull_chunks(
		["{\"status\":\"success\"}\n{\"error\":\"disk full\"}"],
		"gemma4:e4b-it-qat"
	)
	r._assert(
		not bool(pull_err_after_ok["ok"]) and bool(pull_err_after_ok["had_error"]),
		"NDJSON pull stream rejects stream when trailing error follows success"
	)

	# 4. BUG-P1-20 & Perf Rank #12: status_revision, probe_running & cached read-only snapshot
	var st_launch := EvoOllamaClient.check_ollama_status(true)
	var expected_keys: Array[String] = [
		"probed", "connected", "cognitive_mode", "primary_ready", "secondary_ready",
		"both_ready", "primary_tag", "secondary_tag", "chat_models", "decision_models",
		"missing_models", "missing_commands", "status_revision", "probe_running"
	]
	var has_all_keys := true
	for k in expected_keys:
		if not st_launch.has(k):
			has_all_keys = false
			break
	r._assert(has_all_keys, "check_ollama_status() preserves all 12 legacy keys plus status_revision and probe_running")
	r._assert(bool(st_launch["probe_running"]), "check_ollama_status(true) immediately reports probe_running=true")

	var wait_start_ms := Time.get_ticks_msec()
	var st_done := EvoOllamaClient.check_ollama_status(false)
	while bool(st_done["probe_running"]) and (Time.get_ticks_msec() - wait_start_ms) < 2500:
		OS.delay_msec(5)
		st_done = EvoOllamaClient.check_ollama_status(false)
	r._assert(
		bool(st_done["probed"])
		and not bool(st_done["probe_running"])
		and int(st_done["status_revision"]) > int(st_launch["status_revision"]),
		"Completed status probe clears probe_running and increments status_revision monotonically (%d -> %d)" % [
			int(st_launch["status_revision"]), int(st_done["status_revision"])
		]
	)
	var st_cached := EvoOllamaClient.check_ollama_status(false)
	r._assert(
		is_same(st_done, st_cached) and st_cached.is_read_only(),
		"check_ollama_status(false) returns cached read-only snapshot without deep-copying when unchanged"
	)
	var st_sync := EvoOllamaClient._probe_ollama_status_sync()
	r._assert(
		int(st_sync["status_revision"]) == int(st_done["status_revision"]) + 1
		and not bool(st_sync["probe_running"]),
		"_probe_ollama_status_sync() advances status_revision without clobbering probe_running"
	)

	# 5. BUG-P2-12: Upstream /api/tags without 'capabilities' accepts chat models & filters embedding models
	var upstream_tags: Array = [
		{"name": "llama3.2:latest"},
		{"name": "gemma4:e4b-it-qat"},
		{"name": "nomic-embed-text:latest"},
		{"name": "bge-m3:latest"},
		{"name": "mxbai-embed-large:latest"},
		{"name": "all-minilm:latest"},
		{"name": "bge-reranker-v2-m3:latest"},
		{"bad_key": "ignored"},
		"not-a-dict"
	]
	var upstream_chat := EvoOllamaClient.filter_chat_models_from_tags(upstream_tags)
	var upstream_dec := EvoOllamaClient.filter_decision_models_from_tags(upstream_tags)
	var expected_upstream_chat: Array[String] = ["gemma4:e4b-it-qat", "llama3.2:latest"]
	r._assert(
		upstream_chat == expected_upstream_chat and upstream_dec.is_empty(),
		"Upstream /api/tags without capabilities includes chat models in preferred order, filters embedding models, and keeps decision filter strict"
	)

	var cap_tags: Array = [
		{"name": "gemma4:e4b-it-qat", "capabilities": ["completion"]},
		{"name": "tev1:4b", "capabilities": ["decision"]},
		{"name": "custom-vec:latest", "capabilities": ["embedding"]}
	]
	var expected_cap_chat: Array[String] = ["gemma4:e4b-it-qat"]
	var expected_cap_dec: Array[String] = ["tev1:4b"]
	r._assert(
		EvoOllamaClient.filter_chat_models_from_tags(cap_tags) == expected_cap_chat
		and EvoOllamaClient.filter_decision_models_from_tags(cap_tags) == expected_cap_dec,
		"/api/tags entries with explicit capabilities filter strictly by completion vs decision"
	)

	# 6. BUG-P2-10: Mode captured per job at enqueue time survives immediate cognitive_mode switch
	var prev_mode := EvoUserSettings.cognitive_mode
	EvoUserSettings.cognitive_mode = EvoUserSettings.MODE_CHAT_JSON
	var stamped_jobs := EvoOllamaClient.prepare_queued_jobs([
		{"deme_id": "deme-mode-a", "preferred_tag": "gemma4:e4b-it-qat"}
	])
	EvoUserSettings.cognitive_mode = EvoUserSettings.MODE_SYSTEMONE_BATCHED
	var pools := {
		"chat_models": ["gemma4:e4b-it-qat"],
		"decision_models": ["tev1:4b"]
	}
	r._assert(
		str(stamped_jobs[0]["mode"]) == EvoUserSettings.MODE_CHAT_JSON
		and EvoOllamaClient._resolve_ollama_model_for_tag(
			str(stamped_jobs[0]["preferred_tag"]),
			pools,
			str(stamped_jobs[0]["mode"]),
			str(stamped_jobs[0]["active_primary"]),
			str(stamped_jobs[0]["active_secondary"]),
			1 if bool(stamped_jobs[0]["dual_model_duel"]) else 0
		) == "gemma4:e4b-it-qat",
		"prepare_queued_jobs captures cognitive_mode per job so worker resolution ignores subsequent global mode switches"
	)
	EvoUserSettings.cognitive_mode = prev_mode
	EvoOllamaClient.clear_cache()


static func _test_nonblocking_async_decision_and_smooth_panning(r) -> void:
	print("-- Testing Non-Blocking Async Decision Model & Smooth Late-Game Panning --")
	var t0_usec := Time.get_ticks_usec()
	var status := EvoDecisionModel.check_ollama_status(true)
	var status_ms := float(Time.get_ticks_usec() - t0_usec) / 1000.0
	r._assert(status.has("primary_tag") and status.has("secondary_tag"), "check_ollama_status(true) returns valid status dictionary immediately")
	r._assert(status_ms < 15.0, "check_ollama_status(true) is non-blocking on main thread (took %.3f ms)" % status_ms)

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

	main.load_preset("preset-rift-savanna")
	main.hud._set_startup_blocked(false)
	var state := main.world_state

	var land_hexes: Array[String] = []
	for hid in state.cells.keys():
		var c: EvoTypes.HexCell = state.cells[hid]
		if c.biome != "ocean" and c.deme_ids.is_empty():
			land_hexes.append(hid)

	for i in range(14):
		var target_hid := land_hexes[i % land_hexes.size()]
		var d := EvoTypes.Deme.new()
		d.id = "deme-perf-test-%d" % i
		d.name = "Clan Perf %d" % i
		d.hex_id = target_hid
		d.urban_hex_ids = [target_hid]
		d.faction_slot = "A" if (i % 2 == 0) else "B"
		d.population = 80 + (i * 15)
		d.energy_reserves = 60.0 + float(i * 2)
		d.lineage_id = "lineage-rift-west" if (i % 2 == 0) else "lineage-rift-east"
		d.strategy_id = "strat-cooperation" if (i % 2 == 0) else "strat-war"
		d.color = "#f59e0b" if (i % 2 == 0) else "#10b981"
		d.biological_trait_ids.assign(["bio-thermal-tolerance", "bio-social-instinct"])
		if i % 3 == 0:
			d.cultural_trait_ids.assign(["cul-communal-conservation"])
		d.decision_model_tag = EvoDecisionModel.resolve_model_for_slot(d.faction_slot)
		state.demes[d.id] = d
		(state.cells[target_hid] as EvoTypes.HexCell).deme_ids.append(d.id)

	r._assert(state.demes.size() >= 16, "Late-game stress world populated with %d demes" % state.demes.size())

	EvoDecisionModel.wait_for_workers()
	var eval_start_usec := Time.get_ticks_usec()
	EvoDecisionModel.evaluate_all_demes(state, "es")
	var eval_ms := float(Time.get_ticks_usec() - eval_start_usec) / 1000.0
	r._assert(eval_ms < 25.0, "evaluate_all_demes with 16 demes & live models enabled is non-blocking (took %.3f ms)" % eval_ms)

	main.world_renderer.refresh()
	main.world_renderer._process(0.016)
	r._assert(main.world_renderer.terrain != null and main.world_renderer.terrain._terrain_mesh_inst.mesh != null, "WorldRenderer 3D terrain mesh populated")
	r._assert(main.world_renderer.flora != null and main.world_renderer.flora.get_draw_call_count() > 0, "WorldRenderer 3D instanced flora batches populated")
	r._assert(main.world_renderer.settlements != null and main.world_renderer.settlements._anchors.size() >= 16, "WorldRenderer 3D settlement anchors populated for all 16+ demes")
	r._assert(main.world_renderer.interactions != null and main.world_renderer.interactions._layer1_root.get_child_count() >= 4, "WorldRenderer 3D interaction layers populated")

	var max_step_and_frame_ms: float = 0.0
	var max_pan_frame_ms: float = 0.0
	for _step_i in range(6):
		EvoOllamaClient.clear_cache()
		main.camera.focus_world_pos(main.camera.get_target_pos() + Vector3(0.45, 0.0, -0.30), main.camera.get_distance(), false)
		main.camera.set_yaw(main.camera.get_yaw() + 0.08, false)
		var frame_t0 := Time.get_ticks_usec()
		main.step_generation()
		main.camera._process(0.016)
		main.world_renderer._process(0.016)
		main._process(0.016)
		var frame_ms := float(Time.get_ticks_usec() - frame_t0) / 1000.0
		max_step_and_frame_ms = maxf(max_step_and_frame_ms, frame_ms)

		main.camera.focus_world_pos(main.camera.get_target_pos() + Vector3(-0.25, 0.0, 0.18), main.camera.get_distance(), false)
		var pan_t0 := Time.get_ticks_usec()
		main.camera._process(0.016)
		main.world_renderer._process(0.016)
		main._process(0.016)
		max_pan_frame_ms = maxf(max_pan_frame_ms, float(Time.get_ticks_usec() - pan_t0) / 1000.0)

	print("[PERF] check_ollama_status=%.3f ms | evaluate_all_demes(16)=%.3f ms | max_turn_step_while_panning=%.3f ms | max_pan_frame=%.3f ms" % [
		status_ms, eval_ms, max_step_and_frame_ms, max_pan_frame_ms
	])
	r._assert(max_pan_frame_ms < 10.0, "3D camera panning frame with 16 demes renders smoothly without rebuild stutter (max %.3f ms)" % max_pan_frame_ms)
	r._assert(max_step_and_frame_ms < 75.0, "Turn step + 3D diorama rebuild while orbiting with 16 demes completes promptly (max %.3f ms)" % max_step_and_frame_ms)

	main.camera.reset_camera(true)
	r._assert(
		is_equal_approx(main.camera.get_yaw(), EvoCameraController.DEFAULT_YAW)
		and is_equal_approx(main.camera.get_distance(), EvoCameraController.DEFAULT_DISTANCE),
		"3D camera reset_camera(true) restores default yaw and distance"
	)

	main.camera.set_yaw(0.85, true)
	r._assert(is_equal_approx(main.camera.get_yaw(), 0.85), "3D camera set_yaw(0.85, true) updates yaw immediately")

	main.camera.apply_preset("fit", true)
	var fit_dist := main.camera.get_distance()
	r._assert(fit_dist >= EvoCameraController.MIN_DISTANCE and fit_dist <= EvoCameraController.MAX_DISTANCE, "3D camera apply_preset('fit', true) sets bounded fit distance (%.2f)" % fit_dist)

	main.camera.apply_preset("high", true)
	r._assert(is_equal_approx(main.camera.get_pitch_deg(), 72.0), "3D camera apply_preset('high', true) switches pitch to 72 degrees")

	main.camera.zoom_by(-0.25)
	for _z in range(25):
		main.camera._process(0.05)
	r._assert(main.camera.get_distance() < fit_dist, "3D camera zoom_by(-0.25) smoothly decreases camera distance")

	var outer_xz := EvoWorldCoords.hex_to_xz(5, 0)
	main.camera.focus_on_hex(5, 0, 0.5)
	for _f in range(30):
		main.camera._process(0.05)
	var focused_pos := main.camera.get_target_pos()
	r._assert(Vector2(focused_pos.x, focused_pos.z).distance_to(Vector2(outer_xz.x, outer_xz.z)) < 0.25, "Outer ring hex (5,0) is reachable via focus_on_hex without premature clamping")

	var max_id_len: int = 0
	for did in state.demes.keys():
		max_id_len = maxi(max_id_len, str(did).length())
	r._assert(max_id_len < 64, "Deme IDs remain compact and bounded across generations (max len %d)" % max_id_len)

	main.free()
