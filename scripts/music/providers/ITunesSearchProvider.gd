class_name ITunesSearchProvider
extends CatalogSearchProvider

const SEARCH_URL := "https://itunes.apple.com/search"
const COUNTRY := "ES"
var _http: HttpService
var _pending: Dictionary = {}

func _init() -> void:
	super()
	id = "itunes"
	name = "iTunes Search"
	version = "1.0.0"

func initialize(context: Variant = null) -> bool:
	_http = context as HttpService
	if _http != null and not _http.request_completed.is_connected(_on_http_completed):
		_http.request_completed.connect(_on_http_completed)
	initialized = _http != null
	return initialized

func get_provider_id() -> String:
	return "itunes"

func is_available() -> bool:
	return enabled and initialized and _http != null and _http.network_enabled

func request_search(query: String, limit: int = 20, request_token: int = 0) -> int:
	var encoded := "term=%s&media=music&entity=song&country=%s&limit=%d" % [
		query.uri_encode(), COUNTRY, clampi(limit, 1, 50)
	]
	var request_id := _http.get_json(SEARCH_URL + "?" + encoded, PackedStringArray(["Accept: application/json"]), 7.0, 1)
	_pending[request_id] = {"token": request_token, "query": query, "limit": limit}
	return request_token

func cancel_requests_before(request_token: int) -> void:
	var request_ids: Array[int] = []
	for request_id: Variant in _pending:
		if int(_pending[request_id].token) < request_token:
			request_ids.append(int(request_id))
	for request_id: int in request_ids:
		_http.cancel(request_id)

func _on_http_completed(request_id: int, ok: bool, data: Variant, error_code: String, _status: int) -> void:
	if not _pending.has(request_id):
		return
	var context: Dictionary = _pending[request_id]
	_pending.erase(request_id)
	if not ok or not data is Dictionary:
		var empty: Array[OnlineTrack] = []
		search_completed.emit(int(context.token), empty, error_code if not error_code.is_empty() else "invalid_json")
		return
	search_completed.emit(int(context.token), map_response(data as Dictionary, str(context.query), int(context.limit)), "")

func map_response(data: Dictionary, _query: String, limit: int = 20) -> Array[OnlineTrack]:
	var tracks: Array[OnlineTrack] = []
	var position := 0
	for value: Variant in data.get("results", []):
		if tracks.size() >= limit or not value is Dictionary:
			break
		var item: Dictionary = value
		if str(item.get("wrapperType", "")) != "track" or str(item.get("kind", "")) != "song":
			continue
		position += 1
		var track := OnlineTrack.new()
		track.source = get_provider_id()
		track.source_id = str(item.get("trackId", ""))
		track.id = track.source_id
		track.source_ids[get_provider_id()] = track.source_id
		track.title = str(item.get("trackName", "")).strip_edges()
		track.artist = str(item.get("artistName", "")).strip_edges()
		if not track.artist.is_empty():
			track.artists = [track.artist]
		track.album = str(item.get("collectionName", "")).strip_edges()
		track.duration_seconds = float(item.get("trackTimeMillis", 0.0)) / 1000.0
		track.cover_url = _https_artwork(str(item.get("artworkUrl100", item.get("artworkUrl60", ""))))
		track.external_url = _https_url(str(item.get("trackViewUrl", "")))
		track.collection_external_url = _https_url(str(item.get("collectionViewUrl", "")))
		track.country = str(item.get("country", ""))
		track.genre = str(item.get("primaryGenreName", ""))
		track.release_date = str(item.get("releaseDate", ""))
		track.explicit = str(item.get("trackExplicitness", "")).to_lower() == "explicit"
		track.provider_score = maxf(1.0, 21.0 - float(position))
		track.metadata_score = _metadata_quality(track)
		if track.is_valid():
			tracks.append(track)
	_apply_catalog_frequency_hint(tracks)
	return tracks

func _apply_catalog_frequency_hint(tracks: Array[OnlineTrack]) -> void:
	var counts: Dictionary = {}
	for track: OnlineTrack in tracks:
		var key := TrackMatcher.normalize_text(track.title) + "|" + TrackMatcher.normalize_text(track.get_display_artist())
		counts[key] = int(counts.get(key, 0)) + 1
	for track: OnlineTrack in tracks:
		var key := TrackMatcher.normalize_text(track.title) + "|" + TrackMatcher.normalize_text(track.get_display_artist())
		track.popularity_hint = minf(10.0, float(maxi(0, int(counts[key]) - 1)) * 5.0)

func _https_artwork(url: String) -> String:
	var result := _https_url(url)
	return result.replace("100x100bb", "600x600bb").replace("60x60bb", "600x600bb")

func _https_url(url: String) -> String:
	if url.begins_with("http://"):
		return "https://" + url.trim_prefix("http://")
	return url if url.begins_with("https://") else ""

func _metadata_quality(track: OnlineTrack) -> float:
	var score := 0.0
	if track.duration_seconds > 0.0: score += 4.0
	if not track.cover_url.is_empty(): score += 3.0
	if not track.album.is_empty(): score += 2.0
	return score
