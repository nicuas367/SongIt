class_name MusicBrainzMetadataProvider
extends MetadataProvider

const SEARCH_URL := "https://musicbrainz.org/ws/2/recording"
const USER_AGENT := "SongIt/0.18.0 (https://github.com/nicuas367/SongIt)"
const MIN_REQUEST_INTERVAL_SECONDS := 1.1
var _http: HttpService
var _last_request_msec: int = -2000
var _pending: Dictionary = {}
var _request_queue: Array[Dictionary] = []
var _processing_queue: bool = false

func _init() -> void:
	super()
	id = "musicbrainz"
	name = "MusicBrainz + ListenBrainz"
	version = "1.0.0"

func initialize(context: Variant = null) -> bool:
	_http = context as HttpService
	if _http != null and not _http.request_completed.is_connected(_on_http_completed):
		_http.request_completed.connect(_on_http_completed)
	initialized = _http != null
	return initialized

func get_provider_id() -> String:
	return "musicbrainz"

func is_available() -> bool:
	return enabled and initialized and _http != null and _http.network_enabled

func request_search(query: String, limit: int = 20, request_token: int = 0) -> int:
	_request_queue.append({"query": query, "limit": clampi(limit, 1, 100), "token": request_token})
	_process_queue()
	return request_token

func cancel_requests_before(request_token: int) -> void:
	for index: int in range(_request_queue.size() - 1, -1, -1):
		if int(_request_queue[index].token) < request_token:
			_request_queue.remove_at(index)
	var request_ids: Array[int] = []
	for request_id: Variant in _pending:
		if int(_pending[request_id].token) < request_token:
			request_ids.append(int(request_id))
	for request_id: int in request_ids:
		_http.cancel(request_id)

func _process_queue() -> void:
	if _processing_queue:
		return
	_processing_queue = true
	while not _request_queue.is_empty():
		var wait_msec := int(MIN_REQUEST_INTERVAL_SECONDS * 1000.0) - (Time.get_ticks_msec() - _last_request_msec)
		if wait_msec > 0:
			await Engine.get_main_loop().create_timer(float(wait_msec) / 1000.0).timeout
		var item: Dictionary = _request_queue.pop_front()
		_last_request_msec = Time.get_ticks_msec()
		var encoded := "query=%s&fmt=json&limit=%d" % [str(item.query).uri_encode(), int(item.limit)]
		var headers := PackedStringArray(["Accept: application/json", "User-Agent: " + USER_AGENT])
		var http_id := _http.get_json(SEARCH_URL + "?" + encoded, headers, 12.0, 0)
		_pending[http_id] = {"token": int(item.token), "query": str(item.query)}
	_processing_queue = false

func _on_http_completed(request_id: int, ok: bool, data: Variant, error_code: String, _status: int) -> void:
	if not _pending.has(request_id):
		return
	var context: Dictionary = _pending[request_id]
	_pending.erase(request_id)
	if not ok or not data is Dictionary:
		var empty: Array[OnlineTrack] = []
		search_completed.emit(int(context.token), empty, error_code if not error_code.is_empty() else "invalid_json")
		return
	var results := map_response(data as Dictionary, str(context.query))
	search_completed.emit(int(context.token), results, "")

func map_response(data: Dictionary, query: String) -> Array[OnlineTrack]:
	var tracks: Array[OnlineTrack] = []
	for value: Variant in data.get("recordings", []):
		if not value is Dictionary:
			continue
		var recording: Dictionary = value
		var track := OnlineTrack.new()
		track.id = str(recording.get("id", ""))
		track.source_id = track.id
		track.source = get_provider_id()
		track.source_ids[get_provider_id()] = track.source_id
		track.title = str(recording.get("title", "")).strip_edges()
		for credit_value: Variant in recording.get("artist-credit", []):
			if credit_value is Dictionary:
				var credit: Dictionary = credit_value
				var name := str(credit.get("name", "")).strip_edges()
				if not name.is_empty():
					track.artists.append(name)
		track.artist = ", ".join(track.artists)
		track.duration_seconds = float(recording.get("length", 0.0)) / 1000.0
		var isrcs: Array = recording.get("isrcs", [])
		if not isrcs.is_empty():
			track.isrc = str(isrcs[0])
		var releases: Array = recording.get("releases", [])
		if not releases.is_empty() and releases[0] is Dictionary:
			var release: Dictionary = releases[0]
			track.album = str(release.get("title", ""))
			track.release_date = str(release.get("date", ""))
			var release_id := str(release.get("id", ""))
			if not release_id.is_empty():
				track.cover_url = "https://coverartarchive.org/release/%s/front-250" % release_id
		track.external_url = "https://musicbrainz.org/recording/" + track.id
		track.provider_score = clampf(float(recording.get("score", 0.0)) / 10.0, 0.0, 10.0)
		track.metadata_score = calculate_metadata_match_score(query, track, float(recording.get("score", 0.0)))
		if track.is_valid():
			tracks.append(track)
	return filter_and_sort(tracks)

func calculate_metadata_match_score(query: String, track: OnlineTrack, provider_score: float = 0.0) -> float:
	var _normalized := TrackMatcher.normalize_text(query)
	var score := clampf(provider_score / 20.0, 0.0, 5.0)
	if track.duration_seconds > 0.0:
		score += 5.0
	if not track.isrc.is_empty():
		score += 7.0
	if not track.album.is_empty():
		score += 5.0
	if not track.cover_url.is_empty():
		score += 3.0
	return score

func filter_and_sort(tracks: Array[OnlineTrack]) -> Array[OnlineTrack]:
	var by_key: Dictionary = {}
	var identified: Dictionary = {}
	for track: OnlineTrack in tracks:
		if not track.isrc.strip_edges().is_empty():
			identified[TrackMatcher.approximate_key(track)] = true
	for track: OnlineTrack in tracks:
		var key := TrackMatcher.approximate_key(track)
		# A weaker entry without an ISRC must not collapse distinct recordings.
		var code := track.isrc.strip_edges().to_upper()
		if not code.is_empty():
			key += "|" + code
		elif identified.has(key):
			continue
		if not by_key.has(key) or _quality(track) > _quality(by_key[key]):
			by_key[key] = track
	var result: Array[OnlineTrack] = []
	for track: OnlineTrack in by_key.values():
		result.append(track)
	result.sort_custom(func(a: OnlineTrack, b: OnlineTrack): return a.metadata_score > b.metadata_score)
	return result

func _quality(track: OnlineTrack) -> float:
	return track.metadata_score + (20.0 if not track.isrc.is_empty() else 0.0) + (10.0 if not track.cover_url.is_empty() else 0.0)
