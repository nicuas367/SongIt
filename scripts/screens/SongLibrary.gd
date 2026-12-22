extends Control

signal song_selected
signal main_menu_requested
signal home_requested
signal profile_requested
signal library_requested
signal shop_requested
signal settings_requested

@onready var level_label: Label = $HubChrome/TopBar/HBoxContainer/LevelBox/LevelLabel
@onready var xp_label: Label = $HubChrome/TopBar/HBoxContainer/LevelBox/XpLabel
@onready var songers_label: Label = $HubChrome/TopBar/HBoxContainer/SongersBox/SongersLabel
@onready var settings_button: Button = $HubChrome/TopBar/HBoxContainer/SettingsButton
@onready var shop_nav_button: Button = $HubChrome/BottomNav/HBoxContainer/ShopNavButton
@onready var music_nav_button: Button = $HubChrome/BottomNav/HBoxContainer/MusicNavButton
@onready var home_nav_button: Button = $HubChrome/BottomNav/HBoxContainer/HomeNavButton
@onready var friends_nav_button: Button = $HubChrome/BottomNav/HBoxContainer/FriendsNavButton
@onready var profile_nav_button: Button = $HubChrome/BottomNav/HBoxContainer/ProfileNavButton
@onready var test_song_button: Button = $MainContent/TestSongButton
@onready var import_song_button: Button = $MainContent/ImportSongButton
@onready var info_label: Label = $MainContent/InfoLabel
@onready var builtin_songs_container: VBoxContainer = $MainContent/BuiltinSongsPanel/BuiltinSongsBox/BuiltinSongsScroll/BuiltinSongsContainer
@onready var refresh_library_button: Button = $MainContent/RefreshLibraryButton
@onready var recent_songs_container: VBoxContainer = $MainContent/RecentSongsPanel/RecentSongsBox/RecentSongsScroll/RecentSongsContainer
@onready var selected_song_info_label: Label = $MainContent/SelectedSongInfoLabel
@onready var back_to_home_button: Button = $MainContent/BackToHomeButton
@onready var file_dialog: FileDialog = $FileDialog
@onready var search_bar: LineEdit = $MainContent/SearchBar
@onready var search_debounce_timer: Timer = $SearchDebounceTimer
@onready var online_results: VBoxContainer = $MainContent/OnlineResults
@onready var online_results_title_label: Label = $MainContent/OnlineResults/OnlineResultsTitleLabel
@onready var online_status_label: Label = $MainContent/OnlineResults/OnlineStatusLabel
@onready var online_results_container: VBoxContainer = $MainContent/OnlineResults/OnlineResultsContainer
@onready var related_results_title_label: Label = $MainContent/OnlineResults/RelatedResultsTitleLabel
@onready var related_results_container: VBoxContainer = $MainContent/OnlineResults/RelatedResultsContainer
@onready var online_track_detail: OnlineTrackDetail = $OnlineTrackDetail

const BUILTIN_SONGS_MANIFEST_PATH := "res://assets/audio/songs/songs_manifest.json"
var personal_selection := false

func _ready() -> void:
	test_song_button.pressed.connect(_on_test_song_pressed)
	import_song_button.pressed.connect(_on_import_song_pressed)
	refresh_library_button.pressed.connect(_on_refresh_library_pressed)
	back_to_home_button.pressed.connect(_on_home_pressed)
	file_dialog.file_selected.connect(_on_file_selected)
	file_dialog.canceled.connect(func(): personal_selection = false)
	if OS.has_feature("android"):
		file_dialog.use_native_dialog = true
		file_dialog.filters = PackedStringArray(["*.mp3,*.ogg,*.wav;Àudio;audio/mpeg,audio/ogg,audio/wav,audio/x-wav"])
	music_nav_button.pressed.connect(_on_music_pressed)
	home_nav_button.pressed.connect(_on_home_pressed)
	profile_nav_button.pressed.connect(_on_profile_pressed)
	shop_nav_button.pressed.connect(_on_shop_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	search_bar.text_changed.connect(_on_search_text_changed)
	search_bar.text_submitted.connect(_on_search_submitted)
	search_debounce_timer.timeout.connect(_perform_search)
	OnlineMusicService.search_started.connect(_on_online_search_started)
	OnlineMusicService.search_completed.connect(_on_online_search_completed)
	OnlineMusicService.search_failed.connect(_on_online_search_failed)
	_refresh_profile_summary()
	_refresh_builtin_songs()
	_refresh_recent_songs()
	_refresh_song_info()
	CoreScreens.library(self)
	_setup_catalog()
	online_track_detail.recording_requested.connect(_load_matching_recording)
	online_track_detail.personal_file_requested.connect(_on_personal_file_requested)
	get_node("ContentScroll").get_v_scroll_bar().value_changed.connect(_on_library_scrolled)
	_show_library_content()

func _refresh_profile_summary() -> void:
	if SaveManager.profile == null:
		level_label.text = "Nivell 1"
		xp_label.text = "XP: 0 / 100"
		songers_label.text = "0 Songers"
		return
	var profile: PlayerProfile = SaveManager.profile
	level_label.text = "Nivell " + str(profile.level)
	xp_label.text = "XP: %s / %s" % [profile.get_current_level_xp(), profile.get_xp_for_next_level()]
	songers_label.text = str(profile.total_songers) + " Songers"

func _refresh_song_info() -> void:
	var title: String = GameState.song_title
	if title.is_empty() or (GameState.selected_song_source == "builtin" and not ResourceLoader.exists(GameState.selected_song_path)):
		selected_song_info_label.text = "Tria una cançó per començar"
		return
	selected_song_info_label.text = "Cançó actual: " + title

func _refresh_builtin_songs() -> void:
	for child: Node in builtin_songs_container.get_children():
		builtin_songs_container.remove_child(child)
		child.queue_free()
	var builtin_songs: Array[Dictionary] = _scan_builtin_songs()
	set_meta("builtin_count", builtin_songs.size())
	if has_meta("builtin_count_label"):
		get_meta("builtin_count_label").text = "Cançons del joc · " + str(builtin_songs.size())
	if builtin_songs.is_empty():
		var empty_label: Label = Label.new()
		empty_label.text = "Tria una cançó online o importa un fitxer d’àudio."
		empty_label.add_theme_color_override("font_color", Color(0.62, 0.62, 0.62, 1.0))
		empty_label.add_theme_font_size_override("font_size", 23)
		empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		builtin_songs_container.add_child(empty_label)
		return
	for song_data: Dictionary in builtin_songs:
		_create_builtin_song_row(song_data)

func _scan_builtin_songs() -> Array[Dictionary]:
	var manifest_songs: Array[Dictionary] = _load_builtin_songs_manifest()
	if not manifest_songs.is_empty():
		return manifest_songs
	var songs: Array[Dictionary] = []
	songs.append_array(_scan_audio_folder("res://assets/audio/songs/"))
	songs.append_array(_scan_audio_folder("res://assets/audio/"))
	return _dedupe_songs_by_path(songs)

func _load_builtin_songs_manifest() -> Array[Dictionary]:
	var songs: Array[Dictionary] = []
	if not FileAccess.file_exists(BUILTIN_SONGS_MANIFEST_PATH):
		return songs
	var manifest_file: FileAccess = FileAccess.open(BUILTIN_SONGS_MANIFEST_PATH, FileAccess.READ)
	if manifest_file == null:
		return songs
	var json: JSON = JSON.new()
	if json.parse(manifest_file.get_as_text()) != OK or not json.data is Array:
		return songs
	for entry: Variant in json.data:
		if not entry is Dictionary:
			continue
		var song_data: Dictionary = entry
		var path: String = str(song_data.get("path", "")).strip_edges()
		if not path.begins_with("res://") or not _is_supported_audio_file(path.get_file()) or not ResourceLoader.exists(path):
			continue
		var title: String = str(song_data.get("title", path.get_file())).strip_edges()
		songs.append({
			"title": title if not title.is_empty() else _title_from_file_name(path.get_file()),
			"path": path,
			"source": "builtin",
			"cover_path": str(song_data.get("cover_path", ""))
		})
	return _dedupe_songs_by_path(songs)

func _scan_audio_folder(folder_path: String) -> Array[Dictionary]:
	var songs: Array[Dictionary] = []
	var dir: DirAccess = DirAccess.open(folder_path)
	if dir == null:
		return songs
	dir.list_dir_begin()
	var file_name: String = dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and _is_supported_audio_file(file_name):
			var full_path: String = folder_path.path_join(file_name)
			var cover_path: String = ""
			if full_path.get_extension().to_lower() == "mp3":
				cover_path = AudioMetadataExtractor.extract_cover_to_cache(full_path)
			songs.append({
				"title": _title_from_file_name(file_name),
				"path": full_path,
				"source": "builtin",
				"cover_path": cover_path
			})
		file_name = dir.get_next()
	dir.list_dir_end()
	return songs

func _is_supported_audio_file(file_name: String) -> bool:
	if file_name.begins_with("."):
		return false
	var lower_name: String = file_name.to_lower()
	if lower_name.ends_with(".import"):
		return false
	return lower_name.ends_with(".mp3") or lower_name.ends_with(".wav") or lower_name.ends_with(".ogg")

func _title_from_file_name(file_name: String) -> String:
	var base_name: String = file_name.get_basename()
	base_name = base_name.replace("_", " ")
	base_name = base_name.replace("-", " ")
	return base_name.capitalize()

func _dedupe_songs_by_path(songs: Array[Dictionary]) -> Array[Dictionary]:
	var deduped: Array[Dictionary] = []
	var seen_paths: Dictionary = {}
	for song_data: Dictionary in songs:
		var path: String = str(song_data.get("path", "")).strip_edges()
		if path.is_empty() or seen_paths.has(path):
			continue
		seen_paths[path] = true
		deduped.append(song_data)
	return deduped

func _refresh_recent_songs() -> void:
	for child: Node in recent_songs_container.get_children():
		recent_songs_container.remove_child(child)
		child.queue_free()
	if SaveManager.profile == null:
		SaveManager.load_profile()
	var profile: PlayerProfile = SaveManager.profile
	var recent_songs: Array[Dictionary] = []
	if profile != null:
		recent_songs = profile.get_recent_songs()
	if recent_songs.is_empty():
		var empty_label: Label = Label.new()
		empty_label.text = "Encara no has jugat cap cançó."
		empty_label.add_theme_color_override("font_color", Color(0.62, 0.62, 0.62, 1.0))
		empty_label.add_theme_font_size_override("font_size", 23)
		empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		recent_songs_container.add_child(empty_label)
		return
	for song_data: Dictionary in recent_songs:
		_create_recent_song_row(song_data)

func _create_recent_song_row(song_data: Dictionary) -> void:
	_create_song_row(song_data, recent_songs_container, _on_recent_song_pressed.bind(song_data.duplicate()), "")

func _create_builtin_song_row(song_data: Dictionary) -> void:
	_create_song_row(song_data, builtin_songs_container, _on_builtin_song_pressed.bind(song_data.duplicate()), "Joc")

func _create_song_row(song_data: Dictionary, target_container: VBoxContainer, pressed_callable: Callable, _source_label_text: String) -> void:
	target_container.add_child(SongItTheme.song_button(song_data, pressed_callable))


func _select_song(title: String, path: String) -> void:
	GameState.song_title = title
	GameState.verified_stream = null
	GameState.selected_song_path = path
	GameState.selected_online_track = null
	info_label.text = "Tria o importa una canco"
	_refresh_song_info()

func _on_test_song_pressed() -> void:
	GameState.selected_song_source = "builtin"
	_select_song("Test Song", "res://assets/audio/songs/test_song.ogg")
	song_selected.emit()

func _on_import_song_pressed() -> void:
	personal_selection = false
	file_dialog.popup_centered_ratio(0.8)

func _on_personal_file_requested() -> void:
	personal_selection = true
	file_dialog.popup_centered_ratio(0.8)

func _local_file_title(path: String) -> String:
	var filename := path.get_file()
	return filename.uri_decode().get_file() if path.begins_with("content://") else filename

func _on_file_selected(path: String) -> void:
	var personal := personal_selection
	personal_selection = false
	if personal:
		if not _is_supported_audio_file(path.get_file()) or not FileAccess.file_exists(path):
			online_track_detail.info_label.text = "Tria un MP3, WAV o OGG accessible."
			return
		# A personal file is not proof of the identity or license of a search result.
		online_track_detail.hide_detail()
		GameState.selected_song_source = "local"
		_select_song(_local_file_title(path), path)
		song_selected.emit()
		return
	GameState.selected_song_source = "local"
	var title: String = _local_file_title(path)
	_select_song(title, path)
	var cover_path: String = AudioMetadataExtractor.extract_cover_to_cache(path)
	_save_selected_song_to_recent(cover_path)
	_refresh_recent_songs()
	song_selected.emit()

func _on_builtin_song_pressed(song_data: Dictionary) -> void:
	var path: String = str(song_data.get("path", "")).strip_edges()
	var title: String = str(song_data.get("title", path.get_file()))
	var cover_path: String = str(song_data.get("cover_path", ""))
	if path.is_empty():
		info_label.text = "No s'ha trobat aquest fitxer"
		return
	if not path.begins_with("res://") and not FileAccess.file_exists(path):
		info_label.text = "No s'ha trobat aquest fitxer"
		return
	_select_song(title, path)
	GameState.selected_song_source = "builtin"
	_save_selected_song_to_recent(cover_path)
	_refresh_recent_songs()
	song_selected.emit()

func _save_selected_song_to_recent(cover_path: String = "") -> void:
	if SaveManager.profile == null:
		SaveManager.load_profile()
	if SaveManager.profile != null:
		SaveManager.profile.add_recent_song(GameState.song_title, GameState.selected_song_path, cover_path)
		SaveManager.save_profile()

func _on_recent_song_pressed(song_data: Dictionary) -> void:
	var path: String = str(song_data.get("path", "")).strip_edges()
	var title: String = str(song_data.get("title", path.get_file()))
	if not path.begins_with("res://") and not FileAccess.file_exists(path):
		info_label.text = "No s'ha trobat aquest fitxer"
		return
	_select_song(title, path)
	GameState.selected_song_source = "builtin" if path.begins_with("res://") else "local"
	song_selected.emit()

func _on_music_pressed() -> void:
	_refresh_profile_summary()
	_refresh_builtin_songs()
	_refresh_recent_songs()
	_refresh_song_info()

func _on_refresh_library_pressed() -> void:
	_refresh_builtin_songs()
	_refresh_recent_songs()
	_refresh_song_info()

func _on_home_pressed() -> void:
	home_requested.emit()

func _on_profile_pressed() -> void:
	profile_requested.emit()

func _on_shop_pressed() -> void:
	shop_requested.emit()

func _on_settings_pressed() -> void:
	settings_requested.emit()

func _on_search_text_changed(value: String) -> void:
	search_debounce_timer.stop()
	if OnlineMusicService.normalize_query(value).length() < 2:
		OnlineMusicService.clear_results()
		_show_library_content()
		return
	_show_online_state("Buscant…")
	search_debounce_timer.start()

func _on_search_submitted(_value: String) -> void:
	search_debounce_timer.stop()
	_perform_search()

func _perform_search() -> void:
	var query := search_bar.text.strip_edges()
	if OnlineMusicService.normalize_query(query).length() >= 2:
		OnlineMusicService.search(query, 20)

func _on_online_search_started(query: String) -> void:
	if query == OnlineMusicService.normalize_query(search_bar.text):
		_show_online_state("Buscant…")

func _on_online_search_completed(query: String, results: Array[OnlineTrack]) -> void:
	if query != OnlineMusicService.normalize_query(search_bar.text):
		return
	_clear_online_results()
	if results.is_empty():
		_show_online_state("No hem trobat resultats.")
		return
	online_status_label.hide()
	online_results.show()
	var main_count := 0
	var related_count := 0
	for track: OnlineTrack in results:
		var is_unscored_fixture := is_zero_approx(track.local_relevance_score)
		var target: VBoxContainer = online_results_container if OnlineMusicService.ranker.is_main_result(track) or is_unscored_fixture else related_results_container
		var card: OnlineSongCard = load("res://scenes/components/OnlineSongCard.tscn").instantiate()
		target.add_child(card)
		card.setup(track)
		card.track_pressed.connect(_on_online_track_pressed)
		if target == online_results_container: main_count += 1
		else: related_count += 1
	online_results_title_label.visible = main_count > 0
	online_results_container.visible = main_count > 0
	related_results_title_label.visible = related_count > 0
	related_results_container.visible = related_count > 0
	await get_tree().process_frame
	_request_visible_covers()

func _on_online_search_failed(query: String, error_code: String) -> void:
	if query != OnlineMusicService.normalize_query(search_bar.text):
		return
	var message := "No s’ha pogut completar la cerca."
	if error_code == "offline":
		message = "Sense connexió."
	_show_online_state(message)

func _show_online_state(message: String) -> void:
	_clear_online_results()
	online_results.show()
	online_status_label.text = message
	online_status_label.show()
	_set_library_sections_visible(false)

func _show_library_content() -> void:
	online_results.hide()
	_set_library_sections_visible(true)

func _set_library_sections_visible(value: bool) -> void:
	for node: Control in [get_meta("library_actions"), get_meta("recent_title"), recent_songs_container, get_meta("builtin_title"), builtin_songs_container, refresh_library_button, selected_song_info_label, back_to_home_button]:
		node.visible = value

func _clear_online_results() -> void:
	for container: VBoxContainer in [online_results_container, related_results_container]:
		for child: Node in container.get_children():
			child.queue_free()
	online_results_title_label.show()
	online_results_container.show()
	related_results_title_label.hide()
	related_results_container.hide()

func _request_visible_covers() -> void:
	var scroll: ScrollContainer = get_node("ContentScroll")
	var viewport_rect := scroll.get_global_rect()
	var requested := 0
	for container: VBoxContainer in [online_results_container, related_results_container]:
		for child: OnlineSongCard in container.get_children():
			if child.get_global_rect().intersects(viewport_rect):
				child.request_cover_if_needed()
				requested += 1
				if requested >= 4:
					return

func _on_library_scrolled(_value: float) -> void:
	if online_results.visible:
		_request_visible_covers.call_deferred()

func _on_online_track_pressed(track: OnlineTrack) -> void:
	# Browsing metadata must never change the active recording.
	GameState.selected_online_track = OnlineTrack.from_dictionary(track.to_dictionary())
	online_track_detail.show_track(GameState.selected_online_track)

const Catalog = preload("res://scripts/music/VerifiedCatalog.gd")
var catalog := VBoxContainer.new()
const Clock = preload("res://scripts/music/EmbeddedClock.gd")
var chart_panel: VBoxContainer
var chart_rows: VBoxContainer
var active_chart := -1
var download: HTTPRequest
var use_verified_cache := true
var credit := Label.new()
var loading_title := ""
var last_percent := -1

func _process(_delta: float) -> void:
	if not is_instance_valid(download):
		return
	var size := download.get_body_size()
	if size <= 0:
		return
	var percent := clampi(int(100.0 * download.get_downloaded_bytes() / size), 0, 100)
	if percent != last_percent:
		last_percent = percent
		credit.text = "Carregant %s · %d %%" % [loading_title, percent]

func _setup_catalog() -> void:
	var parent := search_bar.get_parent()
	if Engine.has_singleton("AndroidRuntime") and ProjectSettings.get_setting("songit/video_player", false):
		_setup_charts(parent)
	parent.add_child(catalog)
	parent.move_child(catalog, search_bar.get_index() + (2 if is_instance_valid(chart_panel) else 1))
	catalog.add_child(credit)
	SongItTheme.label(credit, 24)
	credit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	search_bar.text_changed.connect(_filter_catalog)
	_filter_catalog("")

func _setup_charts(parent: Control) -> void:
	chart_panel = VBoxContainer.new()
	chart_rows = VBoxContainer.new()
	parent.add_child(chart_panel)
	parent.move_child(chart_panel, search_bar.get_index() + 1)
	chart_panel.add_theme_constant_override("separation", 14)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 12)
	chart_panel.add_child(tabs)
	for index in 2:
		var tab := Button.new()
		tabs.add_child(tab)
		SongItTheme.button(tab, true, 92)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.text = ["Top 50 · Mundial", "Top 50 · Espanya"][index]
		tab.pressed.connect(_open_chart.bind(index))
	chart_panel.add_child(chart_rows)
	chart_rows.add_theme_constant_override("separation", 10)
	search_bar.text_changed.connect(_refresh_chart)

func _open_chart(index: int) -> void:
	active_chart = -1 if active_chart == index else index
	_refresh_chart(search_bar.text)
	get_node("ContentScroll").scroll_vertical = 0

func _refresh_chart(query: String) -> void:
	for child in chart_rows.get_children():
		chart_rows.remove_child(child)
		child.queue_free()
	var term := TrackMatcher.normalize_text(query)
	if active_chart < 0 and term.length() < 2:
		return
	var ids: Array = Clock.Charts.SPAIN if active_chart == 1 else Clock.Charts.WORLD
	if active_chart < 0:
		ids = Clock.Charts.TRACKS.keys()
	var header := Label.new()
	chart_rows.add_child(header)
	SongItTheme.label(header, 24)
	header.text = ["Mundial", "Espanya", "Tots dos Top 50"][active_chart if active_chart >= 0 else 2] + " · 22/12/2026 · YouTube · En proves"
	for i in ids.size():
		var track: Dictionary = Clock.Charts.TRACKS[ids[i]]
		if not term.is_empty() and not TrackMatcher.normalize_text(track.title + " " + track.artist).contains(term):
			continue
		var button := Button.new()
		chart_rows.add_child(button)
		SongItTheme.button(button, false, 116)
		button.clip_text = true
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.text = (("%02d   " % (i + 1)) if active_chart >= 0 else "") + track.title + "\n" + track.artist + " · " + str(track.bpm) + " BPM"
		button.disabled = track.bpm <= 0
		button.pressed.connect(_select_video.bind(ids[i]))
	if chart_rows.get_child_count() == 1:
		header.text += " · Cap resultat"

func _select_video(video: String) -> void:
	var track := Clock.recording(Clock.PREFIX + video)
	if track.is_empty() or track.bpm <= 0:
		return
	search_debounce_timer.stop()
	_filter_catalog(search_bar.text)
	GameState.selected_song_source = "embedded"
	_select_song(track.title + " · " + track.artist, Clock.PREFIX + video)
	song_selected.emit()

func _filter_catalog(query: String) -> void:
	if is_instance_valid(download):
		download.cancel_request()
		download.queue_free()
		download = null
	for child in catalog.get_children():
		if child != credit:
			catalog.remove_child(child)
			child.queue_free()
	credit.text = "Online · Kevin MacLeod (incompetech.com) · CC BY 4.0\nhttps://creativecommons.org/licenses/by/4.0/ · Notes automàtiques"
	for id: String in Catalog.TRACKS:
		var title: String = Catalog.TRACKS[id][0]
		if not query.strip_edges().is_empty() and not (title + " Kevin MacLeod " + id).containsn(query.strip_edges()):
			continue
		var button := Button.new()
		catalog.add_child(button)
		SongItTheme.button(button, true, 86)
		button.text = "Carrega · " + title
		button.pressed.connect(_select_verified.bind(id))
	catalog.visible = catalog.get_child_count() > 1

func _select_verified(id: String) -> void:
	if is_instance_valid(download):
		_filter_catalog(search_bar.text)
		return
	var local := Catalog.cached(id) if use_verified_cache else null
	if local != null:
		_start_verified(id, local)
		return
	if not OnlineMusicService.http_service.network_enabled:
		credit.text = "Sense connexió"
		return
	download = HTTPRequest.new()
	add_child(download)
	for child in catalog.get_children():
		if child is Button:
			child.visible = child.text.ends_with(Catalog.TRACKS[id][0])
			child.text = "Cancel·la"
	loading_title = Catalog.TRACKS[id][0]
	last_percent = -1
	credit.text = "Carregant i verificant " + loading_title + "…"
	var stream := await Catalog.fetch(download, id)
	_filter_catalog(search_bar.text)
	if stream == null:
		credit.text += "\nNo s’ha pogut verificar l’àudio. Torna-ho a provar."
		return
	_start_verified(id, stream)

func _start_verified(id: String, stream: AudioStreamMP3) -> void:
	GameState.selected_online_track = null
	GameState.selected_song_source = "verified"
	GameState.selected_song_path = "isrc://" + id
	GameState.song_title = Catalog.TRACKS[id][0] + " · Kevin MacLeod"
	GameState.verified_stream = stream
	song_selected.emit()

func _load_matching_recording(id: String) -> void:
	if not Catalog.TRACKS.has(id) or Catalog.match_recording(GameState.selected_online_track) != id:
		return
	search_debounce_timer.stop()
	OnlineMusicService.clear_results()
	search_bar.text = Catalog.TRACKS[id][0]
	_filter_catalog(search_bar.text)
	_show_library_content()
	get_node("ContentScroll").scroll_vertical = 0
	_select_verified(id)
