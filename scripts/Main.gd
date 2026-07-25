extends Control

@onready var screen_container: Control = $ScreenContainer

const MAIN_MENU_SCENE := preload("res://scenes/screens/MainMenu.tscn")
const GAMEPLAY_SCENE := preload("res://scenes/screens/Gameplay.tscn")
const RESULTS_SCENE := preload("res://scenes/screens/Results.tscn")
const SONG_LIBRARY_SCENE := preload("res://scenes/screens/SongLibrary.tscn")
const DIFFICULTY_SELECT_SCENE := preload("res://scenes/screens/DifficultySelect.tscn")
const PROFILE_SCENE := preload("res://scenes/screens/Profile.tscn")
const SHOP_SCENE := preload("res://scenes/screens/Shop.tscn")
const SETTINGS_SCENE := preload("res://scenes/screens/Settings.tscn")
const TUTORIAL_SCENE := preload("res://scenes/screens/Tutorial.tscn")

var current_screen: Node = null
var tutorial_auto_open_checked: bool = false

func _ready() -> void:
	call_deferred("_show_initial_screen")

func _show_initial_screen() -> void:
	if tutorial_auto_open_checked:
		return
	tutorial_auto_open_checked = true
	if SaveManager.profile != null and not SaveManager.profile.tutorial_completed:
		GameState.is_tutorial_mode = true
		show_tutorial()
		return
	show_main_menu()

func clear_screen() -> void:
	if current_screen != null:
		current_screen.queue_free()
		current_screen = null

func set_screen(scene: PackedScene) -> void:
	clear_screen()
	current_screen = scene.instantiate()
	screen_container.add_child(current_screen)

	if current_screen.has_signal("start_game_requested"):
		current_screen.start_game_requested.connect(show_difficulty_select)
	if current_screen.has_signal("practice_requested"):
		current_screen.practice_requested.connect(show_gameplay)
	if current_screen.has_signal("library_requested"):
		current_screen.library_requested.connect(show_song_library)
	if current_screen.has_signal("profile_requested"):
		current_screen.profile_requested.connect(show_profile)
	if current_screen.has_signal("shop_requested"):
		current_screen.shop_requested.connect(show_shop)
	if current_screen.has_signal("settings_requested"):
		current_screen.settings_requested.connect(show_settings)
	if current_screen.has_signal("home_requested"):
		current_screen.home_requested.connect(show_main_menu)
	if current_screen.has_signal("song_selected"):
		current_screen.song_selected.connect(show_difficulty_select)
	if current_screen.has_signal("difficulty_selected"):
		current_screen.difficulty_selected.connect(show_gameplay)
	if current_screen.has_signal("results_requested"):
		current_screen.results_requested.connect(show_results)
	if current_screen.has_signal("main_menu_requested"):
		current_screen.main_menu_requested.connect(show_main_menu)
	if current_screen.has_signal("restart_requested"):
		current_screen.restart_requested.connect(show_gameplay)
	if current_screen.has_signal("data_reset_completed"):
		current_screen.data_reset_completed.connect(_on_data_reset_completed)
	if current_screen.has_signal("tutorial_requested"):
		current_screen.tutorial_requested.connect(show_tutorial)

func show_main_menu() -> void:
	set_screen(MAIN_MENU_SCENE)

func show_gameplay() -> void:
	GameState.reset_run()
	set_screen(GAMEPLAY_SCENE)

func show_song_library() -> void:
	set_screen(SONG_LIBRARY_SCENE)

func show_difficulty_select() -> void:
	set_screen(DIFFICULTY_SELECT_SCENE)

func show_profile() -> void:
	set_screen(PROFILE_SCENE)

func show_shop() -> void:
	set_screen(SHOP_SCENE)

func show_settings() -> void:
	set_screen(SETTINGS_SCENE)

func show_tutorial() -> void:
	GameState.is_tutorial_mode = true
	set_screen(TUTORIAL_SCENE)

func show_results() -> void:
	GameState.calculate_rewards()
	set_screen(RESULTS_SCENE)

func _on_data_reset_completed(message: String) -> void:
	show_main_menu()
	if current_screen != null and current_screen.has_method("show_status_message"):
		current_screen.call("show_status_message", message)
