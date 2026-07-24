extends RefCounted
class_name AudioEnergyAnalyzer

const START_TIME: float = 1.0
const END_MARGIN: float = 1.0
const ANALYSIS_WINDOW_SECONDS: float = 0.10
const ESTIMATED_BPM: float = 120.0

static func analyze_stream(stream: AudioStream, song_length: float, difficulty: String, seed_text: String) -> Array[float]:
	var estimated_bpm: float = ESTIMATED_BPM
	var beat_duration: float = 60.0 / estimated_bpm
	print("Musical grid generation")
	print("Estimated BPM: ", estimated_bpm)
	print("Beat duration: ", beat_duration)
	var timestamps: Array[float] = []
	if stream is AudioStreamWAV:
		var wav_timestamps: Array[float] = _analyze_wav_stream(stream as AudioStreamWAV, song_length, difficulty)
		if not wav_timestamps.is_empty():
			print("Anàlisi d'energia PCM utilitzada")
			timestamps = _snap_timestamps_to_grid(wav_timestamps, song_length, difficulty, beat_duration)
	if timestamps.is_empty():
		print("Stream sense PCM analitzable, usant pseudo-energy")
		timestamps = generate_pseudo_energy_timestamps(song_length, difficulty, seed_text)
	print("Generated musical timestamps: ", timestamps.size())
	return timestamps

static func generate_pseudo_energy_timestamps(song_length: float, difficulty: String, seed_text: String) -> Array[float]:
	var timestamps: Array[float] = []
	var end_time: float = song_length - END_MARGIN
	if end_time < START_TIME:
		return timestamps
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash(seed_text + difficulty + "musical_grid")
	var estimated_bpm: float = ESTIMATED_BPM
	var beat_duration: float = 60.0 / estimated_bpm
	var phrase_start: float = START_TIME
	while phrase_start <= end_time:
		var phrase_beats: int = 8 if rng.randf() < 0.55 else 16
		var phrase_type: int = rng.randi_range(0, 2)
		var step_beats: float = _get_phrase_grid_step_beats(difficulty, phrase_type)
		var step_duration: float = beat_duration * step_beats
		var phrase_end: float = minf(end_time + 0.0001, phrase_start + float(phrase_beats) * beat_duration)
		var slot_time: float = phrase_start
		var slot_index: int = 0
		while slot_time < phrase_end and slot_time <= end_time:
			if _should_include_phrase_slot(phrase_type, slot_index):
				timestamps.append(snappedf(slot_time, beat_duration * 0.5))
			slot_time += step_duration
			slot_index += 1
		phrase_start += float(phrase_beats) * beat_duration
	return timestamps

static func _get_phrase_grid_step_beats(difficulty: String, phrase_type: int) -> float:
	match difficulty:
		"Practice", "Pràctica":
			return 2.0
		"Fàcil":
			return 2.0 if phrase_type == 0 else 1.0
		"Difícil":
			return 0.5 if phrase_type == 2 else 1.0
		"Expert":
			return 1.0 if phrase_type == 0 else 0.5
		_:
			return 1.0

static func _should_include_phrase_slot(phrase_type: int, slot_index: int) -> bool:
	match phrase_type:
		0:
			return slot_index % 2 == 0
		1:
			return slot_index % 4 != 3
		_:
			return true

static func _snap_timestamps_to_grid(source: Array[float], song_length: float, difficulty: String, beat_duration: float) -> Array[float]:
	var snapped_timestamps: Array[float] = []
	var step_beats: float = _get_pcm_grid_step_beats(difficulty)
	var grid_step: float = beat_duration * step_beats
	var end_time: float = song_length - END_MARGIN
	var previous_time: float = -1000.0
	for timestamp: float in source:
		var snapped_time: float = snappedf(timestamp, grid_step)
		if snapped_time < START_TIME or snapped_time > end_time:
			continue
		if snapped_time - previous_time >= grid_step - 0.0001:
			snapped_timestamps.append(snapped_time)
			previous_time = snapped_time
	return snapped_timestamps

static func _get_pcm_grid_step_beats(difficulty: String) -> float:
	match difficulty:
		"Practice", "Pràctica":
			return 2.0
		"Fàcil":
			return 1.0
		"Difícil", "Expert":
			return 0.5
		_:
			return 1.0

static func get_min_interval_for_difficulty(difficulty: String) -> float:
	match difficulty:
		"Practice", "Pràctica":
			return 0.72
		"Fàcil":
			return 0.58
		"Difícil":
			return 0.32
		"Expert":
			return 0.25
		_:
			return 0.42

static func get_density_for_difficulty(difficulty: String) -> float:
	match difficulty:
		"Practice", "Pràctica":
			return 0.55
		"Fàcil":
			return 0.68
		"Difícil":
			return 0.94
		"Expert":
			return 1.0
		_:
			return 0.82

static func _get_base_interval(difficulty: String) -> float:
	match difficulty:
		"Practice", "Pràctica":
			return 1.20
		"Fàcil":
			return 1.00
		"Difícil":
			return 0.50
		"Expert":
			return 0.35
		_:
			return 0.70

static func _analyze_wav_stream(stream: AudioStreamWAV, song_length: float, difficulty: String) -> Array[float]:
	var timestamps: Array[float] = []
	if stream.data.is_empty() or stream.mix_rate <= 0:
		return timestamps
	if stream.format != AudioStreamWAV.FORMAT_8_BITS and stream.format != AudioStreamWAV.FORMAT_16_BITS:
		return timestamps
	var channel_count: int = 2 if stream.stereo else 1
	var bytes_per_sample: int = 1 if stream.format == AudioStreamWAV.FORMAT_8_BITS else 2
	var bytes_per_frame: int = bytes_per_sample * channel_count
	var total_frames: int = int(float(stream.data.size()) / float(bytes_per_frame))
	var window_frames: int = maxi(1, int(float(stream.mix_rate) * ANALYSIS_WINDOW_SECONDS))
	var window_energies: Array[float] = []
	var window_times: Array[float] = []
	var frame_start: int = 0
	while frame_start < total_frames:
		var frame_end: int = mini(total_frames, frame_start + window_frames)
		var energy: float = _calculate_window_energy(stream, frame_start, frame_end, bytes_per_sample, bytes_per_frame)
		window_energies.append(energy)
		window_times.append(float(frame_start) / float(stream.mix_rate))
		frame_start = frame_end
	if window_energies.size() < 3:
		return timestamps
	var average_energy: float = 0.0
	for energy: float in window_energies:
		average_energy += energy
	average_energy /= float(window_energies.size())
	if average_energy <= 0.0001:
		return timestamps
	var threshold_multiplier: float = _get_energy_threshold_multiplier(difficulty)
	var threshold: float = average_energy * threshold_multiplier
	var min_interval: float = get_min_interval_for_difficulty(difficulty)
	var last_timestamp: float = -1000.0
	var end_time: float = song_length - END_MARGIN
	for i: int in range(1, window_energies.size() - 1):
		var timestamp: float = window_times[i]
		var energy: float = window_energies[i]
		var is_peak: bool = energy >= window_energies[i - 1] and energy > window_energies[i + 1]
		if timestamp >= START_TIME and timestamp <= end_time and is_peak and energy >= threshold:
			if timestamp - last_timestamp >= min_interval:
				timestamps.append(timestamp)
				last_timestamp = timestamp
	var minimum_useful_notes: int = maxi(4, int(song_length / 12.0))
	if timestamps.size() < minimum_useful_notes:
		timestamps.clear()
	return timestamps

static func _calculate_window_energy(stream: AudioStreamWAV, frame_start: int, frame_end: int, bytes_per_sample: int, bytes_per_frame: int) -> float:
	var energy_sum: float = 0.0
	var sample_count: int = 0
	var sample_stride: int = 4
	var frame: int = frame_start
	while frame < frame_end:
		var byte_offset: int = frame * bytes_per_frame
		var normalized_sample: float = 0.0
		if bytes_per_sample == 1:
			normalized_sample = absf((float(stream.data[byte_offset]) - 128.0) / 128.0)
		else:
			normalized_sample = absf(float(stream.data.decode_s16(byte_offset)) / 32768.0)
		energy_sum += normalized_sample
		sample_count += 1
		frame += sample_stride
	if sample_count == 0:
		return 0.0
	return energy_sum / float(sample_count)

static func _get_energy_threshold_multiplier(difficulty: String) -> float:
	match difficulty:
		"Practice", "Pràctica":
			return 1.40
		"Fàcil":
			return 1.22
		"Difícil":
			return 0.92
		"Expert":
			return 0.78
		_:
			return 1.05
