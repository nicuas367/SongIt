extends Control

signal restart_requested
signal main_menu_requested

@onready var title_label: Label = $CenterContainer/VBoxContainer/TitleLabel
@onready var rank_label: Label = $CenterContainer/VBoxContainer/RankLabel
@onready var record_label: Label = $CenterContainer/VBoxContainer/RecordLabel
@onready var score_label: Label = $CenterContainer/VBoxContainer/ScoreLabel
@onready var accuracy_label: Label = $CenterContainer/VBoxContainer/AccuracyLabel
@onready var combo_label: Label = $CenterContainer/VBoxContainer/ComboLabel
@onready var previous_best_label: Label = $CenterContainer/VBoxContainer/PreviousBestLabel
@onready var record_details_label: Label = $CenterContainer/VBoxContainer/RecordDetailsLabel
@onready var hit_stats_label: Label = $CenterContainer/VBoxContainer/HitStatsLabel
@onready var rewards_label: Label = $CenterContainer/VBoxContainer/RewardsLabel
@onready var total_songers_label: Label = $CenterContainer/VBoxContainer/TotalSongersLabel
@onready var level_label: Label = $CenterContainer/VBoxContainer/LevelLabel
@onready var xp_label: Label = $CenterContainer/VBoxContainer/XpLabel
@onready var best_score_label: Label = $CenterContainer/VBoxContainer/BestScoreLabel
@onready var chest_reward_icon: TextureRect = $CenterContainer/VBoxContainer/ChestRewardIcon
@onready var chest_reward_label: Label = $CenterContainer/VBoxContainer/ChestRewardLabel
@onready var pending_chests_label: Label = $CenterContainer/VBoxContainer/PendingChestsLabel
@onready var restart_button: Button = $CenterContainer/VBoxContainer/RestartButton
@onready var main_menu_button: Button = $CenterContainer/VBoxContainer/MainMenuButton

var rewards_applied: bool = false
var chest_won: bool = false
var record_tween: Tween = null

func _ready() -> void:
	restart_button.pressed.connect(_on_restart_pressed)
	main_menu_button.pressed.connect(_on_main_menu_pressed)
	GameState.calculate_rewards()
	_apply_results_once()
	_fill_results()
	CoreScreens.results(self)

func _apply_results_once() -> void:
	if rewards_applied:
		return
	if SaveManager.profile == null:
		SaveManager.load_profile()
	if SaveManager.profile == null:
		return
	SaveManager.profile.add_run_results(
		GameState.score,
		GameState.max_combo,
		GameState.accuracy,
		GameState.songers_earned,
		GameState.xp_earned
	)
	_apply_song_record_once()
	_try_award_chest()
	SaveManager.save_profile()
	rewards_applied = true
	print("Songers totals: ", SaveManager.profile.total_songers)
	print("XP total: ", SaveManager.profile.total_xp)
	print("Nivell: ", SaveManager.profile.level)

func _apply_song_record_once() -> void:
	GameState.rank = SaveManager.profile.get_rank_from_accuracy(GameState.accuracy)
	if not GameState.song_completed and GameState.score == 0:
		GameState.new_record = false
		return
	var record_result: Dictionary = SaveManager.profile.update_song_record(
		GameState.song_title,
		GameState.difficulty,
		GameState.score,
		GameState.accuracy,
		GameState.max_combo,
		GameState.rank,
		GameState.selected_song_path if GameState.selected_song_source == "verified" else ""
	)
	var previous_record_value: Variant = record_result.get("previous_record", {})
	var previous_record: Dictionary = {}
	if previous_record_value is Dictionary:
		previous_record = previous_record_value as Dictionary
	GameState.previous_best_score = int(previous_record.get("best_score", 0))
	GameState.previous_best_accuracy = float(previous_record.get("best_accuracy", 0.0))
	GameState.previous_best_combo = int(previous_record.get("best_combo", 0))
	GameState.previous_best_rank = str(previous_record.get("best_rank", "D"))
	GameState.new_record = record_result.get("new_record", false) == true
	GameState.new_best_score = record_result.get("new_best_score", false) == true
	GameState.new_best_accuracy = record_result.get("new_best_accuracy", false) == true
	GameState.new_best_combo = record_result.get("new_best_combo", false) == true
	GameState.new_best_rank = record_result.get("new_best_rank", false) == true

func _try_award_chest() -> void:
	var chance: float = _calculate_chest_chance()
	if chance <= 0.0:
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.randomize()
	if rng.randf() <= chance:
		_award_chest()

func _calculate_chest_chance() -> float:
	var chance: float = 0.0
	var total_hits: int = GameState.perfect_count + GameState.good_count
	if total_hits >= 20:
		chance += 0.20
	if GameState.accuracy >= 85.0:
		chance += 0.10
	if GameState.difficulty == "Expert":
		chance += 0.10
	return minf(chance, 0.40)

func _award_chest() -> void:
	if chest_won:
		return
	SaveManager.profile.add_chest(1)
	chest_won = true

func _fill_results() -> void:
	title_label.text = "Resultats"
	rank_label.text = "Rang: " + GameState.rank
	rank_label.add_theme_color_override("font_color", _get_rank_color(GameState.rank))
	record_label.text = "Nou rècord!" if GameState.new_record else "Sense nou rècord"
	record_label.add_theme_color_override("font_color", SongItTheme.PERFECT if GameState.new_record else SongItTheme.SECONDARY)
	score_label.text = "Puntuació: " + str(GameState.score)
	accuracy_label.text = "Precisió: " + str(round(GameState.accuracy * 10.0) / 10.0) + "%"
	combo_label.text = "Combo màxim: " + str(GameState.max_combo)
	previous_best_label.text = "Millor anterior: " + str(GameState.previous_best_score) + " punts"
	record_details_label.text = _get_record_details_text()
	hit_stats_label.text = "Perfect: %s · Good: %s · Miss: %s" % [GameState.perfect_count, GameState.good_count, GameState.miss_count]
	rewards_label.text = "+%s Songers · +%s XP" % [GameState.songers_earned, GameState.xp_earned]

	var profile: PlayerProfile = SaveManager.profile
	total_songers_label.text = "Total Songers: " + str(profile.total_songers)
	level_label.text = "Nivell: " + str(profile.level)
	xp_label.text = "XP: %s / %s" % [profile.get_current_level_xp(), profile.get_xp_for_next_level()]
	best_score_label.text = "Millor puntuació: " + str(profile.best_score)

	chest_reward_icon.visible = chest_won
	chest_reward_label.text = "Has guanyat un cofre!" if chest_won else ""
	pending_chests_label.text = "Cofres pendents: " + str(profile.unopened_chests)
	if GameState.new_record:
		_animate_record_label()

func _get_rank_color(rank: String) -> Color:
	match rank:
		"S":
			return SongItTheme.PERFECT
		"A":
			return SongItTheme.PURPLE_BRIGHT
		"B":
			return SongItTheme.GOOD
		"C":
			return SongItTheme.SECONDARY
		_:
			return SongItTheme.MISS

func _get_record_details_text() -> String:
	var improvements: Array[String] = []
	if GameState.new_best_score:
		improvements.append("puntuació")
	if GameState.new_best_accuracy:
		improvements.append("precisió")
	if GameState.new_best_combo:
		improvements.append("combo")
	if GameState.new_best_rank:
		improvements.append("rang")
	if improvements.is_empty():
		return "Segueix intentant-ho"
	return "Millores: " + ", ".join(improvements)

func _animate_record_label() -> void:
	if record_tween != null and record_tween.is_valid():
		record_tween.kill()
	record_label.pivot_offset = record_label.size * 0.5
	record_label.scale = Vector2.ONE * 1.2
	record_tween = create_tween()
	record_tween.tween_property(record_label, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _on_restart_pressed() -> void:
	restart_requested.emit()

func _on_main_menu_pressed() -> void:
	main_menu_requested.emit()
