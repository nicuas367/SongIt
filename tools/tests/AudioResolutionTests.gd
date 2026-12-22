extends SceneTree

var failures := 0

class FakeResolver extends YouTubeResolver:
	var calls: Array[String] = []
	var search_count := 0
	var fail_all := false
	func is_available() -> bool: return true
	func search(_query: String, _limit: int = 5) -> Array[Dictionary]:
		search_count += 1
		return [{"source_id": "good", "title": "Song", "artist": "Artist", "duration_seconds": 200.0}]
	func resolve(candidate: Dictionary) -> ResolvedAudio:
		calls.append(str(candidate.source_id))
		if fail_all or str(candidate.source_id) != "good":
			last_error = "video_unavailable"
			return null
		var audio := ResolvedAudio.new()
		audio.stream_url = "https://example.invalid/transient?token=secret"
		audio.bitrate = 128000
		audio.codec = "aac"
		audio.candidate_title = "Song"
		audio.candidate_artist = "Artist"
		audio.duration_seconds = 200.0
		last_error = ""
		return audio

func check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error(label)

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	await process_frame
	var track := OnlineTrack.new()
	track.title = "Song"
	track.artist = "Artist"
	track.duration_seconds = 200.0
	var exact := {"title":"Song", "artist":"Artist", "duration_seconds":200}
	check(TrackMatcher.score_audio_match(track, exact) == 235, "Absent IDs never boost confidence")
	var other := exact.duplicate()
	other.isrc = "USUAN1500076"
	track.isrc = "USUAN1200040"
	check(TrackMatcher.ranked_recordings(track, [other, exact]).size() == 1, "Exclude conflicting ISRC")
	track.isrc = ""
	other.duration_seconds = 30
	check(TrackMatcher.ranked_recordings(track, [other]).is_empty(), "Exclude preview")
	track.source_ids.youtube = "dead"
	var plugin := YouTubeAudioSourcePlugin.new()
	plugin.initialize()
	var fake := FakeResolver.new()
	plugin.resolver = fake
	plugin.match_cache.persistent = false
	plugin.match_cache.put(track, plugin.id, {"source_id": "cached_dead", "stream_url": "secret"}, 200)
	var result := await plugin.resolve_audio(track)
	check(result != null and fake.calls == ["dead", "cached_dead", "good"], "known ID, stale cache and candidate fallback")
	check(fake.search_count == 1, "stop searching after successful candidate")
	check(not JSON.stringify(plugin.match_cache.get_match(track, plugin.id)).contains("secret"), "cache excludes stream URLs")
	check(plugin.match_cache.CACHE_VERSION == 2, "cache version")
	plugin.match_cache.put(track, "another", {"source_id": "different"}, 210)
	check(plugin.match_cache.get_match(track, plugin.id).candidate.source_id == "good", "Keep provider matches separate")
	plugin.match_cache.invalidate(track, "another")
	check(not plugin.match_cache.get_match(track, plugin.id).is_empty(), "Invalidation is provider-specific")
	track.duration_seconds = 245
	check(plugin.match_cache.get_match(track, plugin.id).is_empty(), "Avoid reusing another edit")
	track.duration_seconds = 200
	var disk_cache := AudioMatchCache.new()
	disk_cache.cache_path = "user://audio_match_test_" + str(Time.get_ticks_usec()) + "/"
	disk_cache.put(track, plugin.id, {"source_id": "good", "stream_url": "secret", "headers": {"token": "secret"}}, 200.0)
	var reloaded := AudioMatchCache.new()
	reloaded.cache_path = disk_cache.cache_path
	check(str(reloaded.get_match(track, plugin.id).get("candidate", {}).get("source_id", "")) == "good", "disk cache reload")
	check(not FileAccess.get_file_as_string(disk_cache._file_path(disk_cache._track_key(track), plugin.id)).contains("secret"), "disk cache allowlist")
	reloaded.invalidate(track, plugin.id)
	check(not FileAccess.file_exists(disk_cache._file_path(disk_cache._track_key(track), plugin.id)), "disk invalidation")
	DirAccess.remove_absolute(disk_cache.cache_path)
	var base := {"title": "Song", "artist": "Artist", "duration_seconds": 200.0}
	var live := base.duplicate()
	live.raw_title = "Song live"
	var cover := base.duplicate()
	cover.raw_title = "Song cover"
	check(TrackMatcher.score_audio_match(track, base) > TrackMatcher.score_audio_match(track, live), "live penalty")
	check(TrackMatcher.score_audio_match(track, base) > TrackMatcher.score_audio_match(track, cover), "cover penalty")
	var resolver := YouTubeResolver.new()
	check(resolver.parse_streams({"streamingData": {"adaptiveFormats": [{"mimeType": "video/mp4", "url": "https://example.invalid/video"}]}}).is_empty(), "video-only manifest has no audio")
	var streams: Array[Dictionary] = [{"audio_only": false, "bitrate": 128000}, {"audio_only": true, "bitrate": 64000}, {"audio_only": true, "bitrate": 128000}, {"audio_only": true, "bitrate": 192000}]
	for preset: String in ["LOW", "MEDIUM", "HIGH"]:
		resolver.quality_preset = preset
		var ordered := resolver.select_streams(streams)
		check(ordered.size() == 3 and int(ordered[0].bitrate) == {"LOW": 64000, "MEDIUM": 128000, "HIGH": 192000}[preset], "audio-only quality " + preset)
	for item: Array in [[429, "", "rate_limited"], [200, "LOGIN_REQUIRED", "login_required"], [200, "Sign in to confirm you're not a bot", "bot_check"], [200, "not available in your country", "geo_blocked"], [200, "UNPLAYABLE Video unavailable", "video_unavailable"]]:
		check(ResolveError.from_response(item[0], item[1]) == item[2], "error " + str(item[2]))
	var manager := SongPluginManager.new()
	manager.register_plugin(plugin)
	plugin.resolver = fake
	manager.report_failure(plugin.id, "timeout")
	check(manager.get_plugin_health(plugin.id) == SongPluginManager.HealthState.DEGRADED, "first failure degrades")
	manager.report_success(plugin.id)
	check(manager.get_plugin_health(plugin.id) == SongPluginManager.HealthState.HEALTHY, "recovery")
	var service: Node = root.get_node("OnlineMusicService")
	resolver.initialize(service.http_service)
	service.set_network_enabled(false)
	check((await resolver.get_video_info("w9GwwXX5FJs")).is_empty() and resolver.last_error == "network", "offline error")
	service.set_network_enabled(true)
	var fallback_manager := SongPluginManager.new()
	var failed_plugin := YouTubeAudioSourcePlugin.new()
	fallback_manager.register_plugin(failed_plugin)
	var failing_resolver := FakeResolver.new()
	failing_resolver.fail_all = true
	failed_plugin.resolver = failing_resolver
	failed_plugin.match_cache.persistent = false
	# An enabled provider failure must still reach the next provider.
	var working := YouTubeAudioSourcePlugin.new()
	working.id = "second_audio"
	fallback_manager.register_plugin(working)
	working.resolver = FakeResolver.new()
	working.match_cache.persistent = false
	var resolution := AudioResolutionService.new()
	resolution.manager = fallback_manager
	check((await resolution.resolve_audio(track)) != null, "enabled provider fallback")
	check(fallback_manager.get_plugin_health(failed_plugin.id) == SongPluginManager.HealthState.DEGRADED, "failed provider recorded")
	var detail: Control = load("res://scenes/components/OnlineTrackDetail.tscn").instantiate()
	root.add_child(detail)
	detail.show_track(track)
	var requested: Array[String] = []
	detail.recording_requested.connect(func(id: String): requested.append(id))
	check(detail.prepare_button.disabled, "Metadata cannot claim audio availability")
	var prior_path: String = root.get_node("GameState").selected_song_path
	detail._on_prepare_pressed()
	check(requested.is_empty() and root.get_node("GameState").selected_song_path == prior_path, "No fake playback")
	var verified := OnlineTrack.new()
	verified.title = "Pixelland"
	verified.artist = "Kevin MacLeod"
	verified.duration_seconds = 234
	detail.show_track(verified)
	check(not detail.prepare_button.disabled, "Verified source available")
	detail._on_prepare_pressed()
	check(requested == ["USUAN1500076"] and not detail.visible, "Dispatch reviewed recording only")
	detail.queue_free()
	print("AUDIO_RESOLUTION_TESTS: ", "PASS" if failures == 0 else "FAIL", " failures=", failures)
	quit(0 if failures == 0 else 1)
