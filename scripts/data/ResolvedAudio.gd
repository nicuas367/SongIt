class_name ResolvedAudio
extends RefCounted

var provider: String = ""
var source_id: String = ""
var stream_url: String = ""
var container: String = ""
var codec: String = ""
var bitrate: int = 0
var duration_seconds: float = 0.0
var confidence: float = 0.0
var expires_at: int = 0
var headers: Dictionary = {}
var sample_rate: int = 0
var candidate_title: String = ""
var candidate_artist: String = ""
var source_page_url: String = ""
var quality_preset: String = "MEDIUM"

func is_expired(now_unix: int = 0) -> bool:
	var now := int(Time.get_unix_time_from_system()) if now_unix <= 0 else now_unix
	return expires_at > 0 and now >= expires_at

func to_dictionary() -> Dictionary:
	return {
		"provider": provider, "source_id": source_id, "stream_url": stream_url,
		"container": container, "codec": codec, "bitrate": bitrate,
		"duration_seconds": duration_seconds, "confidence": confidence,
		"expires_at": expires_at, "headers": headers.duplicate(true),
		"sample_rate": sample_rate, "candidate_title": candidate_title, "candidate_artist": candidate_artist,
		"source_page_url": source_page_url, "quality_preset": quality_preset
	}

static func from_dictionary(data: Dictionary) -> ResolvedAudio:
	var audio := ResolvedAudio.new()
	audio.provider = str(data.get("provider", ""))
	audio.source_id = str(data.get("source_id", ""))
	audio.stream_url = str(data.get("stream_url", ""))
	audio.container = str(data.get("container", ""))
	audio.codec = str(data.get("codec", ""))
	audio.bitrate = int(data.get("bitrate", 0))
	audio.duration_seconds = float(data.get("duration_seconds", 0.0))
	audio.confidence = float(data.get("confidence", 0.0))
	audio.expires_at = int(data.get("expires_at", 0))
	audio.headers = (data.get("headers", {}) as Dictionary).duplicate(true)
	audio.sample_rate = int(data.get("sample_rate", 0))
	audio.candidate_title = str(data.get("candidate_title", ""))
	audio.candidate_artist = str(data.get("candidate_artist", ""))
	audio.source_page_url = str(data.get("source_page_url", ""))
	audio.quality_preset = str(data.get("quality_preset", "MEDIUM"))
	return audio
