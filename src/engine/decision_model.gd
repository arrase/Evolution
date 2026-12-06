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


static func _deme_eval_snapshot(deme: EvoTypes.Deme) -> Dictionary:
	return {
		"chosen_action": deme.chosen_action,
		"probabilities": deme.action_probabilities,
		"forecasts": deme.action_forecasts,
		"domestic_action": deme.domestic_action,
		"domestic_probabilities": deme.domestic_probabilities,
		"domestic_forecasts": deme.domestic_forecasts,
		"defense_posture": deme.defense_posture,
		"posture_probabilities": deme.posture_probabilities,
		"posture_forecasts": deme.posture_forecasts,
		"confidence": deme.last_confidence,
		"reason": deme.last_reason,
		"plan": deme.current_plan,
		"envoy": deme.last_envoy_sent
	}


static func evaluate_deme(
	deme: EvoTypes.Deme,
	state: EvoTypes.WorldState,
	enqueue_job: bool = false,
	lang: String = "es"
) -> Dictionary:
	if deme.decision_model_tag == "":
		deme.decision_model_tag = resolve_model_for_slot(deme.faction_slot)
	if not state.cells.has(deme.hex_id):
		return _deme_eval_snapshot(deme)
	var job := EvoActionPolicy.prepare_deme_menu(deme, state, {}, "", lang)
	var ready := EvoOllamaClient.take_result(deme.id)
	if not ready.is_empty():
		EvoActionPolicy.apply_live_result(deme, ready, state, lang)
	elif bool(job["is_isolated_solitaire"]) and int(job["dom_option_count"]) <= 2:
		EvoActionPolicy.apply_solitaire_decision(deme, state, lang)
	elif enqueue_job:
		var shared := "" if EvoUserSettings.is_chat_json_mode() else EvoSituationReport.build_shared_world_state(state, [deme])
		EvoOllamaClient.enqueue_jobs([job], shared)
	return _deme_eval_snapshot(deme)


static func evaluate_all_demes(
	state: EvoTypes.WorldState,
	lang: String = "es",
	enqueue_jobs: bool = true
) -> void:
	if enqueue_jobs:
		EvoOllamaClient.clear_cache()
	var contact_cache := EvoActionMenu.build_contact_cache(state)
	var jobs: Array[Dictionary] = []
	var active_demes: Array[EvoTypes.Deme] = []
	for deme_id in state.demes.keys():
		var deme: EvoTypes.Deme = state.demes[deme_id]
		deme.decision_model_tag = resolve_model_for_slot(deme.faction_slot)
		if not state.cells.has(deme.hex_id):
			continue
		var c_entry: Dictionary = contact_cache[deme_id] if contact_cache.has(deme_id) else {}
		var job := EvoActionPolicy.prepare_deme_menu(deme, state, c_entry, EvoUserSettings.cognitive_mode, lang)
		var ready := EvoOllamaClient.take_result(deme.id)
		if not ready.is_empty():
			EvoActionPolicy.apply_live_result(deme, ready, state, lang)
		elif bool(job["is_isolated_solitaire"]) and int(job["dom_option_count"]) <= 2:
			EvoActionPolicy.apply_solitaire_decision(deme, state, lang)
		elif enqueue_jobs:
			jobs.append(job)
			active_demes.append(deme)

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
		var shared_state := "" if EvoUserSettings.is_chat_json_mode() else EvoSituationReport.build_shared_world_state(state, active_demes)
		EvoOllamaClient.enqueue_jobs(jobs, shared_state)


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


static func finalize_turn_decisions(state: EvoTypes.WorldState) -> void:
	var ids := state.demes.keys()
	ids.sort()
	for did in ids:
		var deme: EvoTypes.Deme = state.demes[did]
		if not deme.pending_raw_eval.is_empty():
			EvoActionPolicy.sample_turn_decisions(deme, state.rng)
			deme.pending_raw_eval = {}


static func has_pending_jobs() -> bool:
	return EvoOllamaClient.has_pending_jobs()


static func wait_for_workers() -> void:
	EvoOllamaClient.wait_for_workers()


static func _slugify(text: String) -> String:
	return EvoMilestonePhase._slugify(text)


static func synthesize_milestone_trait(
	state: EvoTypes.WorldState,
	deme: EvoTypes.Deme,
	trigger_type: String,
	lang: String = "es"
) -> EvoTypes.TraitDef:
	return EvoMilestonePhase.synthesize_milestone_trait(state, deme, trigger_type, lang)
