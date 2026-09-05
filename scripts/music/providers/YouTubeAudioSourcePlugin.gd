class_name YouTubeAudioSourcePlugin
extends SongAudioSourcePlugin

var resolver: YouTubeResolver
var match_cache := AudioMatchCache.new()
var last_error: String = "not_configured"
signal progress(stage: String)
var attempted_ids: Array[String] = []
var busy: bool = false

func _init() -> void:
	super()
	id = "youtube_audio"
	name = "YouTube Audio"
	version = "1.0.0"

func initialize(context: Variant = null) -> bool:
	resolver = AndroidYouTubeResolver.new() if OS.has_feature("android") else DesktopYouTubeResolver.new()
	resolver.initialize(context as HttpService)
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
	return matches

func resolve_audio(track: OnlineTrack) -> ResolvedAudio:
	if busy or track == null:
		last_error = "unavailable" if busy else "no_match"
		return null
	busy = true
	attempted_ids.clear()
	track.alternative_matches.clear()
	var audio := await _resolve_track(track)
	busy = false
	return audio

func _resolve_track(track: OnlineTrack) -> ResolvedAudio:
	progress.emit("searching")
	# The discovery ID is always first. A cached ID is only a fallback to it.
	for known: Dictionary in search_matches(track):
		var known_audio := await _try_match(track, known)
		if known_audio != null: return known_audio
	var cached := match_cache.get_match(track, id)
	if not cached.is_empty():
		var cached_audio := await _try_match(track, cached.get("candidate", {}))
		if cached_audio != null:
			return cached_audio
		match_cache.invalidate(track)
	var query := "%s %s" % [track.title, track.get_display_artist()]
	var queries: Array[String] = []
	if not track.isrc.is_empty(): queries.append(track.isrc)
	queries.append_array([query, query + " official audio", query + " topic"])
	var errors: Array[String] = [last_error]
	for search_query: String in queries:
		if attempted_ids.size() >= 5: break
		progress.emit("searching")
		var candidates := await resolver.search(search_query, 15)
		progress.emit("matching")
		for candidate: Dictionary in candidates:
			candidate.match_score = TrackMatcher.score_audio_match(track, candidate)
		candidates.sort_custom(func(a: Dictionary, b: Dictionary): return float(a.match_score) > float(b.match_score))
		for candidate: Dictionary in candidates:
			if float(candidate.match_score) >= 100.0 and track.alternative_matches.size() < 15:
				if track.alternative_matches.all(func(existing: Dictionary): return str(existing.source_id) != str(candidate.source_id)):
					track.alternative_matches.append(AudioSourceMatch.from_dictionary(candidate).to_dictionary())
		for candidate: Dictionary in candidates:
			if attempted_ids.size() >= 5: break
			if float(candidate.match_score) < 100.0: continue
			var audio := await _try_match(track, candidate)
			if audio != null: return audio
			errors.append(last_error)
	for code: String in ["login_required", "bot_check", "rate_limited", "network", "timeout", "geo_blocked"]:
		if errors.has(code):
			last_error = code
			return null
	if last_error.is_empty(): last_error = "no_match"
	return null

func _try_match(track: OnlineTrack, candidate: Dictionary) -> ResolvedAudio:
	var candidate_id := str(candidate.get("source_id", ""))
	if candidate_id.is_empty() or attempted_ids.has(candidate_id) or attempted_ids.size() >= 5: return null
	attempted_ids.append(candidate_id)
	candidate.match_score = TrackMatcher.score_audio_match(track, candidate)
	if track.alternative_matches.all(func(existing: Dictionary): return str(existing.source_id) != candidate_id):
		track.alternative_matches.append(AudioSourceMatch.from_dictionary(candidate).to_dictionary())
	progress.emit("resolving")
	var audio := await resolve_candidate(candidate)
	if audio != null:
		progress.emit("matching")
		var parser := YouTubeMusicMetadataPlugin.new()
		var identity := parser._video_identity(audio.candidate_title, audio.candidate_artist, track.title)
		var verified := candidate.duplicate(true)
		verified.title = identity.title
		verified.artist = identity.artist
		verified.raw_title = audio.candidate_title
		verified.duration_seconds = audio.duration_seconds
		verified.match_score = TrackMatcher.score_audio_match(track, verified)
		if float(verified.match_score) < 100.0:
			last_error = "no_match"
			return null
		candidate = verified
		audio.confidence = clampf(float(candidate.match_score) / 260.0, 0.0, 1.0)
		match_cache.put(track, id, candidate, float(candidate.match_score))
	return audio

func resolve_candidate(candidate: Dictionary) -> ResolvedAudio:
	if not is_available():
		last_error = "provider_down"
		return null
	var audio := await resolver.resolve(candidate)
	last_error = resolver.last_error
	return audio

func get_quality_presets() -> Array[Dictionary]:
	return [
		{"id": "LOW", "target_bitrate": 80000},
		{"id": "MEDIUM", "target_bitrate": 128000},
		{"id": "HIGH", "target_bitrate": 192000}
	]

func get_alternative_sources(track: OnlineTrack) -> Array[Dictionary]:
	return track.alternative_matches.duplicate(true)

func get_alternatives(track: OnlineTrack) -> Array[Dictionary]:
	return get_alternative_sources(track)

func _match_query(track: OnlineTrack) -> String:
	if track == null:
		return ""
	if not track.isrc.is_empty():
		return track.isrc
	return "%s %s" % [track.title, track.get_display_artist()]
