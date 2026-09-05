extends Node

class FakeProvider extends MetadataProvider:
	var responses: Dictionary = {}
	func get_provider_id() -> String: return "fake"
	func is_available() -> bool: return true
	func request_search(query: String, _limit: int = 20, token: int = 0) -> int:
		_emit.call_deferred(query, token)
		return token
	func _emit(query: String, token: int) -> void:
		var tracks: Array[OnlineTrack] = []
		for track: OnlineTrack in responses.get(query, []):
			tracks.append(track)
		search_completed.emit(token, tracks, "")

var failures: int = 0
var completed_queries: Array[String] = []

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("ONLINE TEST: " + message)

func _ready() -> void:
	call_deferred("run")

func run() -> void:
	check(OnlineMusicService.normalize_query("  The   WEEKND ") == "the weeknd", "Query normalization")
	var track := OnlineTrack.new()
	track.id = "recording-id"
	track.source_id = track.id
	track.title = "Blinding Lights"
	track.artist = "The Weeknd"
	track.artists = ["The Weeknd"]
	track.source = "musicbrainz"
	check(track.is_valid(), "Valid track")
	check(OnlineTrack.from_dictionary(track.to_dictionary()).artist == "The Weeknd", "Track round trip")
	var provider := MusicBrainzMetadataProvider.new()
	var mapped := provider.map_response({"recordings": [_fixture("weak", 80, false), _fixture("strong", 99, true)]}, "Blinding Lights")
	check(mapped.size() == 1, "Duplicate filtering")
	check(mapped[0].isrc == "USUG11904206", "Higher-quality duplicate")
	check(mapped[0].album == "After Hours" and mapped[0].duration_seconds > 199.0, "Album and duration mapping")
	check(mapped[0].cover_url.begins_with("https://coverartarchive.org/"), "HTTPS cover mapping")
	check(mapped[0].source == "musicbrainz" and not mapped[0].source_id.is_empty(), "Source IDs")
	var cover_bytes := FileAccess.get_file_as_bytes("res://assets/images/logo_song_it.png")
	var cached_cover := OnlineMusicService.cover_cache._save_image("https://example.invalid/song-it-cover.png", cover_bytes)
	check(not cached_cover.is_empty() and FileAccess.file_exists(cached_cover), "Cover cache write")
	var cached_image := Image.load_from_file(cached_cover)
	check(cached_image != null and maxi(cached_image.get_width(), cached_image.get_height()) <= 512, "Cover cache resize limit")
	check(OnlineMusicService.cover_cache.get_cached_path("https://example.invalid/song-it-cover.png") == cached_cover, "Cover cache reuse")
	var fake := FakeProvider.new()
	var old_track := OnlineTrack.from_dictionary(track.to_dictionary())
	old_track.title = "Old result"
	var new_track := OnlineTrack.from_dictionary(track.to_dictionary())
	new_track.title = "New result"
	fake.responses = {"old query": [old_track], "new query": [new_track]}
	OnlineMusicService.set_provider(fake)
	OnlineMusicService.search_completed.connect(func(query: String, _results: Array[OnlineTrack]): completed_queries.append(query))
	OnlineMusicService.search("old query")
	OnlineMusicService.search("new query")
	for frame: int in range(4): await get_tree().process_frame
	check(not completed_queries.has("old query") and completed_queries.has("new query"), "Stale results ignored")
	check(OnlineMusicService.get_last_results()[0].title == "New result", "Latest results retained")
	check(is_equal_approx(screen_search_debounce(), 0.5), "500 ms debounce")
	OnlineMusicService.set_network_enabled(false)
	var screen: Control = load("res://scenes/screens/SongLibrary.tscn").instantiate()
	add_child(screen)
	await get_tree().process_frame
	check(screen.builtin_songs_container.get_child_count() == 58, "58 builtin songs")
	var events: Array[String] = []
	var playable_path_before := GameState.selected_song_path
	screen.song_selected.connect(func(): events.append("song"))
	screen.search_bar.text = "Blinding Lights"
	var ui_results: Array[OnlineTrack] = [track]
	screen._on_online_search_completed("blinding lights", ui_results)
	await get_tree().process_frame
	check(screen.online_results_container.get_child_count() == 1, "Online result card")
	var card: OnlineSongCard = screen.online_results_container.get_child(0)
	check(not card._cover_requested, "Cover remains lazy")
	screen._on_online_track_pressed(track)
	check(GameState.selected_song_source == "online" and GameState.selected_online_track.id == track.id, "Online selection")
	check(GameState.selected_song_path == playable_path_before and events.is_empty(), "No fake playback or playable replacement")
	screen._on_online_search_failed("blinding lights", "offline")
	check(screen.online_status_label.text == "Sense connexió.", "Offline state")
	var empty_results: Array[OnlineTrack] = []
	screen._on_online_search_completed("blinding lights", empty_results)
	check(screen.online_status_label.text == "No hem trobat resultats.", "Empty state")
	screen.search_bar.text = ""
	screen._on_search_text_changed("")
	check(screen.builtin_songs_container.visible and not screen.online_results.visible, "Return to library")
	screen.queue_free()
	OnlineMusicService.set_network_enabled(true)
	print("ONLINE_MUSIC_TESTS: ", "PASS" if failures == 0 else "FAIL", " failures=", failures)
	get_tree().quit(0 if failures == 0 else 1)

func screen_search_debounce() -> float:
	var packed: PackedScene = load("res://scenes/screens/SongLibrary.tscn")
	var state: SceneState = packed.get_state()
	for index: int in range(state.get_node_count()):
		if str(state.get_node_name(index)) == "SearchDebounceTimer":
			for property_index: int in range(state.get_node_property_count(index)):
				if str(state.get_node_property_name(index, property_index)) == "wait_time":
					return float(state.get_node_property_value(index, property_index))
	return 0.0

func _fixture(id: String, score: int, with_isrc: bool) -> Dictionary:
	return {"id": id, "title": "Blinding Lights", "score": score, "length": 200040,
		"isrcs": ["USUG11904206"] if with_isrc else [],
		"artist-credit": [{"name": "The Weeknd"}],
		"releases": [{"id": "46f2e6c4-9d04-4bd1-b34c-e7874f451374", "title": "After Hours", "date": "2020-03-20"}]}
