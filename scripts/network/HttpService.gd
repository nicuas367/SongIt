class_name HttpService
extends Node

signal request_completed(request_id: int, ok: bool, data: Variant, error_code: String, status_code: int)

const MAX_ACTIVE := 4
const MAX_RESPONSE_BYTES := 8 * 1024 * 1024
var _next_id: int = 1
var _queue: Array[Dictionary] = []
var _active: Dictionary = {}
var network_enabled: bool = true

func get_json(url: String, headers: PackedStringArray = PackedStringArray(), timeout_seconds: float = 12.0, retries: int = 1) -> int:
	return _enqueue(url, headers, "json", timeout_seconds, retries, true, HTTPClient.METHOD_GET, "")

func post_json(url: String, body: String, headers: PackedStringArray = PackedStringArray(), timeout_seconds: float = 12.0, retries: int = 1) -> int:
	return _enqueue(url, headers, "json", timeout_seconds, retries, true, HTTPClient.METHOD_POST, body)

func get_bytes(url: String, headers: PackedStringArray = PackedStringArray(), timeout_seconds: float = 12.0, retries: int = 0) -> int:
	return _enqueue(url, headers, "bytes", timeout_seconds, retries, false, HTTPClient.METHOD_GET, "")

func cancel(request_id: int) -> void:
	for index: int in range(_queue.size() - 1, -1, -1):
		if int(_queue[index].id) == request_id:
			_queue.remove_at(index)
			request_completed.emit(request_id, false, null, "cancelled", 0)
			return
	if _active.has(request_id):
		_active[request_id].node.cancel_request()
		_finish(request_id, false, null, "cancelled", 0)

func _enqueue(url: String, headers: PackedStringArray, kind: String, timeout_seconds: float, retries: int, priority: bool, method: int, body: String) -> int:
	var id := _next_id
	_next_id += 1
	if not network_enabled:
		request_completed.emit.call_deferred(id, false, null, "offline", 0)
		return id
	if not url.begins_with("https://"):
		request_completed.emit.call_deferred(id, false, null, "unavailable", 0)
		return id
	var item := {"id": id, "url": url, "headers": headers, "kind": kind, "timeout": timeout_seconds, "retries": retries, "method": method, "body": body}
	if priority:
		_queue.push_front(item)
	else:
		_queue.append(item)
	_pump.call_deferred()
	return id

func _pump() -> void:
	while _active.size() < MAX_ACTIVE and not _queue.is_empty():
		var item: Dictionary = _queue.pop_front()
		var node := HTTPRequest.new()
		add_child(node)
		node.timeout = float(item.timeout)
		_active[item.id] = {"node": node, "item": item}
		node.request_completed.connect(_on_http_completed.bind(int(item.id)))
		var error := node.request(str(item.url), item.headers, int(item.method), str(item.body))
		if error != OK:
			_finish(int(item.id), false, null, _result_error(error), 0)

func _on_http_completed(result: int, status: int, _headers: PackedStringArray, body: PackedByteArray, request_id: int) -> void:
	if not _active.has(request_id):
		return
	var item: Dictionary = _active[request_id].item
	if (result != HTTPRequest.RESULT_SUCCESS or status == 429 or status >= 500) and int(item.retries) > 0:
		item.retries = int(item.retries) - 1
		_active[request_id].node.queue_free()
		_active.erase(request_id)
		await get_tree().create_timer(1.25).timeout
		_queue.push_front(item)
		_pump()
		return
	if result != HTTPRequest.RESULT_SUCCESS:
		_finish(request_id, false, null, _result_error(result), status)
		return
	if status == 429:
		_finish(request_id, false, null, "rate_limited", status)
		return
	if status < 200 or status >= 300:
		_finish(request_id, false, null, "unavailable", status)
		return
	if body.size() > MAX_RESPONSE_BYTES:
		_finish(request_id, false, null, "unavailable", status)
		return
	if str(item.kind) == "json":
		var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
		if parsed == null:
			_finish(request_id, false, null, "invalid_json", status)
		else:
			_finish(request_id, true, parsed, "", status)
	else:
		_finish(request_id, true, body, "", status)

func _finish(request_id: int, ok: bool, data: Variant, error_code: String, status: int) -> void:
	if _active.has(request_id):
		_active[request_id].node.queue_free()
		_active.erase(request_id)
	request_completed.emit(request_id, ok, data, error_code, status)
	_pump.call_deferred()

func _result_error(result: int) -> String:
	if result in [HTTPRequest.RESULT_CANT_CONNECT, HTTPRequest.RESULT_CANT_RESOLVE, HTTPRequest.RESULT_CONNECTION_ERROR]:
		return "offline"
	if result == HTTPRequest.RESULT_TIMEOUT:
		return "timeout"
	return "network_error"
