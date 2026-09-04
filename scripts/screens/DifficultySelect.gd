extends Control

signal difficulty_selected
signal main_menu_requested

@onready var song_label: Label = $CenterContainer/VBoxContainer/SongLabel
@onready var practice_button: Button = $CenterContainer/VBoxContainer/PracticeButton
@onready var easy_button: Button = $CenterContainer/VBoxContainer/EasyButton
@onready var normal_button: Button = $CenterContainer/VBoxContainer/NormalButton
@onready var hard_button: Button = $CenterContainer/VBoxContainer/HardButton
@onready var expert_button: Button = $CenterContainer/VBoxContainer/ExpertButton
@onready var back_button: Button = $CenterContainer/VBoxContainer/BackButton

var selected_difficulty: String = "Normal"

func _ready() -> void:
	song_label.text = GameState.song_title
	practice_button.pressed.connect(_on_practice_pressed)
	easy_button.pressed.connect(_on_easy_pressed)
	normal_button.pressed.connect(_on_normal_pressed)
	hard_button.pressed.connect(_on_hard_pressed)
	expert_button.pressed.connect(_on_expert_pressed)
	back_button.pressed.connect(_on_back_pressed)
	if GameState.difficulty in ["Practice", "Fàcil", "Normal", "Difícil", "Expert"]:
		selected_difficulty = GameState.difficulty
	CoreScreens.difficulty(self)

func _select_difficulty(value: String) -> void:
	selected_difficulty = value
	CoreScreens.update_difficulty(self)

func _on_play_pressed() -> void:
	GameState.difficulty = selected_difficulty
	print("Dificultat seleccionada: ", GameState.difficulty)
	print("Cançó actual: ", GameState.song_title)
	difficulty_selected.emit()

func _on_practice_pressed() -> void:
	_select_difficulty("Practice")

func _on_easy_pressed() -> void:
	_select_difficulty("Fàcil")

func _on_normal_pressed() -> void:
	_select_difficulty("Normal")

func _on_hard_pressed() -> void:
	_select_difficulty("Difícil")

func _on_expert_pressed() -> void:
	_select_difficulty("Expert")

func _on_back_pressed() -> void:
	main_menu_requested.emit()
