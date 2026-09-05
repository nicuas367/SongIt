extends Node

signal search_started(query: String)
signal search_completed(query: String, results: Array[OnlineTrack])
signal search_failed(query: String, error_message: String)

const SEARCH_ALGORITHM_VERSION: int = 2
const CACHE_TTL_MSEC := 15 * 60 * 1000
const CATALOG_TIMEOUT_SECONDS := 8.0
const METADATA_TIMEOUT_SECONDS := 10.0
var http_service: HttpService
var cover_cache: CoverCache
var catalog_provider: CatalogSearchProvider
var metadata_provider: MetadataProvider
var provider: MetadataProvider
var merger := TrackMerger.new()
var ranker := TrackRanker.new()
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
	set_catalog_provider(ITunesSearchProvider.new())
	set_metadata_provider(MusicBrainzMetadataProvider.new())

func set_catalog_provider(value: CatalogSearchProvider) -> void:
	if catalog_provider != null and catalog_provider.search_completed.is_connected(_on_catalog_completed):
		catalog_provider.search_completed.disconnect(_on_catalog_completed)
	catalog_provider = value
	if catalog_provider is ITunesSearchProvider:
		catalog_provider.initialize(http_service)
	if catalog_provider != null:
		catalog_provider.search_completed.connect(_on_catalog_completed)

func set_metadata_provider(value: MetadataProvider) -> void:
	if metadata_provider != null and metadata_provider.search_completed.is_connected(_on_metadata_completed):
		metadata_provider.search_completed.disconnect(_on_metadata_completed)
	metadata_provider = value
	provider = value
	if metadata_provider is MusicBrainzMetadataProvider:
		metadata_provider.initialize(http_service)
	if metadata_provider != null:
		metadata_provider.search_completed.connect(_on_metadata_completed)

# Compatibility hook used by existing tests and single-provider diagnostics.
func set_provider(value: MetadataProvider) -> void:
	set_catalog_provider(null)
	set_metadata_provider(value)

func restore_default_providers() -> void:
	set_catalog_provider(ITunesSearchProvider.new())
	set_metadata_provider(MusicBrainzMetadataProvider.new())

func search(query: String, limit: int = 20) -> void:
	var normalized := normalize_query(query)
	_generation += 1
	var token := _generation
	if catalog_provider != null: catalog_provider.cancel_requests_before(token)
	if metadata_provider != null: metadata_provider.cancel_requests_before(token)
	if normalized.length() < 2:
		clear_results()
		search_failed.emit(normalized, "query_too_short")
		return
	search_started.emit(normalized)
	var cache_key := _cache_key(normalized)
	if _cache.has(cache_key):
		var entry: Dictionary = _cache[cache_key]
		if Time.get_ticks_msec() - int(entry.created_at) <= CACHE_TTL_MSEC:
			_results = _copy_tracks(entry.results)
			search_completed.emit.call_deferred(normalized, get_last_results())
			return
		_cache.erase(cache_key)
	var context := {
		"query": normalized, "limit": clampi(limit, 1, 20),
		"catalog_pending": false, "metadata_pending": false,
		"catalog_results": [], "metadata_results": [],
		"catalog_error": "", "metadata_error": "",
		"catalog_succeeded": false, "metadata_succeeded": false
	}
	_queries[token] = context
	var provider_query := query.strip_edges()
	_start_catalog(token, provider_query, int(context.limit))
	_start_metadata(token, provider_query, int(context.limit))
	_try_finalize(token)

func _start_catalog(token: int, query: String, limit: int) -> void:
	var context: Dictionary = _queries[token]
	if catalog_provider == null or not catalog_provider.is_available():
		context.catalog_error = "offline"
		return
	context.catalog_pending = true
	catalog_provider.request_search(query, limit, token)
	_watch_timeout(token, "catalog", CATALOG_TIMEOUT_SECONDS)

func _start_metadata(token: int, query: String, limit: int) -> void:
	var context: Dictionary = _queries[token]
	if metadata_provider == null or not metadata_provider.is_available():
		context.metadata_error = "offline"
		return
	context.metadata_pending = true
	metadata_provider.request_search(query, limit, token)
	_watch_timeout(token, "metadata", METADATA_TIMEOUT_SECONDS)

func _watch_timeout(token: int, kind: String, seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
	if not _queries.has(token):
		return
	var context: Dictionary = _queries[token]
	var pending_key := kind + "_pending"
	if bool(context.get(pending_key, false)):
		context[pending_key] = false
		context[kind + "_error"] = "timeout"
		_try_finalize(token)

func _on_catalog_completed(token: int, results: Array[OnlineTrack], error_code: String) -> void:
	if not _queries.has(token):
		return
	var context: Dictionary = _queries[token]
	if not bool(context.catalog_pending):
		return
	context.catalog_pending = false
	context.catalog_results = results
	context.catalog_error = error_code
	context.catalog_succeeded = error_code.is_empty()
	_try_finalize(token)

func _on_metadata_completed(token: int, results: Array[OnlineTrack], error_code: String) -> void:
	if not _queries.has(token):
		return
	var context: Dictionary = _queries[token]
	if not bool(context.metadata_pending):
		return
	context.metadata_pending = false
	context.metadata_results = results
	context.metadata_error = error_code
	context.metadata_succeeded = error_code.is_empty()
	_try_finalize(token)

func _try_finalize(token: int) -> void:
	if not _queries.has(token):
		return
	var context: Dictionary = _queries[token]
	if bool(context.catalog_pending) or bool(context.metadata_pending):
		return
	_queries.erase(token)
	if token != _generation:
		return
	if not bool(context.catalog_succeeded) and not bool(context.metadata_succeeded):
		search_failed.emit(str(context.query), _combined_error(str(context.catalog_error), str(context.metadata_error)))
		return
	var catalog_tracks := _as_tracks(context.catalog_results)
	var metadata_tracks := _as_tracks(context.metadata_results)
	var merged := merger.merge(catalog_tracks, metadata_tracks)
	_results = ranker.rank(str(context.query), merged)
	if _results.size() > int(context.limit):
		_results.resize(int(context.limit))
	_cache[_cache_key(str(context.query))] = {"created_at": Time.get_ticks_msec(), "results": _copy_tracks(_results)}
	_debug_ranking(str(context.query), _results)
	search_completed.emit(str(context.query), get_last_results())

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

func _cache_key(query: String) -> String:
	return "%d|%s" % [SEARCH_ALGORITHM_VERSION, query]

func _combined_error(catalog_error: String, metadata_error: String) -> String:
	if catalog_error == "offline" and metadata_error == "offline": return "offline"
	if catalog_error == "timeout" and metadata_error == "timeout": return "timeout"
	return catalog_error if not catalog_error.is_empty() else metadata_error if not metadata_error.is_empty() else "unavailable"

func _as_tracks(values: Array) -> Array[OnlineTrack]:
	var tracks: Array[OnlineTrack] = []
	for value: Variant in values:
		if value is OnlineTrack: tracks.append(value)
	return tracks

func _copy_tracks(source: Array[OnlineTrack]) -> Array[OnlineTrack]:
	var copied: Array[OnlineTrack] = []
	for track: OnlineTrack in source:
		copied.append(OnlineTrack.from_dictionary(track.to_dictionary()))
	return copied

func _debug_ranking(query: String, tracks: Array[OnlineTrack]) -> void:
	if not OS.is_debug_build():
		return
	print("[SmartSearch] query=", query)
	for index: int in range(mini(tracks.size(), 10)):
		var track := tracks[index]
		print("%d. %s — %s | score=%.1f | sources=%s" % [
			index + 1, track.title, track.get_display_artist(), track.local_relevance_score,
			",".join(track.source_ids.keys())
		])
