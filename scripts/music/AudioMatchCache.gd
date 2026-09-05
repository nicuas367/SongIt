class_name AudioMatchCache
extends RefCounted

const AUDIO_SOURCE_CACHE_VERSION := 2
const CACHE_VERSION := AUDIO_SOURCE_CACHE_VERSION
var cache_path: String = "user://audio_source_match_cache/"
var persistent: bool = true
var _entries: Dictionary = {}

func put(track: OnlineTrack, provider_id: String, candidate: Dictionary, score: float) -> void:
	var key := _track_key(track)
	if key.is_empty() or provider_id.is_empty() or candidate.is_empty():
		return
	var safe_candidate := AudioSourceMatch.from_dictionary(candidate).to_dictionary()
	safe_candidate.track_identity = key
	safe_candidate.last_verified_at = int(Time.get_unix_time_from_system())
	_entries[key] = {
		"version": CACHE_VERSION, "provider": provider_id,
		"candidate": safe_candidate, "score": score,
		"updated_at": int(Time.get_unix_time_from_system())
	}
	if persistent:
		DirAccess.make_dir_recursive_absolute(cache_path)
		var file := FileAccess.open(_file_path(key, provider_id), FileAccess.WRITE)
		if file != null: file.store_string(JSON.stringify(_entries[key]))

func get_match(track: OnlineTrack, provider_id: String = "") -> Dictionary:
	var key := _track_key(track)
	if persistent and not _entries.has(key) and FileAccess.file_exists(_file_path(key, provider_id)):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(_file_path(key, provider_id)))
		if parsed is Dictionary: _entries[key] = parsed
	var entry: Dictionary = _entries.get(_track_key(track), {})
	if entry.is_empty() or int(entry.get("version", 0)) != CACHE_VERSION:
		return {}
	if not provider_id.is_empty() and str(entry.get("provider", "")) != provider_id:
		return {}
	return entry.duplicate(true)

func invalidate(track: OnlineTrack, provider_id: String = "youtube_audio") -> void:
	var key := _track_key(track)
	_entries.erase(key)
	if persistent and FileAccess.file_exists(_file_path(key, provider_id)):
		DirAccess.remove_absolute(_file_path(key, provider_id))

func clear() -> void:
	_entries.clear()
	if persistent:
		for file: String in DirAccess.get_files_at(cache_path):
			if file.ends_with(".json"): DirAccess.remove_absolute(cache_path.path_join(file))

func _file_path(key: String, provider_id: String) -> String:
	return cache_path.path_join((provider_id + "|" + key).sha256_text() + ".json")

func _track_key(track: OnlineTrack) -> String:
	if track == null:
		return ""
	if not track.isrc.is_empty():
		return "isrc:" + track.isrc.to_upper()
	return "track:" + TrackMatcher.normalize_text(track.title) + "|" + TrackMatcher.normalize_text(track.get_display_artist())
