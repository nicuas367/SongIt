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
	return decode(id, response[3])

# Discovery results are hints. Only an independently reviewed catalog entry can supply audio.
static func match_recording(track: OnlineTrack) -> String:
	if track == null or not is_finite(track.duration_seconds) or track.duration_seconds <= 0.0:
		return ""
	if track.get_display_artist().strip_edges().to_lower() != "kevin macleod":
		return ""
	var supplied := track.isrc.strip_edges().to_upper()
	var found := ""
	for id: String in TRACKS:
		var record: Array = TRACKS[id]
		if not supplied.is_empty() and supplied != id:
			continue
		if track.title.strip_edges().to_lower() != str(record[0]).to_lower():
			continue
		if absf(track.duration_seconds - float(record[2])) > 2.0:
			continue
		if not found.is_empty():
			return ""
		found = id
	return found
