extends Control

signal home_requested
signal library_requested
signal profile_requested
signal shop_requested
signal main_menu_requested
signal friends_requested
signal settings_requested

@onready var level_label: Label = $HubChrome/TopBar/HBoxContainer/LevelBox/LevelLabel
@onready var xp_label: Label = $HubChrome/TopBar/HBoxContainer/LevelBox/XpLabel
@onready var songers_label: Label = $HubChrome/TopBar/HBoxContainer/SongersBox/SongersLabel
@onready var settings_button: Button = $HubChrome/TopBar/HBoxContainer/SettingsButton
@onready var shop_nav_button: Button = $HubChrome/BottomNav/HBoxContainer/ShopNavButton
@onready var music_nav_button: Button = $HubChrome/BottomNav/HBoxContainer/MusicNavButton
@onready var home_nav_button: Button = $HubChrome/BottomNav/HBoxContainer/HomeNavButton
@onready var friends_nav_button: Button = $HubChrome/BottomNav/HBoxContainer/FriendsNavButton
@onready var profile_nav_button: Button = $HubChrome/BottomNav/HBoxContainer/ProfileNavButton

func _ready() -> void:
	shop_nav_button.pressed.connect(_on_shop_pressed)
	music_nav_button.pressed.connect(_on_music_pressed)
	home_nav_button.pressed.connect(_on_home_pressed)
	friends_nav_button.pressed.connect(_on_friends_pressed)
	profile_nav_button.pressed.connect(_on_profile_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	_refresh_top_bar()
	_highlight_nav_button(shop_nav_button)
	CoreScreens.shop(self)

func _refresh_top_bar() -> void:
	if SaveManager.profile == null:
		level_label.text = "Nivell 1"
		xp_label.text = "XP: 0 / 100"
		songers_label.text = "0 Songers"
		return
	var profile: PlayerProfile = SaveManager.profile
	level_label.text = "Nivell " + str(profile.level)
	xp_label.text = "XP: %s / %s" % [profile.get_current_level_xp(), profile.get_xp_for_next_level()]
	songers_label.text = str(profile.total_songers) + " Songers"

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

func _on_shop_pressed() -> void:
	_refresh_top_bar()

func _on_music_pressed() -> void:
	library_requested.emit()

func _on_home_pressed() -> void:
	home_requested.emit()

func _on_friends_pressed() -> void:
	friends_requested.emit()

func _on_profile_pressed() -> void:
	profile_requested.emit()

func _on_settings_pressed() -> void:
	settings_requested.emit()
