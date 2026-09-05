class_name JioSaavnAudioSourcePlugin
extends SongAudioSourcePlugin

func _init() -> void:
	super()
	id = "jiosaavn_audio"
	name = "JioSaavn Audio"
	version = "0.1.0"
	enabled = false

func is_available() -> bool:
	return false
