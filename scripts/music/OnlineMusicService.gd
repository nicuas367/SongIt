extends Node

signal search_started(query: String)
signal search_completed(query: String, results: Array[OnlineTrack])
signal search_failed(query: String, error_message: String)

const SEARCH_ALGORITHM_VERSION: int = 4
const CACHE_TTL_MSEC := 15 * 60 * 1000
const PROVIDER_TIMEOUT_SECONDS := 15.0

var http_service: HttpService
var cover_cache: CoverCache
var plugin_manager: SongPluginManager
var audio_resolution: AudioResolutionService
var catalog_provider: CatalogSearchProvider
var metadata_provider: MetadataProvider
var provider: MetadataProvider
var merger := TrackMerger.new()
var ranker := TrackRanker.new()
var _results: Array[OnlineTrack] = []
var _cache: Dictionary = {}
var _generation: int = 0
var _queries: Dictionary = {}
var _metadata_callbacks: Dictionary = {}

func _ready() -> void:
	http_service = HttpService.new()
	add_child(http_service)
	cover_cache = CoverCache.new()
	add_child(cover_cache)
	cover_cache.initialize(http_service)
	restore_default_providers()
	if OS.get_cmdline_user_args().has("--verify-audio-resolution"):
		_run_audio_diagnostics.call_deferred()

func _run_audio_diagnostics() -> void:
	var failures := await AudioResolutionDiagnostics.run(self)
	get_tree().quit(0 if failures == 0 else 1)

func restore_default_providers() -> void:
	_disconnect_metadata_plugins()
	plugin_manager = SongPluginManager.new()
	var youtube := YouTubeMusicMetadataPlugin.new()
	catalog_provider = ITunesSearchProvider.new()
	metadata_provider = MusicBrainzMetadataProvider.new()
	provider = metadata_provider
	_register_metadata_plugin(youtube)
	_register_metadata_plugin(catalog_provider)
	_register_metadata_plugin(metadata_provider)
	plugin_manager.set_default_plugin(SongPluginManager.PluginAbility.METADATA, "youtube")
	plugin_manager.set_fallback_order(SongPluginManager.PluginAbility.METADATA, ["youtube", "itunes", "musicbrainz"])
	plugin_manager.register_plugin(YouTubeAudioSourcePlugin.new(), http_service)
	plugin_manager.register_plugin(JioSaavnAudioSourcePlugin.new())
	plugin_manager.set_default_plugin(SongPluginManager.PluginAbility.AUDIO_SOURCE, "youtube_audio")
	plugin_manager.set_fallback_order(SongPluginManager.PluginAbility.AUDIO_SOURCE, ["youtube_audio", "jiosaavn_audio"])
	plugin_manager.register_plugin(SpotifyMetadataPlugin.new())
	plugin_manager.register_plugin(SpotifyAuthenticationPlugin.new())
	audio_resolution = AudioResolutionService.new()
	audio_resolution.manager = plugin_manager

func set_catalog_provider(value: CatalogSearchProvider) -> void:
	catalog_provider = value
	_rebuild_compatibility_providers()

func set_metadata_provider(value: MetadataProvider) -> void:
	metadata_provider = value
	provider = value
	_rebuild_compatibility_providers()

# Compatibility hook used by deterministic tests and provider diagnostics.
func set_provider(value: MetadataProvider) -> void:
	catalog_provider = null
	metadata_provider = value
	provider = value
	_rebuild_compatibility_providers()

func set_metadata_plugins_for_testing(plugins: Array[SongMetadataPlugin]) -> void:
	catalog_provider = null
	metadata_provider = null
	provider = null
	_disconnect_metadata_plugins()
	if plugin_manager == null:
		plugin_manager = SongPluginManager.new()
	else:
		plugin_manager.clear_plugins_with_ability(SongPluginManager.PluginAbility.METADATA)
	for plugin: SongMetadataPlugin in plugins:
		_register_metadata_plugin(plugin)

func _rebuild_compatibility_providers() -> void:
	_disconnect_metadata_plugins()
	if plugin_manager == null:
		plugin_manager = SongPluginManager.new()
	else:
		plugin_manager.clear_plugins_with_ability(SongPluginManager.PluginAbility.METADATA)
	if catalog_provider != null:
		_register_metadata_plugin(catalog_provider)
	if metadata_provider != null:
		_register_metadata_plugin(metadata_provider)

func _register_metadata_plugin(plugin: SongMetadataPlugin) -> void:
	if plugin == null:
		return
	plugin_manager.register_plugin(plugin, http_service)
	var callback := Callable(self, "_on_plugin_search_completed").bind(plugin.id)
	plugin.search_completed.connect(callback)
	_metadata_callbacks[plugin.id] = {"plugin": plugin, "callback": callback}

func _disconnect_metadata_plugins() -> void:
	for value: Variant in _metadata_callbacks.values():
		if not value is Dictionary:
			continue
		var entry: Dictionary = value
		var plugin: SongMetadataPlugin = entry.get("plugin") as SongMetadataPlugin
		var callback: Callable = entry.get("callback", Callable())
		if plugin != null and callback.is_valid() and plugin.search_completed.is_connected(callback):
			plugin.search_completed.disconnect(callback)
	_metadata_callbacks.clear()

func search(query: String, limit: int = 20) -> void:
	var normalized := normalize_query(query)
	_generation += 1
	var token := _generation
	for plugin: SongPlugin in plugin_manager.get_plugins_with_ability(SongPluginManager.PluginAbility.METADATA):
		(plugin as SongMetadataPlugin).cancel_requests_before(token)
	if normalized.length() < 2:
		_results.clear()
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
		"query": normalized, "raw_query": query.strip_edges(), "limit": clampi(limit, 1, 30),
		"pending": {}, "results": {}, "errors": {}, "succeeded": {}
	}
	_queries[token] = context
	var plugins := plugin_manager.get_plugins_with_ability(SongPluginManager.PluginAbility.METADATA)
	for base_plugin: SongPlugin in plugins:
		var plugin := base_plugin as SongMetadataPlugin
		var plugin_id := plugin.id
		if not plugin.is_available():
			context.errors[plugin_id] = "offline"
			plugin_manager.report_failure(plugin_id, "offline")
			continue
		context.pending[plugin_id] = true
		plugin.request_search(str(context.raw_query), int(context.limit), token)
		_watch_timeout(token, plugin_id, PROVIDER_TIMEOUT_SECONDS)
	_try_finalize(token)

func _watch_timeout(token: int, plugin_id: String, seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
	if not _queries.has(token):
		return
	var context: Dictionary = _queries[token]
	if bool((context.pending as Dictionary).get(plugin_id, false)):
		context.pending[plugin_id] = false
		context.errors[plugin_id] = "timeout"
		plugin_manager.report_failure(plugin_id, "timeout")
		_try_finalize(token)

func _on_plugin_search_completed(token: int, results: Array[OnlineTrack], error_code: String, plugin_id: String) -> void:
	if not _queries.has(token):
		return
	var context: Dictionary = _queries[token]
	if not bool((context.pending as Dictionary).get(plugin_id, false)):
		return
	context.pending[plugin_id] = false
	context.results[plugin_id] = results
	context.errors[plugin_id] = error_code
	context.succeeded[plugin_id] = error_code.is_empty()
	if error_code.is_empty():
		plugin_manager.report_success(plugin_id)
	else:
		plugin_manager.report_failure(plugin_id, error_code)
	_try_finalize(token)

func _try_finalize(token: int) -> void:
	if not _queries.has(token):
		return
	var context: Dictionary = _queries[token]
	for pending: Variant in (context.pending as Dictionary).values():
		if bool(pending):
			return
	_queries.erase(token)
	if token != _generation:
		return
	var success_count := 0
	var groups: Array = []
	for plugin_id: Variant in context.succeeded:
		if bool(context.succeeded[plugin_id]):
			success_count += 1
			groups.append(_as_tracks((context.results as Dictionary).get(plugin_id, [])))
	if success_count == 0:
		search_failed.emit(str(context.query), _combined_error(context.errors))
		return
	var merged := merger.merge_many(groups)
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

func _combined_error(errors: Dictionary) -> String:
	var codes: Array = errors.values()
	if codes.has("rate_limited"):
		return "rate_limited"
	if codes.has("offline"):
		return "offline"
	if codes.has("timeout"):
		return "timeout"
	return str(codes[0]) if not codes.is_empty() else "unavailable"

func _as_tracks(values: Array) -> Array[OnlineTrack]:
	var tracks: Array[OnlineTrack] = []
	for value: Variant in values:
		if value is OnlineTrack:
			tracks.append(value)
	return tracks

func _copy_tracks(source: Array[OnlineTrack]) -> Array[OnlineTrack]:
	var copied: Array[OnlineTrack] = []
	for track: OnlineTrack in source:
		copied.append(OnlineTrack.from_dictionary(track.to_dictionary()))
	return copied

func _debug_ranking(query: String, tracks: Array[OnlineTrack]) -> void:
	if not OS.is_debug_build():
		return
	print("[SmartSearch v4] query=", query)
	for index: int in range(mini(tracks.size(), 10)):
		var track := tracks[index]
		print("%d. %s - %s | video=%s | channel=%s | views=%d | position=%d | score=%.1f | sources=%s" % [
			index + 1, track.title, track.get_display_artist(), str(track.source_ids.get("youtube", "")),
			track.channel, track.view_count, track.search_position, track.local_relevance_score,
			",".join(track.source_ids.keys())
		])
