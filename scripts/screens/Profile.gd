extends Control

signal home_requested
signal library_requested
signal profile_requested
signal main_menu_requested
signal shop_requested
signal settings_requested
signal data_reset_completed(message: String)

@onready var level_label: Label = $HubChrome/TopBar/HBoxContainer/LevelBox/LevelLabel
@onready var xp_label: Label = $HubChrome/TopBar/HBoxContainer/LevelBox/XpLabel
@onready var songers_label: Label = $HubChrome/TopBar/HBoxContainer/SongersBox/SongersLabel
@onready var settings_button: Button = $HubChrome/TopBar/HBoxContainer/SettingsButton
@onready var shop_nav_button: Button = $HubChrome/BottomNav/HBoxContainer/ShopNavButton
@onready var music_nav_button: Button = $HubChrome/BottomNav/HBoxContainer/MusicNavButton
@onready var home_nav_button: Button = $HubChrome/BottomNav/HBoxContainer/HomeNavButton
@onready var profile_nav_button: Button = $HubChrome/BottomNav/HBoxContainer/ProfileNavButton
@onready var level_label_big: Label = $MainContent/LevelLabelBig
@onready var total_songers_label: Label = $MainContent/TotalSongersLabel
@onready var total_xp_label: Label = $MainContent/TotalXpLabel
@onready var games_played_label: Label = $MainContent/GamesPlayedLabel
@onready var best_score_label: Label = $MainContent/BestScoreLabel
@onready var best_combo_label: Label = $MainContent/BestComboLabel
@onready var best_accuracy_label: Label = $MainContent/BestAccuracyLabel
@onready var song_records_count_label: Label = $MainContent/SongRecordsCountLabel
@onready var pending_chests_label: Label = $MainContent/PendingChestsLabel
@onready var opened_chests_label: Label = $MainContent/OpenedChestsLabel
@onready var reset_profile_button: Button = $MainContent/ResetProfileButton
@onready var reset_confirmation_dialog: ConfirmationDialog = $ResetConfirmationDialog

func _ready() -> void:
	music_nav_button.pressed.connect(_on_music_pressed)
	home_nav_button.pressed.connect(_on_home_pressed)
	profile_nav_button.pressed.connect(_on_profile_pressed)
	shop_nav_button.pressed.connect(_on_shop_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	reset_profile_button.pressed.connect(_on_reset_profile_pressed)
	reset_confirmation_dialog.confirmed.connect(_on_reset_confirmed)
	_configure_reset_confirmation()
	_refresh_profile()
	_highlight_nav_button(profile_nav_button)
	CoreScreens.profile(self)

func _refresh_profile() -> void:
	var profile: PlayerProfile = SaveManager.profile
	if profile == null:
		profile = PlayerProfile.new()
	level_label.text = "Nivell " + str(profile.level)
	xp_label.text = "XP: %s / %s" % [profile.get_current_level_xp(), profile.get_xp_for_next_level()]
	songers_label.text = str(profile.total_songers) + " Songers"
	level_label_big.text = "Nivell " + str(profile.level)
	total_songers_label.text = "Songers totals: " + str(profile.total_songers)
	total_xp_label.text = "XP total: " + str(profile.total_xp)
	games_played_label.text = "Partides jugades: " + str(profile.games_played)
	best_score_label.text = "Millor puntuació: " + str(profile.best_score)
	best_combo_label.text = "Millor combo: " + str(profile.best_combo)
	best_accuracy_label.text = "Millor precisió: " + str(snappedf(profile.best_accuracy, 0.1)) + "%"

	song_records_count_label.text = "Rècords de cançons: " + str(profile.song_records.size())
	pending_chests_label.text = "Cofres pendents: " + str(profile.unopened_chests)
	opened_chests_label.text = "Cofres oberts: " + str(profile.total_chests_opened)

func _highlight_nav_button(button: Button) -> void:
	var active_style: StyleBoxFlat = StyleBoxFlat.new()
	active_style.bg_color = SongItTheme.PURPLE
	active_style.corner_radius_top_left = 18
	active_style.corner_radius_top_right = 18
	active_style.corner_radius_bottom_right = 18
	active_style.corner_radius_bottom_left = 18
	button.add_theme_stylebox_override("normal", active_style)
	button.add_theme_stylebox_override("hover", active_style)
	button.add_theme_stylebox_override("pressed", active_style)

func _on_home_pressed() -> void:
	home_requested.emit()

func _on_music_pressed() -> void:
	library_requested.emit()

func _on_profile_pressed() -> void:
	_refresh_profile()

func _on_shop_pressed() -> void:
	shop_requested.emit()

func _on_reset_profile_pressed() -> void:
	reset_confirmation_dialog.popup_centered(Vector2i(820, 420))

func _on_reset_confirmed() -> void:
	if not SaveManager.reset_all_local_data():
		push_error("No s'han pogut reiniciar totes les dades locals.")
		return
	GameState.reset_runtime_state()
	_refresh_profile()
	data_reset_completed.emit("Dades reiniciades")

func _configure_reset_confirmation() -> void:
	var destructive_style: StyleBoxFlat = StyleBoxFlat.new()
	destructive_style.bg_color = SongItTheme.MISS.darkened(0.35)
	destructive_style.corner_radius_top_left = 12
	destructive_style.corner_radius_top_right = 12
	destructive_style.corner_radius_bottom_right = 12
	destructive_style.corner_radius_bottom_left = 12
	var confirm_button: Button = reset_confirmation_dialog.get_ok_button()
	confirm_button.add_theme_stylebox_override("normal", destructive_style)
	confirm_button.add_theme_stylebox_override("hover", destructive_style)
	confirm_button.add_theme_stylebox_override("pressed", destructive_style)
	confirm_button.add_theme_color_override("font_color", SongItTheme.WHITE)

func _on_settings_pressed() -> void:
	settings_requested.emit()
