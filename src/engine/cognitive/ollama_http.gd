class_name EvoOllamaHttp
extends RefCounted

const DEFAULT_HOST: String = "127.0.0.1"
const DEFAULT_PORT: int = 11434
const STATUS_TIMEOUT_MS: int = 1500
const EVAL_TIMEOUT_MS: int = 60000
const PULL_CONNECT_TIMEOUT_MS: int = 5000
const PULL_STALL_TIMEOUT_MS: int = 60000


static func get_json(
	path: String,
	timeout_ms: int,
	is_cancelled: Callable,
	host: String = DEFAULT_HOST,
	port: int = DEFAULT_PORT
) -> Dictionary:
	return request_json(HTTPClient.METHOD_GET, path, "", timeout_ms, is_cancelled, host, port)


static func post_json(
	path: String,
	body: String,
	timeout_ms: int,
	is_cancelled: Callable,
	host: String = DEFAULT_HOST,
	port: int = DEFAULT_PORT
) -> Dictionary:
	return request_json(HTTPClient.METHOD_POST, path, body, timeout_ms, is_cancelled, host, port)


static func request_json(
	method: int,
	path: String,
	body: String,
	timeout_ms: int,
	is_cancelled: Callable,
	host: String = DEFAULT_HOST,
	port: int = DEFAULT_PORT
) -> Dictionary:
	if is_cancelled.call():
		return _json_result(false, {}, "", true, 0)

	var start_ms := Time.get_ticks_msec()
	var opened := _open_request(method, path, body, timeout_ms, timeout_ms, start_ms, 2, is_cancelled, host, port)
	if not bool(opened["ok"]):
		return _json_result(false, {}, str(opened["error"]), bool(opened["cancelled"]), int(opened["http_code"]))

	var client: HTTPClient = opened["client"]
	var body_res := _read_body(client, start_ms, timeout_ms, is_cancelled)
	client.close()
	if not bool(body_res["ok"]):
		return _json_result(false, {}, str(body_res["error"]), bool(body_res["cancelled"]), 200)

	var parsed := parse_json_dict((body_res["bytes"] as PackedByteArray).get_string_from_utf8())
	if parsed.is_empty():
		return _json_result(false, {}, "invalid_json", false, 200)
	return _json_result(true, parsed, "", false, 200)


static func stream_post_ndjson(
	path: String,
	body: String,
	connect_timeout_ms: int,
	stall_timeout_ms: int,
	is_cancelled: Callable,
	on_line: Callable,
	host: String = DEFAULT_HOST,
	port: int = DEFAULT_PORT
) -> Dictionary:
	if is_cancelled.call():
		return {"ok": false, "cancelled": true, "error": ""}

	var start_ms := Time.get_ticks_msec()
	var opened := _open_request(
		HTTPClient.METHOD_POST,
		path,
		body,
		connect_timeout_ms,
		stall_timeout_ms,
		start_ms,
		10,
		is_cancelled,
		host,
		port
	)
	if not bool(opened["ok"]):
		return {"ok": false, "cancelled": bool(opened["cancelled"]), "error": str(opened["error"])}

	var client: HTTPClient = opened["client"]
	var buffer := ""
	var last_progress_ms := Time.get_ticks_msec()
	var stream_error := ""

	while client.get_status() == HTTPClient.STATUS_BODY:
		if is_cancelled.call():
			client.close()
			return {"ok": false, "cancelled": true, "error": ""}
		client.poll()
		var chunk := client.read_response_body_chunk()
		if chunk.size() > 0:
			last_progress_ms = Time.get_ticks_msec()
			buffer = drain_ndjson_lines(buffer + chunk.get_string_from_utf8(), on_line)
			continue
		if Time.get_ticks_msec() - last_progress_ms > stall_timeout_ms:
			stream_error = "stall_timeout"
			break
		OS.delay_msec(10)

	var final_status := client.get_status()
	client.close()

	if is_cancelled.call():
		return {"ok": false, "cancelled": true, "error": ""}
	if stream_error != "":
		return {"ok": false, "cancelled": false, "error": stream_error}
	if final_status == HTTPClient.STATUS_CONNECTION_ERROR:
		return {"ok": false, "cancelled": false, "error": "connection_error"}

	flush_ndjson_buffer(buffer, on_line)
	return {"ok": true, "cancelled": false, "error": ""}


static func drain_ndjson_lines(buffer: String, on_line: Callable) -> String:
	var lines := buffer.split("\n")
	for i in range(lines.size() - 1):
		var line := lines[i].strip_edges()
		if line != "":
			on_line.call(line)
	return lines[lines.size() - 1]


static func flush_ndjson_buffer(buffer: String, on_line: Callable) -> void:
	var trailing := buffer.strip_edges()
	if trailing != "":
		on_line.call(trailing)


static func feed_ndjson_chunks(chunks: Array[String], on_line: Callable) -> void:
	var buffer := ""
	for chunk in chunks:
		buffer = drain_ndjson_lines(buffer + chunk, on_line)
	flush_ndjson_buffer(buffer, on_line)


static func parse_json_dict(text: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(text) != OK:
		return {}
	return json.data as Dictionary if json.data is Dictionary else {}


static func _open_request(
	method: int,
	path: String,
	body: String,
	connect_timeout_ms: int,
	response_timeout_ms: int,
	start_ms: int,
	poll_delay_ms: int,
	is_cancelled: Callable,
	host: String,
	port: int
) -> Dictionary:
	var client := _connect_client(host, port, connect_timeout_ms, mini(poll_delay_ms, 5), is_cancelled)
	if client == null:
		var cancelled := bool(is_cancelled.call())
		return {"ok": false, "client": null, "cancelled": cancelled, "error": "" if cancelled else "connect_failed", "http_code": 0}

	var req_err := _send_request(client, method, path, body)
	if req_err != OK:
		client.close()
		return {"ok": false, "client": null, "cancelled": false, "error": "request_error_%d" % req_err, "http_code": 0}

	var resp := _await_response(client, start_ms, response_timeout_ms, poll_delay_ms, is_cancelled)
	if not bool(resp["ok"]):
		client.close()
		return {"ok": false, "client": null, "cancelled": bool(resp["cancelled"]), "error": str(resp["error"]), "http_code": int(resp["http_code"])}

	return {"ok": true, "client": client, "cancelled": false, "error": "", "http_code": int(resp["http_code"])}


static func _connect_client(
	host: String,
	port: int,
	timeout_ms: int,
	poll_delay_ms: int,
	is_cancelled: Callable
) -> HTTPClient:
	var client := HTTPClient.new()
	if client.connect_to_host(host, port) != OK:
		client.close()
		return null

	var connect_start := Time.get_ticks_msec()
	while client.get_status() in [HTTPClient.STATUS_CONNECTING, HTTPClient.STATUS_RESOLVING]:
		if is_cancelled.call():
			client.close()
			return null
		client.poll()
		if Time.get_ticks_msec() - connect_start > timeout_ms:
			client.close()
			return null
		OS.delay_msec(poll_delay_ms)

	if is_cancelled.call() or client.get_status() != HTTPClient.STATUS_CONNECTED:
		client.close()
		return null
	return client


static func _send_request(client: HTTPClient, method: int, path: String, body: String) -> Error:
	if method == HTTPClient.METHOD_GET:
		return client.request(method, path, PackedStringArray(["Accept: application/json"]))
	var headers := PackedStringArray(["Content-Type: application/json", "Accept: application/json"])
	return client.request(method, path, headers, body)


static func _await_response(
	client: HTTPClient,
	start_ms: int,
	timeout_ms: int,
	poll_delay_ms: int,
	is_cancelled: Callable
) -> Dictionary:
	while client.get_status() == HTTPClient.STATUS_REQUESTING:
		if is_cancelled.call():
			return {"ok": false, "cancelled": true, "error": "", "http_code": 0}
		client.poll()
		if Time.get_ticks_msec() - start_ms > timeout_ms:
			return {"ok": false, "cancelled": false, "error": "request_timeout", "http_code": 0}
		OS.delay_msec(poll_delay_ms)

	if is_cancelled.call():
		return {"ok": false, "cancelled": true, "error": "", "http_code": 0}
	if not client.has_response():
		return {"ok": false, "cancelled": false, "error": "no_response", "http_code": 0}
	var code := client.get_response_code()
	if code != 200:
		return {"ok": false, "cancelled": false, "error": "http_%d" % code, "http_code": code}
	return {"ok": true, "cancelled": false, "error": "", "http_code": code}


static func _read_body(
	client: HTTPClient,
	start_ms: int,
	timeout_ms: int,
	is_cancelled: Callable
) -> Dictionary:
	var rb := PackedByteArray()
	while client.get_status() == HTTPClient.STATUS_BODY:
		if is_cancelled.call():
			return {"ok": false, "cancelled": true, "error": "", "bytes": PackedByteArray()}
		if Time.get_ticks_msec() - start_ms > timeout_ms:
			return {"ok": false, "cancelled": false, "error": "body_timeout", "bytes": PackedByteArray()}
		client.poll()
		var chunk := client.read_response_body_chunk()
		if chunk.size() > 0:
			rb.append_array(chunk)
			continue
		OS.delay_msec(2)

	if is_cancelled.call():
		return {"ok": false, "cancelled": true, "error": "", "bytes": PackedByteArray()}
	if client.get_status() == HTTPClient.STATUS_CONNECTION_ERROR:
		return {"ok": false, "cancelled": false, "error": "connection_error", "bytes": PackedByteArray()}
	if rb.is_empty():
		return {"ok": false, "cancelled": false, "error": "empty_body", "bytes": PackedByteArray()}
	return {"ok": true, "cancelled": false, "error": "", "bytes": rb}


static func _json_result(ok: bool, data: Dictionary, error: String, cancelled: bool, http_code: int) -> Dictionary:
	return {
		"ok": ok,
		"data": data,
		"error": error,
		"cancelled": cancelled,
		"http_code": http_code
	}
