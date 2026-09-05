class_name YouTubeResolver
extends RefCounted

const PLAYER_URL := "https://youtubei.googleapis.com/youtubei/v1/player?prettyPrint=false"
const USER_AGENT := "com.google.android.youtube/20.10.38 (Linux; U; Android 11) gzip"
var last_error: String = ""
var quality_preset: String = "MEDIUM"
var _http: HttpService

func initialize(context: HttpService) -> void:
	_http = context

func is_available() -> bool:
	return is_instance_valid(_http)

func _request(url: String, body: String = "", probe: bool = false) -> Dictionary:
	if not is_available():
		last_error = "provider_down"
		return {}
	if not _http.network_enabled:
		last_error = "network"
		return {}
	var request := HTTPRequest.new()
	_http.add_child(request)
	request.timeout = 15.0
	request.body_size_limit = 65536 if probe else 8 * 1024 * 1024
	var headers := PackedStringArray(["User-Agent: " + USER_AGENT, "Accept: application/json"])
	if probe: headers.append("Range: bytes=0-1023")
	if not body.is_empty(): headers.append("Content-Type: application/json")
	var start := request.request(url, headers, HTTPClient.METHOD_GET if body.is_empty() else HTTPClient.METHOD_POST, body)
	if start != OK:
		request.queue_free()
		last_error = "network"
		return {}
	var response: Array = await request.request_completed
	request.queue_free()
	var status := int(response[1])
	if int(response[0]) != HTTPRequest.RESULT_SUCCESS:
		last_error = "timeout" if int(response[0]) == HTTPRequest.RESULT_TIMEOUT else "network"
		return {}
	if status < 200 or status >= 300:
		last_error = ResolveError.from_response(status)
		return {}
	if probe:
		var media_type := ""
		for header: String in response[2]:
			if header.to_lower().begins_with("content-type:"): media_type = header.get_slice(":", 1).strip_edges().to_lower()
		if (response[3] as PackedByteArray).is_empty() or not (media_type.begins_with("audio/") or media_type.begins_with("application/octet-stream")):
			last_error = "no_audio_stream"
			return {}
		return {"ok": true}
	var data: Variant = JSON.parse_string((response[3] as PackedByteArray).get_string_from_utf8())
	if not data is Dictionary:
		last_error = "invalid_response"
		return {}
	last_error = ""
	return data

func search(query: String, limit: int = 5) -> Array[Dictionary]:
	var data := await _request(YouTubeMusicMetadataPlugin.YOUTUBE_SEARCH_URL, JSON.stringify({
		"context": {"client": {"clientName": "WEB", "clientVersion": YouTubeMusicMetadataPlugin.WEB_CLIENT_VERSION, "hl": "en"}}, "query": query}))
	var matches: Array[Dictionary] = []
	var parser := YouTubeMusicMetadataPlugin.new()
	for track: OnlineTrack in parser.map_video_response(data, query):
		matches.append({"source_id": track.source_id, "title": track.title, "artist": track.get_display_artist(),
			"duration_seconds": track.duration_seconds, "thumbnail_url": track.cover_url, "official": track.official,
			"topic": track.topic, "raw_title": track.raw_metadata.get("raw_title", track.title), "source_page_url": track.external_url})
		if matches.size() >= limit: break
	return matches

func get_video_info(video_id: String) -> Dictionary:
	if video_id.length() != 11 or video_id.contains("/"):
		last_error = "video_unavailable"
		return {}
	var data := await _request(PLAYER_URL, JSON.stringify({"context": {"client": {
		"clientName": "ANDROID", "clientVersion": "20.10.38", "androidSdkVersion": 30, "hl": "en", "userAgent": USER_AGENT}}, "videoId": video_id}))
	if data.is_empty(): return {}
	var status: Dictionary = data.get("playabilityStatus", {})
	if str(status.get("status", "")) != "OK":
		last_error = ResolveError.from_response(200, str(status.get("status", "")) + " " + str(status.get("reason", "")))
		return {}
	if str((data.get("videoDetails", {}) as Dictionary).get("videoId", "")) != video_id:
		last_error = "invalid_response"
		return {}
	return data

func get_audio_streams(video_id: String) -> Array[Dictionary]:
	return parse_streams(await get_video_info(video_id))

func parse_streams(data: Dictionary) -> Array[Dictionary]:
	var streams: Array[Dictionary] = []
	var streaming: Dictionary = data.get("streamingData", {})
	for value: Variant in streaming.get("adaptiveFormats", []):
		if not value is Dictionary: continue
		var format: Dictionary = value
		var mime := str(format.get("mimeType", ""))
		var url := str(format.get("url", ""))
		if not mime.begins_with("audio/") or not url.begins_with("https://"): continue
		var codec := ""
		if mime.contains('codecs="'): codec = mime.split('codecs="')[1].split('"')[0]
		var expires := 0
		for parameter: String in url.get_slice("?", 1).split("&"):
			if parameter.begins_with("expire="): expires = parameter.get_slice("=", 1).to_int()
		streams.append({"url": url, "container": "m4a" if mime.begins_with("audio/mp4") else "webm",
			"codec": codec, "bitrate": int(format.get("bitrate", 0)), "sample_rate": int(format.get("audioSampleRate", 0)),
			"content_length": int(format.get("contentLength", 0)), "audio_only": true, "expires_at": expires})
	return streams

func select_streams(streams: Array[Dictionary]) -> Array[Dictionary]:
	var ordered: Array[Dictionary] = []
	for stream: Dictionary in streams:
		if bool(stream.get("audio_only", false)) and int(stream.get("bitrate", 0)) > 0: ordered.append(stream)
	var target := 80000 if quality_preset == "LOW" else (192000 if quality_preset == "HIGH" else 128000)
	ordered.sort_custom(func(a: Dictionary, b: Dictionary):
		return abs(int(a.bitrate) - target) < abs(int(b.bitrate) - target))
	return ordered

func resolve_best_audio(video_id: String) -> ResolvedAudio:
	var data := await get_video_info(video_id)
	if data.is_empty(): return null
	var streams := select_streams(parse_streams(data))
	if streams.is_empty():
		last_error = "no_audio_stream"
		return null
	var details: Dictionary = data.get("videoDetails", {})
	for stream: Dictionary in streams:
		if int(stream.expires_at) > 0 and int(stream.expires_at) <= int(Time.get_unix_time_from_system()): continue
		var probe := await _request(str(stream.url), "", true)
		if probe.is_empty():
			# Stop this candidate on an access restriction; no identity rotation.
			if last_error in ["login_required", "bot_check", "rate_limited"]: return null
			continue
		var audio := ResolvedAudio.from_dictionary(stream)
		audio.provider = "youtube_audio"
		audio.source_id = video_id
		audio.stream_url = str(stream.url)
		audio.duration_seconds = float(details.get("lengthSeconds", 0))
		audio.candidate_title = str(details.get("title", ""))
		audio.candidate_artist = str(details.get("author", ""))
		audio.source_page_url = "https://www.youtube.com/watch?v=" + video_id
		audio.headers = {"User-Agent": USER_AGENT}
		audio.quality_preset = quality_preset
		last_error = ""
		print("Stream resolved: ", audio.container, " ", audio.codec, " bitrate=", audio.bitrate, " expires_at=", audio.expires_at)
		return audio
	return null

func resolve(candidate: Dictionary) -> ResolvedAudio:
	return await resolve_best_audio(str(candidate.get("source_id", "")))
