class_name OnlineTrackDetail
extends Control

signal closed
signal recording_requested(id: String)
signal personal_file_requested
const Catalog = preload("res://scripts/music/VerifiedCatalog.gd")
@onready var cover: TextureRect = $Backdrop/Center/Panel/Content/Cover
@onready var title_label: Label = $Backdrop/Center/Panel/Content/TitleLabel
@onready var artist_label: Label = $Backdrop/Center/Panel/Content/ArtistLabel
@onready var album_label: Label = $Backdrop/Center/Panel/Content/AlbumLabel
@onready var duration_label: Label = $Backdrop/Center/Panel/Content/DurationLabel
@onready var close_button: Button = $Backdrop/Center/Panel/Content/CloseButton
var track: OnlineTrack
@onready var info_label: Label = $Backdrop/Center/Panel/Content/InfoLabel
@onready var prepare_button: Button = $Backdrop/Center/Panel/Content/PrepareButton

func _ready() -> void:
	$Backdrop/Center/Panel.theme = SongItTheme.get_theme()
	$Backdrop/Center/Panel.add_theme_stylebox_override("panel", SongItTheme.box(SongItTheme.PANEL, 22, SongItTheme.PURPLE_LIGHT))
	for label: Label in [title_label, artist_label, album_label, duration_label]:
		SongItTheme.label(label, 28, SongItTheme.SECONDARY, true)
	SongItTheme.label(title_label, 42, SongItTheme.WHITE, true)
	SongItTheme.label(artist_label, 32, SongItTheme.PURPLE_LIGHT, true)
	SongItTheme.label($Backdrop/Center/Panel/Content/BadgeLabel, 23, SongItTheme.PURPLE_LIGHT, true)
	SongItTheme.label($Backdrop/Center/Panel/Content/InfoLabel, 25, SongItTheme.SECONDARY, true)
	SongItTheme.button($Backdrop/Center/Panel/Content/PrepareButton, false, 96)
	SongItTheme.button(close_button, false, 96)
	SongItTheme.button_icon(prepare_button, "system/play.svg", 32)
	SongItTheme.button_icon(close_button, "system/back.svg", 32)
	close_button.pressed.connect(hide_detail)
	prepare_button.pressed.connect(_on_prepare_pressed)
	var personal := Button.new()
	prepare_button.get_parent().add_child(personal)
	personal.get_parent().move_child(personal, close_button.get_index())
	SongItTheme.button(personal, false, 96)
	personal.text = "Juga amb un fitxer propi"
	personal.pressed.connect(func(): personal_file_requested.emit())
	OnlineMusicService.cover_cache.cover_ready.connect(_on_cover_ready)

func show_track(value: OnlineTrack) -> void:
	var recording_id := Catalog.match_recording(value)
	prepare_button.disabled = recording_id.is_empty()
	prepare_button.text = "Sense font verificada" if recording_id.is_empty() else "Carrega la gravació"
	info_label.text = "Només metadades" if recording_id.is_empty() else "Incompetech · CC BY 4.0 · " + recording_id
	track = value
	title_label.text = track.title
	artist_label.text = track.get_display_artist()
	album_label.text = track.album if not track.album.is_empty() else "Àlbum no disponible"
	duration_label.text = _duration(track.duration_seconds) if track.duration_seconds > 0.0 else "Durada no disponible"
	cover.texture = SongItTheme.icon_texture("music/song.svg")
	SongItTheme.tint_icon(cover, SongItTheme.PURPLE_LIGHT)
	show()
	move_to_front()
	var path := OnlineMusicService.request_cover(track.cover_url)
	if not path.is_empty():
		_set_cover(path)

func hide_detail() -> void:
	hide()
	closed.emit()

func _on_prepare_pressed() -> void:
	var recording_id := Catalog.match_recording(track)
	if recording_id.is_empty() or not visible:
		return
	hide_detail()
	recording_requested.emit(recording_id)

func _on_cover_ready(url: String, path: String) -> void:
	if track != null and url == track.cover_url and not path.is_empty():
		_set_cover(path)

func _set_cover(path: String) -> void:
	var image := Image.load_from_file(path)
	if image != null and not image.is_empty():
		cover.texture = ImageTexture.create_from_image(image)
		cover.material = null

func _duration(seconds: float) -> String:
	return "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]
