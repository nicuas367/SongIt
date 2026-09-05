class_name YouTubeAudioSourcePlugin
extends SongAudioSourcePlugin

var resolver: YouTubeResolver
var match_cache := AudioMatchCache.new()
var last_error: String = "not_configured"

func _init() -> void:
	super()
	id = "youtube_audio"
	name = "YouTube Audio"
	version = "0.1.0"

func initialize(_context: Variant = null) -> bool:
	resolver = AndroidYouTubeResolver.new() if OS.has_feature("android") else DesktopYouTubeResolver.new()
	initialized = true
	last_error = "" if resolver.is_available() else "resolver_not_installed"
	return true

func is_available() -> bool:
	return enabled and initialized and resolver != null and resolver.is_available()

func search_matches(track: OnlineTrack) -> Array[Dictionary]:
	var matches: Array[Dictionary] = []
	if track != null and track.source_ids.has("youtube"):
		matches.append({
			"provider": id, "source_id": str(track.source_ids.youtube),
			"title": track.title, "artist": track.get_display_artist(),
			"duration_seconds": track.duration_seconds, "confidence": 1.0
		})
	if is_available():
		for candidate: Dictionary in resolver.search(_match_query(track)):
			if matches.all(func(existing: Dictionary): return str(existing.get("source_id", "")) != str(candidate.get("source_id", ""))):
				matches.append(candidate)
	return matches

func resolve_audio(track: OnlineTrack) -> ResolvedAudio:
	var cached := match_cache.get_match(track, id)
	if not cached.is_empty():
		var cached_audio := resolve_candidate(cached.get("candidate", {}))
		if cached_audio != null:
			return cached_audio
		match_cache.invalidate(track)
	for candidate: Dictionary in search_matches(track):
		var audio := resolve_candidate(candidate)
		if audio != null:
			match_cache.put(track, id, candidate, float(candidate.get("confidence", 0.0)))
			return audio
	return null

func resolve_candidate(candidate: Dictionary) -> ResolvedAudio:
	if not is_available():
		last_error = "provider_down"
		return null
	var audio := resolver.resolve(candidate)
	last_error = resolver.last_error
	return audio

func get_quality_presets() -> Array[Dictionary]:
	return [
		{"container": "mp4", "bitrates": [256000, 128000, 96000]},
		{"container": "webm", "bitrates": [256000, 128000, 96000]}
	]

func get_alternative_sources(track: OnlineTrack) -> Array[Dictionary]:
	return search_matches(track)

func _match_query(track: OnlineTrack) -> String:
	if track == null:
		return ""
	if not track.isrc.is_empty():
		return track.isrc
	return "%s %s" % [track.title, track.get_display_artist()]
