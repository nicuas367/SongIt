class_name YouTubeMusicMetadataPlugin
extends SongMetadataPlugin

const YOUTUBE_MUSIC_SEARCH_URL := "https://music.youtube.com/youtubei/v1/search?prettyPrint=false"
const YOUTUBE_SEARCH_URL := "https://www.youtube.com/youtubei/v1/search?prettyPrint=false"
const MUSIC_SONG_FILTER := "EgWKAQIIAWoMEAMQBBAJEA4QChAF"
const MUSIC_CLIENT_VERSION := "1.20250910.03.00"
const WEB_CLIENT_VERSION := "2.20250909.00.00"

var _http: HttpService
var _pending: Dictionary = {}
var _searches: Dictionary = {}

func _init() -> void:
	super()
	id = "youtube"
	name = "YouTube / YouTube Music Discovery"
	version = "1.0.0"

func initialize(context: Variant = null) -> bool:
	_http = context as HttpService
	if _http != null and not _http.request_completed.is_connected(_on_http_completed):
		_http.request_completed.connect(_on_http_completed)
	initialized = _http != null
	return initialized

func get_provider_id() -> String:
	return id

func is_available() -> bool:
	return enabled and initialized and _http != null and _http.network_enabled

func request_search(query: String, limit: int = 20, request_token: int = 0) -> int:
	if not is_available():
		var empty: Array[OnlineTrack] = []
		search_completed.emit.call_deferred(request_token, empty, "offline")
		return -1
	var safe_limit := clampi(limit, 1, 30)
	_searches[request_token] = {
		"query": query, "limit": safe_limit, "pending": 2, "successes": 0,
		"tracks": [], "errors": []
	}
	var headers := PackedStringArray([
		"Accept: application/json", "Content-Type: application/json",
		"User-Agent: Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36",
		"Origin: https://music.youtube.com", "Referer: https://music.youtube.com/"
	])
	var music_body := JSON.stringify({
		"context": {"client": {"clientName": "WEB_REMIX", "clientVersion": MUSIC_CLIENT_VERSION, "hl": "en", "gl": "ES"}},
		"query": query, "params": MUSIC_SONG_FILTER
	})
	var music_id := _http.post_json(YOUTUBE_MUSIC_SEARCH_URL, music_body, headers, 8.0, 0)
	_pending[music_id] = {"token": request_token, "kind": "music"}
	var web_headers := PackedStringArray([
		"Accept: application/json", "Content-Type: application/json",
		"User-Agent: Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36",
		"Origin: https://www.youtube.com", "Referer: https://www.youtube.com/"
	])
	var web_body := JSON.stringify({
		"context": {"client": {"clientName": "WEB", "clientVersion": WEB_CLIENT_VERSION, "hl": "es", "gl": "ES"}},
		"query": query
	})
	var web_id := _http.post_json(YOUTUBE_SEARCH_URL, web_body, web_headers, 8.0, 0)
	_pending[web_id] = {"token": request_token, "kind": "video"}
	return request_token

func cancel_requests_before(request_token: int) -> void:
	var request_ids: Array[int] = []
	for request_id: Variant in _pending:
		if int(_pending[request_id].token) < request_token:
			request_ids.append(int(request_id))
	for request_id: int in request_ids:
		_http.cancel(request_id)
	var tokens: Array[int] = []
	for token: Variant in _searches:
		if int(token) < request_token:
			tokens.append(int(token))
	for token: int in tokens:
		_searches.erase(token)

func _on_http_completed(request_id: int, ok: bool, data: Variant, error_code: String, _status: int) -> void:
	if not _pending.has(request_id):
		return
	var request: Dictionary = _pending[request_id]
	_pending.erase(request_id)
	var token := int(request.token)
	if not _searches.has(token):
		return
	var search: Dictionary = _searches[token]
	search.pending = int(search.pending) - 1
	if ok and data is Dictionary:
		search.successes = int(search.successes) + 1
		var mapped := map_music_response(data, str(search.query)) if str(request.kind) == "music" else map_video_response(data, str(search.query))
		for track: OnlineTrack in mapped:
			(search.tracks as Array).append(track)
	else:
		(search.errors as Array).append(error_code if not error_code.is_empty() else "invalid_json")
	if int(search.pending) <= 0:
		_searches.erase(token)
		var tracks := _dedupe_by_video_id(_as_tracks(search.tracks))
		if tracks.size() > int(search.limit) * 2:
			tracks.resize(int(search.limit) * 2)
		var final_error := ""
		if int(search.successes) == 0:
			final_error = _best_error(search.errors)
		search_completed.emit(token, tracks, final_error)

func map_music_response(data: Dictionary, query: String) -> Array[OnlineTrack]:
	var nodes: Array = []
	_collect_nodes(data, "musicResponsiveListItemRenderer", nodes)
	var tracks: Array[OnlineTrack] = []
	var position := 0
	for value: Variant in nodes:
		if not value is Dictionary:
			continue
		var item: Dictionary = value
		var video_id := _music_video_id(item)
		if video_id.is_empty():
			continue
		var columns: Array = item.get("flexColumns", [])
		if columns.is_empty():
			continue
		var title := _column_text(columns[0]).strip_edges()
		if title.is_empty():
			continue
		position += 1
		var artists: Array[String] = []
		var album := ""
		var duration := 0.0
		if columns.size() > 1:
			var runs := _column_runs(columns[1])
			for run_value: Variant in runs:
				if not run_value is Dictionary:
					continue
				var run: Dictionary = run_value
				var text := str(run.get("text", "")).strip_edges()
				var page_type := _run_page_type(run)
				if page_type.contains("ARTIST") and not text.is_empty() and not artists.has(text):
					artists.append(text)
				elif page_type.contains("ALBUM") and album.is_empty():
					album = text
				elif _looks_like_duration(text):
					duration = _parse_duration(text)
		var artist := ", ".join(artists)
		if artist.is_empty() and columns.size() > 1:
			artist = _first_metadata_value(_column_runs(columns[1]))
		if artist.is_empty():
			continue
		var view_text := _column_text(columns[2]) if columns.size() > 2 else ""
		var view_count := _parse_view_count(view_text)
		var track := _new_youtube_track(video_id, title, artist, duration, _best_thumbnail(item), position, view_count)
		track.album = album
		track.channel = artist
		# The Songs filter returns YouTube Music catalog recordings, not generic videos.
		track.official = true
		track.topic = artist.to_lower().ends_with(" - topic")
		track.raw_metadata = {"kind": "youtube_music", "view_text": view_text, "query": query}
		tracks.append(track)
	return tracks

func map_video_response(data: Dictionary, query: String) -> Array[OnlineTrack]:
	var nodes: Array = []
	_collect_nodes(data, "videoRenderer", nodes)
	var tracks: Array[OnlineTrack] = []
	var position := 0
	for value: Variant in nodes:
		if not value is Dictionary:
			continue
		var item: Dictionary = value
		var video_id := str(item.get("videoId", ""))
		var raw_title := _text(item.get("title", {})).strip_edges()
		var channel := _text(item.get("ownerText", item.get("longBylineText", {}))).strip_edges()
		if video_id.is_empty() or raw_title.is_empty() or channel.is_empty():
			continue
		position += 1
		var identity := _video_identity(raw_title, channel, query)
		var duration := _parse_duration(_text(item.get("lengthText", {})))
		var view_text := _text(item.get("viewCountText", {}))
		var view_count := _parse_view_count(view_text)
		var track := _new_youtube_track(video_id, str(identity.title), str(identity.artist), duration, _best_thumbnail(item), position, view_count)
		track.channel = channel
		track.official = _is_official(raw_title, channel, item)
		track.topic = channel.to_lower().ends_with(" - topic")
		track.raw_metadata = {"kind": "youtube_video", "raw_title": raw_title, "view_text": view_text, "query": query}
		tracks.append(track)
	return tracks

func _new_youtube_track(video_id: String, title: String, artist: String, duration: float, thumbnail: String, position: int, views: int) -> OnlineTrack:
	var track := OnlineTrack.new()
	track.id = video_id
	track.source_id = video_id
	track.source = id
	track.source_ids[id] = video_id
	track.title = title.strip_edges()
	track.artist = _clean_channel(artist)
	track.artists = [track.artist]
	track.duration_seconds = duration
	track.cover_url = thumbnail
	track.external_url = "https://www.youtube.com/watch?v=" + video_id
	track.search_position = position
	track.view_count = views
	track.provider_score = maxf(2.0, 20.0 - float(position - 1) * 0.8)
	track.popularity_hint = _view_popularity(views)
	track.metadata_score = (4.0 if duration > 0.0 else 0.0) + (3.0 if not thumbnail.is_empty() else 0.0)
	return track

func _video_identity(raw_title: String, channel: String, query: String) -> Dictionary:
	var cleaned := _strip_official_suffix(raw_title)
	var parts := cleaned.split(" - ", false, 1)
	if parts.size() != 2:
		return {"title": cleaned, "artist": _clean_channel(channel)}
	var first := str(parts[0]).strip_edges()
	var second := _strip_official_suffix(str(parts[1]).strip_edges())
	var normalized_channel := TrackMatcher.normalize_text(_clean_channel(channel))
	var first_channel := TrackMatcher.token_similarity(first, normalized_channel)
	var second_channel := TrackMatcher.token_similarity(second, normalized_channel)
	if first_channel >= second_channel + 0.15:
		return {"title": second, "artist": first}
	if second_channel >= first_channel + 0.15:
		return {"title": first, "artist": second}
	var first_query := _query_coverage(query, first)
	var second_query := _query_coverage(query, second)
	if first_query > second_query:
		return {"title": first, "artist": _clean_channel(channel)}
	return {"title": second, "artist": first}

func _strip_official_suffix(value: String) -> String:
	var regex := RegEx.new()
	regex.compile("(?i)\\s*[\\(\\[]\\s*((official\\s+)?(music\\s+)?(video|audio|visualizer|lyrics?(\\s+video)?)|(video|audio)\\s+oficial)\\s*[\\)\\]]\\s*$")
	return regex.sub(value.strip_edges(), "", true).strip_edges()

func _clean_channel(value: String) -> String:
	var result := _strip_official_suffix(value.strip_edges())
	if result.to_lower().ends_with(" - topic"):
		result = result.left(result.length() - 8).strip_edges()
	return result.replace(" & ", ", ").replace(" y ", ", ")

func _music_video_id(item: Dictionary) -> String:
	var playlist_data: Dictionary = item.get("playlistItemData", {})
	var video_id := str(playlist_data.get("videoId", ""))
	if not video_id.is_empty():
		return video_id
	var endpoints: Array = []
	_collect_nodes(item, "watchEndpoint", endpoints)
	for value: Variant in endpoints:
		if value is Dictionary and not str(value.get("videoId", "")).is_empty():
			return str(value.videoId)
	return ""

func _column_runs(column: Variant) -> Array:
	if not column is Dictionary:
		return []
	var renderer: Dictionary = column.get("musicResponsiveListItemFlexColumnRenderer", {})
	var text_data: Dictionary = renderer.get("text", {})
	return text_data.get("runs", [])

func _column_text(column: Variant) -> String:
	return _text((column as Dictionary).get("musicResponsiveListItemFlexColumnRenderer", {}).get("text", {})) if column is Dictionary else ""

func _run_page_type(run: Dictionary) -> String:
	var navigation: Dictionary = run.get("navigationEndpoint", {})
	var browse: Dictionary = navigation.get("browseEndpoint", {})
	var supported: Dictionary = browse.get("browseEndpointContextSupportedConfigs", {})
	var music: Dictionary = supported.get("browseEndpointContextMusicConfig", {})
	return str(music.get("pageType", ""))

func _first_metadata_value(runs: Array) -> String:
	for value: Variant in runs:
		if value is Dictionary:
			var text := str(value.get("text", "")).strip_edges()
			if not text.is_empty() and text != "•" and not _looks_like_duration(text):
				return text
	return ""

func _text(value: Variant) -> String:
	if not value is Dictionary:
		return ""
	var data: Dictionary = value
	if data.has("simpleText"):
		return str(data.simpleText)
	var result := ""
	for run: Variant in data.get("runs", []):
		if run is Dictionary:
			result += str(run.get("text", ""))
	return result

func _best_thumbnail(value: Dictionary) -> String:
	var thumbnail_nodes: Array = []
	_collect_nodes(value, "thumbnails", thumbnail_nodes)
	var best := ""
	var best_area := -1
	for list_value: Variant in thumbnail_nodes:
		if not list_value is Array:
			continue
		for thumb_value: Variant in list_value:
			if not thumb_value is Dictionary:
				continue
			var thumb: Dictionary = thumb_value
			var url := str(thumb.get("url", ""))
			var area := int(thumb.get("width", 0)) * int(thumb.get("height", 0))
			if url.begins_with("https://") and area >= best_area:
				best = url
				best_area = area
	return best

func _is_official(title: String, channel: String, item: Dictionary) -> bool:
	var haystack := (title + " " + channel).to_lower()
	if haystack.contains("official audio") or haystack.contains("official video") or haystack.contains("video oficial") or haystack.contains(" - topic"):
		return true
	var badges: Array = []
	_collect_nodes(item, "metadataBadgeRenderer", badges)
	for value: Variant in badges:
		if value is Dictionary and str(value.get("style", "")).contains("VERIFIED"):
			return true
	return false

func _parse_duration(value: String) -> float:
	var parts := value.strip_edges().split(":", false)
	if parts.size() < 2 or parts.size() > 3:
		return 0.0
	var total := 0.0
	for part: String in parts:
		if not part.is_valid_int():
			return 0.0
		total = total * 60.0 + float(part.to_int())
	return total

func _looks_like_duration(value: String) -> bool:
	return _parse_duration(value) > 0.0

func _parse_view_count(value: String) -> int:
	var lower := value.to_lower()
	var multiplier := 1.0
	if lower.contains("billion") or lower.contains("mil millones"):
		multiplier = 1000000000.0
	elif lower.contains("million") or lower.contains("millones") or lower.contains("m plays") or lower.contains("m views"):
		multiplier = 1000000.0
	elif lower.contains("thousand") or lower.contains(" k ") or lower.contains("k plays") or lower.contains("k views") or lower.contains(" mil "):
		multiplier = 1000.0
	if multiplier > 1.0:
		var number_regex := RegEx.new()
		number_regex.compile("[0-9]+([.,][0-9]+)?")
		var match := number_regex.search(lower)
		if match != null:
			return int(float(match.get_string().replace(",", ".")) * multiplier)
	var digits := ""
	for character: String in lower:
		if character >= "0" and character <= "9":
			digits += character
	return digits.to_int() if not digits.is_empty() else 0

func _view_popularity(views: int) -> float:
	if views <= 0:
		return 0.0
	return clampf(log(float(views) + 1.0) / log(1000000001.0) * 18.0, 0.0, 18.0)

func _query_coverage(query: String, candidate: String) -> float:
	var query_tokens := TrackMatcher.tokenize_query(query)
	var candidate_tokens := TrackMatcher.tokenize_query(candidate)
	if query_tokens.is_empty():
		return 0.0
	var matches := 0
	for token: String in query_tokens:
		if candidate_tokens.has(token):
			matches += 1
	return float(matches) / float(query_tokens.size())

func _collect_nodes(value: Variant, key: String, output: Array) -> void:
	if value is Dictionary:
		var dictionary: Dictionary = value
		for child_key: Variant in dictionary:
			if str(child_key) == key:
				output.append(dictionary[child_key])
			_collect_nodes(dictionary[child_key], key, output)
	elif value is Array:
		for child: Variant in value:
			_collect_nodes(child, key, output)

func _dedupe_by_video_id(tracks: Array[OnlineTrack]) -> Array[OnlineTrack]:
	var result: Array[OnlineTrack] = []
	var indexes: Dictionary = {}
	for track: OnlineTrack in tracks:
		if indexes.has(track.source_id):
			var index := int(indexes[track.source_id])
			if track.metadata_score > result[index].metadata_score:
				result[index] = track
		else:
			indexes[track.source_id] = result.size()
			result.append(track)
	return result

func _as_tracks(values: Array) -> Array[OnlineTrack]:
	var result: Array[OnlineTrack] = []
	for value: Variant in values:
		if value is OnlineTrack:
			result.append(value)
	return result

func _best_error(errors: Array) -> String:
	for code: Variant in errors:
		if str(code) == "rate_limited":
			return "rate_limited"
	for code: Variant in errors:
		if str(code) == "offline":
			return "offline"
	return str(errors[0]) if not errors.is_empty() else "unavailable"
