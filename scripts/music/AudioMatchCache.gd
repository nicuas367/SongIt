class_name AudioMatchCache
extends RefCounted

const CACHE_VERSION := 1
var _entries: Dictionary = {}

func put(track: OnlineTrack, provider_id: String, candidate: Dictionary, score: float) -> void:
	var key := _track_key(track)
	if key.is_empty() or provider_id.is_empty() or candidate.is_empty():
		return
	_entries[key] = {
		"version": CACHE_VERSION, "provider": provider_id,
		"candidate": candidate.duplicate(true), "score": score,
		"updated_at": int(Time.get_unix_time_from_system())
	}

func get_match(track: OnlineTrack, provider_id: String = "") -> Dictionary:
	var entry: Dictionary = _entries.get(_track_key(track), {})
	if entry.is_empty() or int(entry.get("version", 0)) != CACHE_VERSION:
		return {}
	if not provider_id.is_empty() and str(entry.get("provider", "")) != provider_id:
		return {}
	return entry.duplicate(true)

func invalidate(track: OnlineTrack) -> void:
	_entries.erase(_track_key(track))

func clear() -> void:
	_entries.clear()

func _track_key(track: OnlineTrack) -> String:
	if track == null:
		return ""
	if not track.isrc.is_empty():
		return "isrc:" + track.isrc.to_upper()
	return "track:" + TrackMatcher.normalize_text(track.title) + "|" + TrackMatcher.normalize_text(track.get_display_artist())
