extends Node

class FakeProvider extends MetadataProvider:
	var responses: Dictionary = {}
	var error_code: String = ""
	func get_provider_id() -> String: return "fake"
	func is_available() -> bool: return true
	func request_search(query: String, _limit: int = 20, token: int = 0) -> int:
		_emit.call_deferred(query, token)
		return token
	func _emit(query: String, token: int) -> void:
		var tracks: Array[OnlineTrack] = []
		for track: OnlineTrack in responses.get(query, []):
			tracks.append(track)
		search_completed.emit(token, tracks, error_code)

class FakeCatalogProvider extends CatalogSearchProvider:
	var responses: Dictionary = {}
	var error_code: String = ""
	func get_provider_id() -> String: return "fake_catalog"
	func is_available() -> bool: return true
	func request_search(query: String, _limit: int = 20, token: int = 0) -> int:
		_emit.call_deferred(query, token)
		return token
	func _emit(query: String, token: int) -> void:
		var tracks: Array[OnlineTrack] = []
		for track: OnlineTrack in responses.get(query, []): tracks.append(track)
		search_completed.emit(token, tracks, error_code)

class NamedFakeProvider extends SongMetadataPlugin:
	var responses: Dictionary = {}
	var error_code: String = ""
	func _init(plugin_id: String) -> void:
		super()
		id = plugin_id
	func is_available() -> bool: return enabled
	func request_search(query: String, _limit: int = 20, token: int = 0) -> int:
		_emit.call_deferred(query, token)
		return token
	func _emit(query: String, token: int) -> void:
		var tracks: Array[OnlineTrack] = []
		for value: OnlineTrack in responses.get(query, []): tracks.append(value)
		search_completed.emit(token, tracks, error_code)

var failures: int = 0
var completed_queries: Array[String] = []

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("ONLINE TEST: " + message)

func _ready() -> void:
	call_deferred("run")

func run() -> void:
	var game = load("res://scenes/screens/Gameplay.tscn").instantiate()
	var previous_path := GameState.selected_song_path
	var previous_source := GameState.selected_song_source
	GameState.selected_song_path = "user://missing-track.mp3"
	GameState.selected_song_source = "local"
	check(game._load_selected_audio() == null, "Missing local track must not play test audio")
	GameState.selected_song_source = "online"
	GameState.selected_song_path = previous_path
	check(game._load_selected_audio() == null, "Metadata cannot activate previous audio")
	GameState.selected_song_source = "verified"
	GameState.selected_song_path = "isrc://USUAN1400011"
	check(game._load_selected_audio() == null, "Missing verified audio")
	var catalog = preload("res://scripts/music/VerifiedCatalog.gd")
	var clock = preload("res://scripts/music/EmbeddedClock.gd")
	var path := "youtube://ljAH6jNaApU"
	var grid: Array[NoteData] = clock.make_map("Normal", path)
	var replay: Array[NoteData] = clock.make_map("Normal", path)
	check(clock.recording("youtube://missing").is_empty(), "Reject arbitrary video")
	check(clock.Charts.WORLD.size() == 50 and clock.Charts.SPAIN.size() == 50 and clock.Charts.TRACKS.size() == 97, "Chart sizes")
	check(not grid.is_empty() and grid.size() == replay.size(), "Embedded map reproducibility")
	for i in grid.size():
		check(grid[i].time >= 3 and grid[i].time < clock.recording(path).seconds - 2, "Embedded bounds")
		check(is_equal_approx(grid[i].time * 2, roundf(grid[i].time * 2)), "Embedded beat alignment")
		check(grid[i].normalized_position == replay[i].normalized_position, "Repeatable positions")
	check(catalog.decode("USUAN1400011", PackedByteArray([1, 2])) == null, "Reject corrupt recording")
	check(catalog.decode("unknown", PackedByteArray([1])) == null, "Reject unknown ID")
	GameState.selected_song_path = previous_path
	GameState.selected_song_source = previous_source
	game.free()
	check(OnlineMusicService.normalize_query("  The   WEEKND ") == "the weeknd", "Query normalization")
	check(TrackMatcher.normalize_text("¡Hola Sóy Pro! (Remastered)") == "hola soy pro remastered", "Accent and punctuation normalization")
	check(TrackMatcher.tokenize_query("Hola Soy Pro") == ["hola", "soy", "pro"], "Query tokenization")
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
	var itunes := ITunesSearchProvider.new()
	var itunes_tracks := itunes.map_response({"results": [_itunes_fixture()]}, "Hola Soy Pro", 20)
	check(itunes_tracks.size() == 1 and itunes_tracks[0].title == "Hola Soy Pro", "iTunes mapping")
	check(itunes_tracks[0].source_ids.has("itunes") and itunes_tracks[0].cover_url.begins_with("https://"), "iTunes IDs and HTTPS cover")
	var merger := TrackMerger.new()
	var mb_expected := _track("Hola Soy Pro", "Pereira7, Agustin51", "musicbrainz", 200.0)
	mb_expected.isrc = "ES1234567890"
	var catalog_expected := itunes_tracks[0]
	catalog_expected.duration_seconds = 202.0
	catalog_expected.isrc = "ES1234567890"
	var merged := merger.merge([catalog_expected], [mb_expected])
	check(merged.size() == 1, "ISRC merger")
	var conflicting := OnlineTrack.from_dictionary(mb_expected.to_dictionary())
	conflicting.isrc = "ES1234567891"
	check(not merger.tracks_match(catalog_expected, conflicting), "Do not merge conflicting ISRCs")
	var variants: Array[OnlineTrack] = [catalog_expected, conflicting]
	check(MusicBrainzMetadataProvider.new().filter_and_sort(variants).size() == 2, "Keep distinct recordings in provider")
	var candidate := _track("Pixelland", "Kevin MacLeod", "itunes", 234.0)
	check(catalog.match_recording(candidate) == "USUAN1500076", "Exact source match")
	var decorated := _track("Pixelland (Official Audio)", "Kevin MacLeod - Topic", "youtube", 234)
	check(catalog.match_recording(decorated) == "USUAN1500076", "Match an official audio title and Topic channel")
	decorated.title = "Pixelland (Remix) [Official Audio]"
	check(catalog.match_recording(decorated).is_empty(), "Keep alternate version labels")
	candidate.isrc = "USUAN1500029"
	check(catalog.match_recording(candidate).is_empty(), "Reject other recording")
	candidate.isrc = "USUAN1500076"
	candidate.title += " (Live)"
	check(catalog.match_recording(candidate).is_empty(), "Reject live version")
	candidate.title = "Pixelland"
	candidate.duration_seconds = 30.0
	check(catalog.match_recording(candidate).is_empty(), "Reject preview")
	check(merged[0].source_ids.has("itunes") and merged[0].source_ids.has("musicbrainz"), "Merged source IDs")
	var ranker := TrackRanker.new()
	var partial := _track("Hola Soy Yo", "Otro Artista", "itunes", 190.0)
	var ranked := ranker.rank("Hola Soy Pro", [partial, catalog_expected])
	check(ranked.size() == 1 and ranked[0].title == "Hola Soy Pro", "Exact title outranks partial title")
	var studio := _track("Blinding Lights", "The Weeknd", "itunes", 200.0)
	var live := _track("Blinding Lights (Live)", "The Weeknd", "itunes", 200.0)
	check(ranker.score_track("Blinding Lights", studio) > ranker.score_track("Blinding Lights", live), "Unrequested live penalty")
	check(ranker.score_track("Blinding Lights live", live) > ranker.score_track("Blinding Lights live", studio), "Requested live version allowed")
	var original := _track("Boig per tu", "Sau", "itunes", 258.0)
	original.release_date = "1990-01-01"
	var later_cover := _track("Boig per tu", "Shakira", "itunes", 224.0)
	later_cover.release_date = "2014-03-14"
	var original_ranked := ranker.rank("Boig per tu", [later_cover, original])
	check(original_ranked[0].get_display_artist() == "Sau", "Earliest exact recording signal")
	check(OnlineMusicService.SEARCH_ALGORITHM_VERSION == 4 and OnlineMusicService._cache_key("hola") == "4|hola", "Versioned search cache")
	var youtube := YouTubeMusicMetadataPlugin.new()
	var youtube_tracks := youtube.map_video_response(_youtube_fixture(), "Hola Soy Pro")
	check(youtube_tracks.size() == 1, "YouTube video mapping")
	check(youtube_tracks[0].title == "Hola Soy Pro" and youtube_tracks[0].source_ids.get("youtube") == "w9GwwXX5FJs", "YouTube-only identity")
	check(youtube_tracks[0].get_display_artist().contains("Agustin51") and youtube_tracks[0].official, "YouTube artist and official signal")
	check(youtube_tracks[0].view_count == 1135103 and youtube_tracks[0].search_position == 1, "YouTube popularity evidence")
	var youtube_ranked := ranker.rank("Hola Soy Pro", youtube_tracks)
	check(youtube_ranked.size() == 1 and youtube_ranked[0].source_ids.has("youtube"), "YouTube-only tracks remain valid")
	var audio_plugin := YouTubeAudioSourcePlugin.new()
	audio_plugin.initialize()
	var audio_matches := audio_plugin.search_matches(youtube_tracks[0])
	check(audio_matches.size() == 1 and audio_matches[0].source_id == "w9GwwXX5FJs", "Known YouTube candidate is tried first")
	var cover_fixture := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	cover_fixture.fill(SongItTheme.PURPLE)
	var cover_bytes := cover_fixture.save_png_to_buffer()
	var cached_cover := OnlineMusicService.cover_cache._save_image("https://example.invalid/song-it-cover.png", cover_bytes)
	check(not cached_cover.is_empty() and FileAccess.file_exists(cached_cover), "Cover cache write")
	var cached_image := Image.load_from_file(cached_cover)
	check(cached_image != null and maxi(cached_image.get_width(), cached_image.get_height()) <= 512, "Cover cache resize limit")
	check(OnlineMusicService.cover_cache.get_cached_path("https://example.invalid/song-it-cover.png") == cached_cover, "Cover cache reuse")
	var fake := FakeProvider.new()
	var old_track := OnlineTrack.from_dictionary(track.to_dictionary())
	old_track.title = "Old Query"
	var new_track := OnlineTrack.from_dictionary(track.to_dictionary())
	new_track.title = "New Query"
	fake.responses = {"old query": [old_track], "new query": [new_track]}
	OnlineMusicService.set_provider(fake)
	OnlineMusicService.search_completed.connect(func(query: String, _results: Array[OnlineTrack]): completed_queries.append(query))
	OnlineMusicService.search("old query")
	OnlineMusicService.search("new query")
	for frame: int in range(4): await get_tree().process_frame
	check(not completed_queries.has("old query") and completed_queries.has("new query"), "Stale results ignored")
	check(OnlineMusicService.get_last_results()[0].title == "New Query", "Latest results retained")
	var fallback_catalog := FakeCatalogProvider.new()
	var fallback_metadata := FakeProvider.new()
	var fallback_track := _track("iTunes Fallback", "Fallback Artist", "itunes", 180.0)
	fallback_catalog.responses = {"itunes fallback": [fallback_track]}
	fallback_metadata.error_code = "timeout"
	OnlineMusicService.set_catalog_provider(fallback_catalog)
	OnlineMusicService.set_metadata_provider(fallback_metadata)
	OnlineMusicService.search("itunes fallback")
	for frame: int in range(5): await get_tree().process_frame
	check(not OnlineMusicService.get_last_results().is_empty() and OnlineMusicService.get_last_results()[0].source == "itunes", "iTunes-only fallback")
	fallback_catalog.error_code = "offline"
	fallback_metadata.error_code = ""
	var mb_fallback := _track("Metadata Fallback", "Fallback Artist", "musicbrainz", 180.0)
	fallback_metadata.responses = {"metadata fallback": [mb_fallback]}
	OnlineMusicService.search("metadata fallback")
	for frame: int in range(5): await get_tree().process_frame
	check(not OnlineMusicService.get_last_results().is_empty() and OnlineMusicService.get_last_results()[0].source == "musicbrainz", "MusicBrainz-only fallback")
	var failure_codes: Array[String] = []
	OnlineMusicService.search_failed.connect(func(_query: String, code: String): failure_codes.append(code))
	fallback_catalog.error_code = "offline"
	fallback_metadata.error_code = "timeout"
	OnlineMusicService.search("both providers fail")
	for frame: int in range(5): await get_tree().process_frame
	check(failure_codes.has("offline"), "All-provider failure classification")
	var failed_youtube := NamedFakeProvider.new("youtube")
	var working_itunes := NamedFakeProvider.new("itunes")
	var working_musicbrainz := NamedFakeProvider.new("musicbrainz")
	failed_youtube.error_code = "provider_down"
	working_itunes.responses = {"provider fallback": [_track("Provider Fallback", "Fallback Artist", "itunes", 180.0)]}
	working_musicbrainz.responses = {"provider fallback": [_track("Provider Fallback", "Fallback Artist", "musicbrainz", 180.0)]}
	OnlineMusicService.set_metadata_plugins_for_testing([failed_youtube, working_itunes, working_musicbrainz])
	OnlineMusicService.search("provider fallback")
	for frame: int in range(5): await get_tree().process_frame
	check(not OnlineMusicService.get_last_results().is_empty(), "YouTube failure preserves other providers")
	check(OnlineMusicService.plugin_manager.get_plugin_health("youtube") == SongPluginManager.HealthState.DEGRADED, "Failed provider health recorded")
	check(is_equal_approx(screen_search_debounce(), 0.5), "500 ms debounce")
	OnlineMusicService.set_network_enabled(false)
	var screen: Control = load("res://scenes/screens/SongLibrary.tscn").instantiate()
	screen.use_verified_cache = false
	add_child(screen)
	await get_tree().process_frame
	check(screen.builtin_songs_container.get_child_count() == 58, "58 builtin songs")
	var events: Array[String] = []
	screen._filter_catalog("")
	check(screen.catalog.visible and screen.catalog.get_child_count() == catalog.TRACKS.size() + 1, "Show all reviewed tracks before typing")
	if not is_instance_valid(screen.chart_panel):
		screen._setup_charts(screen.search_bar.get_parent())
	screen._open_chart(1)
	check(screen.chart_rows.get_child_count() == 51 and screen.chart_rows.get_child(1).text.contains("Te Imagino"), "Spain list when search is blank")
	screen._open_chart(0)
	check(screen.chart_rows.get_child_count() == 51 and screen.chart_rows.get_child(1).text.contains("Last Christmas"), "Global list when search is blank")
	screen._refresh_chart("BbY WOW")
	check(screen.chart_rows.get_child_count() == 2, "Filter active chart")
	screen._open_chart(0)
	screen._filter_catalog("snitch")
	check(screen.catalog.get_child_count() == 2, "Filter reviewed tracks")
	var pending := HTTPRequest.new()
	screen.add_child(pending)
	screen.download = pending
	screen._filter_catalog("monkeys")
	check(screen.download == null and pending.is_queued_for_deletion(), "Query change cancels pending request")
	var network_before := OnlineMusicService.http_service.network_enabled
	OnlineMusicService.set_network_enabled(false)
	await screen._select_verified("USUAN1400011")
	check(screen.download == null and screen.credit.text == "Sense connexió", "Offline request blocked")
	OnlineMusicService.set_network_enabled(network_before)
	var source_before := GameState.selected_song_source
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
	check(GameState.selected_song_source == source_before and GameState.selected_online_track.id == track.id, "Online selection")
	check(GameState.selected_song_path == playable_path_before and events.is_empty(), "No fake playback or playable replacement")
	OnlineMusicService.set_network_enabled(false)
	screen._on_online_track_pressed(_track("Pixelland", "Kevin MacLeod", "itunes", 234))
	screen.online_track_detail.prepare_button.pressed.emit()
	check(screen.search_bar.text == "Pixelland" and screen.credit.text == "Sense connexió", "Detail hands off to library and honors offline mode")
	check(GameState.selected_song_path == playable_path_before and events.is_empty(), "Offline detail keeps previous selection")
	screen.search_bar.text = "Blinding Lights"
	screen._on_online_search_failed("blinding lights", "offline")
	check(screen.online_status_label.text == "Sense connexió.", "Offline state")
	var empty_results: Array[OnlineTrack] = []
	screen._on_online_search_completed("blinding lights", empty_results)
	check(screen.online_status_label.text == "No hem trobat resultats.", "Empty state")
	screen.search_bar.text = ""
	screen._on_search_text_changed("")
	check(screen.builtin_songs_container.visible and not screen.online_results.visible, "Return to library")
	screen._on_online_track_pressed(track)
	screen.personal_selection = true
	screen._on_file_selected("user://missing-private-file.mp3")
	check(events.is_empty() and not screen.personal_selection and screen.online_track_detail.visible, "Unusable personal file preserves detail")
	check(screen._local_file_title("content://provider/document/primary%3ADownload%2FMy%20Song.mp3") == "My Song.mp3", "Hide Android document directories")
	var prior_recent := JSON.stringify(SaveManager.profile.recent_songs)
	screen.personal_selection = true
	screen._on_file_selected("res://assets/audio/songs/test_song.ogg")
	check(events.size() == 1 and GameState.selected_song_source == "local" and GameState.selected_online_track == null, "Private selection enters local mode only")
	check(GameState.song_title == "test_song.ogg" and JSON.stringify(SaveManager.profile.recent_songs) == prior_recent, "No false track credit or recent entry")
	screen.queue_free()
	OnlineMusicService.set_network_enabled(true)
	OnlineMusicService.restore_default_providers()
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

func _itunes_fixture() -> Dictionary:
	return {"wrapperType": "track", "kind": "song", "trackId": 123, "artistId": 456,
		"collectionId": 789, "trackName": "Hola Soy Pro", "artistName": "Pereira7 & Agustin51",
		"collectionName": "Hola Soy Pro - Single", "trackTimeMillis": 201000,
		"artworkUrl100": "http://example.com/100x100bb.jpg", "trackViewUrl": "https://music.apple.com/track/123",
		"collectionViewUrl": "https://music.apple.com/album/789", "country": "ESP",
		"primaryGenreName": "Pop", "releaseDate": "2024-01-01T00:00:00Z", "trackExplicitness": "notExplicit"}

func _youtube_fixture() -> Dictionary:
	return {"contents": [{"videoRenderer": {
		"videoId": "w9GwwXX5FJs",
		"title": {"runs": [{"text": "Hola Soy Pro - Peereira7, Agustin51 (Video oficial)"}]},
		"ownerText": {"runs": [{"text": "Peereira7 y Agustin51"}]},
		"lengthText": {"simpleText": "3:53"},
		"viewCountText": {"simpleText": "1.135.103 visualizaciones"},
		"thumbnail": {"thumbnails": [{"url": "https://i.ytimg.com/vi/w9GwwXX5FJs/hqdefault.jpg", "width": 480, "height": 360}]}
	}}]}

func _track(title: String, artist: String, source: String, duration: float) -> OnlineTrack:
	var value := OnlineTrack.new()
	value.id = source + title.sha256_text().left(8)
	value.source_id = value.id
	value.source = source
	value.source_ids[source] = value.source_id
	value.title = title
	value.artist = artist
	value.artists = [artist]
	value.duration_seconds = duration
	value.provider_score = 20.0 if source == "itunes" else 8.0
	return value
