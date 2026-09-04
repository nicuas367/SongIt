extends RefCounted
class_name AudioAnalysisResult

var duration: float = 0.0
var estimated_bpm: float = 120.0
var bpm_confidence: float = 0.0
var energy_points: Array[Dictionary] = []
var accents: Array[Dictionary] = []
var sections: Array[Dictionary] = []
var silence_ranges: Array[Dictionary] = []
var energy_rises: Array[Dictionary] = []
var window_seconds: float = 0.075

func energy_at(time: float) -> float:
	if energy_points.is_empty():
		return 0.0
	var index: int = clampi(int(time / window_seconds), 0, energy_points.size() - 1)
	return float(energy_points[index]["smoothed_energy"])

func mean_energy(start: float, end: float) -> float:
	var total: float = 0.0
	var count: int = 0
	var time: float = start
	while time <= end:
		total += energy_at(time)
		count += 1
		time += window_seconds
	return total / maxf(count, 1.0)

func is_silent(time: float, end: float = -1.0) -> bool:
	end = maxf(end, time)
	for silence: Dictionary in silence_ranges:
		if float(silence["start"]) > end:
			break
		if float(silence["end"]) > time and float(silence["start"]) <= end:
			return true
	return false

func section_at(time: float) -> String:
	for section: Dictionary in sections:
		if time >= float(section["start"]) and time < float(section["end"]):
			return str(section["type"])
	return "normal"

func accent_at(time: float) -> float:
	var strength: float = 0.0
	for accent: Dictionary in accents:
		var accent_time: float = float(accent["time"])
		if accent_time > time + 0.12:
			break
		if absf(time - accent_time) <= 0.12:
			strength = maxf(strength, float(accent["strength"]))
	return strength

func rise_at(time: float) -> float:
	var strength: float = 0.0
	for rise: Dictionary in energy_rises:
		if float(rise["start"]) > time + 0.2:
			break
		if time >= float(rise["start"]) - 0.2 and time <= float(rise["end"]):
			strength = maxf(strength, float(rise["strength"]))
	return strength

func to_dictionary() -> Dictionary:
	return {"duration": duration, "estimated_bpm": estimated_bpm,
		"bpm_confidence": bpm_confidence, "window_seconds": window_seconds,
		"energy_points": energy_points, "accents": accents, "sections": sections,
		"silence_ranges": silence_ranges, "energy_rises": energy_rises}

# Cache is untrusted input: reject incomplete, unbounded or nonnumeric records.
static func from_dictionary(data: Dictionary) -> AudioAnalysisResult:
	for field: String in ["duration", "estimated_bpm", "bpm_confidence", "window_seconds"]:
		if not _number(data.get(field)):
			return null
	if float(data.duration) <= 0.0 or float(data.duration) > 1800.0:
		return null
	if float(data.window_seconds) < 0.05 or float(data.window_seconds) > 0.10:
		return null
	if float(data.estimated_bpm) < 60.0 or float(data.estimated_bpm) > 200.0:
		return null
	if float(data.bpm_confidence) < 0.0 or float(data.bpm_confidence) > 1.0:
		return null
	var schemas: Dictionary = {
		"energy_points": ["time", "energy", "smoothed_energy", "delta"],
		"accents": ["time", "strength"], "sections": ["start", "end", "energy"],
		"silence_ranges": ["start", "end", "energy"],
		"energy_rises": ["start", "end", "strength"]}
	for field: String in schemas:
		if not data.get(field) is Array or data[field].size() > 36001:
			return null
		var last_time: float = -1.0
		for item: Variant in data[field]:
			if not item is Dictionary:
				return null
			for key: String in schemas[field]:
				if not _number(item.get(key)):
					return null
			var time: float = float(item.get("time", item.get("start", -1.0)))
			if time < last_time or time < 0.0 or time > float(data.duration) + 0.1:
				return null
			last_time = time
			if item.has("end") and (float(item.end) < time or float(item.end) > float(data.duration) + 0.1):
				return null
			for key: String in ["energy", "smoothed_energy", "strength"]:
				if item.has(key) and (float(item[key]) < 0.0 or float(item[key]) > 1.0):
					return null
			if field == "sections" and item.get("type") not in ["calm", "normal", "intense"]:
				return null
			if field == "energy_points" and not item.get("is_peak") is bool:
				return null
	if data.energy_points.size() != int(ceil(float(data.duration) / float(data.window_seconds))):
		return null
	for index: int in range(data.energy_points.size()):
		if absf(float(data.energy_points[index].time) - index * float(data.window_seconds)) > 0.001:
			return null
	var result: AudioAnalysisResult = AudioAnalysisResult.new()
	result.duration = data.duration
	result.estimated_bpm = data.estimated_bpm
	result.bpm_confidence = data.bpm_confidence
	result.window_seconds = data.window_seconds
	result.energy_points.assign(data.energy_points)
	result.accents.assign(data.accents)
	result.sections.assign(data.sections)
	result.silence_ranges.assign(data.silence_ranges)
	result.energy_rises.assign(data.energy_rises)
	return result

static func _number(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(float(value))
