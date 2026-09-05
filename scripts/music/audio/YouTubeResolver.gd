class_name YouTubeResolver
extends RefCounted

var last_error: String = "not_configured"

func is_available() -> bool:
	return false

func search(_query: String) -> Array[Dictionary]:
	last_error = "unavailable"
	return []

func resolve(_candidate: Dictionary) -> ResolvedAudio:
	last_error = "no_audio_stream"
	return null
