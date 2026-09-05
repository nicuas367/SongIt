class_name SpotifyAuthenticationPlugin
extends SongAuthenticationPlugin

func _init() -> void:
	super()
	id = "spotify_auth"
	name = "Spotify Authentication"
	version = "0.1.0"
	enabled = false

func is_available() -> bool:
	return false
