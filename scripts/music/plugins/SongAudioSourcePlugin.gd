class_name SongAudioSourcePlugin
extends SongPlugin

func _init() -> void:
	abilities = [SongPluginManager.PluginAbility.AUDIO_SOURCE]

func search_matches(_track: OnlineTrack) -> Array[Dictionary]:
	return []

func resolve_audio(_track: OnlineTrack) -> ResolvedAudio:
	return null

func resolve_candidate(_candidate: Dictionary) -> ResolvedAudio:
	return null

func get_quality_presets() -> Array[Dictionary]:
	return []

func get_alternative_sources(_track: OnlineTrack) -> Array[Dictionary]:
	return []
