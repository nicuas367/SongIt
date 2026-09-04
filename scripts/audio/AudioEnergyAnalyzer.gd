extends RefCounted
class_name AudioEnergyAnalyzer

const ESTIMATED_BPM: float = 120.0

static func analyze_energy(values: Array[float], duration: float, window: float = 0.075) -> AudioAnalysisResult:
	if values.size() < 3:
		return null
	var result: AudioAnalysisResult = AudioAnalysisResult.new()
	result.duration = duration
	result.window_seconds = window
	var sorted: Array[float] = values.duplicate()
	sorted.sort()
	var ceiling: float = maxf(sorted[int((sorted.size() - 1) * 0.95)], 0.00001)
	var normalized: Array[float] = []
	for value: float in values:
		if not is_finite(value):
			return null
		normalized.append(snappedf(clampf(value / ceiling, 0.0, 1.0), 0.00001))
	var smooth: Array[float] = _smooth_energy(normalized, 2)
	for index: int in range(values.size()):
		var before: float = smooth[maxi(0, index - 3)]
		var peak: bool = index > 0 and index < values.size() - 1 and normalized[index] > normalized[index - 1] and normalized[index] >= normalized[index + 1]
		result.energy_points.append({"time": snappedf(index * window, 0.00001),
			"energy": normalized[index], "smoothed_energy": snappedf(smooth[index], 0.00001),
			"delta": snappedf(smooth[index] - before, 0.00001), "is_peak": peak})
	result.accents = detect_accents(result.energy_points)
	result.silence_ranges = detect_silence_ranges(result.energy_points, duration, window)
	result.sections = detect_sections(result)
	result.energy_rises = detect_energy_rises(result)
	var tempo: Dictionary = estimate_bpm(result.accents)
	result.estimated_bpm = tempo.bpm
	result.bpm_confidence = tempo.confidence
	return result

static func _smooth_energy(values: Array[float], radius: int) -> Array[float]:
	var result: Array[float] = []
	for index: int in range(values.size()):
		var sum: float = 0.0
		var start: int = maxi(0, index - radius)
		var end: int = mini(values.size(), index + radius + 1)
		for neighbor: int in range(start, end):
			sum += values[neighbor]
		result.append(sum / float(end - start))
	return result

static func detect_accents(points: Array[Dictionary]) -> Array[Dictionary]:
	var accents: Array[Dictionary] = []
	for index: int in range(1, points.size() - 1):
		var point: Dictionary = points[index]
		if not bool(point.is_peak):
			continue
		var baseline: float = 0.0
		var start: int = maxi(0, index - 12)
		for neighbor: int in range(start, index):
			baseline += float(points[neighbor].energy)
		baseline /= maxf(index - start, 1.0)
		var prominence: float = float(point.energy) - baseline
		if float(point.energy) < 0.10 or (prominence < 0.08 and float(point.delta) < 0.07):
			continue
		var strength: float = snappedf(clampf(0.4 * float(point.energy) + 0.6 * maxf(prominence, float(point.delta)), 0.0, 1.0), 0.00001)
		var accent: Dictionary = {"time": point.time, "strength": strength}
		if not accents.is_empty() and float(point.time) - float(accents.back().time) < 0.25:
			if strength > float(accents.back().strength):
				accents[accents.size() - 1] = accent
		else:
			accents.append(accent)
	return accents

static func detect_silence_ranges(points: Array[Dictionary], duration: float, window: float) -> Array[Dictionary]:
	var ranges: Array[Dictionary] = []
	var start: float = -1.0
	var sum: float = 0.0
	var count: int = 0
	for index: int in range(points.size() + 1):
		var time: float = minf(index * window, duration)
		var quiet: bool = index < points.size() and float(points[index].energy) < 0.055
		if quiet:
			if start < 0.0:
				start = time
			sum += float(points[index].energy)
			count += 1
		elif start >= 0.0:
			if time - start >= 0.5:
				ranges.append({"start": start, "end": time, "energy": sum / maxf(count, 1.0)})
			start = -1.0
			sum = 0.0
			count = 0
	return ranges

static func detect_sections(analysis: AudioAnalysisResult) -> Array[Dictionary]:
	var sections: Array[Dictionary] = []
	var means: Array[float] = []
	var start: float = 0.0
	while start < analysis.duration:
		var end: float = minf(start + 4.0, analysis.duration)
		var energy: float = analysis.mean_energy(start, end - analysis.window_seconds)
		means.append(energy)
		sections.append({"start": start, "end": end, "energy": energy, "type": "normal"})
		start = end
	means.sort()
	var low: float = means[int((means.size() - 1) * 0.30)]
	var high: float = means[int((means.size() - 1) * 0.70)]
	for section: Dictionary in sections:
		var energy: float = section.energy
		var accent_count: int = 0
		for accent: Dictionary in analysis.accents:
			if float(accent.time) >= float(section.start) and float(accent.time) < float(section.end):
				accent_count += 1
		var accent_rate: float = accent_count / maxf(float(section.end) - float(section.start), 0.1)
		if energy < 0.07 or (high - low > 0.04 and energy <= low):
			section.type = "calm"
		elif high - low > 0.04 and energy >= high:
			section.type = "intense"
		elif high - low <= 0.04:
			# Nearly uniform songs still differ in rhythmic activity.
			if accent_rate < 1.0 and energy < 0.55: section.type = "calm"
			elif accent_rate >= 1.7: section.type = "intense"
	return sections

static func detect_energy_rises(analysis: AudioAnalysisResult) -> Array[Dictionary]:
	var rises: Array[Dictionary] = []
	var step: int = maxi(1, int(0.75 / analysis.window_seconds))
	for index: int in range(step, analysis.energy_points.size(), step):
		var start: float = float(analysis.energy_points[index - step].time)
		var end: float = float(analysis.energy_points[index].time)
		var strength: float = analysis.energy_at(end) - analysis.energy_at(start)
		var middle: float = analysis.energy_at((start + end) * 0.5)
		if strength > 0.10 and middle >= analysis.energy_at(start) and middle <= analysis.energy_at(end) + 0.04:
			rises.append({"start": start, "end": end, "strength": clampf(strength * 2.0, 0.0, 1.0)})
	return rises

static func estimate_bpm(accents: Array[Dictionary]) -> Dictionary:
	var intervals: Array[float] = []
	for index: int in range(1, accents.size()):
		var interval: float = float(accents[index].time) - float(accents[index - 1].time)
		if interval < 0.25 or interval > 2.0:
			continue
		while interval > 1.0:
			interval *= 0.5
		while interval < 0.30:
			interval *= 2.0
		intervals.append(interval)
	if intervals.size() < 4:
		return {"bpm": ESTIMATED_BPM, "confidence": 0.0}
	var best_interval: float = 0.5
	var best_count: int = 0
	for bpm: int in range(60, 201):
		var interval: float = 60.0 / bpm
		var count: int = 0
		for observed: float in intervals:
			if absf(observed - interval) <= 0.065:
				count += 1
		if count > best_count:
			best_count = count
			best_interval = interval
	var cluster: Array[float] = []
	for observed: float in intervals:
		if absf(observed - best_interval) <= 0.065:
			cluster.append(observed)
	# Average the recurrent cluster to cancel the window's timing quantization.
	best_interval = 0.0
	for interval: float in cluster:
		best_interval += interval
	best_interval /= cluster.size()
	var confidence: float = float(best_count) / intervals.size() * minf(intervals.size() / 16.0, 1.0)
	return {"bpm": clampf(60.0 / best_interval, 60.0, 200.0), "confidence": confidence}

# One explicit legacy fallback. No real-energy decisions are made in this branch.
static func analyze_stream(_stream: AudioStream, song_length: float, difficulty: String, seed_text: String) -> Array[float]:
	print("Audio analysis unavailable, using fallback generator")
	return generate_pseudo_energy_timestamps(song_length, difficulty, seed_text)

static func generate_pseudo_energy_timestamps(song_length: float, difficulty: String, seed_text: String) -> Array[float]:
	var timestamps: Array[float] = []
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash(seed_text + difficulty + "musical_grid")
	var phrase_start: float = 1.0
	while phrase_start <= song_length - 1.0:
		var beats: int = 8 if rng.randf() < 0.55 else 16
		var phrase_type: int = rng.randi_range(0, 2)
		var step: float = 1.0
		match difficulty:
			"Practice", "Pràctica": step = 2.0
			"Fàcil": step = 2.0 if phrase_type == 0 else 1.0
			"Difícil": step = 0.5 if phrase_type == 2 else 1.0
			"Expert": step = 1.0 if phrase_type == 0 else 0.5
		var slot: int = 0
		var time: float = phrase_start
		while time < phrase_start + beats * 0.5 and time <= song_length - 1.0:
			if (phrase_type == 0 and slot % 2 == 0) or (phrase_type == 1 and slot % 4 != 3) or phrase_type == 2:
				timestamps.append(snappedf(time, 0.25))
			slot += 1
			time += step * 0.5
		phrase_start += beats * 0.5
	return timestamps
