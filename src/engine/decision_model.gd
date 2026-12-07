class_name EvoDecisionModel
extends RefCounted

static var _last_completed_deme_ids: Array[String] = []


static func resolve_model_for_slot(
	faction_slot: String,
	primary_tag: String = "",
	secondary_tag: String = ""
) -> String:
	if primary_tag != "" or secondary_tag != "":
		var p_tag := primary_tag if primary_tag != "" else EvoUserSettings.get_active_model("A")
		var s_tag := secondary_tag if secondary_tag != "" else EvoUserSettings.get_active_model("B")
		return s_tag if faction_slot == "B" else p_tag
	return EvoUserSettings.get_active_model(faction_slot)


static func reassign_world_models(state: EvoTypes.WorldState) -> void:
	for deme_id in state.demes.keys():
		var deme: EvoTypes.Deme = state.demes[deme_id]
		deme.decision_model_tag = resolve_model_for_slot(deme.faction_slot)


static func check_ollama_status(force_refresh: bool = false) -> Dictionary:
	return EvoOllamaClient.check_ollama_status(force_refresh)


static func get_eval_progress() -> Dictionary:
	return EvoOllamaClient.get_eval_progress()


static func get_last_completed_deme_ids() -> Array[String]:
	return _last_completed_deme_ids.duplicate()


## Builds one O(D + R) per-turn cache shared across menu building, forecasts, and situation reports.
static func _build_eval_turn_context(state: EvoTypes.WorldState) -> Dictionary:
	var ctx := EvoPayoffs.build_turn_context(state)
	var owned_by_deme: Dictionary = ctx["owned_by_deme"]
	var lineage_counts: Dictionary = {}
	var lineage_pops: Dictionary = {}
	var need_by_deme: Dictionary = {}
	var open_rural_by_deme: Dictionary = {}
	var forage_inc_by_deme: Dictionary = {}
	var intensify_inc_by_deme: Dictionary = {}
	var urban_k_pct_by_deme: Dictionary = {}
	var total_demes := 0
	var total_pop := 0

	var living_demes: Array[EvoTypes.Deme] = []

	for did in state.demes.keys():
		var d: EvoTypes.Deme = state.demes[did]
		total_demes += 1
		total_pop += d.population
		lineage_counts[d.lineage_id] = int(lineage_counts.get(d.lineage_id, 0)) + 1
		lineage_pops[d.lineage_id] = int(lineage_pops.get(d.lineage_id, 0)) + d.population
		if not state.cells.has(d.hex_id):
			continue
		if d.population > 0:
			living_demes.append(d)
		var cell: EvoTypes.HexCell = state.cells[d.hex_id]
		need_by_deme[did] = EvoPayoffs.food_need(d, cell, state)
		var owned: Array[EvoTypes.HexCell] = owned_by_deme[did]
		var open_rural := EvoRuralHinterland.rural_yield_for_owned(d, state, owned, "open_harvest")
		open_rural_by_deme[did] = open_rural
		var posture := d.defense_posture if EvoTypes.DEFENSE_POSTURES.has(d.defense_posture) else "open_harvest"
		var rural_cur := open_rural * float(EvoPayoffs.POSTURE_HARVEST_MULT[posture])
		var pact_mult := EvoPayoffs.pact_multiplier(d, state, ctx)
		forage_inc_by_deme[did] = (EvoPayoffs.urban_harvest_for_posture(d, state, "forage", posture) + rural_cur) * pact_mult
		intensify_inc_by_deme[did] = (EvoPayoffs.urban_harvest_for_posture(d, state, "intensify", posture) + rural_cur) * pact_mult
		var k_sum := 0.0
		var k_max_sum := 0.0
		for hid in d.urban_hex_ids:
			var uc: EvoTypes.HexCell = state.cells[hid]
			k_sum += uc.carrying_capacity
			k_max_sum += uc.carrying_capacity_max
		urban_k_pct_by_deme[did] = int(roundf(k_sum / maxf(1.0, k_max_sum) * 100.0))

	var pending_by_deme: Dictionary = {}
	for pk in state.relations.keys():
		var rel: EvoTypes.Relation = state.relations[pk]
		if rel.proposal_from == "":
			continue
		var proposer_id := rel.proposal_from
		var responder_id := EvoRelationsStore.pair_partner(str(pk), proposer_id)
		if responder_id == "" or not state.demes.has(proposer_id) or not state.demes.has(responder_id):
			continue
		if not pending_by_deme.has(responder_id):
			pending_by_deme[responder_id] = []
		(pending_by_deme[responder_id] as Array).append({
			"proposer_id": proposer_id,
			"kind": rel.proposal_kind,
			"rel": rel
		})
	for rid in pending_by_deme.keys():
		var arr: Array = pending_by_deme[rid]
		if arr.size() > 1:
			arr.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				return str(a["proposer_id"]) < str(b["proposer_id"])
			)

	living_demes.sort_custom(func(a: EvoTypes.Deme, b: EvoTypes.Deme) -> bool:
		if a.population != b.population:
			return a.population > b.population
		return a.id < b.id
	)

	ctx["living_demes"] = living_demes
	ctx["lineage_counts"] = lineage_counts
	ctx["lineage_pops"] = lineage_pops
	ctx["total_demes"] = total_demes
	ctx["total_pop"] = total_pop
	ctx["need_by_deme"] = need_by_deme
	ctx["open_rural_by_deme"] = open_rural_by_deme
	ctx["forage_inc_by_deme"] = forage_inc_by_deme
	ctx["intensify_inc_by_deme"] = intensify_inc_by_deme
	ctx["urban_k_pct_by_deme"] = urban_k_pct_by_deme
	ctx["pending_by_deme"] = pending_by_deme
	return ctx


## Stamps a focused per-chunk world state onto each 4-deme SystemOne chunk so late-game
## batched calls stay sharp and never truncate active relations for any chunk.
static func _stamp_systemone_chunk_states(
	jobs: Array[Dictionary],
	state: EvoTypes.WorldState,
	contact_cache: Dictionary,
	turn_ctx: Dictionary
) -> void:
	var idx := 0
	var chunk_size := EvoOllamaClient.SYSTEMONE_BATCH_DEMES
	while idx < jobs.size():
		var tag := str(jobs[idx]["preferred_tag"])
		var end_idx := idx
		while end_idx < jobs.size() and (end_idx - idx) < chunk_size and str(jobs[end_idx]["preferred_tag"]) == tag:
			end_idx += 1
		var chunk_demes: Array[EvoTypes.Deme] = []
		for i in range(idx, end_idx):
			var did := str(jobs[i]["deme_id"])
			if state.demes.has(did):
				chunk_demes.append(state.demes[did])
		var chunk_state := EvoSituationReport.build_shared_world_state(state, chunk_demes, contact_cache, turn_ctx)
		for i in range(idx, end_idx):
			jobs[i]["briefing"] = chunk_state
		idx = end_idx


static func evaluate_all_demes(
	state: EvoTypes.WorldState,
	lang: String = "es",
	enqueue_jobs: bool = true
) -> void:
	if enqueue_jobs:
		EvoOllamaClient.clear_cache()
	var turn_ctx := _build_eval_turn_context(state)
	var contact_cache := EvoActionMenu.build_contact_cache(state)
	var active_mode := EvoUserSettings.cognitive_mode
	var jobs: Array[Dictionary] = []

	for deme_id in state.demes.keys():
		var deme: EvoTypes.Deme = state.demes[deme_id]
		deme.decision_model_tag = resolve_model_for_slot(deme.faction_slot)
		if not state.cells.has(deme.hex_id):
			continue
		var c_entry: Dictionary = contact_cache.get(deme_id, {})
		var job := EvoActionPolicy.prepare_deme_menu(deme, state, c_entry, active_mode, lang, turn_ctx)
		if not enqueue_jobs:
			var ready := EvoOllamaClient.take_result(deme.id)
			if not ready.is_empty():
				EvoActionPolicy.apply_live_result(deme, ready, state, lang)
				continue
		if bool(job["is_isolated_solitaire"]) and int(job["dom_option_count"]) <= 2:
			EvoActionPolicy.apply_solitaire_decision(deme, state, lang, turn_ctx)
		elif enqueue_jobs:
			jobs.append(job)

	if enqueue_jobs and not jobs.is_empty():
		# Sort by (model, strategy, deme_id) to maximize KV-cache prefix locality.
		jobs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var ma := str(a["preferred_tag"])
			var mb := str(b["preferred_tag"])
			if ma != mb:
				return ma < mb
			var sa := str(a["strategy_id"])
			var sb := str(b["strategy_id"])
			if sa != sb:
				return sa < sb
			return str(a["deme_id"]) < str(b["deme_id"])
		)
		if active_mode != EvoUserSettings.MODE_CHAT_JSON:
			_stamp_systemone_chunk_states(jobs, state, contact_cache, turn_ctx)
		EvoOllamaClient.enqueue_jobs(jobs, "")


static func apply_completed_live_results(state: EvoTypes.WorldState, lang: String = "es", last_seen_rev: int = -1) -> Dictionary:
	var popped := EvoOllamaClient.pop_newly_completed(last_seen_rev)
	var current_rev := int(popped["revision"])
	var newly_completed: Dictionary = popped["newly_completed"]
	_last_completed_deme_ids.clear()
	if newly_completed.is_empty():
		return {"updated": false, "dom_changed": false, "revision": current_rev, "completed_ids": []}

	var any_updated := false
	var any_changed := false
	for deme_id in newly_completed.keys():
		if not state.demes.has(deme_id):
			continue
		var deme: EvoTypes.Deme = state.demes[deme_id]
		var prev_key := str(deme.chosen_action["key"])
		var prev_dom := deme.domestic_action
		var prev_posture := deme.defense_posture
		var entry: Dictionary = newly_completed[deme_id]
		EvoActionPolicy.apply_live_result(deme, entry, state, lang)
		_last_completed_deme_ids.append(str(deme_id))
		if str(deme.chosen_action["key"]) != prev_key or deme.domestic_action != prev_dom or deme.defense_posture != prev_posture:
			any_changed = true
		any_updated = true

	return {
		"updated": any_updated,
		"dom_changed": any_changed,
		"revision": current_rev,
		"completed_ids": _last_completed_deme_ids.duplicate()
	}


static func finalize_turn_decisions(state: EvoTypes.WorldState, lang: String = "") -> void:
	var ids := state.demes.keys()
	ids.sort()
	for did in ids:
		var deme: EvoTypes.Deme = state.demes[did]
		if not deme.pending_raw_eval.is_empty():
			var eval_lang := lang if lang != "" else str(deme.pending_raw_eval.get("lang", "es"))
			EvoActionPolicy.sample_turn_decisions(deme, state.rng, state, eval_lang)
			deme.pending_raw_eval = {}


static func has_pending_jobs() -> bool:
	return EvoOllamaClient.has_pending_jobs()


static func wait_for_workers() -> void:
	EvoOllamaClient.wait_for_workers()
