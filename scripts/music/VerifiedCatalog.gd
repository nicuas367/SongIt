extends RefCounted

# Reviewed recordings only. License evidence: https://incompetech.com/music/royalty-free/index.html?isrc=<id>
const TRACKS := {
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
	request.body_size_limit = 8000000
	request.max_redirects = 0
	request.timeout = 90.0
	request.use_threads = true
	var title: String = TRACKS[id][0]
	if request.request(BASE + title.uri_encode() + ".mp3") != OK:
		return null
	var response: Array = await request.request_completed
	if response[0] != HTTPRequest.RESULT_SUCCESS or response[1] != 200:
		return null
	return decode(id, response[3])
