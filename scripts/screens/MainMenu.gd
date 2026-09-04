extends Control

signal start_game_requested
signal library_requested
signal practice_requested
signal profile_requested
signal shop_requested
signal settings_requested

@onready var level_label: Label = $TopBar/HBoxContainer/LevelBox/LevelLabel
@onready var xp_label: Label = $TopBar/HBoxContainer/LevelBox/XpLabel
@onready var songers_label: Label = $TopBar/HBoxContainer/SongersBox/SongersLabel
@onready var settings_button: Button = $TopBar/HBoxContainer/SettingsButton
@onready var current_song_name_label: Label = $MainContent/CurrentSongCard/VBoxContainer/CurrentSongNameLabel
@onready var current_difficulty_label: Label = $MainContent/CurrentSongCard/VBoxContainer/CurrentDifficultyLabel
@onready var play_button: Button = $MainContent/ActionButtons/PlayButton
@onready var library_button: Button = $MainContent/ActionButtons/LibraryButton
@onready var practice_button: Button = $MainContent/PracticeButton
@onready var chest_icon: TextureRect = $MainContent/ChestPanel/HBoxContainer/ChestIcon
@onready var chest_count_label: Label = $MainContent/ChestPanel/HBoxContainer/VBoxContainer/ChestCountLabel
@onready var open_chest_button: Button = $MainContent/ChestPanel/HBoxContainer/VBoxContainer/OpenChestButton
@onready var chest_result_label: Label = $MainContent/ChestPanel/HBoxContainer/VBoxContainer/ChestResultLabel
@onready var shop_nav_button: Button = $BottomNav/HBoxContainer/ShopNavButton
@onready var music_nav_button: Button = $BottomNav/HBoxContainer/MusicNavButton
@onready var home_nav_button: Button = $BottomNav/HBoxContainer/HomeNavButton
@onready var friends_nav_button: Button = $BottomNav/HBoxContainer/FriendsNavButton
@onready var profile_nav_button: Button = $BottomNav/HBoxContainer/ProfileNavButton

func _ready() -> void:
	play_button.pressed.connect(_on_play_pressed)
	library_button.pressed.connect(_on_library_pressed)
	practice_button.pressed.connect(_on_practice_pressed)
	home_nav_button.pressed.connect(_on_home_pressed)
	music_nav_button.pressed.connect(_on_music_pressed)
	profile_nav_button.pressed.connect(_on_profile_pressed)
	shop_nav_button.pressed.connect(_on_shop_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	open_chest_button.pressed.connect(_open_chest)
	friends_nav_button.disabled = true
	_refresh_profile_summary()
	_refresh_current_song()
	_refresh_chest_panel()
	CoreScreens.home(self)

func _refresh_profile_summary() -> void:
	if SaveManager.profile == null:
		level_label.text = "Nivell 1"
		xp_label.text = "XP: 0 / 100"
		songers_label.text = "0 Songers"
		return
	var profile: PlayerProfile = SaveManager.profile
	level_label.text = "Nivell " + str(profile.level)
	xp_label.text = "XP: %s / %s" % [profile.get_current_level_xp(), profile.get_xp_for_next_level()]
	songers_label.text = str(profile.total_songers) + " Songers"

func _refresh_current_song() -> void:
	var song_title: String = GameState.song_title
	if song_title.is_empty():
		song_title = "Test Song"
	var difficulty: String = GameState.difficulty
	if difficulty.is_empty():
		difficulty = "Normal"
	current_song_name_label.text = song_title
	current_difficulty_label.text = difficulty

func _refresh_chest_panel() -> void:
	if SaveManager.profile == null:
		chest_count_label.text = "Pendents: 0"
		open_chest_button.text = "Cap cofre"
		open_chest_button.disabled = true
		return
	var pending: int = SaveManager.profile.unopened_chests
	chest_count_label.text = "Pendents: " + str(pending)
	open_chest_button.disabled = pending <= 0
	open_chest_button.text = "Obrir cofre" if pending > 0 else "Cap cofre"

func show_status_message(message: String) -> void:
	chest_result_label.text = message

func _open_chest() -> void:
	if SaveManager.profile == null or not SaveManager.profile.consume_chest():
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.randomize()
	var locked_colors: Array[Dictionary] = []
	for item: Dictionary in CosmeticCatalog.get_note_colors():
		var color_id: String = str(item.get("id", ""))
		if not SaveManager.profile.owns_note_color(color_id):
			locked_colors.append(item)
	if rng.randf() < 0.60 or locked_colors.is_empty():
		var minimum_songers: int = 30 if locked_colors.is_empty() else 10
		var maximum_songers: int = 60 if locked_colors.is_empty() else 40
		var reward_songers: int = rng.randi_range(minimum_songers, maximum_songers)
		SaveManager.profile.total_songers += reward_songers
		chest_result_label.text = "Has guanyat " + str(reward_songers) + " Songers!"
	else:
		var reward_index: int = rng.randi_range(0, locked_colors.size() - 1)
		var reward: Dictionary = locked_colors[reward_index]
		var reward_id: String = str(reward.get("id", ""))
		SaveManager.profile.unlock_note_color(reward_id)
		chest_result_label.text = "Has desbloquejat " + str(reward.get("name", reward_id)) + "!"
	SaveManager.save_profile()
	_refresh_profile_summary()
	_refresh_chest_panel()

func _on_play_pressed() -> void:
	if GameState.selected_song_path.is_empty():
		GameState.selected_song_path = "res://assets/audio/songs/test_song.ogg"
		GameState.song_title = "Test Song"
	start_game_requested.emit()

func _on_practice_pressed() -> void:
	GameState.difficulty = "Practice"
	if GameState.selected_song_path.is_empty():
		GameState.selected_song_path = "res://assets/audio/songs/test_song.ogg"
		GameState.song_title = "Test Song"
	practice_requested.emit()

func _on_library_pressed() -> void:
	library_requested.emit()

func _on_home_pressed() -> void:
	_refresh_profile_summary()
	_refresh_current_song()
	_refresh_chest_panel()

func _on_music_pressed() -> void:
	library_requested.emit()

func _on_profile_pressed() -> void:
	profile_requested.emit()

func _on_shop_pressed() -> void:
	shop_requested.emit()

func _on_settings_pressed() -> void:
	settings_requested.emit()
