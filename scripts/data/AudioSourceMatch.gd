class_name AudioSourceMatch
extends RefCounted

var provider_id: String = "youtube_audio"
var track_identity: String = ""
var candidate_id: String = ""
var candidate_title: String = ""
var candidate_artist: String = ""
var candidate_duration: float = 0.0
var thumbnail_url: String = ""
var source_page_url: String = ""
var match_score: float = 0.0
var is_official: bool = false
var is_topic: bool = false
var created_at: int = 0
var last_verified_at: int = 0

func to_dictionary() -> Dictionary:
	return {"provider_id": provider_id, "track_identity": track_identity, "source_id": candidate_id,
		"title": candidate_title, "artist": candidate_artist, "duration_seconds": candidate_duration,
		"thumbnail_url": thumbnail_url, "source_page_url": source_page_url, "match_score": match_score,
		"official": is_official, "topic": is_topic, "created_at": created_at, "last_verified_at": last_verified_at}

static func from_dictionary(data: Dictionary) -> AudioSourceMatch:
	var result := AudioSourceMatch.new()
	result.provider_id = str(data.get("provider_id", "youtube_audio"))
	result.track_identity = str(data.get("track_identity", ""))
	result.candidate_id = str(data.get("source_id", ""))
	result.candidate_title = str(data.get("title", ""))
	result.candidate_artist = str(data.get("artist", ""))
	result.candidate_duration = float(data.get("duration_seconds", 0.0))
	result.thumbnail_url = str(data.get("thumbnail_url", ""))
	result.source_page_url = str(data.get("source_page_url", ""))
	result.match_score = float(data.get("match_score", 0.0))
	result.is_official = bool(data.get("official", false))
	result.is_topic = bool(data.get("topic", false))
	result.created_at = int(data.get("created_at", Time.get_unix_time_from_system()))
	result.last_verified_at = int(data.get("last_verified_at", 0))
	return result
