class_name AudioSourceProvider
extends RefCounted

func get_provider_id() -> String:
	return "base"

func resolve_audio(_track: OnlineTrack) -> ResolvedAudio:
	return null

func is_available() -> bool:
	return false
