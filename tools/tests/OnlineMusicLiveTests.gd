extends Node

var failures: int = 0
var received: bool = false
var failed_code: String = ""
var received_results: Array[OnlineTrack] = []

func _ready() -> void:
	OnlineMusicService.search_completed.connect(_completed)
	OnlineMusicService.search_failed.connect(_failed)
	call_deferred("run")

func run() -> void:
	var cases: Array[Dictionary] = [
		{"query": "Hola Soy Pro", "title": "hola soy pro", "artist": "agustin51"},
		{"query": "Blinding Lights", "title": "blinding lights", "artist": "the weeknd"},
		{"query": "Believer Imagine Dragons", "title": "believer", "artist": "imagine dragons"},
		{"query": "bad guy Billie Eilish", "title": "bad guy", "artist": "billie eilish"},
		{"query": "Boig per tu", "title": "boig per tu", "artist": "sau"},
		{"query": "Vivir Mi Vida", "title": "vivir mi vida", "artist": "marc anthony"},
		{"query": "Shape of You", "title": "shape of you", "artist": "ed sheeran"}
	]
	for item: Dictionary in cases:
		var results := await _search(str(item.query))
		var position := _find_position(results, str(item.title), str(item.artist))
		check(position >= 0, "%s expected track missing" % item.query)
		check(position == 0 if str(item.query) in ["Hola Soy Pro", "Boig per tu"] else position <= 2, "%s expected track ranking: %d" % [item.query, position + 1])
		if str(item.query) == "Hola Soy Pro" and position >= 0:
			check(results[position].source_ids.has("youtube"), "Hola Soy Pro must retain YouTube source ID")
		_print_evidence(str(item.query), results, position)
	var studio_results := await _search("Blinding Lights")
	var live_results := await _search("Blinding Lights live")
	check(not studio_results.is_empty() and not TrackMatcher.normalize_text(studio_results[0].title).contains("live"), "Studio query puts live first")
	check(_first_version_position(live_results, "live") >= 0 and _first_version_position(live_results, "live") <= 2, "Live intent not respected")
	var nonsense := await _search("zzzzsongit987654")
	check(nonsense.is_empty(), "Nonsense query should be empty")

	OnlineMusicService._cache.clear()
	OnlineMusicService.set_catalog_provider(ITunesSearchProvider.new())
	OnlineMusicService.set_metadata_provider(null)
	var itunes_only := await _search("Blinding Lights")
	check(not itunes_only.is_empty(), "iTunes-only fallback")
	print("FALLBACK iTunes-only: ", _result_name(itunes_only))

	OnlineMusicService._cache.clear()
	OnlineMusicService.set_catalog_provider(null)
	OnlineMusicService.set_metadata_provider(MusicBrainzMetadataProvider.new())
	var musicbrainz_only := await _search_optional("Blinding Lights")
	if failed_code.is_empty():
		check(not musicbrainz_only.is_empty(), "MusicBrainz-only fallback")
		print("FALLBACK MusicBrainz-only: ", _result_name(musicbrainz_only))
	else:
		print("FALLBACK MusicBrainz-only unavailable during live run: ", failed_code)
	OnlineMusicService.restore_default_providers()
	print("ONLINE_MUSIC_LIVE_TESTS: ", "PASS" if failures == 0 else "FAIL", " failures=", failures)
	get_tree().quit(0 if failures == 0 else 1)

func _search(query: String) -> Array[OnlineTrack]:
	received = false
	failed_code = ""
	received_results.clear()
	OnlineMusicService.search(query, 20)
	var deadline := Time.get_ticks_msec() + 20000
	while not received and failed_code.is_empty() and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	check(failed_code.is_empty(), "%s failed: %s" % [query, failed_code])
	check(received, query + " timed out")
	return received_results.duplicate()

func _search_optional(query: String) -> Array[OnlineTrack]:
	received = false
	failed_code = ""
	received_results.clear()
	OnlineMusicService.search(query, 20)
	var deadline := Time.get_ticks_msec() + 20000
	while not received and failed_code.is_empty() and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	return received_results.duplicate()

func _find_position(results: Array[OnlineTrack], title: String, artist: String) -> int:
	for index: int in range(results.size()):
		var title_ok := TrackMatcher.normalize_text(results[index].title) == title
		var artist_ok := artist.is_empty() or TrackMatcher.normalize_text(results[index].get_display_artist()).contains(artist)
		if title_ok and artist_ok: return index
	return -1

func _first_version_position(results: Array[OnlineTrack], term: String) -> int:
	for index: int in range(results.size()):
		if TrackMatcher.normalize_text(results[index].title).contains(term): return index
	return -1

func _print_evidence(query: String, results: Array[OnlineTrack], expected_position: int) -> void:
	print("EVIDENCE query=", query, " expected_position=", expected_position + 1, " count=", results.size())
	for index: int in range(mini(3, results.size())):
		print("  #", index + 1, " ", results[index].title, " — ", results[index].get_display_artist(), " score=", snappedf(results[index].local_relevance_score, 0.1))

func _result_name(results: Array[OnlineTrack]) -> String:
	return "none" if results.is_empty() else "%s — %s" % [results[0].title, results[0].get_display_artist()]

func _completed(_query: String, results: Array[OnlineTrack]) -> void:
	received_results = results
	received = true

func _failed(_query: String, code: String) -> void:
	failed_code = code

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("ONLINE LIVE TEST: " + message)
