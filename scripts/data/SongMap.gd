extends Node
class_name SongMap

const GENERATOR_VERSION: int = 2

static func create_musical_map(analysis: AudioAnalysisResult, song_length: float, difficulty: String, path: String, title: String = "") -> Array[NoteData]:
	var seed_text: String = "%s|%s|%s|%.6f|%s" % [path, title, difficulty, song_length, GENERATOR_VERSION]
	if analysis == null:
		print("Audio analysis unavailable, using fallback generator")
		print("Generator mode: fallback")
		var timestamps: Array[float] = AudioEnergyAnalyzer.generate_pseudo_energy_timestamps(song_length, difficulty, seed_text)
		return create_energy_map(timestamps, difficulty, seed_text, song_length)
	print("=== Song Analysis ===")
	print("Estimated BPM: ", analysis.estimated_bpm)
	print("BPM confidence: ", analysis.bpm_confidence)
	print("Accents: ", analysis.accents.size())
	print("Sections: ", analysis.sections.size())
	print("Silences: ", analysis.silence_ranges.size())
	var fallback: bool = analysis.accents.is_empty() or analysis.bpm_confidence < 0.35
	print("Generator mode: ", "fallback" if fallback else "analysis_v2")
	if fallback:
		print("Audio analysis unavailable, using fallback generator")
	var bpm: float = 120.0 if fallback else analysis.estimated_bpm
	var beat: float = 60.0 / bpm
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash(seed_text)
	var subdivision: int = 2
	var key: String = _get_difficulty_key(difficulty)
	if key in ["practice", "easy"]:
		subdivision = 1
	elif key in ["hard", "expert"]:
		subdivision = 4
	var phase: float = float(analysis.accents[0].time) if not analysis.accents.is_empty() and not fallback else 0.0
	var candidates: Array[Dictionary] = []
	var source_times: Array[float] = []
	if fallback:
		source_times = AudioEnergyAnalyzer.generate_pseudo_energy_timestamps(song_length, difficulty, seed_text)
	else:
		var time: float = phase
		while time < song_length - 1.0:
			source_times.append(time)
			time += beat / subdivision
	for time: float in source_times:
		if time < 1.0 or analysis.is_silent(time):
			continue
		var section: String = analysis.section_at(time)
		var probability: float = 0.68
		if section == "calm": probability *= 0.55
		if section == "intense": probability *= 1.45
		if key == "practice": probability *= 0.45
		if key == "easy": probability *= 0.8
		if key == "expert": probability *= 1.25
		# Quarter beats primarily belong to energetic phrases, not every section.
		var slot: int = int(round((time - phase) / (beat / subdivision)))
		if subdivision == 4 and slot % 2 != 0:
			probability *= (0.75 if key == "expert" else 0.4) if section == "intense" else 0.18
		probability *= lerpf(0.55, 1.1, analysis.energy_at(time))
		if rng.randf() <= probability:
			candidates.append({"time": time, "score": _get_musical_candidate_score(time, analysis, "tap")})
	for accent: Dictionary in analysis.accents:
		var time: float = float(accent.time)
		if not fallback:
			time = phase + _snap_to_nearest_grid(time - phase, beat, subdivision, 0.08)
		if time >= 1.0 and time < song_length - 1.0 and not analysis.is_silent(time):
			candidates.append({"time": time, "score": 1.0 + float(accent.strength)})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.score) > float(b.score) if a.score != b.score else float(a.time) < float(b.time))
	var notes: Array[NoteData] = []
	var position_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	position_rng.seed = hash(seed_text + "positions")
	for candidate: Dictionary in candidates:
		var time: float = candidate.time
		var gap: float = _get_tap_gap_for_difficulty(difficulty)
		if key == "practice": gap = 1.0
		elif key == "easy": gap = 0.85
		elif key == "normal": gap = 0.65
		elif key == "hard": gap = 0.40
		if analysis.section_at(time) == "calm": gap *= 1.5
		var valid: bool = true
		for other: NoteData in notes:
			if absf(other.time - time) < gap:
				valid = false
				break
		if not valid:
			continue
		var location: Dictionary = _pick_random_valid_position(position_rng, time, "tap", 0.0, notes, _get_approach_time_for_difficulty(difficulty))
		if location.valid:
			notes.append(NoteData.new().setup(time, location.position))
	notes.sort_custom(func(a: NoteData, b: NoteData) -> bool: return a.time < b.time)
	_upgrade_notes_to_special_types(notes, difficulty, seed_text, song_length, analysis)
	_debug_validate_no_impossible_inputs(notes, difficulty)
	print("=== Generated Map ===")
	print(_count_note_types(notes))
	return notes

static func _snap_to_nearest_grid(time: float, beat_duration: float, subdivision: int, max_snap_distance: float) -> float:
	if beat_duration <= 0.0 or subdivision <= 0:
		return time
	var nearest: float = snappedf(time, beat_duration / subdivision)
	return nearest if absf(nearest - time) <= max_snap_distance else time

static func _get_musical_candidate_score(time: float, analysis: AudioAnalysisResult, note_type: String) -> float:
	if analysis == null:
		return 0.5
	if analysis.is_silent(time):
		return 0.0
	var energy: float = analysis.energy_at(time)
	var accent: float = analysis.accent_at(time)
	var sustain: float = analysis.mean_energy(time + 0.15, time + 0.8)
	var intense: float = 1.0 if analysis.section_at(time) == "intense" else 0.0
	var score: float = 0.0
	match note_type:
		"hold": score = 0.45 * accent + 0.55 * sustain
		"double": score = 0.60 * accent + 0.25 * maxf(energy - sustain, 0.0) + 0.15 * intense
		"drag":
			var transition: float = 1.0 if analysis.section_at(time) != analysis.section_at(maxf(0.0, time - 0.7)) and energy > analysis.energy_at(time - 0.7) else 0.0
			score = 0.70 * analysis.rise_at(time) + 0.20 * transition + 0.10 * energy
		_: score = 0.5 * accent + 0.5 * energy
	return clampf(score, 0.0, 1.0)

const HOLD_PRE_BUFFER: float = 0.15
const HOLD_POST_BUFFER: float = 0.25
const DOUBLE_PRE_BUFFER: float = 0.10
const DOUBLE_POST_BUFFER: float = 0.45
const DRAG_PRE_BUFFER: float = 0.10
const DRAG_POST_BUFFER: float = 0.20
const MIN_TAP_GAP: float = 0.32
const MIN_DOUBLE_GAP: float = 0.65
const MIN_AFTER_DOUBLE_GAP: float = 0.55
const MIN_BEFORE_DOUBLE_GAP: float = 0.08
const MIN_BEFORE_HOLD_GAP: float = 0.25
const MIN_AFTER_HOLD_GAP: float = 0.35
const MIN_POSITION_DISTANCE: float = 0.24
const PHRASE_BEATS: int = 8
const DEFAULT_BEAT_DURATION: float = 60.0 / 120.0
const TAP_VISUAL_END_EXTRA: float = 0.38
const DOUBLE_VISUAL_END_EXTRA: float = 0.58
const HOLD_VISUAL_END_EXTRA: float = 0.35

static func create_energy_map(timestamps: Array[float], difficulty: String, seed_text: String, song_length: float = 0.0) -> Array[NoteData]:
	var notes: Array[NoteData] = []
	if timestamps.is_empty():
		return notes
	timestamps.sort()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash(seed_text + difficulty + "musical_grid")
	var position_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	position_rng.seed = hash(seed_text + difficulty + "random_positions")
	var approach_time: float = _get_approach_time_for_difficulty(difficulty)
	var beat_duration: float = DEFAULT_BEAT_DURATION
	var phrase_duration: float = beat_duration * float(PHRASE_BEATS)
	var current_phrase: int = -1
	var current_pattern_type: String = "tap_stream"
	for timestamp: float in timestamps:
		if timestamp < 1.0:
			continue
		var phrase_index: int = int(floor(timestamp / phrase_duration))
		if phrase_index != current_phrase:
			current_phrase = phrase_index
			current_pattern_type = _pick_phrase_pattern_type(rng, difficulty)
		if _should_skip_for_phrase(rng, difficulty, current_pattern_type):
			continue
		var note: NoteData = NoteData.new()
		var note_type: String = "tap"
		var hold_duration: float = 0.0
		if not _is_target_time_valid(timestamp, note_type, hold_duration, notes, difficulty):
			continue
		var position_result: Dictionary = _pick_random_valid_position(position_rng, timestamp, note_type, hold_duration, notes, approach_time)
		if not bool(position_result.get("valid", false)):
			continue
		var position: Vector2 = position_result["position"]
		note.setup(timestamp, position, note_type, hold_duration)
		notes.append(note)
	_upgrade_notes_to_special_types(notes, difficulty, seed_text, song_length)
	var final_counts: Dictionary = _count_note_types(notes)
	_print_note_mix(notes, int(final_counts.get("tap", 0)), int(final_counts.get("hold", 0)), int(final_counts.get("double", 0)), difficulty)
	_debug_validate_no_impossible_inputs(notes, difficulty)
	return notes

static func _get_position_patterns() -> Array[PackedVector2Array]:
	var patterns: Array[PackedVector2Array] = [
		PackedVector2Array([Vector2(0.24, 0.52), Vector2(0.50, 0.52), Vector2(0.76, 0.52), Vector2(0.50, 0.52)]),
		PackedVector2Array([Vector2(0.26, 0.30), Vector2(0.74, 0.30), Vector2(0.74, 0.72), Vector2(0.26, 0.72)]),
		PackedVector2Array([Vector2(0.50, 0.50), Vector2(0.22, 0.50), Vector2(0.50, 0.50), Vector2(0.78, 0.50)]),
		PackedVector2Array([Vector2(0.50, 0.76), Vector2(0.50, 0.52), Vector2(0.50, 0.27), Vector2(0.50, 0.52)]),
		PackedVector2Array([Vector2(0.24, 0.28), Vector2(0.76, 0.50), Vector2(0.24, 0.74), Vector2(0.76, 0.28)]),
		PackedVector2Array([Vector2(0.50, 0.50), Vector2(0.24, 0.50), Vector2(0.50, 0.50), Vector2(0.76, 0.50)]),
		PackedVector2Array([Vector2(0.50, 0.26), Vector2(0.76, 0.50), Vector2(0.50, 0.76), Vector2(0.24, 0.50)]),
		PackedVector2Array([Vector2(0.25, 0.28), Vector2(0.50, 0.50), Vector2(0.75, 0.74), Vector2(0.50, 0.50)])
	]
	return patterns

static func _pick_pattern_position(pattern: PackedVector2Array, index: int, previous_position: Vector2) -> Vector2:
	var fallback_position: Vector2 = pattern[index % pattern.size()]
	var greatest_distance: float = -1.0
	for offset: int in range(pattern.size()):
		var candidate: Vector2 = pattern[(index + offset) % pattern.size()]
		if previous_position.x < 0.0:
			return candidate
		var distance: float = candidate.distance_to(previous_position)
		if distance >= 0.22:
			return candidate
		if distance > greatest_distance:
			greatest_distance = distance
			fallback_position = candidate
	return fallback_position

static func create_generated_map(song_length: float, difficulty: String, seed_text: String) -> Array[NoteData]:
	var notes: Array[NoteData] = []
	var end_time: float = song_length - 1.0
	if end_time < 1.0:
		return notes
	var base_interval: float = _get_interval_for_difficulty(difficulty)
	var approach_time: float = _get_approach_time_for_difficulty(difficulty)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash(seed_text + difficulty)
	var position_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	position_rng.seed = hash(seed_text + difficulty + "random_positions")
	var note_time: float = 1.0
	var phrase_duration: float = DEFAULT_BEAT_DURATION * float(PHRASE_BEATS)
	var current_phrase: int = -1
	var current_pattern_type: String = "tap_stream"
	while note_time <= end_time:
		var phrase_index: int = int(floor(note_time / phrase_duration))
		if phrase_index != current_phrase:
			current_phrase = phrase_index
			current_pattern_type = _pick_phrase_pattern_type(rng, difficulty)
		if _should_skip_for_phrase(rng, difficulty, current_pattern_type):
			note_time += maxf(0.25, base_interval)
			continue
		var note: NoteData = NoteData.new()
		var note_type: String = "tap"
		var hold_duration: float = 0.0
		if not _is_target_time_valid(note_time, note_type, hold_duration, notes, difficulty):
			note_time += maxf(0.25, base_interval)
			continue
		var position_result: Dictionary = _pick_random_valid_position(position_rng, note_time, note_type, hold_duration, notes, approach_time)
		if not bool(position_result.get("valid", false)):
			note_time += maxf(0.25, base_interval)
			continue
		var position: Vector2 = position_result["position"]
		note.setup(note_time, position, note_type, hold_duration)
		notes.append(note)
		var variation: float = rng.randf_range(-0.08, 0.08)
		if current_pattern_type == "intense":
			variation = rng.randf_range(-0.12, 0.04)
		elif current_pattern_type == "calm":
			variation = rng.randf_range(0.02, 0.16)
		var interval: float = maxf(0.25, base_interval + variation)
		note_time += interval
	_upgrade_notes_to_special_types(notes, difficulty, seed_text, song_length)
	var final_counts: Dictionary = _count_note_types(notes)
	_print_note_mix(notes, int(final_counts.get("tap", 0)), int(final_counts.get("hold", 0)), int(final_counts.get("double", 0)), difficulty)
	_debug_validate_no_impossible_inputs(notes, difficulty)
	return notes

static func _get_interval_for_difficulty(difficulty: String) -> float:
	match _get_difficulty_key(difficulty):
		"practice":
			return 1.10
		"easy":
			return 1.00
		"hard":
			return 0.55
		"expert":
			return 0.40
		_:
			return 0.75

static func _get_approach_time_for_difficulty(difficulty: String) -> float:
	match _get_difficulty_key(difficulty):
		"practice", "easy":
			return 1.5
		"hard":
			return 1.0
		"expert":
			return 0.85
		_:
			return 1.2
	match difficulty:
		"Practice", "Pràctica":
			return 1.10
		"Fàcil":
			return 1.00
		"Difícil":
			return 0.55
		"Expert":
			return 0.40
		_:
			return 0.75

static func _get_hold_chance(difficulty: String) -> float:
	match _get_difficulty_key(difficulty):
		"practice":
			return 0.03
		"easy":
			return 0.08
		"normal":
			return 0.15
		"hard":
			return 0.22
		"expert":
			return 0.30
		_:
			return 0.15
	match difficulty:
		"Practice", "PrÃ ctica":
			return 0.0
		"FÃ cil":
			return 0.05
		"DifÃ­cil":
			return 0.15
		"Expert":
			return 0.20
		_:
			return 0.10

static func _get_hold_duration(rng: RandomNumberGenerator, difficulty: String) -> float:
	match _get_difficulty_key(difficulty):
		"practice":
			return rng.randf_range(0.40, 0.60)
		"easy":
			return rng.randf_range(0.45, 0.70)
		"normal":
			return rng.randf_range(0.50, 0.90)
		"hard":
			return rng.randf_range(0.55, 1.10)
		"expert":
			return rng.randf_range(0.60, 1.25)
		_:
			return rng.randf_range(0.50, 0.90)

static func _get_drag_duration(rng: RandomNumberGenerator, difficulty: String) -> float:
	match _get_difficulty_key(difficulty):
		"easy":
			return rng.randf_range(0.45, 0.65)
		"normal":
			return rng.randf_range(0.50, 0.80)
		"hard":
			return rng.randf_range(0.55, 0.95)
		"expert":
			return rng.randf_range(0.60, 1.05)
		_:
			return 0.0
	match difficulty:
		"FÃ cil":
			return rng.randf_range(0.6, 0.9)
		"DifÃ­cil":
			return rng.randf_range(0.8, 1.5)
		"Expert":
			return rng.randf_range(0.8, 1.8)
		_:
			return rng.randf_range(0.7, 1.2)

static func _get_double_chance(difficulty: String) -> float:
	match _get_difficulty_key(difficulty):
		"practice":
			return 0.0
		"easy":
			return 0.06
		"normal":
			return 0.15
		"hard":
			return 0.22
		"expert":
			return 0.30
		_:
			return 0.15

static func _get_double_gap_seconds(difficulty: String) -> float:
	match _get_difficulty_key(difficulty):
		"easy":
			return 5.0
		"normal":
			return 3.5
		"hard":
			return 2.5
		"expert":
			return 1.8
		_:
			return 3.5

static func _get_difficulty_key(difficulty: String) -> String:
	var normalized: String = difficulty.to_lower()
	if normalized == "practice" or normalized.contains("pr"):
		return "practice"
	if normalized == "expert":
		return "expert"
	if normalized.contains("dif") or normalized.contains("hard"):
		return "hard"
	if normalized.contains("cil"):
		return "easy"
	return "normal"

static func _pick_phrase_pattern_type(rng: RandomNumberGenerator, difficulty: String) -> String:
	var difficulty_key: String = _get_difficulty_key(difficulty)
	var roll: float = rng.randf()
	match difficulty_key:
		"practice":
			return "calm" if roll < 0.70 else "tap_stream"
		"easy":
			if roll < 0.35:
				return "calm"
			if roll < 0.80:
				return "tap_stream"
			return "accent_hold"
		"hard":
			if roll < 0.25:
				return "tap_stream"
			if roll < 0.55:
				return "tap_hold_mix"
			if roll < 0.80:
				return "accent_hold"
			return "intense"
		"expert":
			if roll < 0.20:
				return "tap_stream"
			if roll < 0.45:
				return "tap_hold_mix"
			if roll < 0.70:
				return "accent_hold"
			return "intense"
		_:
			if roll < 0.40:
				return "tap_stream"
			if roll < 0.75:
				return "tap_hold_mix"
			return "accent_hold"

static func _should_skip_for_phrase(rng: RandomNumberGenerator, difficulty: String, pattern_type: String) -> bool:
	var difficulty_key: String = _get_difficulty_key(difficulty)
	if pattern_type == "calm":
		return rng.randf() < (0.46 if difficulty_key == "practice" else 0.28)
	if pattern_type == "tap_stream" and difficulty_key == "practice":
		return rng.randf() < 0.18
	return false

static func _get_hold_gap_seconds(difficulty: String) -> float:
	match _get_difficulty_key(difficulty):
		"practice":
			return 5.0
		"easy":
			return 5.0
		"normal":
			return 4.0
		"hard":
			return 3.0
		"expert":
			return 2.5
		_:
			return 4.0

static func _get_pattern_hold_chance(base_chance: float, pattern_type: String, phrase_hold_count: int) -> float:
	match pattern_type:
		"tap_stream":
			return base_chance * 0.30
		"tap_hold_mix":
			return base_chance * (2.0 if phrase_hold_count == 0 else 0.35)
		"accent_hold":
			return base_chance * (2.4 if phrase_hold_count == 0 else 0.20)
		"calm":
			return base_chance * 0.20
		"intense":
			return base_chance * (1.7 if phrase_hold_count < 2 else 0.25)
		_:
			return base_chance

static func _is_phrase_accent(phrase_position: float, beat_duration: float) -> bool:
	var beat_index: int = int(round(phrase_position / beat_duration))
	var beat_error: float = absf(phrase_position - float(beat_index) * beat_duration)
	return beat_error <= 0.12 and (beat_index == 0 or beat_index == 4)

static func _is_double_pattern_allowed(pattern_type: String) -> bool:
	return pattern_type == "tap_stream" or pattern_type == "tap_hold_mix" or pattern_type == "accent_hold" or pattern_type == "intense"

static func _get_pattern_double_chance(base_chance: float, pattern_type: String, phrase_position: float, beat_duration: float) -> float:
	if not _is_double_pattern_allowed(pattern_type):
		return 0.0
	var accent_multiplier: float = 1.8 if _is_phrase_accent(phrase_position, beat_duration) else 0.55
	match pattern_type:
		"tap_stream":
			return base_chance * accent_multiplier
		"accent_hold":
			return base_chance * accent_multiplier * 0.85
		"intense":
			return base_chance * accent_multiplier * 1.35
		"tap_hold_mix":
			return base_chance * accent_multiplier * 1.25
		_:
			return 0.0

static func _should_make_double(
	rng: RandomNumberGenerator,
	difficulty: String,
	note_time: float,
	last_double_time: float,
	pattern_type: String,
	phrase_position: float,
	beat_duration: float
) -> bool:
	var base_chance: float = _get_double_chance(difficulty)
	var double_chance: float = _get_pattern_double_chance(base_chance, pattern_type, phrase_position, beat_duration)
	if double_chance <= 0.0:
		return false
	if note_time - last_double_time < _get_double_gap_seconds(difficulty):
		return false
	if rng.randf() > double_chance:
		return false
	return true

static func _get_max_holds_for_phrase(difficulty: String, pattern_type: String) -> int:
	if pattern_type == "intense" and (_get_difficulty_key(difficulty) == "hard" or _get_difficulty_key(difficulty) == "expert"):
		return 2
	if pattern_type == "tap_stream" or pattern_type == "calm":
		return 1
	return 1

static func _should_make_hold(
	rng: RandomNumberGenerator,
	difficulty: String,
	note_time: float,
	song_length: float,
	last_hold_time: float,
	hold_duration: float,
	pattern_type: String,
	phrase_position: float,
	beat_duration: float,
	phrase_hold_count: int
) -> bool:
	var base_chance: float = _get_hold_chance(difficulty)
	var hold_chance: float = _get_pattern_hold_chance(base_chance, pattern_type, phrase_hold_count)
	if hold_chance <= 0.0:
		return false
	if rng.randf() > hold_chance:
		return false
	if phrase_hold_count >= _get_max_holds_for_phrase(difficulty, pattern_type):
		return false
	if pattern_type == "accent_hold" and not _is_phrase_accent(phrase_position, beat_duration):
		return false
	if pattern_type == "calm" and hold_duration > 0.85:
		return false
	if note_time - last_hold_time < _get_hold_gap_seconds(difficulty):
		return false
	if note_time + hold_duration + HOLD_POST_BUFFER > song_length - 0.5:
		return false
	return true

static func _get_tap_gap_for_difficulty(difficulty: String) -> float:
	match _get_difficulty_key(difficulty):
		"practice":
			return 0.45
		"easy":
			return 0.40
		"hard":
			return 0.28
		"expert":
			return 0.24
		_:
			return MIN_TAP_GAP

static func _get_double_gap_for_difficulty(difficulty: String) -> float:
	match _get_difficulty_key(difficulty):
		"practice":
			return 0.70
		"easy":
			return 0.65
		"hard":
			return 0.52
		"expert":
			return 0.48
		_:
			return 0.58

static func _get_before_hold_gap_for_difficulty(difficulty: String) -> float:
	match _get_difficulty_key(difficulty):
		"practice":
			return 0.35
		"easy":
			return 0.30
		"hard":
			return 0.22
		"expert":
			return 0.20
		_:
			return MIN_BEFORE_HOLD_GAP

static func _get_after_hold_gap_for_difficulty(difficulty: String) -> float:
	match _get_difficulty_key(difficulty):
		"practice":
			return 0.45
		"easy":
			return 0.35
		"hard":
			return 0.22
		"expert":
			return 0.20
		_:
			return 0.25

static func _get_after_double_gap_for_difficulty(difficulty: String) -> float:
	match _get_difficulty_key(difficulty):
		"practice", "easy":
			return 0.55
		"hard":
			return 0.46
		"expert":
			return 0.42
		_:
			return 0.50

static func _get_special_note_targets(difficulty: String, total_notes: int) -> Dictionary:
	var hold_ratio: float = 0.0
	var double_ratio: float = 0.0
	var drag_ratio: float = 0.0
	match _get_difficulty_key(difficulty):
		"practice":
			hold_ratio = 0.03
			double_ratio = 0.0
			drag_ratio = 0.0
		"easy":
			hold_ratio = 0.06
			double_ratio = 0.04
			drag_ratio = 0.03
		"normal":
			hold_ratio = 0.12
			double_ratio = 0.10
			drag_ratio = 0.08
		"hard":
			hold_ratio = 0.18
			double_ratio = 0.15
			drag_ratio = 0.13
		"expert":
			hold_ratio = 0.24
			double_ratio = 0.20
			drag_ratio = 0.18
		_:
			hold_ratio = 0.12
			double_ratio = 0.10
			drag_ratio = 0.08
	return {
		"min_hold": int(floor(float(total_notes) * hold_ratio)),
		"min_double": int(floor(float(total_notes) * double_ratio)),
		"min_drag": int(floor(float(total_notes) * drag_ratio))
	}

static func _is_target_time_valid(
	candidate_time: float,
	candidate_type: String,
	candidate_duration: float,
	accepted_notes: Array[NoteData],
	difficulty: String
) -> bool:
	var tap_gap: float = _get_tap_gap_for_difficulty(difficulty)
	var double_gap: float = _get_double_gap_for_difficulty(difficulty)
	var before_hold_gap: float = _get_before_hold_gap_for_difficulty(difficulty)
	var after_hold_gap: float = _get_after_hold_gap_for_difficulty(difficulty)
	for existing_note: NoteData in accepted_notes:
		var time_diff: float = absf(candidate_time - existing_note.time)
		if candidate_type == "tap" and existing_note.note_type == "tap" and time_diff < tap_gap:
			return false
		if (candidate_type == "double" or existing_note.note_type == "double") and time_diff < double_gap:
			return false
		if existing_note.note_type == "hold":
			var existing_hold_start: float = existing_note.time - before_hold_gap
			var existing_hold_end: float = existing_note.time + existing_note.duration + after_hold_gap
			if candidate_time >= existing_hold_start and candidate_time <= existing_hold_end:
				return false
		if candidate_type == "hold":
			var candidate_hold_start: float = candidate_time - before_hold_gap
			var candidate_hold_end: float = candidate_time + candidate_duration + after_hold_gap
			if existing_note.time >= candidate_hold_start and existing_note.time <= candidate_hold_end:
				return false
		if existing_note.note_type == "double":
			var existing_double_start: float = existing_note.time - MIN_BEFORE_DOUBLE_GAP
			var existing_double_end: float = existing_note.time + _get_after_double_gap_for_difficulty(difficulty)
			if candidate_time >= existing_double_start and candidate_time <= existing_double_end:
				return false
		if candidate_type == "double":
			var candidate_double_start: float = candidate_time - MIN_BEFORE_DOUBLE_GAP
			var candidate_double_end: float = candidate_time + _get_after_double_gap_for_difficulty(difficulty)
			if existing_note.time >= candidate_double_start and existing_note.time <= candidate_double_end:
				return false
		if existing_note.note_type == "drag":
			var existing_drag_start: float = existing_note.time - DRAG_PRE_BUFFER
			var existing_drag_end: float = existing_note.time + existing_note.drag_duration + DRAG_POST_BUFFER
			if candidate_time >= existing_drag_start and candidate_time <= existing_drag_end:
				return false
		if candidate_type == "drag":
			var candidate_drag_start: float = candidate_time - DRAG_PRE_BUFFER
			var candidate_drag_end: float = candidate_time + candidate_duration + DRAG_POST_BUFFER
			if existing_note.time >= candidate_drag_start and existing_note.time <= candidate_drag_end:
				return false
	return true

static func _can_note_be_type(
	note_index: int,
	new_type: String,
	new_duration: float,
	notes: Array[NoteData],
	difficulty: String,
	drag_end_position: Vector2 = Vector2.ZERO
) -> bool:
	if note_index < 0 or note_index >= notes.size():
		return false
	var candidate: NoteData = notes[note_index]
	var other_notes: Array[NoteData] = []
	var prunable_tap_indices: Array[int] = _get_prunable_tap_indices(
		note_index,
		new_type,
		new_duration,
		notes,
		difficulty
	)
	for index: int in range(notes.size()):
		if index == note_index or index in prunable_tap_indices:
			continue
		other_notes.append(notes[index])
	if not _is_target_time_valid(candidate.time, new_type, new_duration, other_notes, difficulty):
		return false
	if not _is_position_valid_nearby(candidate.time, candidate.normalized_position, other_notes, new_type):
		return false
	if new_type == "drag" and not _is_drag_endpoint_valid(
		candidate.time,
		candidate.normalized_position,
		drag_end_position,
		other_notes
	):
		return false
	return true

static func _get_prunable_tap_indices(
	note_index: int,
	new_type: String,
	new_duration: float,
	notes: Array[NoteData],
	difficulty: String
) -> Array[int]:
	var indices: Array[int] = []
	if note_index < 0 or note_index >= notes.size():
		return indices
	var candidate_time: float = notes[note_index].time
	var lock_start: float = candidate_time
	var lock_end: float = candidate_time
	match new_type:
		"hold":
			lock_start = candidate_time - _get_before_hold_gap_for_difficulty(difficulty)
			lock_end = candidate_time + new_duration + _get_after_hold_gap_for_difficulty(difficulty)
		"double":
			lock_start = candidate_time - maxf(MIN_BEFORE_DOUBLE_GAP, _get_double_gap_for_difficulty(difficulty))
			lock_end = candidate_time + maxf(_get_after_double_gap_for_difficulty(difficulty), _get_double_gap_for_difficulty(difficulty))
		"drag":
			lock_start = candidate_time - DRAG_PRE_BUFFER
			lock_end = candidate_time + new_duration + DRAG_POST_BUFFER
		_:
			return indices
	for index: int in range(notes.size()):
		if index == note_index:
			continue
		var note: NoteData = notes[index]
		if note.note_type == "tap" and note.time >= lock_start and note.time <= lock_end:
			indices.append(index)
	return indices

static func _remove_notes_at_indices(notes: Array[NoteData], indices: Array[int]) -> void:
	indices.sort()
	indices.reverse()
	for index: int in indices:
		if index >= 0 and index < notes.size():
			notes.remove_at(index)

static func _trim_excess_special_type(
	notes: Array[NoteData],
	note_type: String,
	target_ratio: float,
	rng: RandomNumberGenerator,
	analysis: AudioAnalysisResult = null
) -> void:
	var type_indices: Array[int] = []
	for index: int in range(notes.size()):
		if notes[index].note_type == note_type:
			type_indices.append(index)
	var target_count: int = int(ceil(float(notes.size()) * target_ratio))
	if type_indices.size() <= target_count:
		return
	_shuffle_int_array(type_indices, rng)
	if analysis != null:
		type_indices.sort_custom(func(a: int, b: int) -> bool:
			var left: float = _get_musical_candidate_score(notes[a].time, analysis, note_type)
			var right: float = _get_musical_candidate_score(notes[b].time, analysis, note_type)
			return left < right if left != right else a < b)
	var demote_count: int = type_indices.size() - target_count
	for offset: int in range(demote_count):
		var note: NoteData = notes[type_indices[offset]]
		note.note_type = "tap"
		note.duration = 0.0
		note.drag_end_position = Vector2.ZERO
		note.drag_duration = 0.0

static func _count_note_types(notes: Array[NoteData]) -> Dictionary:
	var tap_count: int = 0
	var hold_count: int = 0
	var double_count: int = 0
	var drag_count: int = 0
	for note: NoteData in notes:
		match note.note_type:
			"hold":
				hold_count += 1
			"double":
				double_count += 1
			"drag":
				drag_count += 1
			_:
				tap_count += 1
	return {
		"tap": tap_count,
		"hold": hold_count,
		"double": double_count,
		"drag": drag_count
	}

static func _get_upgrade_candidate_indices(notes: Array[NoteData], song_length: float) -> Array[int]:
	var candidates: Array[int] = []
	var effective_song_length: float = song_length
	if effective_song_length <= 0.0 and not notes.is_empty():
		effective_song_length = notes[notes.size() - 1].time + 2.5
	for index: int in range(notes.size()):
		var note: NoteData = notes[index]
		if note.note_type != "tap":
			continue
		if note.time < 1.0:
			continue
		if effective_song_length > 0.0 and note.time > effective_song_length - 2.0:
			continue
		candidates.append(index)
	return candidates

static func _shuffle_int_array(values: Array[int], rng: RandomNumberGenerator) -> void:
	for index: int in range(values.size() - 1, 0, -1):
		var swap_index: int = rng.randi_range(0, index)
		var temp: int = values[index]
		values[index] = values[swap_index]
		values[swap_index] = temp

static func _try_upgrade_notes_to_type(
	notes: Array[NoteData],
	difficulty: String,
	song_length: float,
	rng: RandomNumberGenerator,
	target_type: String,
	target_count: int,
	analysis: AudioAnalysisResult = null,
	max_additions: int = 0
) -> void:
	var counts: Dictionary = _count_note_types(notes)
	var current_count: int = int(counts.get(target_type, 0))
	var added: int = 0
	var musical_scores: Dictionary = {}
	if analysis != null:
		for note: NoteData in notes:
			musical_scores[note.time] = _get_musical_candidate_score(note.time, analysis, target_type)
	var initial_size: int = notes.size()
	var target_ratio: float = float(target_count) / maxf(float(initial_size), 1.0)
	if target_ratio <= 0.0:
		return
	var attempts: int = 0
	var max_upgrade_attempts: int = maxi(notes.size() * 5, 1)
	while attempts < max_upgrade_attempts:
		var adjusted_target_count: int = int(floor(float(notes.size()) * target_ratio))
		if current_count >= adjusted_target_count:
			return
		var candidates: Array[int] = _get_upgrade_candidate_indices(notes, song_length)
		if candidates.is_empty():
			return
		_shuffle_int_array(candidates, rng)
		if analysis != null:
			candidates.sort_custom(func(a: int, b: int) -> bool:
				var left: float = musical_scores[notes[a].time]
				var right: float = musical_scores[notes[b].time]
				return left > right if left != right else a < b)
		var upgraded_this_pass: bool = false
		for candidate_index: int in candidates:
			if attempts >= max_upgrade_attempts:
				break
			attempts += 1
			var note: NoteData = notes[candidate_index]
			if analysis != null and (analysis.is_silent(note.time) or analysis.section_at(note.time) == "calm"):
				continue
			var duration_attempts: int = 12 if target_type == "drag" else (4 if target_type == "hold" else 1)
			for _duration_attempt: int in range(duration_attempts):
				var new_duration: float = 0.0
				var new_drag_end_position: Vector2 = Vector2.ZERO
				if target_type == "hold":
					new_duration = _get_hold_duration(rng, difficulty)
				elif target_type == "drag":
					new_duration = _get_drag_duration(rng, difficulty)
					new_drag_end_position = _generate_drag_end_position(rng, note.normalized_position)
				if analysis != null:
					var action_duration: float = 0.5 if target_type == "double" else new_duration
					if analysis.is_silent(note.time, note.time + action_duration):
						continue
					if target_type == "hold" and analysis.mean_energy(note.time + 0.15, note.time + new_duration) < 0.12:
						continue
				if target_type == "hold" and song_length > 0.0 and note.time + new_duration + _get_after_hold_gap_for_difficulty(difficulty) > song_length - 0.5:
					continue
				if target_type == "drag" and song_length > 0.0 and note.time + new_duration + DRAG_POST_BUFFER > song_length - 0.5:
					continue
				if _can_note_be_type(candidate_index, target_type, new_duration, notes, difficulty, new_drag_end_position):
					var prunable_tap_indices: Array[int] = _get_prunable_tap_indices(
						candidate_index,
						target_type,
						new_duration,
						notes,
						difficulty
					)
					note.note_type = target_type
					if target_type == "hold":
						note.duration = new_duration
					elif target_type == "drag":
						note.drag_end_position = new_drag_end_position
						note.drag_duration = new_duration
					_remove_notes_at_indices(notes, prunable_tap_indices)
					current_count += 1
					added += 1
					if max_additions > 0 and added >= max_additions:
						return
					upgraded_this_pass = true
					break
			if upgraded_this_pass:
				break
		if not upgraded_this_pass:
			return

static func _upgrade_notes_to_special_types(
	notes: Array[NoteData],
	difficulty: String,
	seed_text: String,
	song_length: float = 0.0,
	analysis: AudioAnalysisResult = null
) -> void:
	if notes.is_empty():
		return
	if analysis != null:
		_upgrade_contextual_notes(notes, difficulty, seed_text, song_length, analysis)
		return
	var targets: Dictionary = _get_special_note_targets(difficulty, notes.size())
	var min_hold: int = int(targets.get("min_hold", 0))
	var min_double: int = int(targets.get("min_double", 0))
	var min_drag: int = int(targets.get("min_drag", 0))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash(seed_text + difficulty + "special_upgrades")
	_try_upgrade_notes_to_type(notes, difficulty, song_length, rng, "drag", min_drag, analysis)
	_try_upgrade_notes_to_type(notes, difficulty, song_length, rng, "double", min_double, analysis)
	_try_upgrade_notes_to_type(notes, difficulty, song_length, rng, "hold", min_hold, analysis)
	var drag_ratio: float = float(min_drag) / maxf(float(notes.size()), 1.0)
	match _get_difficulty_key(difficulty):
		"easy":
			drag_ratio = 0.03
		"normal":
			drag_ratio = 0.08
		"hard":
			drag_ratio = 0.13
		"expert":
			drag_ratio = 0.18
		_:
			drag_ratio = 0.0
	_trim_excess_special_type(notes, "drag", drag_ratio, rng, analysis)

static func _upgrade_contextual_notes(notes: Array[NoteData], difficulty: String, seed_text: String, song_length: float, analysis: AudioAnalysisResult) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash(seed_text + "contextual_upgrades")
	# Interleave upgrades so an early category cannot consume every useful gap.
	for _round: int in range(notes.size()):
		var progress: bool = false
		var current: Dictionary = _count_note_types(notes)
		var goals: Dictionary = _get_special_note_targets(difficulty, notes.size())
		var types: Array[String] = ["hold", "double", "drag"]
		types.sort_custom(func(a: String, b: String) -> bool:
			var left: float = float(current[a]) / maxf(float(goals["min_" + a]), 1.0)
			var right: float = float(current[b]) / maxf(float(goals["min_" + b]), 1.0)
			return left < right if left != right else a < b)
		for type: String in types:
			var targets: Dictionary = _get_special_note_targets(difficulty, notes.size())
			var before: int = int(_count_note_types(notes)[type])
			var target: int = int(targets["min_" + type])
			if before >= target:
				continue
			_try_upgrade_notes_to_type(notes, difficulty, song_length, rng, type, target, analysis, 1)
			progress = int(_count_note_types(notes)[type]) > before or progress
			if progress:
				break
		if not progress:
			break
	var targets: Dictionary = _get_special_note_targets(difficulty, notes.size())
	for type: String in ["hold", "double", "drag"]:
		var ratio: float = float(targets["min_" + type]) / maxf(notes.size(), 1.0)
		_trim_excess_special_type(notes, type, ratio, rng, analysis)

static func _get_min_position_distance_for_types(candidate_type: String, existing_type: String) -> float:
	if candidate_type == "drag" or existing_type == "drag":
		return 0.34
	if candidate_type == "hold" or existing_type == "hold":
		return 0.32
	if candidate_type == "double" or existing_type == "double":
		return 0.28
	return MIN_POSITION_DISTANCE

static func _is_position_valid_nearby(
	candidate_time: float,
	candidate_position: Vector2,
	accepted_notes: Array[NoteData],
	candidate_type: String = "tap"
) -> bool:
	for existing_note: NoteData in accepted_notes:
		if absf(candidate_time - existing_note.time) >= 1.2:
			continue
		var min_distance: float = _get_min_position_distance_for_types(candidate_type, existing_note.note_type)
		if candidate_position.distance_to(existing_note.normalized_position) < min_distance:
			return false
	return true

static func _pick_random_valid_position(
	rng: RandomNumberGenerator,
	target_time: float,
	note_type: String,
	duration: float,
	existing_notes: Array[NoteData],
	approach_time: float
) -> Dictionary:
	for _attempt: int in range(12):
		var candidate: Vector2 = Vector2(
			rng.randf_range(0.18, 0.82),
			rng.randf_range(0.25, 0.78)
		)
		if _is_position_valid_nearby(target_time, candidate, existing_notes, note_type):
			return {
				"valid": true,
				"position": candidate
			}
	return {
		"valid": false,
		"position": Vector2.ZERO
	}

static func _generate_drag_end_position(rng: RandomNumberGenerator, start_position: Vector2) -> Vector2:
	for _attempt: int in range(12):
		var candidate: Vector2 = Vector2(
			rng.randf_range(0.18, 0.82),
			rng.randf_range(0.25, 0.78)
		)
		var offset: Vector2 = candidate - start_position
		var distance: float = offset.length()
		if distance < 0.22 or distance > 0.45:
			continue
		if absf(offset.x) < 0.10 and absf(offset.y) > 0.28:
			continue
		return candidate
	return Vector2.ZERO

static func _is_drag_endpoint_valid(
	candidate_time: float,
	start_position: Vector2,
	end_position: Vector2,
	other_notes: Array[NoteData]
) -> bool:
	if end_position == Vector2.ZERO:
		return false
	if end_position.x < 0.18 or end_position.x > 0.82 or end_position.y < 0.25 or end_position.y > 0.78:
		return false
	var distance: float = start_position.distance_to(end_position)
	if distance < 0.22 or distance > 0.45:
		return false
	var midpoint: Vector2 = start_position.lerp(end_position, 0.5)
	for existing_note: NoteData in other_notes:
		if absf(candidate_time - existing_note.time) >= 1.2:
			continue
		if end_position.distance_to(existing_note.normalized_position) < 0.22:
			return false
		if midpoint.distance_to(existing_note.normalized_position) < 0.16:
			return false
		if existing_note.note_type == "drag":
			if end_position.distance_to(existing_note.drag_end_position) < 0.22:
				return false
			if midpoint.distance_to(existing_note.normalized_position.lerp(existing_note.drag_end_position, 0.5)) < 0.18:
				return false
	return true

static func _print_note_mix(notes: Array[NoteData], tap_count: int, hold_count: int, double_count: int, difficulty: String) -> void:
	var targets: Dictionary = _get_special_note_targets(difficulty, notes.size())
	var min_hold: int = int(targets.get("min_hold", 0))
	var min_double: int = int(targets.get("min_double", 0))
	var min_drag: int = int(targets.get("min_drag", 0))
	var drag_count: int = int(_count_note_types(notes).get("drag", 0))
	print("Old tap-only feeling mode restored")
	print("Multiple visible notes allowed, impossible inputs blocked")
	print("Generated notes total: ", notes.size())
	print("Tap notes: ", tap_count)
	print("Hold notes: ", hold_count)
	print("Double notes: ", double_count)
	print("Drag notes: ", drag_count)
	print("Special upgrade targets:")
	print("Target Hold: ", min_hold)
	print("Target Double: ", min_double)
	print("Target Drag: ", min_drag)
	print("Final Tap notes: ", tap_count)
	print("Final Hold notes: ", hold_count)
	print("Final Double notes: ", double_count)
	print("Final Drag notes: ", drag_count)
	if hold_count < min_hold:
		print("Warning: Hold target not fully reached. Wanted ", min_hold, " got ", hold_count)
	if double_count < min_double:
		print("Warning: Double target not fully reached. Wanted ", min_double, " got ", double_count)
	if drag_count < min_drag:
		print("Warning: Drag target not fully reached. Wanted ", min_drag, " got ", drag_count)
	print("Hold ratio: ", float(hold_count) / maxf(float(tap_count + hold_count + double_count + drag_count), 1.0))
	var total_notes: int = tap_count + hold_count + double_count + drag_count
	if total_notes > 0:
		print("Double ratio: ", float(double_count) / float(total_notes))
		print("Drag ratio: ", float(drag_count) / float(total_notes))

static func _debug_validate_no_impossible_inputs(notes: Array[NoteData], difficulty: String) -> void:
	var tap_gap: float = _get_tap_gap_for_difficulty(difficulty)
	var double_gap: float = _get_double_gap_for_difficulty(difficulty)
	var before_hold_gap: float = _get_before_hold_gap_for_difficulty(difficulty)
	var after_hold_gap: float = _get_after_hold_gap_for_difficulty(difficulty)
	for left_index: int in range(notes.size()):
		var left_note: NoteData = notes[left_index]
		for right_index: int in range(left_index + 1, notes.size()):
			var right_note: NoteData = notes[right_index]
			var time_diff: float = absf(left_note.time - right_note.time)
			if left_note.note_type == "tap" and right_note.note_type == "tap" and time_diff < tap_gap:
				push_error("IMPOSSIBLE INPUT CONFLICT between taps at " + str(left_note.time) + " and " + str(right_note.time))
			if (left_note.note_type == "double" or right_note.note_type == "double") and time_diff < double_gap:
				push_error("IMPOSSIBLE INPUT CONFLICT near double at " + str(left_note.time) + " and " + str(right_note.time))
			if left_note.note_type == "hold":
				var left_hold_start: float = left_note.time - before_hold_gap
				var left_hold_end: float = left_note.time + left_note.duration + after_hold_gap
				if right_note.time >= left_hold_start and right_note.time <= left_hold_end:
					push_error("HOLD LOCK CONFLICT: note at " + str(right_note.time) + " inside hold from " + str(left_hold_start) + " to " + str(left_hold_end))
			if right_note.note_type == "hold":
				var right_hold_start: float = right_note.time - before_hold_gap
				var right_hold_end: float = right_note.time + right_note.duration + after_hold_gap
				if left_note.time >= right_hold_start and left_note.time <= right_hold_end:
					push_error("HOLD LOCK CONFLICT: note at " + str(left_note.time) + " inside hold from " + str(right_hold_start) + " to " + str(right_hold_end))
			if left_note.note_type == "double":
				var left_double_start: float = left_note.time - MIN_BEFORE_DOUBLE_GAP
				var left_double_end: float = left_note.time + _get_after_double_gap_for_difficulty(difficulty)
				if right_note.time >= left_double_start and right_note.time <= left_double_end:
					push_error("DOUBLE LOCK CONFLICT: note at " + str(right_note.time) + " inside double from " + str(left_double_start) + " to " + str(left_double_end))
			if right_note.note_type == "double":
				var right_double_start: float = right_note.time - MIN_BEFORE_DOUBLE_GAP
				var right_double_end: float = right_note.time + _get_after_double_gap_for_difficulty(difficulty)
				if left_note.time >= right_double_start and left_note.time <= right_double_end:
					push_error("DOUBLE LOCK CONFLICT: note at " + str(left_note.time) + " inside double from " + str(right_double_start) + " to " + str(right_double_end))
			if left_note.note_type == "drag":
				var left_drag_start: float = left_note.time - DRAG_PRE_BUFFER
				var left_drag_end: float = left_note.time + left_note.drag_duration + DRAG_POST_BUFFER
				if right_note.time >= left_drag_start and right_note.time <= left_drag_end:
					push_error("DRAG LOCK CONFLICT: note at " + str(right_note.time) + " inside drag from " + str(left_drag_start) + " to " + str(left_drag_end))
			if right_note.note_type == "drag":
				var right_drag_start: float = right_note.time - DRAG_PRE_BUFFER
				var right_drag_end: float = right_note.time + right_note.drag_duration + DRAG_POST_BUFFER
				if left_note.time >= right_drag_start and left_note.time <= right_drag_end:
					push_error("DRAG LOCK CONFLICT: note at " + str(left_note.time) + " inside drag from " + str(right_drag_start) + " to " + str(right_drag_end))
			if time_diff < 1.2:
				var min_distance: float = _get_min_position_distance_for_types(left_note.note_type, right_note.note_type)
				if left_note.normalized_position.distance_to(right_note.normalized_position) < min_distance:
					push_error("POSITION STACK CONFLICT between notes at " + str(left_note.time) + " and " + str(right_note.time))

static func _generate_separated_position(rng: RandomNumberGenerator, previous_position: Vector2) -> Vector2:
	var candidate: Vector2 = Vector2.ZERO
	for _attempt: int in range(12):
		candidate = Vector2(
			rng.randf_range(0.18, 0.82),
			rng.randf_range(0.25, 0.78)
		)
		if previous_position.x < 0.0 or candidate.distance_to(previous_position) >= 0.22:
			break
	if previous_position.x >= 0.0 and candidate.distance_to(previous_position) < 0.22:
		var fallback_x: float = 0.82 if previous_position.x < 0.5 else 0.18
		var fallback_y: float = 0.78 if previous_position.y < 0.515 else 0.25
		candidate = Vector2(fallback_x, fallback_y)
	return candidate

static func create_test_map() -> Array[NoteData]:
	var notes: Array[NoteData] = []
	var position_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	position_rng.seed = hash("test_map_random_positions")
	var t: float = 1.0
	var index: int = 0
	var approach_time: float = 1.2
	while t <= 45.0:
		var note: NoteData = NoteData.new()
		var note_type: String = "tap"
		var duration: float = 0.0
		if not _is_target_time_valid(t, note_type, duration, notes, "Normal"):
			if note_type != "tap" and _is_target_time_valid(t, "tap", 0.0, notes, "Normal"):
				note_type = "tap"
				duration = 0.0
			else:
				t += 0.75
				index += 1
				continue
		var position_result: Dictionary = _pick_random_valid_position(position_rng, t, note_type, duration, notes, approach_time)
		if not bool(position_result.get("valid", false)):
			t += 0.75
			index += 1
			continue
		var position: Vector2 = position_result["position"]
		note.setup(t, position, note_type, duration)
		notes.append(note)
		index += 1
		if index % 8 == 0:
			t += 0.5
		else:
			t += 0.75
	_upgrade_notes_to_special_types(notes, "Normal", "test_map", 45.0)
	var final_counts: Dictionary = _count_note_types(notes)
	_print_note_mix(notes, int(final_counts.get("tap", 0)), int(final_counts.get("hold", 0)), int(final_counts.get("double", 0)), "Normal")
	_debug_validate_no_impossible_inputs(notes, "Normal")
	return notes
