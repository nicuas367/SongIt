extends Control

signal results_requested
signal main_menu_requested
signal restart_requested

@onready var audio_player: AudioStreamPlayer = $AudioPlayer
@onready var notes_layer: Node2D = $NotesLayer
@onready var score_label: Label = $UI/TopBar/ScoreLabel
@onready var combo_label: Label = $UI/TopBar/ComboLabel
@onready var lives_label: Label = $UI/TopBar/LivesLabel
@onready var feedback_label: Label = $UI/FeedbackLabel
@onready var pause_button: Button = $UI/PauseButton
@onready var progress_bar: ProgressBar = $UI/ProgressBar
@onready var song_info_label: Label = $UI/SongInfoLabel
@onready var pause_overlay: Control = $UI/PauseOverlay
@onready var resume_button: Button = $UI/PauseOverlay/CenterContainer/PanelContainer/VBoxContainer/ResumeButton
@onready var restart_button: Button = $UI/PauseOverlay/CenterContainer/PanelContainer/VBoxContainer/RestartButton
@onready var exit_to_menu_button: Button = $UI/PauseOverlay/CenterContainer/PanelContainer/VBoxContainer/ExitToMenuButton

const RHYTHM_NOTE_SCENE: PackedScene = preload("res://scenes/gameplay/RhythmNote.tscn")
const HIT_EFFECT_SCENE: PackedScene = preload("res://scenes/gameplay/HitEffect.tscn")
const PERFECT_COLOR: Color = SongItTheme.PERFECT
const GOOD_COLOR: Color = SongItTheme.GOOD
const MISS_COLOR: Color = SongItTheme.MISS

var song_map: Array[NoteData] = []
var active_notes: Array[RhythmNote] = []
var note_index: int = 0
var score: int = 0
var combo: int = 0
var max_combo: int = 0
var lives: int = 3
var perfect_count: int = 0
var good_count: int = 0
var miss_count: int = 0
var active_hold_note: RhythmNote = null
var active_hold_pointer_id: int = -1
var active_double_note: RhythmNote = null
var active_drag_note: RhythmNote = null
var active_drag_pointer_id: int = -1
var approach_time: float = 1.2
var song_time: float = 0.0
var timing_offset_seconds: float = 0.0
var is_playing: bool = false
var is_game_over: bool = false
var has_audio: bool = false
var stopped_frames := 0
var song_length: float = 45.0
var equipped_note_color: Color = Color("#7A35FF")
var feedback_tween: Tween = null
var feedback_shake_tween: Tween = null
var lives_tween: Tween = null
var is_paused: bool = false
var analysis_job: MusicAnalysisJob = null
var is_preparing: bool = false
var preparation_frame_shown: bool = false
var is_counting_down: bool = false
const VideoClock = preload("res://scripts/music/EmbeddedClock.gd")
var video_clock: VideoClock
var video_time := 0.0
var video_wait := 0.0
var video_sample := ""
var field_top := 280.0

func _ready() -> void:
	set_process_input(true)
	pause_button.pressed.connect(_on_pause_pressed)
	resume_button.pressed.connect(_on_resume_pressed)
	restart_button.pressed.connect(_on_restart_pressed)
	exit_to_menu_button.pressed.connect(_on_exit_to_menu_pressed)
	audio_player.finished.connect(_finish_song)
	_prepare_game()
	CoreScreens.gameplay(self)
	if video_clock != null:
		var offset := get_viewport_rect().size.y * 0.35
		field_top += offset
		$UI/TopBar.position.y += offset
		pause_button.position.y += offset
		feedback_label.text = "Prem ▶ al vídeo · Notes de SONG IT"

func _sync_video(delta: float) -> void:
	var sample := video_clock.poll()
	video_wait += delta
	if sample.begins_with("error:") or (video_wait > 45.0 and not sample.begins_with("clock:2:") and not sample.begins_with("clock:-1:") and not sample.begins_with("clock:5:")):
		print("Video unavailable: ", sample.left(32))
		_abort_audio()
		return
	if not sample.begins_with("clock:") or sample == video_sample:
		return
	video_sample = sample
	video_wait = 0.0
	var parts := sample.split(":")
	if parts.size() != 4:
		return
	var state := parts[1].to_int()
	var current := parts[2].to_float()
	var duration := parts[3].to_float()
	if state == 0:
		if absf(duration - song_length) > 2.0 or video_time < duration - 1.0 or note_index < song_map.size():
			_abort_audio()
			return
		song_length = duration
		_finish_song()
		return
	is_playing = state == 1
	if not is_playing:
		return
	if absf(duration - song_length) > 2.0 or current - video_time > 2.0 or current < video_time - 0.5:
		_abort_audio()
		return
	if video_time == 0.0:
		feedback_label.text = ""
	video_time = current
	song_time = maxf(0, current + timing_offset_seconds)
	progress_bar.value = current / song_length
	_spawn_due_notes()
	_update_active_notes()

func _process(_delta: float) -> void:
	if video_clock != null:
		if not is_paused and not is_game_over:
			_sync_video(_delta)
		return
	if is_preparing:
		if is_counting_down:
			return
		if not preparation_frame_shown:
			preparation_frame_shown = true
			return
		if analysis_job == null:
			analysis_job = MusicAnalysisJob.new()
			analysis_job.begin(audio_player.stream, song_length, GameState.selected_song_path)
		if analysis_job.step():
			if GameState.selected_song_source == "verified" and analysis_job.result == null:
				_abort_audio()
				return
			_generate_song_map(analysis_job.result)
			analysis_job = null
			is_counting_down = true
			_begin_countdown()
		return
	if is_paused or not is_playing or is_game_over:
		return
	if has_audio and audio_player.playing:
		stopped_frames = 0
		var playback_time: float = audio_player.get_playback_position()
		playback_time += AudioServer.get_time_since_last_mix()
		playback_time -= AudioServer.get_output_latency()
		playback_time = maxf(playback_time, 0.0)
		song_time = playback_time + timing_offset_seconds
		song_time = maxf(song_time, 0.0)
		if song_length > 0.0:
			progress_bar.value = clampf(playback_time / song_length, 0.0, 1.0)
	else:
		# AudioStreamPlayer can report stopped one frame before emitting finished.
		stopped_frames += 1
		if stopped_frames > 3:
			_abort_audio()
		return
	_spawn_due_notes()
	_update_active_notes()
	pause_button.disabled = _has_active_action()

func _input(event: InputEvent) -> void:
	if is_game_over or is_preparing:
		return
	if event is InputEventKey:
		if event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
			if is_paused:
				_resume_game()
			else:
				_pause_game()
			get_viewport().set_input_as_handled()
			return
	if _is_pointer_event_over_ui(event):
		return
	if is_paused or not is_playing:
		return
	if event is InputEventScreenDrag:
		_update_active_drag(event.position, event.index)
		return
	if event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		_update_active_drag(event.position, -1)
		return
	var press_position: Vector2 = Vector2.ZERO
	var pointer_id: int = -1
	var is_input_event: bool = false
	var is_pressed: bool = false
	if event is InputEventScreenTouch:
		press_position = event.position
		pointer_id = event.index
		is_input_event = true
		is_pressed = event.pressed
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			press_position = event.position
			is_input_event = true
			is_pressed = event.pressed
	if not is_input_event:
		return
	if is_pressed:
		if active_drag_note != null and is_instance_valid(active_drag_note):
			return
		if active_double_note != null and is_instance_valid(active_double_note):
			if active_double_note.global_position.distance_to(press_position) <= active_double_note.hit_radius:
				active_double_note.judge_press()
			return
		if active_hold_note != null and is_instance_valid(active_hold_note):
			return
		active_double_note = null
		_try_press_note_at_position(press_position, pointer_id)
	else:
		if active_drag_note != null and is_instance_valid(active_drag_note):
			_try_release_drag(press_position, pointer_id)
		else:
			_try_release_hold(pointer_id)

func _try_press_note_at_position(press_position: Vector2, pointer_id: int) -> void:
	var best_note: RhythmNote = null
	var best_distance: float = 999999.0
	for note: RhythmNote in active_notes:
		if not is_instance_valid(note) or note.is_queued_for_deletion():
			continue
		if absf(song_time - note.target_time) > note.good_window:
			continue
		var distance: float = note.global_position.distance_to(press_position)
		if distance <= note.hit_radius and distance < best_distance:
			best_distance = distance
			best_note = note
	if best_note != null:
		match best_note.note_type:
			"drag":
				if best_note.start_drag(song_time, press_position):
					active_drag_note = best_note
					active_drag_pointer_id = pointer_id
			"hold":
				active_hold_note = best_note
				active_hold_pointer_id = pointer_id
				best_note.start_hold(song_time)
			"double":
				active_double_note = best_note
				best_note.judge_press()
			_:
				best_note.judge_press()

func _update_active_drag(pointer_position: Vector2, pointer_id: int) -> void:
	if active_drag_note == null or not is_instance_valid(active_drag_note):
		active_drag_note = null
		active_drag_pointer_id = -1
		return
	if active_drag_pointer_id != -1 and pointer_id != active_drag_pointer_id:
		return
	var drag_note: RhythmNote = active_drag_note
	drag_note.update_drag(song_time, pointer_position)
	if active_drag_note == drag_note and drag_note.was_judged:
		active_drag_note = null
		active_drag_pointer_id = -1

func _try_release_drag(pointer_position: Vector2, pointer_id: int) -> void:
	if active_drag_pointer_id != -1 and pointer_id != active_drag_pointer_id:
		return
	if active_drag_note != null and is_instance_valid(active_drag_note):
		active_drag_note.release_drag(song_time, pointer_position)
	active_drag_note = null
	active_drag_pointer_id = -1

func _try_release_hold(pointer_id: int) -> void:
	if active_hold_pointer_id != -1 and pointer_id != active_hold_pointer_id:
		return
	if active_hold_note != null and is_instance_valid(active_hold_note):
		active_hold_note.release_hold(song_time)
	active_hold_note = null
	active_hold_pointer_id = -1

func _prepare_game() -> void:
	GameState.reset_run()
	score = 0
	combo = 0
	max_combo = 0
	lives = 3
	perfect_count = 0
	good_count = 0
	miss_count = 0
	active_hold_note = null
	active_hold_pointer_id = -1
	active_double_note = null
	active_drag_note = null
	active_drag_pointer_id = -1
	note_index = 0
	song_time = 0.0
	is_game_over = false
	is_paused = false
	pause_overlay.visible = false
	_load_timing_offset()
	_load_equipped_note_color()
	progress_bar.value = 0.0
	song_info_label.text = GameState.song_title + " · " + GameState.difficulty
	if GameState.selected_song_source == "embedded" and Engine.has_singleton("AndroidRuntime"):
		var path := GameState.selected_song_path
		var track := VideoClock.recording(path)
		if track.is_empty():
			_abort_audio()
			return
		song_length = track.seconds
		_apply_difficulty_settings()
		_update_ui()
		song_map = VideoClock.make_map(GameState.difficulty, path)
		if song_map.is_empty():
			_abort_audio()
			return
		print("SONG IT video map ", song_map.size())
		video_clock = VideoClock.new()
		video_clock.open(int(DisplayServer.window_get_size().y * 0.34), path)
		return
	_load_audio()
	if not has_audio:
		_abort_audio()
		return
	_detect_song_length()
	_apply_difficulty_settings()
	_update_ui()
	is_preparing = true
	is_counting_down = false
	preparation_frame_shown = false
	pause_button.disabled = true
	feedback_label.text = "Analitzant cançó…"
	feedback_label.modulate = Color.WHITE

func _load_equipped_note_color() -> void:
	equipped_note_color = Color("#7A35FF")
	if SaveManager.profile != null:
		equipped_note_color = CosmeticCatalog.get_note_color_value(SaveManager.profile.equipped_note_color)

func _load_timing_offset() -> void:
	timing_offset_seconds = 0.0
	if SaveManager.profile != null:
		timing_offset_seconds = SaveManager.profile.get_audio_offset_seconds()

func _abort_audio() -> void:
	if video_clock != null:
		video_clock.close()
		print("Video interrupted at ", video_time, " of ", song_length, " sample=", video_sample.left(60))
	is_preparing = false
	is_playing = false
	is_game_over = true
	audio_player.stop()
	feedback_label.text = "Àudio no disponible"
	pause_button.disabled = true
	await get_tree().create_timer(1.5).timeout
	main_menu_requested.emit()

func _load_audio() -> void:
	audio_player.stream = _load_selected_audio()
	has_audio = audio_player.stream != null and audio_player.stream.get_length() > 0.0

func _detect_song_length() -> void:
	song_length = 45.0
	if audio_player.stream != null:
		var detected_length: float = audio_player.stream.get_length()
		if detected_length > 0.0:
			song_length = detected_length
	print("Durada cançó: ", song_length)

func _generate_song_map(analysis: AudioAnalysisResult = null) -> void:
	song_map = SongMap.create_musical_map(analysis, song_length, GameState.difficulty,
		GameState.selected_song_path, GameState.song_title)
	print("Notes generades: ", song_map.size())

func _exit_tree() -> void:
	if video_clock != null:
		video_clock.close()
	if analysis_job != null:
		analysis_job.cancel()

func _load_selected_audio() -> AudioStream:
	var selected_path: String = GameState.selected_song_path.strip_edges()
	if GameState.selected_song_source == "verified":
		if GameState.verified_stream == null or not selected_path.begins_with("isrc://"):
			return null
		return preload("res://scripts/music/VerifiedCatalog.gd").decode(
			selected_path.trim_prefix("isrc://"), GameState.verified_stream.data)
	if GameState.selected_song_source == "online":
		return null
	return _load_audio_from_path(selected_path)

func _load_audio_from_path(song_path: String) -> AudioStream:
	if song_path.is_empty():
		return null
	if song_path.begins_with("res://"):
		if not ResourceLoader.exists(song_path, "AudioStream"):
			return null
		var resource: Resource = load(song_path)
		if resource is AudioStream:
			return resource as AudioStream
		return null
	if not FileAccess.file_exists(song_path):
		return null
	var extension: String = song_path.get_extension().to_lower()
	match extension:
		"ogg":
			return AudioStreamOggVorbis.load_from_file(song_path)
		"wav":
			return AudioStreamWAV.load_from_file(song_path)
		"mp3":
			return AudioStreamMP3.load_from_file(song_path)
		_:
			return null

func _start_game() -> void:
	is_playing = true
	if has_audio:
		audio_player.play()

func _begin_countdown() -> void:
	pause_button.disabled = true
	_show_feedback("Preparat")
	await get_tree().create_timer(0.55).timeout
	if is_game_over or not is_inside_tree():
		return
	is_counting_down = false
	is_preparing = false
	pause_button.disabled = false
	_show_feedback("Go")
	_start_game()

func _apply_difficulty_settings() -> void:
	match GameState.difficulty:
		"Practice", "Pràctica", "Fàcil":
			approach_time = 1.5
		"Difícil":
			approach_time = 1.0
		"Expert":
			approach_time = 0.85
		_:
			approach_time = 1.2

func _spawn_due_notes() -> void:
	while note_index < song_map.size():
		var note_data: NoteData = song_map[note_index]
		var spawn_time: float = note_data.time - approach_time
		if song_time < spawn_time:
			break
		_spawn_note(note_data)
		note_index += 1

func _spawn_note(note_data: NoteData) -> void:
	var note: RhythmNote = RHYTHM_NOTE_SCENE.instantiate() as RhythmNote
	var viewport_size: Vector2 = get_viewport_rect().size
	var margin_x: float = 120.0
	var spawn_position: Vector2 = Vector2(
		lerpf(margin_x, viewport_size.x - margin_x, note_data.normalized_position.x),
		lerpf(field_top, viewport_size.y - 240.0, note_data.normalized_position.y)
	)
	var drag_end_position: Vector2 = Vector2.ZERO
	if note_data.note_type == "drag":
		drag_end_position = Vector2(
			lerpf(margin_x, viewport_size.x - margin_x, note_data.drag_end_position.x),
			lerpf(field_top, viewport_size.y - 240.0, note_data.drag_end_position.y)
		)
	note.setup(
		note_data.time,
		spawn_position,
		approach_time,
		equipped_note_color,
		note_data.note_type,
		note_data.duration,
		drag_end_position,
		note_data.drag_duration
	)
	_apply_note_input_settings(note)
	if note_data.note_type == "drag":
		note.drag_tolerance = _get_drag_tolerance(viewport_size)
	notes_layer.add_child(note)
	note.note_hit.connect(_on_note_hit)
	note.note_missed.connect(_on_note_missed)
	active_notes.append(note)

func _update_active_notes() -> void:
	for note: RhythmNote in active_notes.duplicate():
		if not is_instance_valid(note) or note.is_queued_for_deletion():
			if active_hold_note == note:
				active_hold_note = null
				active_hold_pointer_id = -1
			if active_double_note == note:
				active_double_note = null
			if active_drag_note == note:
				active_drag_note = null
				active_drag_pointer_id = -1
			active_notes.erase(note)
			continue
		note.update_note(song_time)

func _on_note_hit(result: String, score_value: int, note: Node) -> void:
	var effect_position: Vector2 = Vector2.ZERO
	if note is Node2D:
		effect_position = (note as Node2D).global_position
	if note is RhythmNote:
		var rhythm_note: RhythmNote = note as RhythmNote
		active_notes.erase(rhythm_note)
		if active_hold_note == rhythm_note:
			active_hold_note = null
			active_hold_pointer_id = -1
		if active_double_note == rhythm_note:
			active_double_note = null
		if active_drag_note == rhythm_note:
			active_drag_note = null
			active_drag_pointer_id = -1
	match result:
		"Perfect":
			_spawn_hit_effect(effect_position, PERFECT_COLOR)
			perfect_count += 1
			_register_success(score_value, result)
		"Good":
			_spawn_hit_effect(effect_position, GOOD_COLOR)
			good_count += 1
			_register_success(score_value, result)
		_:
			_spawn_hit_effect(effect_position, MISS_COLOR)
			_register_miss()

func _on_note_missed(note: Node) -> void:
	var effect_position: Vector2 = Vector2.ZERO
	if note is Node2D:
		effect_position = (note as Node2D).global_position
	if note is RhythmNote:
		var rhythm_note: RhythmNote = note as RhythmNote
		active_notes.erase(rhythm_note)
		if active_hold_note == rhythm_note:
			active_hold_note = null
			active_hold_pointer_id = -1
		if active_double_note == rhythm_note:
			active_double_note = null
		if active_drag_note == rhythm_note:
			active_drag_note = null
			active_drag_pointer_id = -1
	_spawn_hit_effect(effect_position, MISS_COLOR)
	_register_miss()

func _spawn_hit_effect(effect_position: Vector2, color: Color) -> void:
	var effect: HitEffect = HIT_EFFECT_SCENE.instantiate() as HitEffect
	notes_layer.add_child(effect)
	effect.setup(effect_position, color)

func _get_drag_tolerance(viewport_size: Vector2) -> float:
	var base_tolerance: float = clampf(minf(viewport_size.x, viewport_size.y) * 0.07, 65.0, 90.0)
	match GameState.difficulty:
		"Practice", "Pràctica", "Fàcil":
			return minf(base_tolerance + 10.0, 96.0)
		"Expert":
			return maxf(base_tolerance - 5.0, 65.0)
		_:
			return base_tolerance

func _apply_note_input_settings(note: RhythmNote) -> void:
	match GameState.difficulty:
		"Practice", "Pràctica":
			note.perfect_window = 0.13
			note.good_window = 0.28
			note.double_tap_window = 0.38
			note.hit_radius = 118.0
		"Fàcil":
			note.perfect_window = 0.11
			note.good_window = 0.24
			note.double_tap_window = 0.34
			note.hit_radius = 112.0
		"Difícil":
			note.perfect_window = 0.085
			note.good_window = 0.19
			note.double_tap_window = 0.29
			note.hit_radius = 100.0
		"Expert":
			note.perfect_window = 0.075
			note.good_window = 0.17
			note.double_tap_window = 0.26
			note.hit_radius = 96.0
		_:
			note.perfect_window = 0.095
			note.good_window = 0.21
			note.double_tap_window = 0.32
			note.hit_radius = 106.0

func _register_success(base_score: int, label: String) -> void:
	combo += 1
	max_combo = maxi(max_combo, combo)
	var multiplier: int = _get_multiplier()
	score += base_score * multiplier
	_show_feedback(label)
	_update_ui()

func _register_miss() -> void:
	miss_count += 1
	if combo > 0:
		combo = 0
	else:
		lives -= 1
		_animate_lives_loss()
	_show_feedback("Miss")
	_update_ui()
	if lives <= 0:
		_game_over()

func _get_multiplier() -> int:
	if combo >= 50:
		return 4
	if combo >= 25:
		return 3
	if combo >= 10:
		return 2
	return 1

func _update_ui() -> void:
	score_label.text = "PUNTS\n" + str(score)
	combo_label.text = "COMBO\n" + str(combo) + "  ·  ×" + str(_get_multiplier())
	lives_label.text = "● ".repeat(lives) + "○ ".repeat(maxi(3 - lives, 0))

func _show_feedback(text: String) -> void:
	if feedback_tween != null and feedback_tween.is_valid():
		feedback_tween.kill()
	if feedback_shake_tween != null and feedback_shake_tween.is_valid():
		feedback_shake_tween.kill()
	feedback_label.text = text
	feedback_label.pivot_offset = feedback_label.size * 0.5
	var start_scale: float = 1.1
	var feedback_color: Color = GOOD_COLOR
	match text:
		"Perfect":
			start_scale = 1.12
			feedback_color = PERFECT_COLOR
		"Good":
			start_scale = 1.08
			feedback_color = GOOD_COLOR
		"Miss":
			start_scale = 1.06
			feedback_color = MISS_COLOR
		_:
			feedback_color = GOOD_COLOR
	feedback_label.modulate = feedback_color
	feedback_label.scale = Vector2.ONE * start_scale
	feedback_tween = create_tween()
	feedback_tween.set_parallel(true)
	feedback_tween.tween_property(feedback_label, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	feedback_tween.tween_property(feedback_label, "modulate:a", 0.0, 0.45).set_ease(Tween.EASE_IN)
	if text == "Miss":
		var original_position: Vector2 = feedback_label.position
		feedback_shake_tween = create_tween()
		feedback_shake_tween.tween_property(feedback_label, "position", original_position + Vector2(12.0, 0.0), 0.05)
		feedback_shake_tween.tween_property(feedback_label, "position", original_position - Vector2(10.0, 0.0), 0.05)
		feedback_shake_tween.tween_property(feedback_label, "position", original_position + Vector2(6.0, 0.0), 0.05)
		feedback_shake_tween.tween_property(feedback_label, "position", original_position, 0.05)

func _animate_lives_loss() -> void:
	if lives_tween != null and lives_tween.is_valid():
		lives_tween.kill()
	lives_label.pivot_offset = lives_label.size * 0.5
	lives_label.modulate = MISS_COLOR
	lives_label.scale = Vector2.ONE * 1.18
	lives_tween = create_tween()
	lives_tween.set_parallel(true)
	lives_tween.tween_property(lives_label, "scale", Vector2.ONE, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	lives_tween.tween_property(lives_label, "modulate", Color.WHITE, 0.20)

func _game_over() -> void:
	if is_game_over:
		return
	if video_clock != null:
		video_clock.close()
	GameState.song_completed = false
	is_game_over = true
	is_playing = false
	if audio_player.playing:
		audio_player.stop()
	_clear_active_notes()
	_save_results()
	results_requested.emit()

func _finish_song() -> void:
	if not is_game_over and song_time - timing_offset_seconds < song_length - 1.0:
		_abort_audio()
		return
	if is_game_over:
		return
	GameState.song_completed = true
	if video_clock != null:
		video_clock.close()
	is_game_over = true
	is_playing = false
	_clear_active_notes()
	_save_results()
	results_requested.emit()

func _save_results() -> void:
	GameState.score = score
	GameState.max_combo = max_combo
	GameState.perfect_count = perfect_count
	GameState.good_count = good_count
	GameState.miss_count = miss_count
	var total_notes: int = perfect_count + good_count + miss_count
	if total_notes > 0:
		var successful_hits: float = float(perfect_count + good_count)
		GameState.accuracy = successful_hits / float(total_notes) * 100.0
	else:
		GameState.accuracy = 0.0

func _pause_game(force: bool = false) -> void:
	if is_game_over:
		return
	if not force and _has_active_action():
		return
	if video_clock != null:
		video_clock.pause()
	is_paused = true
	is_playing = false
	_cancel_active_drag()
	if has_audio:
		audio_player.stream_paused = true
	pause_overlay.visible = true
	pause_button.text = "Continua"
	_show_feedback("Pausa")

func _resume_game() -> void:
	if is_game_over:
		return
	is_paused = false
	is_playing = true
	if has_audio:
		audio_player.stream_paused = false
	pause_overlay.visible = false
	pause_button.text = "Pausa"
	if video_clock != null:
		is_playing = false
		video_wait = 0.0
		video_sample = ""
		_show_feedback("Prem ▶ al vídeo")
	else:
		_show_feedback("Go")

func _on_pause_pressed() -> void:
	if is_paused:
		_resume_game()
	else:
		_pause_game()

func _on_resume_pressed() -> void:
	_resume_game()

func _on_restart_pressed() -> void:
	if is_game_over:
		return
	is_game_over = true
	is_playing = false
	is_paused = false
	audio_player.stream_paused = false
	audio_player.stop()
	pause_overlay.visible = false
	_clear_active_notes()
	restart_requested.emit()

func _on_exit_to_menu_pressed() -> void:
	if is_game_over:
		return
	is_game_over = true
	is_playing = false
	is_paused = false
	audio_player.stream_paused = false
	audio_player.stop()
	pause_overlay.visible = false
	_clear_active_notes()
	main_menu_requested.emit()

func _clear_active_notes() -> void:
	_cancel_active_drag()
	active_hold_note = null
	active_hold_pointer_id = -1
	active_double_note = null
	for note: RhythmNote in active_notes:
		if is_instance_valid(note):
			note.queue_free()
	active_notes.clear()

func _cancel_active_drag() -> void:
	if active_drag_note != null and is_instance_valid(active_drag_note):
		active_drag_note.cancel_drag()
		active_notes.erase(active_drag_note)
		active_drag_note.queue_free()
	active_drag_note = null
	active_drag_pointer_id = -1

func _has_active_action() -> bool:
	return (active_hold_note != null and is_instance_valid(active_hold_note)) \
		or (active_double_note != null and is_instance_valid(active_double_note)) \
		or (active_drag_note != null and is_instance_valid(active_drag_note))

func _is_pointer_event_over_ui(event: InputEvent) -> bool:
	if pause_overlay.visible:
		return event is InputEventScreenTouch or event is InputEventScreenDrag \
			or event is InputEventMouseButton or event is InputEventMouseMotion
	var pointer_position := Vector2(-1.0, -1.0)
	if event is InputEventScreenTouch:
		pointer_position = event.position
	elif event is InputEventMouseButton:
		pointer_position = event.position
	if pointer_position.x < 0.0:
		return false
	return pause_button.visible and pause_button.get_global_rect().has_point(pointer_position)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_playing and not is_paused:
		_pause_game(true)
