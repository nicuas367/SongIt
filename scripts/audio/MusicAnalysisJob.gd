extends RefCounted
class_name MusicAnalysisJob

const ANALYSIS_VERSION: int = 1
const CACHE_PATH: String = "user://analysis_cache"
const WINDOW: float = 0.075
const SAMPLE_RATE: float = 22050.0
const MAX_DURATION: float = 1800.0
const MAX_CACHE_BYTES: int = 8000000

var result: AudioAnalysisResult = null
var done: bool = false
var cache_hit: bool = false
var cache_key: String = ""
var _playback: AudioStreamPlayback = null
var _energies: Array[float] = []
var _duration: float = 0.0
var _frames_read: int = 0
var _rate_scale: float = 1.0

func begin(stream: AudioStream, duration: float, path: String, use_cache: bool = true) -> void:
	_duration = duration
	if stream == null or not is_finite(duration) or duration <= 0.0 or duration > MAX_DURATION:
		done = true
		return
	if not (stream is AudioStreamMP3 or stream is AudioStreamWAV or stream is AudioStreamOggVorbis):
		done = true
		return
	cache_key = make_cache_key(stream, path, duration) if use_cache else ""
	if not cache_key.is_empty():
		result = _load_cache(cache_key)
		if result != null:
			cache_hit = true
			done = true
			return
	_playback = stream.instantiate_playback()
	if _playback == null or not _playback.has_method("mix_audio"):
		done = true
		return
	# Decoding is independent of the audible player. Fixed sample rate bounds memory.
	_rate_scale = float(AudioServer.get_mix_rate()) / SAMPLE_RATE
	_playback.start(0.0)

func step() -> bool:
	if done:
		return true
	# Wall clock only limits work per frame, never influences analysis or the seed.
	var deadline: int = Time.get_ticks_usec() + 6000
	while _energies.size() < int(ceil(_duration / WINDOW)):
		var next_frame: int = mini(int(round((_energies.size() + 1) * WINDOW * SAMPLE_RATE)), int(ceil(_duration * SAMPLE_RATE)))
		var count: int = next_frame - _frames_read
		var samples: PackedVector2Array = _playback.mix_audio(_rate_scale, count)
		# Resamplers may return a few fewer frames at EOF. Only pad the final window.
		if samples.size() != count and (_energies.size() + 1 < int(ceil(_duration / WINDOW)) or samples.size() > count):
			print("Analysis decode incomplete at frame ", _frames_read, ": requested ", count, " received ", samples.size(), " rate ", _rate_scale, " position ", _playback.get_playback_position())
			cancel()
			return true
		var sum: float = 0.0
		for sample: Vector2 in samples:
			sum += (sample.x * sample.x + sample.y * sample.y) * 0.5
		_energies.append(sqrt(sum / maxf(count, 1.0)))
		_frames_read = next_frame
		if Time.get_ticks_usec() >= deadline:
			return false
	_playback.stop()
	_playback = null
	result = AudioEnergyAnalyzer.analyze_energy(_energies, _duration, WINDOW)
	_energies.clear()
	done = true
	if result != null and not cache_key.is_empty():
		_store_cache(cache_key, result)
	return true

func cancel() -> void:
	if _playback != null:
		_playback.stop()
	_playback = null
	_energies.clear()
	result = null
	done = true

static func make_cache_key(stream: AudioStream, path: String, duration: float) -> String:
	var actual_path: String = stream.resource_path if not stream.resource_path.is_empty() else path
	var identity: String = actual_path + "|" + str(duration) + "|" + str(ANALYSIS_VERSION)
	if actual_path.begins_with("res://"):
		# Imported sources may not exist in an APK; hash the packaged compressed data.
		var digest: HashingContext = HashingContext.new()
		digest.start(HashingContext.HASH_SHA256)
		if stream is AudioStreamMP3 or stream is AudioStreamWAV:
			digest.update(stream.data)
		elif stream is AudioStreamOggVorbis and stream.packet_sequence != null:
			for page: Array in stream.packet_sequence.packet_data:
				for packet: PackedByteArray in page:
					digest.update(packet)
		else:
			return ""
		identity += "|" + digest.finish().hex_encode()
	else:
		var file: FileAccess = FileAccess.open(actual_path, FileAccess.READ)
		if file == null:
			return ""
		identity += "|%s|%s" % [file.get_length(), FileAccess.get_modified_time(actual_path)]
	return identity.sha256_text()

static func _load_cache(key: String) -> AudioAnalysisResult:
	var file: FileAccess = FileAccess.open(CACHE_PATH.path_join(key + ".json"), FileAccess.READ)
	if file == null or file.get_length() > MAX_CACHE_BYTES:
		return null
	var parser: JSON = JSON.new()
	if parser.parse(file.get_as_text()) != OK:
		return null
	var data: Variant = parser.data
	if not data is Dictionary or data.get("version") != ANALYSIS_VERSION or data.get("key") != key:
		return null
	if not data.get("analysis") is Dictionary:
		return null
	return AudioAnalysisResult.from_dictionary(data.analysis)

static func _store_cache(key: String, analysis: AudioAnalysisResult) -> void:
	if DirAccess.make_dir_recursive_absolute(CACHE_PATH) != OK:
		return
	var path: String = CACHE_PATH.path_join(key + ".json")
	var file: FileAccess = FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify({"version": ANALYSIS_VERSION, "key": key, "analysis": analysis.to_dictionary()}, "", true, true))
	file.close()
	DirAccess.rename_absolute(path + ".tmp", path)
