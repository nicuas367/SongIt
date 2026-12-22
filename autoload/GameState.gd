extends Node

var score: int = 0
var song_completed := false
var max_combo: int = 0
var perfect_count: int = 0
var good_count: int = 0
var miss_count: int = 0
var accuracy: float = 0.0
var song_title: String = "Test Song"
var difficulty: String = "Normal"
var selected_song_path: String = "res://assets/audio/songs/test_song.ogg"
var selected_song_source: String = "builtin"
var verified_stream: AudioStreamMP3 = null
var selected_online_track: OnlineTrack = null
var songers_earned: int = 0
var xp_earned: int = 0
var rank: String = "D"
var new_record: bool = false
var new_best_score: bool = false
var new_best_accuracy: bool = false
var new_best_combo: bool = false
var new_best_rank: bool = false
var previous_best_score: int = 0
var previous_best_accuracy: float = 0.0
var previous_best_combo: int = 0
var previous_best_rank: String = "D"
var is_tutorial_mode: bool = false
var tutorial_step: int = 0

func reset_run() -> void:
	song_completed = false
	score = 0
	max_combo = 0
	perfect_count = 0
	good_count = 0
	miss_count = 0
	accuracy = 0.0
	songers_earned = 0
	xp_earned = 0
	rank = "D"
	new_record = false
	new_best_score = false
	new_best_accuracy = false
	new_best_combo = false
	new_best_rank = false
	previous_best_score = 0
	previous_best_accuracy = 0.0
	previous_best_combo = 0
	previous_best_rank = "D"

func reset_runtime_state() -> void:
	reset_run()
	song_title = ""
	difficulty = ""
	selected_song_path = ""
	selected_song_source = ""
	verified_stream = null
	selected_online_track = null
	is_tutorial_mode = false
	tutorial_step = 0

func calculate_rewards() -> void:
	var total_hits: int = perfect_count + good_count
	var base_songers: int = int(float(score) / 1000.0)
	if total_hits > 0:
		base_songers = maxi(base_songers, 1)
	if accuracy >= 90.0:
		base_songers += 5
	songers_earned = base_songers
	xp_earned = total_hits * 2 + perfect_count
	if accuracy >= 80.0:
		xp_earned += 20
