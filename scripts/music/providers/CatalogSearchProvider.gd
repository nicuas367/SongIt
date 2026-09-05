class_name CatalogSearchProvider
extends RefCounted

signal search_completed(request_token: int, results: Array[OnlineTrack], error_code: String)

func get_provider_id() -> String:
	return "base"

func request_search(_query: String, _limit: int = 20, request_token: int = 0) -> int:
	var empty: Array[OnlineTrack] = []
	search_completed.emit(request_token, empty, "unavailable")
	return -1

func is_available() -> bool:
	return false

func cancel_requests_before(_request_token: int) -> void:
	pass
