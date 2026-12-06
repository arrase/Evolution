class_name EvoOllamaClient
extends RefCounted

const DEFAULT_OLLAMA_HOST: String = EvoOllamaHttp.DEFAULT_HOST
const DEFAULT_OLLAMA_PORT: int = EvoOllamaHttp.DEFAULT_PORT
const STATUS_TIMEOUT_MS: int = EvoOllamaHttp.STATUS_TIMEOUT_MS
const EVAL_TIMEOUT_MS: int = EvoOllamaHttp.EVAL_TIMEOUT_MS
const PULL_STALL_TIMEOUT_MS: int = EvoOllamaHttp.PULL_STALL_TIMEOUT_MS
const SYSTEMONE_BATCH_DEMES: int = 4

const PREFERRED_CHAT_MODELS: Array[String] = EvoOllamaRegistry.PREFERRED_CHAT_MODELS
const PREFERRED_DECISION_MODELS: Array[String] = EvoOllamaRegistry.PREFERRED_DECISION_MODELS

static var _mutex := Mutex.new()
static var _results_by_deme: Dictionary = {}
static var _pending_jobs: Array[Dictionary] = []
static var _pending_shared_state: String = ""
static var _cache_epoch: int = 0
static var _active_worker_epoch: int = -1
static var _worker_task_id: int = -1
static var _worker_running: bool = false
static var _shutdown_requested: bool = false
static var _completed_revision: int = 0
static var _newly_completed: Dictionary = {}
static var _eval_total: int = 0
static var _eval_done: int = 0
static var _ping_pong_flip: bool = false
static var _reapable_task_ids: Array[int] = []


static func _is_pending_locked() -> bool:
	return not _pending_jobs.is_empty() or (_worker_running and _active_worker_epoch == _cache_epoch)


static func _is_shutdown() -> bool:
	_mutex.lock()
	var shutting_down := _shutdown_requested
	_mutex.unlock()
	return shutting_down


static func _is_cancelled(batch_epoch: int) -> bool:
	_mutex.lock()
	var cancelled := _shutdown_requested or (batch_epoch >= 0 and _cache_epoch != batch_epoch)
	_mutex.unlock()
	return cancelled


static func clear_cache() -> void:
	_mutex.lock()
	_cache_epoch += 1
	_completed_revision += 1
	_results_by_deme.clear()
	_pending_jobs.clear()
	_pending_shared_state = ""
	_newly_completed.clear()
	_eval_total = 0
	_eval_done = 0
	_mutex.unlock()


static func check_ollama_status(force_refresh: bool = false) -> Dictionary:
	return EvoOllamaRegistry.check_ollama_status(force_refresh)


static func refresh_ollama_status_async() -> void:
	EvoOllamaRegistry.refresh_ollama_status_async()


static func _probe_ollama_status_sync() -> Dictionary:
	return EvoOllamaRegistry.probe_status_sync()


static func filter_decision_models_from_tags(models: Array) -> Array[String]:
	return EvoOllamaRegistry.filter_decision_models_from_tags(models)


static func filter_chat_models_from_tags(models: Array) -> Array[String]:
	return EvoOllamaRegistry.filter_chat_models_from_tags(models)


static func get_available_chat_models() -> Array[String]:
	return EvoOllamaRegistry.get_available_chat_models()


static func get_available_decision_models() -> Array[String]:
	return EvoOllamaRegistry.get_available_decision_models()


static func start_pull_models(models: Array[String]) -> void:
	EvoOllamaRegistry.start_pull_models(models)


static func cancel_pull() -> void:
	EvoOllamaRegistry.cancel_pull()


static func get_pull_state() -> Dictionary:
	return EvoOllamaRegistry.get_pull_state()


static func get_eval_progress() -> Dictionary:
	_mutex.lock()
	var snap := {
		"done": _eval_done,
		"total": _eval_total,
		"pending": _is_pending_locked()
	}
	_mutex.unlock()
	return snap


static func has_pending_jobs() -> bool:
	_mutex.lock()
	var pending := _is_pending_locked()
	_mutex.unlock()
	return pending


static func _resolve_ollama_model_for_tag(
	desired: String,
	status: Dictionary,
	mode: String = "",
	active_primary: String = "",
	active_secondary: String = "",
	dual_duel: int = -1
) -> String:
	var resolved_mode := mode if mode != "" else EvoUserSettings.cognitive_mode
	var use_chat := resolved_mode == EvoUserSettings.MODE_CHAT_JSON
	var pool_key := "chat_models" if use_chat else "decision_models"
	var pool: Array = status[pool_key]
	var is_duel := (dual_duel == 1) if dual_duel >= 0 else EvoUserSettings.dual_model_duel
	var active_p := active_primary if active_primary != "" else EvoUserSettings.get_active_model("A")
	var active_s := active_secondary if active_secondary != "" else (EvoUserSettings.get_active_model("B") if is_duel else active_p)
	if not pool.is_empty():
		if desired != "" and pool.has(desired):
			return desired
		if pool.has(active_p):
			return active_p
		if is_duel and pool.has(active_s):
			return active_s
		return str(pool[0])
	return desired if desired != "" else active_p


static func prepare_queued_jobs(jobs: Array[Dictionary]) -> Array[Dictionary]:
	var active_mode := EvoUserSettings.cognitive_mode
	var dual_duel := EvoUserSettings.dual_model_duel
	var active_primary := EvoUserSettings.get_active_model("A")
	var active_secondary := EvoUserSettings.get_active_model("B") if dual_duel else active_primary
	var stamped: Array[Dictionary] = []
	for job in jobs:
		var entry := job.duplicate()
		if not entry.has("mode") or str(entry["mode"]) == "":
			entry["mode"] = active_mode
		entry["dual_model_duel"] = dual_duel
		entry["active_primary"] = active_primary
		entry["active_secondary"] = active_secondary
		stamped.append(entry)
	return stamped


static func enqueue_jobs(jobs: Array[Dictionary], shared_world_state: String = "") -> void:
	if jobs.is_empty():
		return
	var first_job := jobs[0]
	var batch_mode := str(first_job["mode"]) if (first_job.has("mode") and str(first_job["mode"]) != "") else EvoUserSettings.cognitive_mode
	if not EvoOllamaRegistry.can_accept_jobs(batch_mode):
		return
	var stamped := prepare_queued_jobs(jobs)
	_mutex.lock()
	var can_enqueue := not _shutdown_requested
	if can_enqueue:
		_pending_jobs.append_array(stamped)
		if shared_world_state != "":
			_pending_shared_state = shared_world_state
		_eval_total += stamped.size()
	_mutex.unlock()
	if can_enqueue:
		_start_worker_if_needed()


static func seed_deme_result(deme_id: String, entry: Dictionary) -> void:
	_mutex.lock()
	_results_by_deme[deme_id] = entry.duplicate(true)
	_mutex.unlock()


static func take_result(deme_id: String) -> Dictionary:
	_mutex.lock()
	var result: Dictionary = (_results_by_deme[deme_id] as Dictionary).duplicate(true) if _results_by_deme.has(deme_id) else {}
	_mutex.unlock()
	return result


static func pop_newly_completed(_last_seen_rev: int = -1) -> Dictionary:
	_mutex.lock()
	var current_rev := _completed_revision
	if _newly_completed.is_empty():
		_mutex.unlock()
		return {"revision": current_rev, "newly_completed": {}}
	var newly := _newly_completed.duplicate(true)
	_newly_completed.clear()
	_mutex.unlock()
	return {"revision": current_rev, "newly_completed": newly}


static func _start_worker_if_needed() -> void:
	var completed_to_reap: Array[int] = []
	_mutex.lock()
	var should_start := not _shutdown_requested and not _worker_running and not _pending_jobs.is_empty()
	if should_start:
		_worker_running = true
		_active_worker_epoch = _cache_epoch
		completed_to_reap = EvoOllamaRegistry.collect_reapable_tasks_locked(_reapable_task_ids, _worker_task_id)
		_worker_task_id = WorkerThreadPool.add_task(Callable(EvoOllamaClient, "_run_ollama_worker"))
	_mutex.unlock()

	EvoOllamaRegistry.reap_task_ids(completed_to_reap)


static func _publish_results(batch_epoch: int, entries: Dictionary) -> void:
	if entries.is_empty():
		return
	_mutex.lock()
	if _cache_epoch == batch_epoch:
		for deme_id in entries.keys():
			_results_by_deme[deme_id] = entries[deme_id]
			_newly_completed[deme_id] = entries[deme_id]
			_eval_done += 1
		_completed_revision += 1
	_mutex.unlock()


static func _record_failed_jobs(batch_epoch: int, count: int) -> void:
	if count <= 0:
		return
	_mutex.lock()
	if _cache_epoch == batch_epoch:
		_eval_done += count
	_mutex.unlock()


static func _run_ollama_worker() -> void:
	EvoOllamaRegistry.ensure_probed_sync(Callable(EvoOllamaClient, "_is_shutdown"))
	while not _is_shutdown():
		_mutex.lock()
		if _pending_jobs.is_empty():
			_worker_running = false
			_active_worker_epoch = -1
			_mutex.unlock()
			return
		var batch_epoch := _cache_epoch
		var all_jobs: Array[Dictionary] = _pending_jobs.duplicate()
		var shared_state := _pending_shared_state
		_pending_jobs.clear()
		var flip := _ping_pong_flip
		_ping_pong_flip = not _ping_pong_flip
		_active_worker_epoch = batch_epoch
		_mutex.unlock()

		var any_runnable := false
		for item in all_jobs:
			if EvoOllamaRegistry.can_accept_jobs(str(item["mode"])):
				any_runnable = true
				break
		if not any_runnable:
			_mutex.lock()
			if _cache_epoch != batch_epoch and not _pending_jobs.is_empty():
				_mutex.unlock()
				continue
			_pending_jobs.clear()
			_pending_shared_state = ""
			_eval_total = 0
			_eval_done = 0
			_worker_running = false
			_active_worker_epoch = -1
			_mutex.unlock()
			return

		var pools := EvoOllamaRegistry.get_model_pools()
		_dispatch_job_batch(all_jobs, shared_state, pools, batch_epoch, flip)

	_mutex.lock()
	_worker_running = false
	_active_worker_epoch = -1
	_mutex.unlock()


static func _dispatch_job_batch(
	all_jobs: Array[Dictionary],
	shared_state: String,
	status: Dictionary,
	batch_epoch: int,
	flip: bool
) -> void:
	# Group strictly by (mode, resolved model tag) so we never interleave models in VRAM.
	var by_group: Dictionary = {}
	var group_order: Array[String] = []
	for item in all_jobs:
		var job_mode := str(item["mode"])
		var mtag := _resolve_ollama_model_for_tag(
			str(item["preferred_tag"]),
			status,
			job_mode,
			str(item["active_primary"]),
			str(item["active_secondary"]),
			1 if bool(item["dual_model_duel"]) else 0
		)
		var gkey := "%s\t%s" % [job_mode, mtag]
		if not by_group.has(gkey):
			var empty_jobs: Array[Dictionary] = []
			by_group[gkey] = {"mode": job_mode, "model": mtag, "jobs": empty_jobs}
			group_order.append(gkey)
		var grp_jobs: Array[Dictionary] = by_group[gkey]["jobs"]
		grp_jobs.append(item)

	if group_order.size() > 1 and flip:
		group_order.reverse()

	for gkey in group_order:
		if _is_cancelled(batch_epoch):
			break
		var grp: Dictionary = by_group[gkey]
		var grp_mode := str(grp["mode"])
		var mtag := str(grp["model"])
		var group: Array[Dictionary] = grp["jobs"]
		if not EvoOllamaRegistry.can_accept_jobs(grp_mode):
			_record_failed_jobs(batch_epoch, group.size())
			continue
		if grp_mode == EvoUserSettings.MODE_CHAT_JSON:
			_run_chat_json_group(group, mtag, batch_epoch)
		else:
			_run_systemone_batched_group(group, shared_state, mtag, batch_epoch)


static func build_chat_payload(job: Dictionary, model_tag: String) -> Dictionary:
	return {
		"model": model_tag,
		"keep_alive": "30m",
		"stream": false,
		"think": false,
		"format": job["chat_schema"],
		"options": EvoActionPolicy.CHAT_OPTIONS,
		"messages": [
			{"role": "system", "content": EvoActionPolicy.chat_system_prompt(str(job["lang"]))},
			{"role": "user", "content": str(job["chat_user_prompt"])}
		]
	}


static func build_payload(job: Dictionary, model_tag: String) -> Dictionary:
	return {
		"model": model_tag,
		"keep_alive": "30m",
		"state": str(job["briefing"]),
		"questions": {
			"posture": {
				"type": "choice",
				"instructions": str(job["posture_instructions"]),
				"criteria": job["posture_criteria"]
			},
			"domestic": {
				"type": "choice",
				"instructions": str(job["domestic_instructions"]),
				"criteria": job["domestic_criteria"]
			},
			"decision": {
				"type": "choice",
				"instructions": str(job["instructions"]),
				"criteria": job["criteria"]
			}
		}
	}


static func build_batched_systemone_payload(
	group_jobs: Array[Dictionary],
	shared_state: String,
	model_tag: String
) -> Dictionary:
	var questions: Dictionary = {}
	for job in group_jobs:
		var did := str(job["deme_id"])
		questions[did + "__posture"] = {
			"type": "choice",
			"instructions": str(job["posture_instructions"]),
			"criteria": job["posture_criteria"]
		}
		questions[did + "__domestic"] = {
			"type": "choice",
			"instructions": str(job["domestic_instructions"]),
			"criteria": job["domestic_criteria"]
		}
		if (job["criteria"] as Dictionary).size() > 1:
			questions[did + "__decision"] = {
				"type": "choice",
				"instructions": str(job["instructions"]),
				"criteria": job["criteria"]
			}
	var state_text := shared_state if shared_state != "" else str(group_jobs[0]["briefing"])
	return {
		"model": model_tag,
		"keep_alive": "30m",
		"state": state_text,
		"questions": questions
	}


static func normalize_probabilities(raw: Dictionary, keys: Array) -> Dictionary:
	var total := 0.0
	var clean: Dictionary = {}
	for key in keys:
		var val := 0.0
		if raw.has(key):
			var rv: Variant = raw[key]
			if rv is float or rv is int:
				val = float(rv)
		clean[key] = val if is_finite(val) and val > 0.0 else 0.0
		total += float(clean[key])
	if total <= 0.0:
		return {}
	for key in keys:
		clean[key] = float(clean[key]) / total
	return clean


static func parse_chat_response(resp: Dictionary) -> Dictionary:
	if resp.is_empty() or not resp.has("message") or not (resp["message"] is Dictionary):
		return {}
	var msg := resp["message"] as Dictionary
	if not msg.has("content") or not (msg["content"] is String):
		return {}
	var obj := EvoOllamaHttp.parse_json_dict(msg["content"] as String)
	if obj.is_empty():
		return {}
	if not obj.has("action") or not obj.has("domestic") or not obj.has("posture"):
		return {}
	if not (obj["action"] is String and obj["domestic"] is String and obj["posture"] is String):
		return {}
	var action_key := (obj["action"] as String).strip_edges()
	var dom_key := (obj["domestic"] as String).strip_edges()
	var posture_key := (obj["posture"] as String).strip_edges()
	if action_key == "" or dom_key == "" or posture_key == "":
		return {}

	var reason_txt := (obj["reason"] as String) if (obj.has("reason") and obj["reason"] is String) else ""
	var plan_txt := (obj["plan"] as String) if (obj.has("plan") and obj["plan"] is String) else ""
	var envoy_txt := ""
	if obj.has("envoy") and obj["envoy"] is String:
		var raw_envoy := (obj["envoy"] as String).strip_edges()
		if raw_envoy.to_lower() not in ["null", "none", "n/a"]:
			envoy_txt = raw_envoy

	return {
		"mode": EvoUserSettings.MODE_CHAT_JSON,
		"chosen_action_key": action_key,
		"domestic_action": dom_key,
		"defense_posture": posture_key,
		"reason": reason_txt,
		"envoy": envoy_txt,
		"plan": plan_txt,
		"confidence": 0.88
	}


static func _extract_choice_answer(answers: Dictionary, key: String, criteria_keys: Array) -> Dictionary:
	if not answers.has(key) or not (answers[key] is Dictionary):
		return {}
	var ans := answers[key] as Dictionary
	if not ans.has("probabilities") or not (ans["probabilities"] is Dictionary):
		return {}
	var probs := normalize_probabilities(ans["probabilities"] as Dictionary, criteria_keys)
	if probs.is_empty():
		return {}
	var conf := 0.5
	if ans.has("confidence") and (ans["confidence"] is float or ans["confidence"] is int):
		var raw_c := float(ans["confidence"])
		if is_finite(raw_c):
			conf = clampf(raw_c, 0.0, 1.0)
	return {"probabilities": probs, "confidence": conf}


static func parse_systemone_response(resp: Dictionary, chunk: Array[Dictionary]) -> Dictionary:
	if resp.is_empty() or not resp.has("answers") or not (resp["answers"] is Dictionary):
		return {}
	var answers := resp["answers"] as Dictionary
	var chunk_results: Dictionary = {}
	for job in chunk:
		var did := str(job["deme_id"])
		var posture_parsed := _extract_choice_answer(answers, did + "__posture", (job["posture_criteria"] as Dictionary).keys())
		var dom_parsed := _extract_choice_answer(answers, did + "__domestic", (job["domestic_criteria"] as Dictionary).keys())
		if posture_parsed.is_empty() or dom_parsed.is_empty():
			continue

		var action_keys := (job["criteria"] as Dictionary).keys()
		var action_probs: Dictionary = {}
		var conf := float(dom_parsed["confidence"])
		if action_keys.size() <= 1:
			if not action_keys.is_empty():
				action_probs[action_keys[0]] = 1.0
		else:
			var dec_parsed := _extract_choice_answer(answers, did + "__decision", action_keys)
			if dec_parsed.is_empty():
				continue
			action_probs = dec_parsed["probabilities"] as Dictionary
			conf = float(dec_parsed["confidence"])

		if action_probs.is_empty():
			continue
		chunk_results[did] = {
			"mode": EvoUserSettings.MODE_SYSTEMONE_BATCHED,
			"probabilities": action_probs,
			"domestic_probabilities": dom_parsed["probabilities"] as Dictionary,
			"posture_probabilities": posture_parsed["probabilities"] as Dictionary,
			"confidence": clampf(conf, 0.0, 1.0)
		}
	return chunk_results


static func _run_chat_json_group(group: Array[Dictionary], model_tag: String, batch_epoch: int) -> void:
	var cancel_fn := func() -> bool:
		return _is_cancelled(batch_epoch)
	for job in group:
		if _is_cancelled(batch_epoch):
			return
		var did := str(job["deme_id"])
		var payload := build_chat_payload(job, model_tag)
		var res := EvoOllamaHttp.post_json("/api/chat", JSON.stringify(payload), EVAL_TIMEOUT_MS, cancel_fn)
		if not bool(res["ok"]):
			if not bool(res["cancelled"]):
				push_warning("EvoOllamaClient: /api/chat failed for %s (%s)" % [did, str(res["error"])])
				_record_failed_jobs(batch_epoch, 1)
			continue
		var entry := parse_chat_response(res["data"] as Dictionary)
		if entry.is_empty():
			push_warning("EvoOllamaClient: /api/chat returned malformed JSON for %s" % did)
			_record_failed_jobs(batch_epoch, 1)
			continue
		_publish_results(batch_epoch, {did: entry})


static func _run_systemone_batched_group(
	group: Array[Dictionary],
	shared_state: String,
	model_tag: String,
	batch_epoch: int
) -> void:
	var cancel_fn := func() -> bool:
		return _is_cancelled(batch_epoch)
	var idx := 0
	while idx < group.size():
		if _is_cancelled(batch_epoch):
			return
		var end_idx := mini(group.size(), idx + SYSTEMONE_BATCH_DEMES)
		var chunk: Array[Dictionary] = []
		for i in range(idx, end_idx):
			chunk.append(group[i])
		idx = end_idx

		var payload := build_batched_systemone_payload(chunk, shared_state, model_tag)
		var res := EvoOllamaHttp.post_json("/v1/systemone", JSON.stringify(payload), EVAL_TIMEOUT_MS, cancel_fn)
		if not bool(res["ok"]):
			if not bool(res["cancelled"]):
				push_warning("EvoOllamaClient: /v1/systemone failed (%s)" % str(res["error"]))
				_record_failed_jobs(batch_epoch, chunk.size())
			continue

		var chunk_results := parse_systemone_response(res["data"] as Dictionary, chunk)
		if chunk_results.size() < chunk.size():
			var missing_count := chunk.size() - chunk_results.size()
			push_warning("EvoOllamaClient: /v1/systemone returned incomplete/malformed answers (%d/%d valid)" % [
				chunk_results.size(), chunk.size()
			])
			_record_failed_jobs(batch_epoch, missing_count)
		_publish_results(batch_epoch, chunk_results)


static func wait_for_workers() -> void:
	var reg_tasks := EvoOllamaRegistry.begin_shutdown()
	var client_tasks: Array[int] = []
	_mutex.lock()
	_shutdown_requested = true
	_cache_epoch += 1
	_pending_jobs.clear()
	_pending_shared_state = ""
	_eval_total = 0
	_eval_done = 0
	if _worker_task_id != -1:
		client_tasks.append(_worker_task_id)
		_worker_task_id = -1
	for tid in _reapable_task_ids:
		if tid != -1:
			client_tasks.append(tid)
	_reapable_task_ids.clear()
	_mutex.unlock()

	EvoOllamaRegistry.reap_task_ids(reg_tasks)
	EvoOllamaRegistry.reap_task_ids(client_tasks)

	EvoOllamaRegistry.finish_shutdown()
	_mutex.lock()
	_worker_running = false
	_active_worker_epoch = -1
	_shutdown_requested = false
	_mutex.unlock()
