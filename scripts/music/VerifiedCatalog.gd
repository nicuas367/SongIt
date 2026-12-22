extends RefCounted

# Reviewed recordings only. License evidence: https://incompetech.com/music/royalty-free/index.html?isrc=<id>
const TRACKS := {
	"USUAN1200040": ["RetroFuture Clean", "938e73adab977e5d6610c98b6a65b774b214b95d48bcd897e55e0847da38a40b", 206],
	"USUAN1500029": ["Exit the Premises", "441d1b594a15b0acdac531495e9c56906e3df5d4002fc651b5a0b763f679c70b", 210],
	"USUAN1500076": ["Pixelland", "889fd6f06fd077689d512d4169a0efc4a61b717af73ac64ecca361eb5a4c4b7d", 234],
	"USUAN1400011": ["Monkeys Spinning Monkeys", "a5bb345c23849ad0786aa0bc5157a9f2d4039660fe00282e55754d475f36dc14", 125],
	"USUAN1100772": ["Sneaky Snitch", "db1710333d68a215277f77e4e17e1a64bf4ed38f87c70f8d0f56b16b6aa4f884", 137],
}
const BASE := "https://incompetech.com/music/royalty-free/mp3-royaltyfree/"
const CACHE := "user://verified_audio/"

static func cached(id: String) -> AudioStreamMP3:
	if not TRACKS.has(id) or not FileAccess.file_exists(CACHE + id):
		return null
	var file := FileAccess.open(CACHE + id, FileAccess.READ)
	if file == null or file.get_length() > 10000000:
		return null
	return decode(id, file.get_buffer(file.get_length()))

static func decode(id: String, data: PackedByteArray) -> AudioStreamMP3:
	if not TRACKS.has(id) or data.is_empty():
		return null
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(data)
	if hash.finish().hex_encode() != TRACKS[id][1]:
		return null
	var stream := AudioStreamMP3.load_from_buffer(data)
	if stream == null or absf(stream.get_length() - TRACKS[id][2]) > 2.0:
		return null
	stream.loop = false
	return stream

static func fetch(request: HTTPRequest, id: String) -> AudioStreamMP3:
	if not TRACKS.has(id):
		return null
	request.body_size_limit = 10000000
	request.max_redirects = 0
	request.timeout = 180.0
	request.use_threads = true
	var title: String = TRACKS[id][0]
	if request.request(BASE + title.uri_encode() + ".mp3") != OK:
		return null
	var response: Array = await request.request_completed
	if response[0] != HTTPRequest.RESULT_SUCCESS or response[1] != 200:
		return null
	var stream := decode(id, response[3])
	if stream != null and DirAccess.make_dir_recursive_absolute(CACHE) == OK:
		var file := FileAccess.open(CACHE + id, FileAccess.WRITE)
		if file != null:
			file.store_buffer(response[3])
	return stream

static func sources() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id: String in TRACKS:
		result.append({"provider": "incompetech", "isrc": id, "title": TRACKS[id][0],
			"artist": "Kevin MacLeod", "duration_seconds": TRACKS[id][2]})
	return result

# Discovery results are hints. Only an independently reviewed catalog entry can supply audio.
static func match_recording(track: OnlineTrack) -> String:
	if track == null or not is_finite(track.duration_seconds) or track.duration_seconds <= 0.0:
		return ""
	var artist := track.get_display_artist().strip_edges().to_lower().trim_suffix(" - topic")
	if artist != "kevin macleod":
		return ""
	var query := OnlineTrack.new()
	query.artist = artist
	query.duration_seconds = track.duration_seconds
	query.isrc = track.isrc
	query.title = track.title.strip_edges().to_lower()
	for suffix in [" (official audio)", " [official audio]", " (audio oficial)"]:
		if query.title.ends_with(suffix):
			query.title = query.title.trim_suffix(suffix).strip_edges()
			break
	var found := ""
	for item in TrackMatcher.ranked_recordings(query, sources()):
		if query.title != str(item.title).to_lower():
			continue
		if not found.is_empty():
			return ""
		found = item.isrc
	return found
