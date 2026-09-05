class_name AudioResolutionService
extends RefCounted

signal progress(stage: String)
var manager: SongPluginManager
var last_error: String = ""
var busy: bool = false

func resolve_audio(track: OnlineTrack) -> ResolvedAudio:
	if busy:
		last_error = "unavailable"
		return null
	busy = true
	last_error = "provider_down"
	for plugin: SongPlugin in manager.get_plugins_with_ability(SongPluginManager.PluginAbility.AUDIO_SOURCE):
		if not plugin.is_available(): continue
		if plugin.has_signal("progress"): plugin.connect("progress", _on_progress)
		var audio: ResolvedAudio = await (plugin as SongAudioSourcePlugin).resolve_audio(track)
		if plugin.has_signal("progress"): plugin.disconnect("progress", _on_progress)
		if audio != null and not audio.stream_url.is_empty() and not audio.is_expired():
			manager.report_success(plugin.id)
			last_error = ""
			busy = false
			return audio
		last_error = str(plugin.get("last_error"))
		manager.report_failure(plugin.id, last_error)
	busy = false
	return null

func _on_progress(stage: String) -> void:
	progress.emit(stage)
