class_name EvoOllamaClient
extends RefCounted

const STATUS_TIMEOUT_MS: int = EvoOllamaHttp.STATUS_TIMEOUT_MS
const EVAL_TIMEOUT_MS: int = EvoOllamaHttp.EVAL_TIMEOUT_MS
const PULL_STALL_TIMEOUT_MS: int = EvoOllamaHttp.PULL_STALL_TIMEOUT_MS
const PREFERRED_CHAT_MODELS: Array[String] = EvoOllamaRegistry.PREFERRED_CHAT_MODELS

static var _mutex := Mutex.new()
static var _results_by_deme: Dictionary = {}
static var _pending_jobs: Array[Dictionary] = []
static var _pending_model_tag: String = ""
static var _cache_epoch: int = 0
static var _active_worker_epoch: int = -1
static var _worker_task_id: int = -1
static var _worker_running: bool = false
static var _shutdown_requested: bool = false
static var _completed_revision: int = 0
static var _newly_completed: Dictionary = {}
static var _eval_total: int = 0
static var _eval_done: int = 0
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
	_pending_model_tag = ""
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


static func filter_chat_models_from_tags(models: Array) -> Array[String]:
	return EvoOllamaRegistry.filter_chat_models_from_tags(models)


static func get_available_chat_models() -> Array[String]:
	return EvoOllamaRegistry.get_available_chat_models()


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


static func _resolve_chat_model(desired: String, chat_models: Array[String]) -> String:
	if chat_models.is_empty():
		return desired if desired != "" else EvoUserSettings.model
	if desired != "" and chat_models.has(desired):
		return desired
	return chat_models[0]


static func enqueue_jobs(jobs: Array[Dictionary]) -> void:
	if jobs.is_empty() or not EvoOllamaRegistry.can_accept_jobs():
		return
	var desired_model := EvoUserSettings.model
	_mutex.lock()
	var can_enqueue := not _shutdown_requested
	if can_enqueue:
		_pending_jobs.append_array(jobs)
		_pending_model_tag = desired_model
		_eval_total += jobs.size()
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
		var desired_model := _pending_model_tag
		_pending_jobs.clear()
		_active_worker_epoch = batch_epoch
		_mutex.unlock()

		if not EvoOllamaRegistry.can_accept_jobs():
			_mutex.lock()
			if _cache_epoch != batch_epoch and not _pending_jobs.is_empty():
				_mutex.unlock()
				continue
			_pending_jobs.clear()
			_pending_model_tag = ""
			_eval_total = 0
			_eval_done = 0
			_worker_running = false
			_active_worker_epoch = -1
			_mutex.unlock()
			return

		var model_tag := _resolve_chat_model(desired_model, EvoOllamaRegistry.get_available_chat_models())
		_run_chat_json_batch(all_jobs, model_tag, batch_epoch)

	_mutex.lock()
	_worker_running = false
	_active_worker_epoch = -1
	_mutex.unlock()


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
		"chosen_action_key": action_key,
		"domestic_action": dom_key,
		"defense_posture": posture_key,
		"reason": reason_txt,
		"envoy": envoy_txt,
		"plan": plan_txt
	}


static func _run_chat_json_batch(jobs: Array[Dictionary], model_tag: String, batch_epoch: int) -> void:
	var cancel_fn := func() -> bool:
		return _is_cancelled(batch_epoch)
	for job in jobs:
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


static func wait_for_workers() -> void:
	var reg_tasks := EvoOllamaRegistry.begin_shutdown()
	var client_tasks: Array[int] = []
	_mutex.lock()
	_shutdown_requested = true
	_cache_epoch += 1
	_pending_jobs.clear()
	_pending_model_tag = ""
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
