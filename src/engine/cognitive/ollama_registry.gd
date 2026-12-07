class_name EvoOllamaRegistry
extends RefCounted

const PREFERRED_CHAT_MODELS: Array[String] = [
	"gemma4:e4b-it-qat",
	"ornith-1.5:9b",
	"gemma4:12b-it-qat",
	"ornith:9b",
	"gemma4:e2b"
]
const EMBEDDING_NAME_MARKERS: Array[String] = [
	"embed",
	"bge",
	"minilm",
	"rerank"
]

static var _mutex := Mutex.new()
static var _status_probed: bool = false
static var _status_connected: bool = false
static var _status_chat_models: Array[String] = []
static var _status_revision: int = 0
static var _status_probe_running: bool = false
static var _status_reprobe_requested: bool = false
static var _status_task_id: int = -1
static var _cached_snapshot: Dictionary = {}
static var _cached_snapshot_key: String = ""

static var _shutdown_requested: bool = false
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


static func collect_reapable_tasks_locked(reapable: Array[int], old_tid: int) -> Array[int]:
	if old_tid != -1:
		reapable.append(old_tid)
	var completed: Array[int] = []
	var still_running: Array[int] = []
	for tid in reapable:
		if tid == -1:
			continue
		if WorkerThreadPool.is_task_completed(tid):
			completed.append(tid)
		else:
			still_running.append(tid)
	reapable.assign(still_running)
	return completed


static func reap_task_ids(task_ids: Array[int]) -> void:
	for tid in task_ids:
		if tid != -1:
			WorkerThreadPool.wait_for_task_completion(tid)


static func _is_shutdown() -> bool:
	_mutex.lock()
	var shutting_down := _shutdown_requested
	_mutex.unlock()
	return shutting_down


static func _is_pull_cancelled() -> bool:
	_mutex.lock()
	var cancelled := _shutdown_requested or _pull_cancel_requested
	_mutex.unlock()
	return cancelled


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


static func _is_embedding_model_name(model_name: String) -> bool:
	var lower := model_name.to_lower()
	for marker in EMBEDDING_NAME_MARKERS:
		if lower.contains(marker):
			return true
	return false


static func filter_chat_models_from_tags(models: Array) -> Array[String]:
	var matched: Array[String] = []
	for item in models:
		if not (item is Dictionary):
			continue
		var entry := item as Dictionary
		if not entry.has("name"):
			continue
		var mname := str(entry["name"]).strip_edges()
		if mname == "" or matched.has(mname):
			continue
		if entry.has("capabilities") and entry["capabilities"] is Array:
			if (entry["capabilities"] as Array).has("completion"):
				matched.append(mname)
		elif not _is_embedding_model_name(mname):
			matched.append(mname)
	return _sort_preferred(matched, PREFERRED_CHAT_MODELS)


static func fetch_tags_sync(
	is_cancelled: Callable,
	host: String = EvoOllamaHttp.DEFAULT_HOST,
	port: int = EvoOllamaHttp.DEFAULT_PORT
) -> Dictionary:
	var chat_models: Array[String] = []
	var connected := false

	var res := EvoOllamaHttp.get_json("/api/tags", EvoOllamaHttp.STATUS_TIMEOUT_MS, is_cancelled, host, port)
	if bool(res["ok"]):
		var data: Dictionary = res["data"]
		if data.has("models") and data["models"] is Array:
			connected = true
			chat_models = filter_chat_models_from_tags(data["models"] as Array)

	return {
		"connected": connected,
		"chat_models": chat_models
	}


static func _pick_tag(chat_models: Array[String], desired: String) -> String:
	if chat_models.has(desired):
		return desired
	return chat_models[0] if not chat_models.is_empty() else desired


static func _build_status_snapshot(
	connected: bool,
	probed: bool,
	status_revision: int,
	probe_running: bool,
	chat_models: Array[String],
	desired_model: String
) -> Dictionary:
	var model_ready := not chat_models.is_empty()
	var model_tag := _pick_tag(chat_models, desired_model)
	var missing_models: Array[String] = []
	if not model_ready:
		missing_models.append(desired_model)

	var chat_copy: Array[String] = chat_models.duplicate()
	chat_copy.make_read_only()
	missing_models.make_read_only()

	var snap := {
		"probed": probed,
		"connected": connected,
		"ready": connected and model_ready,
		"model_tag": model_tag,
		"chat_models": chat_copy,
		"missing_models": missing_models,
		"status_revision": status_revision,
		"probe_running": probe_running
	}
	snap.make_read_only()
	return snap


static func _get_snapshot_locked() -> Dictionary:
	var desired_model := EvoUserSettings.model
	var key := "%d|%d|%d|%d|%s" % [
		1 if _status_probed else 0,
		1 if _status_connected else 0,
		_status_revision,
		1 if _status_probe_running else 0,
		desired_model
	]
	if key != _cached_snapshot_key:
		_cached_snapshot = _build_status_snapshot(
			_status_connected,
			_status_probed,
			_status_revision,
			_status_probe_running,
			_status_chat_models,
			desired_model
		)
		_cached_snapshot_key = key
	return _cached_snapshot


static func _commit_tags_result_locked(tags: Dictionary) -> void:
	var chat_list: Array[String] = tags["chat_models"]
	_status_connected = bool(tags["connected"])
	_status_chat_models = chat_list.duplicate()
	_status_probed = true
	_status_revision += 1
	_cached_snapshot_key = ""


static func check_ollama_status(force_refresh: bool = false) -> Dictionary:
	var completed_to_reap: Array[int] = []
	_mutex.lock()
	var should_launch := (not _status_probed or force_refresh) and not _status_probe_running and not _shutdown_requested
	if should_launch:
		_status_probe_running = true
		_status_reprobe_requested = false
		_cached_snapshot_key = ""
		completed_to_reap = collect_reapable_tasks_locked(_reapable_task_ids, _status_task_id)
		_status_task_id = WorkerThreadPool.add_task(Callable(EvoOllamaRegistry, "_probe_status_worker"))
	elif force_refresh and _status_probe_running and not _shutdown_requested:
		_status_reprobe_requested = true
	var snapshot := _get_snapshot_locked()
	_mutex.unlock()

	reap_task_ids(completed_to_reap)
	return snapshot


static func refresh_ollama_status_async() -> void:
	check_ollama_status(true)


static func probe_status_sync() -> Dictionary:
	var tags := fetch_tags_sync(Callable(EvoOllamaRegistry, "_is_shutdown"))
	_mutex.lock()
	if not _shutdown_requested:
		_commit_tags_result_locked(tags)
	var snapshot := _get_snapshot_locked()
	_mutex.unlock()
	return snapshot


static func ensure_probed_sync(is_cancelled: Callable) -> void:
	while true:
		if is_cancelled.call() or _is_shutdown():
			return
		_mutex.lock()
		var probed := _status_probed
		var probe_active := _status_probe_running
		_mutex.unlock()
		if probed:
			return
		if not probe_active:
			break
		OS.delay_msec(5)

	var combined_cancel := func() -> bool:
		return bool(is_cancelled.call()) or _is_shutdown()
	var tags := fetch_tags_sync(combined_cancel)
	_mutex.lock()
	if not _shutdown_requested and not bool(is_cancelled.call()):
		_commit_tags_result_locked(tags)
	_mutex.unlock()


static func _probe_status_worker() -> void:
	while true:
		if _is_shutdown():
			_mutex.lock()
			_status_probe_running = false
			_status_reprobe_requested = false
			_cached_snapshot_key = ""
			_mutex.unlock()
			return

		var tags := fetch_tags_sync(Callable(EvoOllamaRegistry, "_is_shutdown"))
		_mutex.lock()
		if not _shutdown_requested:
			_commit_tags_result_locked(tags)
		if _status_reprobe_requested and not _shutdown_requested:
			_status_reprobe_requested = false
			_mutex.unlock()
			continue
		_status_probe_running = false
		_cached_snapshot_key = ""
		_mutex.unlock()
		return


static func can_accept_jobs() -> bool:
	_mutex.lock()
	var ok := not _shutdown_requested and (not _status_probed or (_status_connected and not _status_chat_models.is_empty()))
	_mutex.unlock()
	return ok


static func get_available_chat_models() -> Array[String]:
	_mutex.lock()
	var out: Array[String] = _status_chat_models.duplicate()
	_mutex.unlock()
	return out


static func start_pull_models(models: Array[String]) -> void:
	if models.is_empty():
		return
	var completed_to_reap: Array[int] = []
	_mutex.lock()
	if _pull_running or _shutdown_requested:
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
	completed_to_reap = collect_reapable_tasks_locked(_reapable_task_ids, _pull_task_id)
	_pull_task_id = WorkerThreadPool.add_task(Callable(EvoOllamaRegistry, "_run_pull_worker"))
	_mutex.unlock()

	reap_task_ids(completed_to_reap)


static func cancel_pull() -> void:
	_mutex.lock()
	_pull_cancel_requested = true
	_mutex.unlock()


static func get_pull_state() -> Dictionary:
	_mutex.lock()
	var snap := _pull_state.duplicate(true)
	_mutex.unlock()
	return snap


static func create_pull_stream_state(model_name: String, model_idx: int = 0, total_models: int = 1) -> Dictionary:
	var count := maxi(1, total_models)
	return {
		"model_name": model_name,
		"model_idx": model_idx,
		"total_models": count,
		"saw_success": false,
		"had_error": false,
		"error_text": "",
		"status_text": model_name,
		"percent": (float(model_idx) * 100.0) / float(count)
	}


static func process_pull_line(line: String, state: Dictionary) -> void:
	var trimmed := line.strip_edges()
	if trimmed == "":
		return
	var d := EvoOllamaHttp.parse_json_dict(trimmed)
	if d.is_empty():
		return
	var model_name := str(state["model_name"])
	if d.has("error"):
		state["had_error"] = true
		state["error_text"] = str(d["error"])
		state["status_text"] = "%s: %s" % [model_name, str(d["error"])]
		return

	var st_txt := str(d["status"]) if d.has("status") else model_name
	var model_pct := 0.0
	if d.has("total") and d.has("completed") and (d["total"] is int or d["total"] is float):
		var total_v := float(d["total"])
		var completed_v := float(d["completed"]) if (d["completed"] is int or d["completed"] is float) else 0.0
		if is_finite(total_v) and total_v > 0.0 and is_finite(completed_v):
			model_pct = clampf(completed_v / total_v * 100.0, 0.0, 100.0)
	elif st_txt == "success":
		model_pct = 100.0
	if st_txt == "success":
		state["saw_success"] = true

	var model_idx := int(state["model_idx"])
	var total_models := int(state["total_models"])
	state["status_text"] = "%s: %s" % [model_name, st_txt]
	state["percent"] = ((float(model_idx) * 100.0) + model_pct) / float(total_models)


static func is_pull_stream_successful(state: Dictionary) -> bool:
	return bool(state["saw_success"]) and not bool(state["had_error"])


static func evaluate_pull_chunks(
	chunks: Array[String],
	model_name: String,
	model_idx: int = 0,
	total_models: int = 1
) -> Dictionary:
	var state := create_pull_stream_state(model_name, model_idx, total_models)
	EvoOllamaHttp.feed_ndjson_chunks(chunks, func(line: String) -> void:
		process_pull_line(line, state)
	)
	state["ok"] = is_pull_stream_successful(state)
	return state


static func _run_pull_worker() -> void:
	_mutex.lock()
	var queue: Array[String] = _pull_queue.duplicate()
	_mutex.unlock()

	var all_ok := true
	var total_models := maxi(1, queue.size())

	for idx in range(queue.size()):
		if _is_pull_cancelled():
			all_ok = false
			break
		var model_name := queue[idx]
		_mutex.lock()
		_pull_state["current_model"] = model_name
		_pull_state["status_text"] = "%s (%d/%d)" % [model_name, idx + 1, total_models]
		_mutex.unlock()

		if not _pull_single_model_sync(model_name, idx, total_models):
			all_ok = false
			break

	if not _is_shutdown():
		var tags := fetch_tags_sync(Callable(EvoOllamaRegistry, "_is_shutdown"))
		_mutex.lock()
		if not _shutdown_requested:
			_commit_tags_result_locked(tags)
		_mutex.unlock()

	_mutex.lock()
	var cancelled := _pull_cancel_requested
	_pull_running = false
	_pull_state["running"] = false
	_pull_state["done"] = all_ok and not cancelled
	_pull_state["failed"] = not all_ok and not cancelled
	if all_ok and not cancelled:
		_pull_state["percent"] = 100.0
	_mutex.unlock()


static func _pull_single_model_sync(model_name: String, model_idx: int, total_models: int) -> bool:
	var stream_state := create_pull_stream_state(model_name, model_idx, total_models)
	var body := JSON.stringify({"model": model_name, "stream": true})
	var res := EvoOllamaHttp.stream_post_ndjson(
		"/api/pull",
		body,
		EvoOllamaHttp.PULL_CONNECT_TIMEOUT_MS,
		EvoOllamaHttp.PULL_STALL_TIMEOUT_MS,
		Callable(EvoOllamaRegistry, "_is_pull_cancelled"),
		func(line: String) -> void:
			process_pull_line(line, stream_state)
			_mutex.lock()
			_pull_state["status_text"] = str(stream_state["status_text"])
			_pull_state["percent"] = float(stream_state["percent"])
			_mutex.unlock()
	)
	if not bool(res["ok"]):
		if not bool(res["cancelled"]):
			push_warning("EvoOllamaRegistry: pull '%s' failed (%s)" % [model_name, str(res["error"])])
		return false
	if not is_pull_stream_successful(stream_state):
		if not _is_pull_cancelled():
			var reason := str(stream_state["error_text"]) if bool(stream_state["had_error"]) else "stream ended before success"
			push_warning("EvoOllamaRegistry: pull '%s' failed (%s)" % [model_name, reason])
		return false
	return not _is_pull_cancelled()


static func begin_shutdown() -> Array[int]:
	var tasks: Array[int] = []
	_mutex.lock()
	_shutdown_requested = true
	_pull_cancel_requested = true
	if _status_task_id != -1:
		tasks.append(_status_task_id)
		_status_task_id = -1
	if _pull_task_id != -1:
		tasks.append(_pull_task_id)
		_pull_task_id = -1
	for tid in _reapable_task_ids:
		if tid != -1:
			tasks.append(tid)
	_reapable_task_ids.clear()
	_mutex.unlock()
	return tasks


static func finish_shutdown() -> void:
	_mutex.lock()
	_status_probe_running = false
	_status_reprobe_requested = false
	_cached_snapshot_key = ""
	_pull_running = false
	_pull_cancel_requested = false
	_shutdown_requested = false
	_mutex.unlock()
