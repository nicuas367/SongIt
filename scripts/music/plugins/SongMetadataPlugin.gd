class_name SongMetadataPlugin
extends SongPlugin

signal search_completed(request_token: int, results: Array[OnlineTrack], error_code: String)

func _init() -> void:
	abilities = [SongPluginManager.PluginAbility.METADATA]

func get_provider_id() -> String:
	return id

func search_tracks(query: String, limit: int = 20, request_token: int = 0) -> int:
	return request_search(query, limit, request_token)

func request_search(_query: String, _limit: int = 20, request_token: int = 0) -> int:
	var empty: Array[OnlineTrack] = []
	search_completed.emit(request_token, empty, "unavailable")
	return -1

func get_track(_track_id: String) -> OnlineTrack:
	return null

func get_artist(_artist_id: String) -> Dictionary:
	return {}

func get_album(_album_id: String) -> Dictionary:
	return {}

func get_recommendations() -> Array[OnlineTrack]:
	return []

func get_recent_tracks() -> Array[OnlineTrack]:
	return []

func get_top_tracks() -> Array[OnlineTrack]:
	return []

func get_liked_tracks() -> Array[OnlineTrack]:
	return []

func cancel_requests_before(_request_token: int) -> void:
	pass
