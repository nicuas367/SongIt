class_name OnlineSongCard
extends Button

signal track_pressed(track: OnlineTrack)
var track: OnlineTrack
var cover: TextureRect
var _cover_requested: bool = false

func setup(value: OnlineTrack) -> void:
	track = value
	theme = SongItTheme.get_theme()
	SongItTheme.button(self, false, 146, true)
	tooltip_text = "%s · %s" % [track.title, track.get_display_artist()]
	var row := HBoxContainer.new()
	add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 22
	row.offset_right = -22
	row.offset_top = 14
	row.offset_bottom = -14
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover = SongItTheme.cover("", 104)
	row.add_child(cover)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 3)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(words)
	words.add_child(SongItTheme.text(track.title, 30))
	words.add_child(SongItTheme.text(track.get_display_artist(), 25, SongItTheme.SECONDARY))
	var details := track.album
	if track.duration_seconds > 0.0:
		details += (" · " if not details.is_empty() else "") + _duration(track.duration_seconds)
	words.add_child(SongItTheme.text(details if not details.is_empty() else "Cançó online", 21, SongItTheme.MUTED))
	var badge := SongItTheme.text("Online", 22, SongItTheme.PURPLE_LIGHT)
	badge.size_flags_horizontal = Control.SIZE_SHRINK_END
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.autowrap_mode = TextServer.AUTOWRAP_OFF
	var source := HBoxContainer.new()
	source.add_theme_constant_override("separation", 7)
	source.size_flags_horizontal = Control.SIZE_SHRINK_END
	source.add_child(SongItTheme.icon_view("music/online.svg", 25, SongItTheme.PURPLE_LIGHT))
	source.add_child(badge)
	row.add_child(source)
	row.minimum_size_changed.connect(func(): custom_minimum_size.y = maxf(146, row.get_combined_minimum_size().y + 28))
	pressed.connect(func(): track_pressed.emit(track))
	OnlineMusicService.cover_cache.cover_ready.connect(_on_cover_ready)

func request_cover_if_needed() -> void:
	if _cover_requested or track == null or track.cover_url.is_empty():
		return
	_cover_requested = true
	var path := OnlineMusicService.request_cover(track.cover_url)
	if not path.is_empty():
		_set_cover(path)

func _on_cover_ready(url: String, path: String) -> void:
	if track != null and url == track.cover_url and not path.is_empty():
		_set_cover(path)

func _set_cover(path: String) -> void:
	var image := Image.load_from_file(path)
	if image == null or image.is_empty():
		return
	cover.texture = ImageTexture.create_from_image(image)
	cover.material = null

func _duration(seconds: float) -> String:
	return "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]

func _exit_tree() -> void:
	if OnlineMusicService != null and OnlineMusicService.cover_cache != null and OnlineMusicService.cover_cache.cover_ready.is_connected(_on_cover_ready):
		OnlineMusicService.cover_cache.cover_ready.disconnect(_on_cover_ready)
