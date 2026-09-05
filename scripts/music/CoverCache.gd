class_name CoverCache
extends Node

signal cover_ready(url: String, local_path: String)
const CACHE_DIR := "user://online_cover_cache"
const MAX_ACTIVE := 3
var _http: HttpService
var _queued_urls: Array[String] = []
var _requests: Dictionary = {}
var _active_urls: Dictionary = {}

func initialize(http_service: HttpService) -> void:
	_http = http_service
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CACHE_DIR))
	if not _http.request_completed.is_connected(_on_http_completed):
		_http.request_completed.connect(_on_http_completed)

func get_cached_path(url: String) -> String:
	if url.is_empty():
		return ""
	var path := CACHE_DIR.path_join(url.sha256_text() + ".png")
	return path if FileAccess.file_exists(path) else ""

func request_cover(url: String) -> String:
	var cached := get_cached_path(url)
	if not cached.is_empty():
		cover_ready.emit.call_deferred(url, cached)
		return cached
	if url.is_empty() or not url.begins_with("https://") or _active_urls.has(url) or _queued_urls.has(url):
		return ""
	_queued_urls.append(url)
	_pump()
	return ""

func _pump() -> void:
	while _active_urls.size() < MAX_ACTIVE and not _queued_urls.is_empty():
		var url: String = _queued_urls.pop_front()
		var request_id := _http.get_bytes(url, PackedStringArray(["Accept: image/*"]), 12.0, 0)
		_requests[request_id] = url
		_active_urls[url] = true

func _on_http_completed(request_id: int, ok: bool, data: Variant, _error: String, _status: int) -> void:
	if not _requests.has(request_id):
		return
	var url: String = _requests[request_id]
	_requests.erase(request_id)
	_active_urls.erase(url)
	var local_path := ""
	if ok and data is PackedByteArray:
		local_path = _save_image(url, data)
	cover_ready.emit(url, local_path)
	_pump()

func _save_image(url: String, bytes: PackedByteArray) -> String:
	var image := Image.new()
	var is_png := bytes.size() >= 8 and bytes[0] == 0x89 and bytes[1] == 0x50 and bytes[2] == 0x4e and bytes[3] == 0x47
	var is_jpeg := bytes.size() >= 2 and bytes[0] == 0xff and bytes[1] == 0xd8
	var error := image.load_png_from_buffer(bytes) if is_png else image.load_jpg_from_buffer(bytes) if is_jpeg else ERR_FILE_UNRECOGNIZED
	if error != OK or image.is_empty():
		return ""
	var largest := maxi(image.get_width(), image.get_height())
	if largest > 512:
		var scale := 512.0 / float(largest)
		image.resize(maxi(1, int(image.get_width() * scale)), maxi(1, int(image.get_height() * scale)), Image.INTERPOLATE_LANCZOS)
	var path := CACHE_DIR.path_join(url.sha256_text() + ".png")
	return path if image.save_png(path) == OK else ""
