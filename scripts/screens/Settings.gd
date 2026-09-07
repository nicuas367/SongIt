extends Control

signal home_requested
signal library_requested
signal profile_requested
signal shop_requested
signal friends_requested
signal main_menu_requested
signal tutorial_requested

@onready var level_label: Label = $TopBar/HBoxContainer/LevelBox/LevelLabel
@onready var xp_label: Label = $TopBar/HBoxContainer/LevelBox/XpLabel
@onready var songers_label: Label = $TopBar/HBoxContainer/SongersBox/SongersLabel
@onready var settings_button: Button = $TopBar/HBoxContainer/SettingsButton
@onready var calibration_tick_player: AudioStreamPlayer = $CalibrationTickPlayer
@onready var current_offset_label: Label = $MainContent/AudioOffsetPanel/VBoxContainer/CurrentOffsetLabel
@onready var minus_50_button: Button = $MainContent/AudioOffsetPanel/VBoxContainer/ButtonsRow/Minus50Button
@onready var minus_10_button: Button = $MainContent/AudioOffsetPanel/VBoxContainer/ButtonsRow/Minus10Button
@onready var reset_button: Button = $MainContent/AudioOffsetPanel/VBoxContainer/ButtonsRow/ResetButton
@onready var plus_10_button: Button = $MainContent/AudioOffsetPanel/VBoxContainer/ButtonsRow/Plus10Button
@onready var plus_50_button: Button = $MainContent/AudioOffsetPanel/VBoxContainer/ButtonsRow/Plus50Button
@onready var calibration_circle: PanelContainer = $MainContent/CalibrationPanel/VBoxContainer/CircleCenter/CalibrationCircle
@onready var calibration_status_label: Label = $MainContent/CalibrationPanel/VBoxContainer/CalibrationStatusLabel
@onready var calibration_result_label: Label = $MainContent/CalibrationPanel/VBoxContainer/CalibrationResultLabel
@onready var start_calibration_button: Button = $MainContent/CalibrationPanel/VBoxContainer/CalibrationButtonsRow/StartCalibrationButton
@onready var apply_calibration_button: Button = $MainContent/CalibrationPanel/VBoxContainer/CalibrationButtonsRow/ApplyCalibrationButton
@onready var repeat_tutorial_button: Button = $MainContent/RepeatTutorialButton
@onready var shop_nav_button: Button = $BottomNav/HBoxContainer/ShopNavButton
@onready var music_nav_button: Button = $BottomNav/HBoxContainer/MusicNavButton
@onready var home_nav_button: Button = $BottomNav/HBoxContainer/HomeNavButton
@onready var friends_nav_button: Button = $BottomNav/HBoxContainer/FriendsNavButton
@onready var profile_nav_button: Button = $BottomNav/HBoxContainer/ProfileNavButton

const CALIBRATION_TICK_PATH: String = "res://assets/audio/calibration_tick.wav"
const GENERATED_TICK_MIX_RATE: int = 44100
const GENERATED_TICK_DURATION_SECONDS: float = 0.07
const GENERATED_TICK_FREQUENCY: float = 1200.0

var calibration_active: bool = false
var calibration_start_time: float = 0.0
var beat_interval: float = 0.8
var total_calibration_beats: int = 8
var current_beat_index: int = 0
var beat_times: Array[float] = []
var tap_offsets: Array[float] = []
var recommended_offset_ms: int = 0
var calibration_timer: Timer
var calibration_tween: Tween = null

func _ready() -> void:
	set_process_input(true)
	settings_button.pressed.connect(_on_settings_pressed)
	minus_50_button.pressed.connect(_change_offset.bind(-50))
	minus_10_button.pressed.connect(_change_offset.bind(-10))
	reset_button.pressed.connect(_set_offset.bind(0))
	plus_10_button.pressed.connect(_change_offset.bind(10))
	plus_50_button.pressed.connect(_change_offset.bind(50))
	start_calibration_button.pressed.connect(_start_calibration)
	apply_calibration_button.pressed.connect(_apply_calibration_offset)
	repeat_tutorial_button.pressed.connect(_on_repeat_tutorial_pressed)
	shop_nav_button.pressed.connect(_on_shop_pressed)
	music_nav_button.pressed.connect(_on_music_pressed)
	home_nav_button.pressed.connect(_on_home_pressed)
	friends_nav_button.pressed.connect(_on_friends_pressed)
	profile_nav_button.pressed.connect(_on_profile_pressed)
	calibration_timer = Timer.new()
	calibration_timer.one_shot = false
	calibration_timer.wait_time = beat_interval
	calibration_timer.timeout.connect(_on_calibration_beat)
	add_child(calibration_timer)
	_setup_calibration_tick()
	_refresh_top_bar()
	_refresh_offset_label()
	CoreScreens.settings(self)
	_highlight_settings_button()

func _input(event: InputEvent) -> void:
	if not calibration_active:
		return
	var is_tap: bool = false
	if event is InputEventScreenTouch:
		is_tap = event.pressed
	elif event is InputEventMouseButton:
		is_tap = event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if not is_tap or beat_times.is_empty():
		return
	var tap_time: float = Time.get_ticks_msec() / 1000.0 - calibration_start_time
	var nearest_delta: float = 999.0
	for beat_time: float in beat_times:
		var delta: float = tap_time - beat_time
		if absf(delta) < absf(nearest_delta):
			nearest_delta = delta
	tap_offsets.append(nearest_delta)
	if absf(nearest_delta) < 0.05:
		calibration_status_label.text = "Perfecte"
	elif nearest_delta > 0.0:
		calibration_status_label.text = "Una mica tard"
	else:
		calibration_status_label.text = "Una mica aviat"

func _change_offset(delta: int) -> void:
	var current_value: int = 0
	if SaveManager.profile != null:
		current_value = SaveManager.profile.audio_offset_ms
	_set_offset(current_value + delta)

func _set_offset(value: int) -> void:
	if SaveManager.profile == null:
		SaveManager.load_profile()
	if SaveManager.profile == null:
		return
	SaveManager.profile.set_audio_offset_ms(value)
	SaveManager.save_profile()
	_refresh_offset_label()

func _start_calibration() -> void:
	if calibration_timer == null:
		return
	if calibration_tween != null and calibration_tween.is_valid():
		calibration_tween.kill()
	calibration_active = true
	calibration_start_time = Time.get_ticks_msec() / 1000.0
	current_beat_index = 0
	beat_times.clear()
	tap_offsets.clear()
	recommended_offset_ms = 0
	calibration_circle.scale = Vector2.ONE
	calibration_status_label.text = "Prepara't..."
	calibration_result_label.text = ""
	apply_calibration_button.disabled = true
	start_calibration_button.disabled = true
	calibration_timer.wait_time = beat_interval
	calibration_timer.start()

func _on_calibration_beat() -> void:
	if not calibration_active:
		calibration_timer.stop()
		return
	current_beat_index += 1
	var beat_time: float = Time.get_ticks_msec() / 1000.0 - calibration_start_time
	beat_times.append(beat_time)
	_play_calibration_tick()
	calibration_status_label.text = "Toca!"
	_pulse_calibration_circle()
	if current_beat_index >= total_calibration_beats:
		calibration_timer.stop()
		var finish_timer: SceneTreeTimer = get_tree().create_timer(0.35)
		finish_timer.timeout.connect(_finish_calibration)

func _setup_calibration_tick() -> void:
	if ResourceLoader.exists(CALIBRATION_TICK_PATH, "AudioStream"):
		var tick_resource: Resource = load(CALIBRATION_TICK_PATH)
		if tick_resource is AudioStream:
			calibration_tick_player.stream = tick_resource as AudioStream
			print("Calibration tick loaded")
			return
	print("Calibration tick missing: add res://assets/audio/calibration_tick.wav")
	calibration_tick_player.stream = _create_generated_tick_stream()

func _create_generated_tick_stream() -> AudioStreamWAV:
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = GENERATED_TICK_MIX_RATE
	stream.stereo = false
	var sample_count: int = int(float(GENERATED_TICK_MIX_RATE) * GENERATED_TICK_DURATION_SECONDS)
	var tick_data: PackedByteArray = PackedByteArray()
	tick_data.resize(sample_count * 2)
	for sample_index: int in range(sample_count):
		var progress: float = float(sample_index) / float(sample_count)
		var envelope: float = 1.0 - progress
		var phase: float = TAU * GENERATED_TICK_FREQUENCY * float(sample_index) / float(GENERATED_TICK_MIX_RATE)
		var sample_value: int = int(sin(phase) * envelope * 24000.0)
		tick_data.encode_s16(sample_index * 2, sample_value)
	stream.data = tick_data
	return stream

func _play_calibration_tick() -> void:
	if calibration_tick_player.stream != null:
		calibration_tick_player.stop()
		calibration_tick_player.play()
	print("Calibration beat played")

func _pulse_calibration_circle() -> void:
	if calibration_tween != null and calibration_tween.is_valid():
		calibration_tween.kill()
	calibration_circle.scale = Vector2.ONE
	calibration_circle.modulate = SongItTheme.PURPLE
	calibration_tween = create_tween()
	calibration_tween.tween_property(calibration_circle, "scale", Vector2.ONE * 1.35, 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	calibration_tween.tween_property(calibration_circle, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)

func _finish_calibration() -> void:
	calibration_active = false
	start_calibration_button.disabled = false
	calibration_circle.scale = Vector2.ONE
	if tap_offsets.is_empty():
		calibration_status_label.text = "Prova acabada"
		calibration_result_label.text = "No s'han detectat tocs."
		apply_calibration_button.disabled = true
		return
	var offset_sum: float = 0.0
	for offset_seconds: float in tap_offsets:
		offset_sum += offset_seconds
	var average_offset: float = offset_sum / float(tap_offsets.size())
	# Si el calibratge sembla invertir-se, canviar signe aquí.
	recommended_offset_ms = clampi(int(round(average_offset * 1000.0)), -300, 300)
	calibration_status_label.text = "Prova acabada"
	calibration_result_label.text = "Offset recomanat: " + str(recommended_offset_ms) + " ms"
	apply_calibration_button.disabled = false

func _apply_calibration_offset() -> void:
	_set_offset(recommended_offset_ms)
	calibration_status_label.text = "Offset aplicat"
	apply_calibration_button.disabled = true

func _refresh_offset_label() -> void:
	var offset_ms: int = 0
	if SaveManager.profile != null:
		offset_ms = SaveManager.profile.audio_offset_ms
	current_offset_label.text = "Offset: " + str(offset_ms) + " ms"

func _refresh_top_bar() -> void:
	if SaveManager.profile == null:
		level_label.text = "Nivell 1"
		xp_label.text = "XP: 0 / 100"
		songers_label.text = "0 Songers"
		return
	var profile: PlayerProfile = SaveManager.profile
	level_label.text = "Nivell " + str(profile.level)
	xp_label.text = "XP: %s / %s" % [profile.get_current_level_xp(), profile.get_xp_for_next_level()]
	songers_label.text = str(profile.total_songers) + " Songers"

func _highlight_settings_button() -> void:
	var active_style: StyleBoxFlat = StyleBoxFlat.new()
	active_style.bg_color = SongItTheme.PURPLE
	active_style.border_width_left = 2
	active_style.border_width_top = 2
	active_style.border_width_right = 2
	active_style.border_width_bottom = 2
	active_style.border_color = SongItTheme.PURPLE_LIGHT
	active_style.corner_radius_top_left = 20
	active_style.corner_radius_top_right = 20
	active_style.corner_radius_bottom_right = 20
	active_style.corner_radius_bottom_left = 20
	settings_button.add_theme_stylebox_override("normal", active_style)
	settings_button.add_theme_stylebox_override("hover", active_style)
	settings_button.add_theme_stylebox_override("pressed", active_style)

func _on_settings_pressed() -> void:
	_refresh_top_bar()
	_refresh_offset_label()

func _on_shop_pressed() -> void:
	shop_requested.emit()

func _on_music_pressed() -> void:
	library_requested.emit()

func _on_home_pressed() -> void:
	home_requested.emit()

func _on_friends_pressed() -> void:
	friends_requested.emit()

func _on_profile_pressed() -> void:
	profile_requested.emit()

func _on_repeat_tutorial_pressed() -> void:
	GameState.is_tutorial_mode = true
	GameState.tutorial_step = 0
	tutorial_requested.emit()
