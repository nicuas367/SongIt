extends Node

signal search_started(query: String)
signal search_completed(query: String, results: Array[OnlineTrack])
signal search_failed(query: String, error_message: String)

const CACHE_TTL_MSEC := 15 * 60 * 1000
var http_service: HttpService
var cover_cache: CoverCache
var provider: MetadataProvider
var _results: Array[OnlineTrack] = []
var _cache: Dictionary = {}
var _generation: int = 0
var _queries: Dictionary = {}

func _ready() -> void:
	http_service = HttpService.new()
	add_child(http_service)
	cover_cache = CoverCache.new()
	add_child(cover_cache)
	cover_cache.initialize(http_service)
	set_provider(MusicBrainzMetadataProvider.new())

func set_provider(value: MetadataProvider) -> void:
	if provider != null and provider.search_completed.is_connected(_on_provider_completed):
		provider.search_completed.disconnect(_on_provider_completed)
	provider = value
	if provider is MusicBrainzMetadataProvider:
		provider.initialize(http_service)
	provider.search_completed.connect(_on_provider_completed)

func search(query: String, limit: int = 20) -> void:
	var normalized := normalize_query(query)
	_generation += 1
	var token := _generation
	if normalized.length() < 2:
		clear_results()
		search_failed.emit(normalized, "query_too_short")
		return
	search_started.emit(normalized)
	if _cache.has(normalized):
		var entry: Dictionary = _cache[normalized]
		if Time.get_ticks_msec() - int(entry.created_at) <= CACHE_TTL_MSEC:
			_results = _copy_tracks(entry.results)
			search_completed.emit.call_deferred(normalized, get_last_results())
			return
		_cache.erase(normalized)
	if provider == null or not provider.is_available():
		search_failed.emit.call_deferred(normalized, "offline")
		return
	_queries[token] = normalized
	provider.request_search(normalized, limit, token)

func _on_provider_completed(token: int, results: Array[OnlineTrack], error_code: String) -> void:
	var query := str(_queries.get(token, ""))
	_queries.erase(token)
	if token != _generation:
		return
	if not error_code.is_empty():
		search_failed.emit(query, error_code)
		return
	_results = results
	_cache[query] = {"created_at": Time.get_ticks_msec(), "results": _copy_tracks(results)}
	search_completed.emit(query, get_last_results())

func normalize_query(query: String) -> String:
	return TrackMatcher.normalize_text(query)

func get_last_results() -> Array[OnlineTrack]:
	return _copy_tracks(_results)

func clear_results() -> void:
	_generation += 1
	_results.clear()

func request_cover(url: String) -> String:
	return cover_cache.request_cover(url)

func set_network_enabled(value: bool) -> void:
	http_service.network_enabled = value

func _copy_tracks(source: Array[OnlineTrack]) -> Array[OnlineTrack]:
	var copied: Array[OnlineTrack] = []
	for track: OnlineTrack in source:
		copied.append(OnlineTrack.from_dictionary(track.to_dictionary()))
	return copied
