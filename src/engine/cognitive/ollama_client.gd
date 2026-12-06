class_name EvoOllamaClient
extends RefCounted

const DEFAULT_OLLAMA_HOST: String = "127.0.0.1"
const DEFAULT_OLLAMA_PORT: int = 11434
const STATUS_TIMEOUT_MS: int = 1500
const EVAL_TIMEOUT_MS: int = 60000
const PULL_STALL_TIMEOUT_MS: int = 60000
const SYSTEMONE_BATCH_DEMES: int = 4

const PREFERRED_CHAT_MODELS: Array[String] = [
	"gemma4:e4b-it-qat",
	"ornith-1.5:9b",
	"gemma4:12b-it-qat",
	"ornith:9b",
	"gemma4:e2b"
]
const PREFERRED_DECISION_MODELS: Array[String] = [
	"tev1:4b",
	"d3:4b",
	"d3:9b",
	"nimble:9b",
	"nimble:latest"
]

static var _mutex := Mutex.new()
static var _cached_ollama_status: Dictionary = {}
static var _results_by_deme: Dictionary = {}
static var _pending_jobs: Array[Dictionary] = []
static var _pending_shared_state: String = ""
static var _cache_epoch: int = 0
static var _active_worker_epoch: int = -1
static var _worker_task_id: int = -1
static var _worker_running: bool = false
static var _status_probed: bool = false
static var _status_probe_running: bool = false
static var _status_reprobe_requested: bool = false
static var _status_task_id: int = -1
static var _shutdown_requested: bool = false
static var _completed_revision: int = 0
static var _newly_completed: Dictionary = {}
static var _eval_total: int = 0
static var _eval_done: int = 0
static var _ping_pong_flip: bool = false
static var _reapable_task_ids: Array[int] = []

static var _pull_task_id: int = -1
static var _pull_running: bool = false
static var _pull_cancel_requested: bool = false
static var _pull_queue: Array[String] = []
static var _pull_state: Dictionary = {
	"running": false,
	"done": false,
	"failed": false,
	"current_model": "",
	"status_text": "",
	"percent": 0.0
}


static func _reap_completed_tasks_nonblocking() -> void:
	var still_running: Array[int] = []
	for tid in _reapable_task_ids:
		if tid == -1:
			continue
		if WorkerThreadPool.is_task_completed(tid):
			WorkerThreadPool.wait_for_task_completion(tid)
		else:
			still_running.append(tid)
	_reapable_task_ids = still_running


static func _retire_task_id(tid: int) -> void:
	if tid != -1:
		_reapable_task_ids.append(tid)
	_reap_completed_tasks_nonblocking()


static func _default_ollama_status() -> Dictionary:
	var p_tag := EvoUserSettings.get_active_model("A")
	var s_tag := EvoUserSettings.get_active_model("B") if EvoUserSettings.dual_model_duel else p_tag
	var missing_cmds: Array[String] = ["ollama pull " + p_tag]
	var missing_mods: Array[String] = [p_tag]
	if EvoUserSettings.dual_model_duel and s_tag != p_tag:
		missing_cmds.append("ollama pull " + s_tag)
		missing_mods.append(s_tag)
	var dec_models: Array[String] = []
	var chat_models: Array[String] = []
	return {
		"probed": false,
		"connected": false,
		"cognitive_mode": EvoUserSettings.cognitive_mode,
		"primary_ready": false,
		"secondary_ready": false,
		"both_ready": false,
		"primary_tag": p_tag,
		"secondary_tag": s_tag,
		"chat_models": chat_models,
		"decision_models": dec_models,
		"missing_models": missing_mods,
		"missing_commands": missing_cmds
	}


static func clear_cache() -> void:
	_mutex.lock()
	_cache_epoch += 1
	_completed_revision = 0
	_results_by_deme.clear()
	_pending_jobs.clear()
	_pending_shared_state = ""
	_newly_completed.clear()
	_eval_total = 0
	_eval_done = 0
	_mutex.unlock()


static func get_available_chat_models() -> Array[String]:
	_mutex.lock()
	var out: Array[String] = []
	if _cached_ollama_status.has("chat_models"):
		for m in (_cached_ollama_status["chat_models"] as Array):
			out.append(str(m))
	_mutex.unlock()
	return out


static func get_available_decision_models() -> Array[String]:
	_mutex.lock()
	var out: Array[String] = []
	if _cached_ollama_status.has("decision_models"):
		for m in (_cached_ollama_status["decision_models"] as Array):
			out.append(str(m))
	_mutex.unlock()
	return out


static func get_eval_progress() -> Dictionary:
	_mutex.lock()
	var pending := not _pending_jobs.is_empty() or (_worker_running and _active_worker_epoch == _cache_epoch)
	var snap := {
		"done": _eval_done,
		"total": _eval_total,
		"pending": pending
	}
	_mutex.unlock()
	return snap


static func _to_string_array(arr: Array) -> Array[String]:
	var out: Array[String] = []
	for item in arr:
		out.append(str(item))
	return out


static func _build_status_for_active_mode(
	connected: bool,
	probed: bool,
	chat_models: Array[String],
	decision_models: Array[String]
) -> Dictionary:
	var mode_str := EvoUserSettings.cognitive_mode
	var is_chat := mode_str == EvoUserSettings.MODE_CHAT_JSON
	var duel := EvoUserSettings.dual_model_duel
	var desired_primary := EvoUserSettings.get_active_model("A")
	var desired_secondary := EvoUserSettings.get_active_model("B") if duel else desired_primary
	var pool: Array[String] = chat_models if is_chat else decision_models

	var primary_ready := false
	var secondary_ready := false
	var primary_tag := desired_primary
	var secondary_tag := desired_secondary

	if pool.has(desired_primary):
		primary_ready = true
		primary_tag = desired_primary
	elif not pool.is_empty():
		primary_ready = true
		primary_tag = pool[0]

	if duel:
		if pool.has(desired_secondary):
			secondary_ready = true
			secondary_tag = desired_secondary
		elif not pool.is_empty():
			secondary_ready = true
			secondary_tag = pool[0]
	else:
		secondary_ready = primary_ready
		secondary_tag = primary_tag

	var missing_models: Array[String] = []
	var missing_commands: Array[String] = []
	if not primary_ready:
		missing_models.append(desired_primary)
		missing_commands.append("ollama pull " + desired_primary)
	if duel and not secondary_ready and desired_secondary != desired_primary:
		missing_models.append(desired_secondary)
		missing_commands.append("ollama pull " + desired_secondary)

	return {
		"probed": probed,
		"connected": connected,
		"cognitive_mode": mode_str,
		"primary_ready": primary_ready,
		"secondary_ready": secondary_ready,
		"both_ready": connected and primary_ready and (secondary_ready if duel else true),
		"primary_tag": primary_tag,
		"secondary_tag": secondary_tag,
		"chat_models": chat_models,
		"decision_models": decision_models,
		"missing_models": missing_models,
		"missing_commands": missing_commands
	}


static func check_ollama_status(force_refresh: bool = false) -> Dictionary:
	var task_to_retire: int = -1
	_mutex.lock()
	if _cached_ollama_status.is_empty():
		_cached_ollama_status = _default_ollama_status()
	else:
		var c_models := _to_string_array(_cached_ollama_status["chat_models"] as Array) if _cached_ollama_status.has("chat_models") else ([] as Array[String])
		var d_models := _to_string_array(_cached_ollama_status["decision_models"] as Array) if _cached_ollama_status.has("decision_models") else ([] as Array[String])
		_cached_ollama_status = _build_status_for_active_mode(
			bool(_cached_ollama_status.get("connected", false)),
			_status_probed,
			c_models,
			d_models
		)
	var should_launch := (not _status_probed or force_refresh) and not _status_probe_running and not _shutdown_requested
	if should_launch:
		_status_probe_running = true
		_status_reprobe_requested = false
		task_to_retire = _status_task_id
		_status_task_id = -1
	elif force_refresh and _status_probe_running and not _shutdown_requested:
		_status_reprobe_requested = true
	var snapshot := _cached_ollama_status.duplicate(true)
	_mutex.unlock()

	if should_launch:
		_retire_task_id(task_to_retire)
		var new_task_id := WorkerThreadPool.add_task(Callable(EvoOllamaClient, "_probe_ollama_status_worker"))
		_mutex.lock()
		_status_task_id = new_task_id
		_mutex.unlock()

	return snapshot


static func refresh_ollama_status_async() -> void:
	check_ollama_status(true)


static func _probe_ollama_status_worker() -> void:
	_probe_ollama_status_sync()


static func _sort_preferred(models: Array[String], preferred: Array[String]) -> Array[String]:
	var sorted: Array[String] = []
	for p in preferred:
		if models.has(p) and not sorted.has(p):
			sorted.append(p)
	var rest: Array[String] = []
	for m in models:
		if not sorted.has(m):
			rest.append(m)
	rest.sort()
	sorted.append_array(rest)
	return sorted


static func filter_decision_models_from_tags(models: Array) -> Array[String]:
	var decision_models: Array[String] = []
	for m in models:
		if typeof(m) == TYPE_DICTIONARY and m.has("name"):
			var mname := str(m["name"])
			if m.has("capabilities") and typeof(m["capabilities"]) == TYPE_ARRAY:
				var caps: Array = m["capabilities"]
				if caps.has("decision") and not decision_models.has(mname):
					decision_models.append(mname)
	return _sort_preferred(decision_models, PREFERRED_DECISION_MODELS)


static func filter_chat_models_from_tags(models: Array) -> Array[String]:
	var chat_models: Array[String] = []
	for m in models:
		if typeof(m) == TYPE_DICTIONARY and m.has("name"):
			var mname := str(m["name"])
			if m.has("capabilities") and typeof(m["capabilities"]) == TYPE_ARRAY:
				var caps: Array = m["capabilities"]
				if caps.has("completion") and not chat_models.has(mname):
					chat_models.append(mname)
	return _sort_preferred(chat_models, PREFERRED_CHAT_MODELS)


static func _probe_ollama_status_sync() -> Dictionary:
	var status: Dictionary = {}
	while true:
		var connected := false
		var decision_models: Array[String] = []
		var chat_models: Array[String] = []

		if not _shutdown_requested:
			var client := HTTPClient.new()
			var err := client.connect_to_host(DEFAULT_OLLAMA_HOST, DEFAULT_OLLAMA_PORT)
			if err == OK:
				var start_ms := Time.get_ticks_msec()
				while not _shutdown_requested and client.get_status() in [HTTPClient.STATUS_CONNECTING, HTTPClient.STATUS_RESOLVING]:
					client.poll()
					if Time.get_ticks_msec() - start_ms > STATUS_TIMEOUT_MS:
						break
					OS.delay_msec(2)

				if not _shutdown_requested and client.get_status() == HTTPClient.STATUS_CONNECTED:
					var req_err := client.request(HTTPClient.METHOD_GET, "/api/tags", ["Accept: application/json"])
					if req_err == OK:
						while not _shutdown_requested and client.get_status() == HTTPClient.STATUS_REQUESTING:
							client.poll()
							if Time.get_ticks_msec() - start_ms > STATUS_TIMEOUT_MS:
								break
							OS.delay_msec(2)

						if not _shutdown_requested and client.has_response() and client.get_response_code() == 200:
							var rb := PackedByteArray()
							while not _shutdown_requested and client.get_status() == HTTPClient.STATUS_BODY:
								client.poll()
								var chunk := client.read_response_body_chunk()
								if chunk.size() > 0:
									rb.append_array(chunk)
								else:
									if Time.get_ticks_msec() - start_ms > STATUS_TIMEOUT_MS:
										break
									OS.delay_msec(1)
							var parsed = JSON.parse_string(rb.get_string_from_utf8())
							if typeof(parsed) == TYPE_DICTIONARY and parsed.has("models"):
								connected = true
								var models: Array = parsed["models"]
								decision_models = filter_decision_models_from_tags(models)
								chat_models = filter_chat_models_from_tags(models)
			client.close()

		status = _build_status_for_active_mode(connected, true, chat_models, decision_models)

		_mutex.lock()
		_cached_ollama_status = status
		_status_probed = true
		if _status_reprobe_requested and not _shutdown_requested:
			_status_reprobe_requested = false
			_mutex.unlock()
			continue
		_status_probe_running = false
		_mutex.unlock()
		break
	return status.duplicate(true)


static func start_pull_models(models: Array[String]) -> void:
	if models.is_empty():
		return
	var task_to_retire: int = -1
	_mutex.lock()
	if _pull_running:
		_mutex.unlock()
		return
	_pull_running = true
	_pull_cancel_requested = false
	_pull_queue = models.duplicate()
	_pull_state = {
		"running": true,
		"done": false,
		"failed": false,
		"current_model": models[0],
		"status_text": "Starting download...",
		"percent": 0.0
	}
	task_to_retire = _pull_task_id
	_pull_task_id = -1
	_mutex.unlock()

	_retire_task_id(task_to_retire)
	var new_task_id := WorkerThreadPool.add_task(Callable(EvoOllamaClient, "_run_pull_worker"))
	_mutex.lock()
	_pull_task_id = new_task_id
	_mutex.unlock()


static func cancel_pull() -> void:
	_mutex.lock()
	_pull_cancel_requested = true
	_mutex.unlock()


static func get_pull_state() -> Dictionary:
	_mutex.lock()
	var snap := _pull_state.duplicate(true)
	_mutex.unlock()
	return snap


static func _run_pull_worker() -> void:
	_mutex.lock()
	var queue: Array[String] = _pull_queue.duplicate()
	_mutex.unlock()

	var all_ok := true
	var total_models := maxi(1, queue.size())

	for idx in range(queue.size()):
		if _shutdown_requested or _pull_cancel_requested:
			all_ok = false
			break
		var model_name: String = str(queue[idx])
		_mutex.lock()
		_pull_state["current_model"] = model_name
		_pull_state["status_text"] = "%s (%d/%d)" % [model_name, idx + 1, total_models]
		_mutex.unlock()

		var ok := _pull_single_model_sync(model_name, idx, total_models)
		if not ok:
			all_ok = false
			break

	if not _shutdown_requested:
		_probe_ollama_status_sync()

	_mutex.lock()
	_pull_running = false
	_pull_state["running"] = false
	_pull_state["done"] = all_ok and not _pull_cancel_requested
	_pull_state["failed"] = not all_ok and not _pull_cancel_requested
	if all_ok:
		_pull_state["percent"] = 100.0
	_mutex.unlock()


static func _pull_single_model_sync(model_name: String, model_idx: int, total_models: int) -> bool:
	var client := HTTPClient.new()
	var err := client.connect_to_host(DEFAULT_OLLAMA_HOST, DEFAULT_OLLAMA_PORT)
	if err != OK:
		client.close()
		return false

	var connect_start := Time.get_ticks_msec()
	while not _shutdown_requested and not _pull_cancel_requested and client.get_status() in [HTTPClient.STATUS_CONNECTING, HTTPClient.STATUS_RESOLVING]:
		client.poll()
		if Time.get_ticks_msec() - connect_start > 5000:
			client.close()
			return false
		OS.delay_msec(5)

	if client.get_status() != HTTPClient.STATUS_CONNECTED:
		client.close()
		return false

	var body := JSON.stringify({"model": model_name, "stream": true})
	var headers := PackedStringArray(["Content-Type: application/json", "Accept: application/json"])
	var req_err := client.request(HTTPClient.METHOD_POST, "/api/pull", headers, body)
	if req_err != OK:
		client.close()
		return false

	var req_start := Time.get_ticks_msec()
	while not _shutdown_requested and not _pull_cancel_requested and client.get_status() == HTTPClient.STATUS_REQUESTING:
		client.poll()
		if Time.get_ticks_msec() - req_start > PULL_STALL_TIMEOUT_MS:
			client.close()
			return false
		OS.delay_msec(10)

	if not client.has_response() or client.get_response_code() != 200:
		client.close()
		return false

	var buffer := ""
	var had_error := false
	var last_progress_ms := Time.get_ticks_msec()
	while not _shutdown_requested and not _pull_cancel_requested and client.get_status() == HTTPClient.STATUS_BODY:
		client.poll()
		var chunk := client.read_response_body_chunk()
		if chunk.size() > 0:
			last_progress_ms = Time.get_ticks_msec()
			buffer += chunk.get_string_from_utf8()
			var lines := buffer.split("\n")
			buffer = lines[lines.size() - 1]
			for i in range(lines.size() - 1):
				var line := lines[i].strip_edges()
				if line == "":
					continue
				var parsed = JSON.parse_string(line)
				if typeof(parsed) == TYPE_DICTIONARY:
					var d := parsed as Dictionary
					if d.has("error"):
						had_error = true
					var st_txt := str(d["status"]) if d.has("status") else model_name
					var model_pct := 0.0
					if d.has("total") and d.has("completed") and float(d["total"]) > 0.0:
						model_pct = clampf(float(d["completed"]) / float(d["total"]) * 100.0, 0.0, 100.0)
					elif st_txt == "success":
						model_pct = 100.0
					var global_pct := ((float(model_idx) * 100.0) + model_pct) / float(total_models)
					_mutex.lock()
					_pull_state["status_text"] = "%s: %s" % [model_name, st_txt]
					_pull_state["percent"] = global_pct
					_mutex.unlock()
		else:
			if Time.get_ticks_msec() - last_progress_ms > PULL_STALL_TIMEOUT_MS:
				client.close()
				return false
			OS.delay_msec(10)

	client.close()
	return not had_error and not _shutdown_requested and not _pull_cancel_requested


static func _resolve_ollama_model_for_tag(desired: String, status: Dictionary) -> String:
	var use_chat := EvoUserSettings.is_chat_json_mode()
	var pool_key := "chat_models" if use_chat else "decision_models"
	var pool: Array = status[pool_key] if status.has(pool_key) else []
	var active_p := EvoUserSettings.get_active_model("A")
	var active_s := EvoUserSettings.get_active_model("B") if EvoUserSettings.dual_model_duel else active_p
	if not pool.is_empty():
		if desired != "" and pool.has(desired):
			return desired
		if pool.has(active_p):
			return active_p
		if EvoUserSettings.dual_model_duel and pool.has(active_s):
			return active_s
		return str(pool[0])
	if desired != "":
		return desired
	return active_p


static func _can_enqueue_locked() -> bool:
	if _shutdown_requested:
		return false
	if not _status_probed:
		return true
	if str(_cached_ollama_status.get("cognitive_mode", "")) != EvoUserSettings.cognitive_mode:
		return true
	return bool(_cached_ollama_status["connected"]) and (
		bool(_cached_ollama_status["primary_ready"])
		or bool(_cached_ollama_status["secondary_ready"])
	)


static func enqueue_jobs(jobs: Array[Dictionary], shared_world_state: String = "") -> void:
	_mutex.lock()
	var can_enqueue := _can_enqueue_locked()
	if can_enqueue:
		_pending_jobs.append_array(jobs)
		if shared_world_state != "":
			_pending_shared_state = shared_world_state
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


static func pop_newly_completed(last_seen_rev: int) -> Dictionary:
	_mutex.lock()
	var current_rev := _completed_revision
	var newly := {} if current_rev == last_seen_rev else _newly_completed.duplicate(true)
	_newly_completed.clear()
	_mutex.unlock()
	return {"revision": current_rev, "newly_completed": newly}


static func _start_worker_if_needed() -> void:
	var task_to_retire: int = -1
	_mutex.lock()
	var should_start := not _shutdown_requested and not _worker_running and not _pending_jobs.is_empty()
	if should_start:
		_worker_running = true
		_active_worker_epoch = _cache_epoch
		task_to_retire = _worker_task_id
		_worker_task_id = -1
	_mutex.unlock()

	if should_start:
		_retire_task_id(task_to_retire)
		var new_task_id := WorkerThreadPool.add_task(Callable(EvoOllamaClient, "_run_ollama_worker"))
		_mutex.lock()
		_worker_task_id = new_task_id
		_mutex.unlock()


static func _is_cancelled(batch_epoch: int) -> bool:
	_mutex.lock()
	var cancelled := _shutdown_requested or (batch_epoch >= 0 and _cache_epoch != batch_epoch)
	_mutex.unlock()
	return cancelled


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


static func _run_ollama_worker() -> void:
	_mutex.lock()
	var needs_probe := not _status_probed or str(_cached_ollama_status.get("cognitive_mode", "")) != EvoUserSettings.cognitive_mode
	_mutex.unlock()
	if needs_probe:
		_probe_ollama_status_sync()
	while not _shutdown_requested:
		_mutex.lock()
		if _pending_jobs.is_empty() or not _can_enqueue_locked():
			_pending_jobs.clear()
			_worker_running = false
			_active_worker_epoch = -1
			_mutex.unlock()
			return
		var status := _cached_ollama_status.duplicate(true)
		var batch_epoch := _cache_epoch
		_active_worker_epoch = batch_epoch
		var all_jobs := _pending_jobs.duplicate()
		var shared_state := _pending_shared_state
		_pending_jobs.clear()
		var use_chat := EvoUserSettings.is_chat_json_mode()
		var flip := _ping_pong_flip
		_ping_pong_flip = not _ping_pong_flip
		_mutex.unlock()

		# Group strictly by resolved model tag so we never interleave models in VRAM.
		var by_model: Dictionary = {}
		var model_order: Array[String] = []
		for item in all_jobs:
			var mtag := _resolve_ollama_model_for_tag(str(item["preferred_tag"]), status)
			if not by_model.has(mtag):
				by_model[mtag] = []
				model_order.append(mtag)
			(by_model[mtag] as Array).append(item)

		if model_order.size() > 1 and flip:
			model_order.reverse()

		for mtag in model_order:
			if _is_cancelled(batch_epoch):
				break
			var group_raw: Array = by_model[mtag]
			var group: Array[Dictionary] = []
			for g in group_raw:
				group.append(g as Dictionary)
			if use_chat:
				_run_chat_json_group(group, mtag, batch_epoch)
			else:
				_run_systemone_batched_group(group, shared_state, mtag, batch_epoch)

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
		var val := float(raw[key]) if raw.has(key) else 0.0
		clean[key] = val if is_finite(val) and val > 0.0 else 0.0
		total += float(clean[key])
	if total <= 0.0:
		return {}
	for key in keys:
		clean[key] = float(clean[key]) / total
	return clean


static func _http_post_json(path: String, body_str: String, batch_epoch: int) -> Dictionary:
	var client := HTTPClient.new()
	var err := client.connect_to_host(DEFAULT_OLLAMA_HOST, DEFAULT_OLLAMA_PORT)
	if err != OK:
		client.close()
		return {}

	var start_ms := Time.get_ticks_msec()
	var headers := PackedStringArray(["Content-Type: application/json", "Accept: application/json"])
	var stage := "connecting"
	var rb := PackedByteArray()

	while Time.get_ticks_msec() - start_ms <= EVAL_TIMEOUT_MS:
		if _is_cancelled(batch_epoch):
			client.close()
			return {}
		client.poll()
		var st := client.get_status()
		if stage == "connecting":
			if st == HTTPClient.STATUS_CONNECTED:
				if client.request(HTTPClient.METHOD_POST, path, headers, body_str) == OK:
					stage = "requesting"
				else:
					break
			elif st not in [HTTPClient.STATUS_CONNECTING, HTTPClient.STATUS_RESOLVING]:
				break
		elif st == HTTPClient.STATUS_BODY:
			if client.get_response_code() != 200:
				break
			var chunk := client.read_response_body_chunk()
			if chunk.size() > 0:
				rb.append_array(chunk)
			if client.get_status() != HTTPClient.STATUS_BODY:
				stage = "done"
				break
		elif st != HTTPClient.STATUS_REQUESTING:
			if rb.size() > 0:
				stage = "done"
			break
		OS.delay_msec(2)

	client.close()
	if stage != "done" or rb.is_empty():
		return {}
	var parsed = JSON.parse_string(rb.get_string_from_utf8())
	return parsed as Dictionary if typeof(parsed) == TYPE_DICTIONARY else {}


static func _run_chat_json_group(group: Array[Dictionary], model_tag: String, batch_epoch: int) -> void:
	for job in group:
		if _is_cancelled(batch_epoch):
			return
		var payload := build_chat_payload(job, model_tag)
		var resp := _http_post_json("/api/chat", JSON.stringify(payload), batch_epoch)
		if resp.is_empty() or not resp.has("message"):
			continue
		var msg: Dictionary = resp["message"]
		if not msg.has("content"):
			continue
		var parsed = JSON.parse_string(str(msg["content"]))
		if typeof(parsed) != TYPE_DICTIONARY:
			continue
		var obj := parsed as Dictionary
		if not obj.has("action") or not obj.has("domestic") or not obj.has("posture"):
			continue
		var raw_envoy: Variant = obj.get("envoy", null)
		var entry := {
			"mode": EvoUserSettings.MODE_CHAT_JSON,
			"chosen_action_key": str(obj["action"]),
			"domestic_action": str(obj["domestic"]),
			"defense_posture": str(obj["posture"]),
			"reason": str(obj.get("reason", "")),
			"envoy": "" if raw_envoy == null else str(raw_envoy),
			"plan": str(obj.get("plan", "")),
			"confidence": 0.88
		}
		_publish_results(batch_epoch, {str(job["deme_id"]): entry})


static func _run_systemone_batched_group(
	group: Array[Dictionary],
	shared_state: String,
	model_tag: String,
	batch_epoch: int
) -> void:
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
		var resp := _http_post_json("/v1/systemone", JSON.stringify(payload), batch_epoch)
		if resp.is_empty() or not resp.has("answers"):
			continue
		var answers: Dictionary = resp["answers"]
		var chunk_results: Dictionary = {}
		for job in chunk:
			var did := str(job["deme_id"])
			var p_key := did + "__posture"
			var d_key := did + "__domestic"
			var a_key := did + "__decision"
			if not answers.has(p_key) or not answers.has(d_key):
				continue
			var posture_ans: Dictionary = answers[p_key]
			var dom_ans: Dictionary = answers[d_key]
			var posture_probs := normalize_probabilities(posture_ans["probabilities"], (job["posture_criteria"] as Dictionary).keys())
			var dom_probs := normalize_probabilities(dom_ans["probabilities"], (job["domestic_criteria"] as Dictionary).keys())
			var action_keys := (job["criteria"] as Dictionary).keys()
			var action_probs: Dictionary = {}
			var conf := float(dom_ans["confidence"])
			if action_keys.size() <= 1:
				if not action_keys.is_empty():
					action_probs[action_keys[0]] = 1.0
			elif answers.has(a_key):
				var dec_ans: Dictionary = answers[a_key]
				action_probs = normalize_probabilities(dec_ans["probabilities"], action_keys)
				conf = float(dec_ans["confidence"])
			if action_probs.is_empty() or dom_probs.is_empty() or posture_probs.is_empty():
				continue
			chunk_results[did] = {
				"mode": EvoUserSettings.MODE_SYSTEMONE_BATCHED,
				"probabilities": action_probs,
				"domestic_probabilities": dom_probs,
				"posture_probabilities": posture_probs,
				"confidence": clampf(conf, 0.0, 1.0)
			}
		_publish_results(batch_epoch, chunk_results)


static func has_pending_jobs() -> bool:
	_mutex.lock()
	var pending := not _pending_jobs.is_empty() or (_worker_running and _active_worker_epoch == _cache_epoch)
	_mutex.unlock()
	return pending


static func wait_for_workers() -> void:
	_mutex.lock()
	_shutdown_requested = true
	_pull_cancel_requested = true
	_cache_epoch += 1
	_pending_jobs.clear()
	var s_task := _status_task_id
	var w_task := _worker_task_id
	var p_task := _pull_task_id
	var extra_tasks := _reapable_task_ids.duplicate()
	_status_task_id = -1
	_worker_task_id = -1
	_pull_task_id = -1
	_reapable_task_ids.clear()
	_mutex.unlock()

	if s_task != -1:
		WorkerThreadPool.wait_for_task_completion(s_task)
	if w_task != -1:
		WorkerThreadPool.wait_for_task_completion(w_task)
	if p_task != -1:
		WorkerThreadPool.wait_for_task_completion(p_task)
	for tid in extra_tasks:
		if tid != -1:
			WorkerThreadPool.wait_for_task_completion(tid)

	_mutex.lock()
	_status_probe_running = false
	_status_reprobe_requested = false
	_worker_running = false
	_active_worker_epoch = -1
	_pull_running = false
	_shutdown_requested = false
	_pull_cancel_requested = false
	_mutex.unlock()
