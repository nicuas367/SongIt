class_name SpotifyMetadataPlugin
extends SongMetadataPlugin

func _init() -> void:
	super()
	id = "spotify_metadata"
	name = "Spotify Metadata"
	version = "0.1.0"
	enabled = false

func is_available() -> bool:
	return false
