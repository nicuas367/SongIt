extends Resource
class_name PlayerProfile

var total_songers: int = 0
var total_xp: int = 0
var level: int = 1
var games_played: int = 0
var best_score: int = 0
var best_combo: int = 0
var best_accuracy: float = 0.0
var owned_note_colors: Array[String] = ["purple"]
var equipped_note_color: String = "purple"
var unopened_chests: int = 0
var total_chests_opened: int = 0
var recent_songs: Array[Dictionary] = []
var audio_offset_ms: int = 0
var song_records: Dictionary = {}
var tutorial_completed: bool = false

static func create_default_profile() -> PlayerProfile:
	var default_profile: PlayerProfile = PlayerProfile.new()
	default_profile.reset_to_defaults()
	return default_profile

func reset_to_defaults() -> void:
	total_songers = 0
	total_xp = 0
	level = 1
	games_played = 0
	best_score = 0
	best_combo = 0
	best_accuracy = 0.0
	owned_note_colors = ["purple"]
	equipped_note_color = "purple"
	unopened_chests = 0
	total_chests_opened = 0
	recent_songs.clear()
	audio_offset_ms = 0
	song_records.clear()
	tutorial_completed = false

func mark_tutorial_completed() -> void:
	tutorial_completed = true

func add_run_results(score: int, max_combo: int, accuracy: float, songers: int, xp: int) -> void:
	total_songers += maxi(songers, 0)
	total_xp += maxi(xp, 0)
	games_played += 1
	best_score = maxi(best_score, score)
	best_combo = maxi(best_combo, max_combo)
	best_accuracy = maxf(best_accuracy, accuracy)
	recalculate_level()

func recalculate_level() -> void:
	level = 1
	var remaining_xp: int = maxi(total_xp, 0)
	var required_xp: int = get_xp_for_next_level()
	while remaining_xp >= required_xp:
		remaining_xp -= required_xp
		level += 1
		required_xp = get_xp_for_next_level()

func get_xp_for_next_level() -> int:
	return 100 + ((level - 1) * 50)

func get_current_level_xp() -> int:
	var spent_xp: int = 0
	for completed_level: int in range(1, level):
		spent_xp += 100 + ((completed_level - 1) * 50)
	return maxi(total_xp - spent_xp, 0)

func get_current_level_progress() -> float:
	var required_xp: int = get_xp_for_next_level()
	if required_xp <= 0:
		return 0.0
	return clampf(float(get_current_level_xp()) / float(required_xp), 0.0, 1.0)

func owns_note_color(color_id: String) -> bool:
	return owned_note_colors.has(color_id)

func unlock_note_color(color_id: String) -> void:
	if not color_id.is_empty() and not owned_note_colors.has(color_id):
		owned_note_colors.append(color_id)

func equip_note_color(color_id: String) -> void:
	if owns_note_color(color_id):
		equipped_note_color = color_id

func add_chest(amount: int = 1) -> void:
	unopened_chests += maxi(amount, 0)

func can_open_chest() -> bool:
	return unopened_chests > 0

func consume_chest() -> bool:
	if not can_open_chest():
		return false
	unopened_chests -= 1
	total_chests_opened += 1
	return true

func add_recent_song(title: String, path: String, cover_path: String = "") -> void:
	var clean_path: String = path.strip_edges()
	if clean_path.is_empty():
		return
	var clean_title: String = title.strip_edges()
	if clean_title.is_empty():
		clean_title = clean_path.get_file()
	var clean_cover_path: String = cover_path.strip_edges()
	for index: int in range(recent_songs.size() - 1, -1, -1):
		if str(recent_songs[index].get("path", "")) == clean_path:
			recent_songs.remove_at(index)
	recent_songs.push_front({
		"title": clean_title,
		"path": clean_path,
		"cover_path": clean_cover_path
	})
	while recent_songs.size() > 10:
		recent_songs.pop_back()

func get_recent_songs() -> Array[Dictionary]:
	return recent_songs

func set_audio_offset_ms(value: int) -> void:
	audio_offset_ms = clampi(value, -300, 300)

func get_audio_offset_seconds() -> float:
	return float(audio_offset_ms) / 1000.0

func get_song_record_key(song_title: String, difficulty: String) -> String:
	return song_title + "::" + difficulty

func get_rank_from_accuracy(accuracy: float) -> String:
	if accuracy >= 95.0:
		return "S"
	if accuracy >= 90.0:
		return "A"
	if accuracy >= 80.0:
		return "B"
	if accuracy >= 65.0:
		return "C"
	return "D"

func is_rank_better(new_rank: String, old_rank: String) -> bool:
	var rank_order: Dictionary = {
		"S": 5,
		"A": 4,
		"B": 3,
		"C": 2,
		"D": 1
	}
	return int(rank_order.get(new_rank, 0)) > int(rank_order.get(old_rank, 0))

func update_song_record(song_title: String, difficulty: String, score: int, accuracy: float, max_combo: int, rank: String, recording_id: String = "") -> Dictionary:
	var clean_song_title: String = song_title.strip_edges()
	if clean_song_title.is_empty():
		clean_song_title = "Test Song"
	var clean_difficulty: String = difficulty.strip_edges()
	if clean_difficulty.is_empty():
		clean_difficulty = "Normal"
	var record_key: String = get_song_record_key(recording_id if not recording_id.is_empty() else clean_song_title, clean_difficulty)
	var has_existing_record: bool = song_records.has(record_key) and song_records[record_key] is Dictionary
	var previous_record: Dictionary = {}
	if has_existing_record:
		previous_record = (song_records[record_key] as Dictionary).duplicate(true)
	var record: Dictionary = previous_record.duplicate(true)
	if record.is_empty():
		record = {
			"song_title": clean_song_title,
			"difficulty": clean_difficulty,
			"best_score": score,
			"best_accuracy": accuracy,
			"best_combo": max_combo,
			"times_played": 1,
			"best_rank": rank
		}
		song_records[record_key] = record
		return {
			"new_record": true,
			"new_best_score": true,
			"new_best_accuracy": true,
			"new_best_combo": true,
			"new_best_rank": true,
			"previous_record": previous_record,
			"record": record
		}
	record["song_title"] = clean_song_title
	record["difficulty"] = clean_difficulty
	record["times_played"] = int(record.get("times_played", 0)) + 1
	var new_best_score: bool = score > int(record.get("best_score", 0))
	var new_best_accuracy: bool = accuracy > float(record.get("best_accuracy", 0.0))
	var new_best_combo: bool = max_combo > int(record.get("best_combo", 0))
	var new_best_rank: bool = is_rank_better(rank, str(record.get("best_rank", "D")))
	if new_best_score:
		record["best_score"] = score
	if new_best_accuracy:
		record["best_accuracy"] = accuracy
	if new_best_combo:
		record["best_combo"] = max_combo
	if new_best_rank:
		record["best_rank"] = rank
	song_records[record_key] = record
	return {
		"new_record": new_best_score or new_best_accuracy or new_best_combo or new_best_rank,
		"new_best_score": new_best_score,
		"new_best_accuracy": new_best_accuracy,
		"new_best_combo": new_best_combo,
		"new_best_rank": new_best_rank,
		"previous_record": previous_record,
		"record": record
	}

func to_dictionary() -> Dictionary:
	var data: Dictionary = {
		"total_songers": total_songers,
		"total_xp": total_xp,
		"level": level,
		"games_played": games_played,
		"best_score": best_score,
		"best_combo": best_combo,
		"best_accuracy": best_accuracy,
		"owned_note_colors": owned_note_colors,
		"equipped_note_color": equipped_note_color,
		"unopened_chests": unopened_chests,
		"total_chests_opened": total_chests_opened,
		"recent_songs": recent_songs,
		"audio_offset_ms": audio_offset_ms,
		"song_records": song_records,
		"tutorial_completed": tutorial_completed
	}
	return data

func from_dictionary(data: Dictionary) -> void:
	reset_to_defaults()
	total_songers = int(data.get("total_songers", 0))
	total_xp = int(data.get("total_xp", 0))
	games_played = int(data.get("games_played", 0))
	best_score = int(data.get("best_score", 0))
	best_combo = int(data.get("best_combo", 0))
	best_accuracy = float(data.get("best_accuracy", 0.0))
	var saved_colors: Variant = data.get("owned_note_colors", [])
	if saved_colors is Array:
		for saved_color: Variant in saved_colors:
			unlock_note_color(str(saved_color))
	equipped_note_color = str(data.get("equipped_note_color", "purple"))
	if not owns_note_color(equipped_note_color):
		equipped_note_color = "purple"
	unopened_chests = maxi(int(data.get("unopened_chests", 0)), 0)
	total_chests_opened = maxi(int(data.get("total_chests_opened", 0)), 0)
	set_audio_offset_ms(int(data.get("audio_offset_ms", 0)))
	recent_songs.clear()
	var saved_recent_songs: Variant = data.get("recent_songs", [])
	if saved_recent_songs is Array:
		for index: int in range(saved_recent_songs.size() - 1, -1, -1):
			var saved_song: Variant = saved_recent_songs[index]
			if saved_song is Dictionary:
				var song_data: Dictionary = saved_song as Dictionary
				var song_title: String = str(song_data.get("title", ""))
				var song_path: String = str(song_data.get("path", ""))
				var cover_path: String = str(song_data.get("cover_path", ""))
				add_recent_song(song_title, song_path, cover_path)
	song_records.clear()
	var saved_song_records: Variant = data.get("song_records", {})
	if saved_song_records is Dictionary:
		var saved_song_records_dict: Dictionary = saved_song_records as Dictionary
		for record_key: Variant in saved_song_records_dict.keys():
			var saved_record: Variant = saved_song_records_dict[record_key]
			if saved_record is Dictionary:
				song_records[str(record_key)] = (saved_record as Dictionary).duplicate(true)
	tutorial_completed = bool(data.get("tutorial_completed", false))
	recalculate_level()
