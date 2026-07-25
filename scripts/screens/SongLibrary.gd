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

const BUILTIN_SONGS_MANIFEST_PATH := "res://assets/audio/songs/songs_manifest.json"

func _ready() -> void:
	test_song_button.pressed.connect(_on_test_song_pressed)
	import_song_button.pressed.connect(_on_import_song_pressed)
	refresh_library_button.pressed.connect(_on_refresh_library_pressed)
	back_to_home_button.pressed.connect(_on_home_pressed)
	file_dialog.file_selected.connect(_on_file_selected)
	music_nav_button.pressed.connect(_on_music_pressed)
	home_nav_button.pressed.connect(_on_home_pressed)
	profile_nav_button.pressed.connect(_on_profile_pressed)
	shop_nav_button.pressed.connect(_on_shop_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	_refresh_profile_summary()
	_refresh_builtin_songs()
	_refresh_recent_songs()
	_refresh_song_info()
	_highlight_nav_button(music_nav_button)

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
	if title.is_empty():
		title = "Test Song"
	selected_song_info_label.text = "Canco actual: " + title

func _refresh_builtin_songs() -> void:
	for child: Node in builtin_songs_container.get_children():
		builtin_songs_container.remove_child(child)
		child.queue_free()
	var builtin_songs: Array[Dictionary] = _scan_builtin_songs()
	if builtin_songs.is_empty():
		var empty_label: Label = Label.new()
		empty_label.text = "No hi ha cancons incloses al joc.\nPosa fitxers .mp3, .wav o .ogg a assets/audio/songs/ abans d'exportar."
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
		if not path.begins_with("res://") or not _is_supported_audio_file(path.get_file()):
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
		empty_label.text = "Encara no has importat cap canco"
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

func _create_song_row(song_data: Dictionary, target_container: VBoxContainer, pressed_callable: Callable, source_label_text: String) -> void:
	var title: String = str(song_data.get("title", "Canco"))
	var path: String = str(song_data.get("path", ""))
	var cover_path: String = str(song_data.get("cover_path", ""))
	var button: Button = Button.new()
	button.custom_minimum_size = Vector2(0.0, 96.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.text = ""
	button.add_theme_stylebox_override("normal", _make_song_button_style(Color("#171717")))
	button.add_theme_stylebox_override("hover", _make_song_button_style(Color("#2A1747")))
	button.add_theme_stylebox_override("pressed", _make_song_button_style(Color("#7A35FF")))
	button.pressed.connect(pressed_callable)
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 16)
	row.anchor_right = 1.0
	row.anchor_bottom = 1.0
	row.offset_left = 12.0
	row.offset_top = 10.0
	row.offset_right = -12.0
	row.offset_bottom = -10.0
	button.add_child(row)
	row.add_child(_create_cover_preview(cover_path))
	var text_box: VBoxContainer = VBoxContainer.new()
	text_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_box.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(text_box)
	var title_label: Label = Label.new()
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_label.text = title
	title_label.add_theme_color_override("font_color", Color.WHITE)
	title_label.add_theme_font_size_override("font_size", 25)
	title_label.text_overrun_behavior = 3
	text_box.add_child(title_label)
	if not source_label_text.is_empty():
		var source_label: Label = Label.new()
		source_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		source_label.text = source_label_text
		source_label.add_theme_color_override("font_color", Color("#D8C8FF"))
		source_label.add_theme_font_size_override("font_size", 16)
		text_box.add_child(source_label)
	var path_label: Label = Label.new()
	path_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	path_label.text = path
	path_label.add_theme_color_override("font_color", Color(0.62, 0.62, 0.62, 1.0))
	path_label.add_theme_font_size_override("font_size", 17)
	path_label.text_overrun_behavior = 3
	text_box.add_child(path_label)
	target_container.add_child(button)

func _create_cover_preview(cover_path: String) -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(72.0, 72.0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _make_cover_style())
	var texture: Texture2D = _load_cover_texture(cover_path)
	if texture != null:
		var texture_rect: TextureRect = TextureRect.new()
		texture_rect.custom_minimum_size = Vector2(72.0, 72.0)
		texture_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		texture_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		texture_rect.texture = texture
		panel.add_child(texture_rect)
		return panel
	var placeholder: Label = Label.new()
	placeholder.custom_minimum_size = Vector2(72.0, 72.0)
	placeholder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	placeholder.text = "♪"
	placeholder.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	placeholder.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	placeholder.add_theme_color_override("font_color", Color("#D8C8FF"))
	placeholder.add_theme_font_size_override("font_size", 34)
	panel.add_child(placeholder)
	return panel

func _load_cover_texture(cover_path: String) -> Texture2D:
	var clean_cover_path: String = cover_path.strip_edges()
	if clean_cover_path.is_empty():
		return null
	if not FileAccess.file_exists(clean_cover_path):
		return null
	var image: Image = Image.new()
	if image.load(clean_cover_path) != OK:
		return null
	return ImageTexture.create_from_image(image)

func _make_cover_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color("#24133D")
	style.corner_radius_top_left = 10
	style.corner_radius_top_right = 10
	style.corner_radius_bottom_right = 10
	style.corner_radius_bottom_left = 10
	return style

func _make_song_button_style(color: Color) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = color
	style.corner_radius_top_left = 14
	style.corner_radius_top_right = 14
	style.corner_radius_bottom_right = 14
	style.corner_radius_bottom_left = 14
	style.content_margin_left = 18.0
	style.content_margin_top = 10.0
	style.content_margin_right = 18.0
	style.content_margin_bottom = 10.0
	return style

func _highlight_nav_button(button: Button) -> void:
	var active_style: StyleBoxFlat = StyleBoxFlat.new()
	active_style.bg_color = Color("#7A35FF")
	active_style.corner_radius_top_left = 18
	active_style.corner_radius_top_right = 18
	active_style.corner_radius_bottom_right = 18
	active_style.corner_radius_bottom_left = 18
	button.add_theme_stylebox_override("normal", active_style)
	button.add_theme_stylebox_override("hover", active_style)
	button.add_theme_stylebox_override("pressed", active_style)

func _select_song(title: String, path: String) -> void:
	GameState.song_title = title
	GameState.selected_song_path = path
	info_label.text = "Tria o importa una canco"
	_refresh_song_info()

func _on_test_song_pressed() -> void:
	_select_song("Test Song", "res://assets/audio/test_song.ogg")
	song_selected.emit()

func _on_import_song_pressed() -> void:
	file_dialog.popup_centered_ratio(0.8)

func _on_file_selected(path: String) -> void:
	var title: String = path.get_file()
	_select_song(title, path)
	var cover_path: String = AudioMetadataExtractor.extract_cover_to_cache(path)
	_save_selected_song_to_recent(cover_path)
	_refresh_recent_songs()
	print("Canco seleccionada: ", GameState.selected_song_path)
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
	_save_selected_song_to_recent(cover_path)
	_refresh_recent_songs()
	print("Canco seleccionada: ", GameState.selected_song_path)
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
	print("Canco seleccionada: ", GameState.selected_song_path)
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
