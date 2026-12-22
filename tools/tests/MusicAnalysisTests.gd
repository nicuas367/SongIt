extends Node

var failures: int = 0

func check(value: bool, message: String) -> void:
	if not value:
		failures += 1
		push_error("TEST: " + message)

func _ready() -> void:
	call_deferred("run")

func fixture(kind: String) -> AudioAnalysisResult:
	var values: Array[float] = []
	for index: int in range(1600):
		var time: float = index * 0.075
		var amplitude: float = 0.2
		var period: float = 1.5
		if kind == "intense" or (kind == "transition" and time >= 60.0):
			amplitude = 0.85
			period = 0.5
		var pulse: float = maxf(0.0, 1.0 - fmod(time, period) / 0.15)
		var energy: float = amplitude * (0.15 + pulse * 0.85)
		if kind == "intro" and time < 8.0: energy = 0.0
		if kind == "silent": energy = 0.0
		values.append(energy)
	return AudioEnergyAnalyzer.analyze_energy(values, 120.0)

func fingerprint(notes: Array[NoteData]) -> String:
	var data: Array = []
	for note: NoteData in notes:
		data.append([note.time, str(note.normalized_position), note.note_type, note.duration, str(note.drag_end_position), note.drag_duration])
	return JSON.stringify(data)

func validate_locks(notes: Array[NoteData], difficulty: String) -> void:
	for note: NoteData in notes:
		var others: Array[NoteData] = notes.duplicate()
		others.erase(note)
		var duration: float = note.drag_duration if note.note_type == "drag" else note.duration
		check(SongMap._is_target_time_valid(note.time, note.note_type, duration, others, difficulty), "Input lock " + note.note_type)

func run() -> void:
	if not OS.get_user_data_dir().ends_with("SongItAnalysisTests"):
		push_error("Tests require isolated SongItAnalysisTests user directory; no reset performed")
		get_tree().quit(2)
		return
	check(SaveManager.reset_all_local_data(), "Initial isolated reset failed")
	var calm: AudioAnalysisResult = fixture("calm")
	var intense: AudioAnalysisResult = fixture("intense")
	var calm_map: Array[NoteData] = SongMap.create_musical_map(calm, 120.0, "Normal", "calm")
	var intense_map: Array[NoteData] = SongMap.create_musical_map(intense, 120.0, "Normal", "intense")
	print("DENSITIES calm=", calm_map.size(), " intense=", intense_map.size())
	check(intense_map.size() > calm_map.size(), "Intense must be denser than calm")
	var intro: AudioAnalysisResult = fixture("intro")
	var intro_map: Array[NoteData] = SongMap.create_musical_map(intro, 120.0, "Expert", "intro")
	for note: NoteData in intro_map:
		check(note.time >= 8.0, "Silent intro populated")
	check(SongMap.create_musical_map(fixture("silent"), 120.0, "Expert", "silent").is_empty(), "Silent audio must remain empty")
	var transition: AudioAnalysisResult = fixture("transition")
	var transition_map: Array[NoteData] = SongMap.create_musical_map(transition, 120.0, "Normal", "transition")
	var before: int = 0
	var after: int = 0
	for note: NoteData in transition_map:
		if note.time < 60.0: before += 1
		else: after += 1
	print("TRANSITION before=", before, " after=", after)
	check(after > before, "Energy transition must increase density")
	check(not transition.energy_rises.is_empty(), "Energy rises missing")
	var normal: Array[NoteData] = SongMap.create_musical_map(intense, 120.0, "Normal", "same")
	var expert: Array[NoteData] = SongMap.create_musical_map(intense, 120.0, "Expert", "same")
	check(expert.size() > normal.size(), "Expert must be denser")
	check(fingerprint(expert) == fingerprint(SongMap.create_musical_map(intense, 120.0, "Expert", "same")), "Determinism failed")
	for difficulty: String in ["Practice", "Fàcil", "Normal", "Difícil", "Expert"]:
		for seed: int in range(3):
			var notes: Array[NoteData] = SongMap.create_musical_map(transition, 120.0, difficulty, str(seed))
			validate_locks(notes, difficulty)
	validate_locks(expert, "Expert")
	check(not SongMap.create_musical_map(null, 120.0, "Normal", "fallback").is_empty(), "Fallback not playable")
	check(SongMap._snap_to_nearest_grid(1.37, 0.5, 2, 0.08) == 1.37, "Distant accent snapped")
	check(is_equal_approx(SongMap._snap_to_nearest_grid(1.48, 0.5, 2, 0.08), 1.5), "Near accent not snapped")
	check(AudioAnalysisResult.from_dictionary(intense.to_dictionary()) != null, "Analysis serialization failed")
	check(AudioAnalysisResult.from_dictionary({"duration": "bad"}) == null, "Invalid cache accepted")
	await test_decode_cache_and_reset()
	await test_gameplay()
	await test_profile_and_screens()
	print("MUSIC_ANALYSIS_TESTS: ", "PASS" if failures == 0 else "FAIL", " failures=", failures)
	get_tree().quit(0 if failures == 0 else 1)

func finish_job(job: MusicAnalysisJob) -> void:
	while not job.step():
		await get_tree().process_frame

func test_decode_cache_and_reset() -> void:
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.mix_rate = 22050
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(22050 * 12 * 2)
	for frame: int in range(22050 * 12):
		var time: float = frame / 22050.0
		var envelope: float = 0.0 if time < 2.0 else (0.15 + 0.7 * maxf(0.0, 1.0 - fmod(time, 0.5) / 0.15))
		bytes.encode_s16(frame * 2, int(sin(time * TAU * 330.0) * envelope * 32000))
	wav.data = bytes
	wav.save_to_wav("user://test.wav")
	var job: MusicAnalysisJob = MusicAnalysisJob.new()
	job.begin(wav, 12.0, "user://test.wav")
	await finish_job(job)
	check(job.result != null, "WAV decoding unavailable")
	if job.result != null:
		check(job.result.is_silent(1.0) and not job.result.is_silent(4.0), "Decoded timing or energy incorrect")
		check(absf(job.result.estimated_bpm - 120.0) < 15.0, "PCM BPM detection failed")
	var key: String = job.cache_key
	var cached: MusicAnalysisJob = MusicAnalysisJob.new()
	cached.begin(wav, 12.0, "user://test.wav")
	check(cached.cache_hit, "Cache not reused")
	if job.result != null and cached.result != null:
		check(fingerprint(SongMap.create_musical_map(job.result, 12.0, "Normal", "wav")) == fingerprint(SongMap.create_musical_map(cached.result, 12.0, "Normal", "wav")), "Cache changes map")
	var corrupt: FileAccess = FileAccess.open(MusicAnalysisJob.CACHE_PATH.path_join(key + ".json"), FileAccess.WRITE)
	if corrupt == null:
		check(false, "Cache file unavailable")
		return
	corrupt.store_string("{broken")
	corrupt.close()
	var repaired: MusicAnalysisJob = MusicAnalysisJob.new()
	repaired.begin(wav, 12.0, "user://test.wav")
	check(not repaired.cache_hit, "Corrupt cache accepted")
	await finish_job(repaired)
	var changed: FileAccess = FileAccess.open("user://test.wav", FileAccess.READ_WRITE)
	changed.seek_end()
	changed.store_8(0)
	changed.close()
	check(MusicAnalysisJob.make_cache_key(wav, "user://test.wav", 12.0) != key, "File size invalidation failed")
	var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/audio/songs/songs_manifest.json"))
	var songs: Array = manifest.songs if manifest is Dictionary else manifest
	check(songs.size() == 58, "Builtin song count changed")
	for song: Dictionary in songs:
		var audio: AudioStream = load(str(song.path)) as AudioStream
		check(audio != null and audio.get_length() > 0.0, "Builtin audio cannot load " + str(song.path))
	print("BUILTIN_RESOURCES: ", songs.size(), " loaded")
	var paths: Array[String] = [str(songs[0].path), "res://assets/audio/songs/test_song.ogg"]
	for path: String in paths:
		var stream: AudioStream = load(path) as AudioStream
		check(stream != null, "Builtin audio missing " + path)
		if stream == null: continue
		var decoded: MusicAnalysisJob = MusicAnalysisJob.new()
		var start: int = Time.get_ticks_msec()
		decoded.begin(stream, stream.get_length(), path)
		await finish_job(decoded)
		check(decoded.result != null, "Decode failed " + path)
		print("DECODE ", path, " ms=", Time.get_ticks_msec() - start)
		if decoded.result != null and path.ends_with(".mp3"):
			var real_normal: Array[NoteData] = SongMap.create_musical_map(decoded.result, stream.get_length(), "Normal", path)
			var real_expert: Array[NoteData] = SongMap.create_musical_map(decoded.result, stream.get_length(), "Expert", path)
			validate_locks(real_normal, "Normal")
			validate_locks(real_expert, "Expert")
			print("REAL_SONG Normal=", real_normal.size(), " Expert=", real_expert.size())
			check(real_expert.size() > real_normal.size(), "Real song Expert density regression")
			for map: Array[NoteData] in [real_normal, real_expert]:
				var counts: Dictionary = SongMap._count_note_types(map)
				check(counts.hold > 0 and counts.double > 0 and counts.drag > 0, "Real song lost special types")
		# Test runtime load_from_file using only isolated user:// fixtures.
		var user_path: String = "user://imported." + path.get_extension()
		var copy: FileAccess = FileAccess.open(user_path, FileAccess.WRITE)
		copy.store_buffer(FileAccess.get_file_as_bytes(path))
		copy.close()
		var imported: AudioStream = AudioStreamMP3.load_from_file(user_path) if path.ends_with(".mp3") else AudioStreamOggVorbis.load_from_file(user_path)
		var imported_job: MusicAnalysisJob = MusicAnalysisJob.new()
		imported_job.begin(imported, imported.get_length(), user_path)
		await finish_job(imported_job)
		check(imported_job.result != null, "Imported decoding failed " + user_path)
		if decoded.result != null and imported_job.result != null:
			check(decoded.result.energy_points.size() == imported_job.result.energy_points.size(), "res/user duration differs")
			var max_difference: float = 0.0
			for index: int in range(mini(decoded.result.energy_points.size(), imported_job.result.energy_points.size())):
				max_difference = maxf(max_difference, absf(float(decoded.result.energy_points[index].energy) - float(imported_job.result.energy_points[index].energy)))
			print("DECODE res/user maximum energy difference=", max_difference)
			check(max_difference < 0.001, "res/user decoding differs")
	check(SaveManager.reset_all_local_data(), "Complete reset failed")
	check(not DirAccess.dir_exists_absolute(MusicAnalysisJob.CACHE_PATH), "Reset left analysis cache")
	check(ResourceLoader.exists(str(songs[0].path)), "Reset removed builtin audio")
	check(SaveManager.profile.total_xp == 0, "Reset XP failed")
	for path: String in ["user://test.wav", "user://imported.mp3", "user://imported.ogg"]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(path)

func test_gameplay() -> void:
	GameState.selected_song_path = "res://assets/audio/songs/test_song.ogg"
	GameState.song_title = "Analysis test"
	GameState.difficulty = "Normal"
	var gameplay: Control = load("res://scenes/screens/Gameplay.tscn").instantiate()
	add_child(gameplay)
	check(gameplay.is_preparing and not gameplay.is_playing, "Gameplay starts before analysis")
	while gameplay.is_preparing:
		await get_tree().process_frame
	check(gameplay.is_playing, "Gameplay did not start after analysis")
	gameplay._pause_game()
	var time: float = gameplay.song_time
	await get_tree().create_timer(0.1).timeout
	check(gameplay.song_time == time, "Pause advances timing")
	gameplay._resume_game()
	gameplay._clear_active_notes()
	gameplay.is_playing = false
	for type: String in ["tap", "hold", "double", "drag"]:
		var note: RhythmNote = load("res://scenes/gameplay/RhythmNote.tscn").instantiate()
		note.setup(1.0, Vector2(300, 600), 1.0, Color.WHITE, type, 0.6, Vector2(600, 600), 0.6)
		gameplay.notes_layer.add_child(note)
		gameplay.active_notes.append(note)
		note.note_hit.connect(gameplay._on_note_hit)
		note.update_note(1.0)
		match type:
			"tap": note.judge_press()
			"double":
				note.judge_press()
				note.judge_press()
			"hold":
				note.start_hold(1.0)
				note.update_note(1.61)
			"drag":
				note.start_drag(1.0, Vector2(300, 600))
				for index: int in range(1, 11):
					note.update_drag(1.0 + index * 0.06, Vector2(300 + index * 30, 600))
		await get_tree().process_frame
	check(gameplay.perfect_count == 4, "Note scoring regression")
	gameplay._save_results()
	check(GameState.accuracy == 100.0 and GameState.max_combo == 4, "Results regression")
	var early_note: RhythmNote = load("res://scenes/gameplay/RhythmNote.tscn").instantiate()
	early_note.setup(5.0, Vector2(300, 600), 1.2)
	gameplay.notes_layer.add_child(early_note)
	gameplay.active_notes.append(early_note)
	early_note.update_note(4.0)
	gameplay.song_time = 4.0
	gameplay._try_press_note_at_position(Vector2(300, 600), 0)
	check(not early_note.was_judged, "Early visible note was unfairly judged")
	gameplay.active_notes.erase(early_note)
	early_note.queue_free()
	var double_note: RhythmNote = load("res://scenes/gameplay/RhythmNote.tscn").instantiate()
	double_note.setup(2.0, Vector2(300, 600), 1.0, Color.WHITE, "double")
	gameplay.notes_layer.add_child(double_note)
	gameplay.active_notes.append(double_note)
	double_note.update_note(2.0)
	gameplay.song_time = 2.0
	gameplay.is_playing = true
	gameplay._try_press_note_at_position(Vector2(300, 600), 1)
	var far_touch := InputEventScreenTouch.new()
	far_touch.index = 1
	far_touch.position = Vector2(800, 1200)
	far_touch.pressed = true
	gameplay._input(far_touch)
	check(double_note.double_tap_count == 1 and not double_note.was_judged, "Far Double tap was accepted")
	var near_touch := InputEventScreenTouch.new()
	near_touch.index = 1
	near_touch.position = Vector2(300, 600)
	near_touch.pressed = true
	gameplay._input(near_touch)
	check(double_note.was_judged, "Valid Double second tap rejected")
	gameplay.active_notes.erase(double_note)
	var ui_note: RhythmNote = load("res://scenes/gameplay/RhythmNote.tscn").instantiate()
	var pause_center: Vector2 = gameplay.pause_button.get_global_rect().get_center()
	ui_note.setup(3.0, pause_center, 1.0)
	gameplay.notes_layer.add_child(ui_note)
	gameplay.active_notes.append(ui_note)
	ui_note.update_note(3.0)
	gameplay.song_time = 3.0
	var pause_touch := InputEventScreenTouch.new()
	pause_touch.position = pause_center
	pause_touch.pressed = true
	gameplay._input(pause_touch)
	check(not ui_note.was_judged, "Pause button touch reached gameplay")
	gameplay.active_notes.erase(ui_note)
	ui_note.queue_free()
	GameState.difficulty = "Fàcil"
	var easy_note: RhythmNote = load("res://scenes/gameplay/RhythmNote.tscn").instantiate()
	gameplay._apply_note_input_settings(easy_note)
	check(easy_note.good_window == 0.24 and easy_note.hit_radius == 112.0, "Easy input leniency")
	easy_note.free()
	gameplay.is_playing = false
	gameplay.queue_free()
	await get_tree().process_frame
	var tutorial: Control = load("res://scenes/screens/Tutorial.tscn").instantiate()
	add_child(tutorial)
	var profile_before: String = JSON.stringify(SaveManager.profile.to_dictionary())
	tutorial._show_step(4)
	await get_tree().create_timer(0.65).timeout
	check(tutorial.active_note != null and tutorial.active_note.note_type == "drag", "Tutorial Drag missing")
	check(JSON.stringify(SaveManager.profile.to_dictionary()) == profile_before, "Tutorial changed profile")
	tutorial.queue_free()
	await get_tree().process_frame

func test_profile_and_screens() -> void:
	GameState.is_tutorial_mode = false
	var saved_score := GameState.score
	var record_count := SaveManager.profile.song_records.size()
	GameState.score = 0
	GameState.song_completed = false
	var failed = load("res://scenes/screens/Results.tscn").instantiate()
	add_child(failed)
	check(failed.title_label.text == "Sense vides" and not failed.record_label.visible, "No false completion or zero record")
	check(SaveManager.profile.song_records.size() == record_count, "No record on zero-point loss")
	failed.queue_free()
	GameState.score = saved_score
	GameState.song_completed = true
	var results: Control = load("res://scenes/screens/Results.tscn").instantiate()
	add_child(results)
	check(results.title_label.text == "Cançó completada!", "Completed song title")
	check(SaveManager.profile.games_played > 0, "Results not persisted")
	check(not SaveManager.profile.song_records.is_empty(), "Record not saved")
	results.queue_free()
	var old_source := GameState.selected_song_source
	var old_path := GameState.selected_song_path
	GameState.selected_song_source = "verified"
	GameState.selected_song_path = "isrc://USUAN1400011"
	var online_results: Control = load("res://scenes/screens/Results.tscn").instantiate()
	add_child(online_results)
	online_results._apply_results_once()
	var key := SaveManager.profile.get_song_record_key(GameState.selected_song_path, GameState.difficulty)
	check(SaveManager.profile.song_records.get(key, {}).get("times_played", 0) == 1, "Unique ISRC result")
	online_results.queue_free()
	GameState.selected_song_source = old_source
	GameState.selected_song_path = old_path
	await get_tree().process_frame
	SaveManager.profile.add_chest()
	check(SaveManager.profile.consume_chest(), "Chest regression")
	SaveManager.profile.add_recent_song("test", "res://assets/audio/songs/test_song.ogg")
	SaveManager.profile.set_audio_offset_ms(50)
	SaveManager.save_profile()
	var saved: Dictionary = SaveManager.profile.to_dictionary().duplicate(true)
	SaveManager.load_profile()
	# JSON numbers in nested records load as floats, so compare normalized values.
	check(JSON.parse_string(JSON.stringify(SaveManager.profile.to_dictionary())) == JSON.parse_string(JSON.stringify(saved)), "Profile persistence regression")
	check(SaveManager.profile.get_audio_offset_seconds() == 0.05, "Calibration persistence regression")
	for screen: String in ["MainMenu", "SongLibrary", "Profile", "Shop", "Settings"]:
		var node: Control = load("res://scenes/screens/" + screen + ".tscn").instantiate()
		add_child(node)
		await get_tree().process_frame
		node.queue_free()
		await get_tree().process_frame
