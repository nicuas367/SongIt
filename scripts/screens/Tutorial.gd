extends Control

signal home_requested

@onready var title_label: Label = $Header/TitleLabel
@onready var step_label: Label = $Header/StepLabel
@onready var instruction_label: Label = $InstructionPanel/VBoxContainer/InstructionLabel
@onready var secondary_instruction_label: Label = $InstructionPanel/VBoxContainer/SecondaryInstructionLabel
@onready var tutorial_play_area: Control = $TutorialPlayArea
@onready var notes_container: Node2D = $TutorialPlayArea/NotesContainer
@onready var feedback_label: Label = $TutorialPlayArea/FeedbackLabel
@onready var pause_demo_button: Button = $TutorialPlayArea/PauseDemoButton
@onready var combo_label: Label = $TutorialHUD/HBoxContainer/ComboLabel
@onready var lives_label: Label = $TutorialHUD/HBoxContainer/LivesLabel
@onready var action_button: Button = $BottomControls/ActionButton
@onready var skip_button: Button = $BottomControls/SkipButton
@onready var skip_confirmation_dialog: ConfirmationDialog = $SkipConfirmationDialog
@onready var exit_confirmation_dialog: ConfirmationDialog = $ExitConfirmationDialog

const RHYTHM_NOTE_SCENE: PackedScene = preload("res://scenes/gameplay/RhythmNote.tscn")
const NOTE_COLOR: Color = SongItTheme.PURPLE
const NOTE_APPROACH_TIME: float = 1.2
const HOLD_DURATION: float = 1.1
const DRAG_DURATION: float = 0.75

var current_step: int = 0
var lesson_time: float = 0.0
var active_note: RhythmNote = null
var active_hold_pointer_id: int = -1
var active_drag_pointer_id: int = -1
var lesson_locked: bool = false

func _ready() -> void:
	set_process_input(true)
	action_button.pressed.connect(_on_action_pressed)
	skip_button.pressed.connect(_on_skip_pressed)
	skip_confirmation_dialog.confirmed.connect(_complete_and_leave)
	exit_confirmation_dialog.confirmed.connect(_exit_without_completing)
	GameState.is_tutorial_mode = true
	_show_step(0)
	CoreScreens.tutorial(self)

func _process(delta: float) -> void:
	if active_note == null or not is_instance_valid(active_note) or active_note.is_queued_for_deletion():
		return
	lesson_time += delta
	active_note.update_note(lesson_time)

func _input(event: InputEvent) -> void:
	if skip_confirmation_dialog.visible or exit_confirmation_dialog.visible:
		return
	if event is InputEventKey:
		if event.pressed and not event.echo and (event.keycode == KEY_ESCAPE or event.keycode == KEY_BACK):
			_show_exit_confirmation()
			get_viewport().set_input_as_handled()
		return
	if active_note == null or lesson_locked:
		return
	if event is InputEventScreenDrag:
		_handle_drag_motion(event.position, event.index)
		return
	if event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		_handle_drag_motion(event.position, -1)
		return
	var press_position: Vector2 = Vector2.ZERO
	var pointer_id: int = -1
	var is_pointer_event: bool = false
	var is_pressed: bool = false
	if event is InputEventScreenTouch:
		press_position = event.position
		pointer_id = event.index
		is_pointer_event = true
		is_pressed = event.pressed
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		press_position = event.position
		is_pointer_event = true
		is_pressed = event.pressed
	if not is_pointer_event:
		return
	if is_pressed:
		_handle_note_press(press_position, pointer_id)
	else:
		if active_note.note_type == "drag":
			_handle_drag_release(press_position, pointer_id)
		else:
			_handle_hold_release(pointer_id)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree():
		_show_exit_confirmation()

func _handle_note_press(press_position: Vector2, pointer_id: int) -> void:
	if active_note == null or not is_instance_valid(active_note):
		return
	if active_note.note_type == "double" and active_note.double_tap_count == 1:
		active_note.judge_press()
		return
	if active_note.global_position.distance_to(press_position) > active_note.hit_radius:
		return
	match active_note.note_type:
		"drag":
			if active_note.start_drag(lesson_time, press_position):
				active_drag_pointer_id = pointer_id
		"hold":
			active_hold_pointer_id = pointer_id
			active_note.start_hold(lesson_time)
		"double":
			active_note.judge_press()
		_:
			active_note.judge_press()

func _handle_drag_motion(pointer_position: Vector2, pointer_id: int) -> void:
	if active_note == null or active_note.note_type != "drag" or not active_note.is_dragging:
		return
	if active_drag_pointer_id != -1 and pointer_id != active_drag_pointer_id:
		return
	active_note.update_drag(lesson_time, pointer_position)

func _handle_drag_release(pointer_position: Vector2, pointer_id: int) -> void:
	if active_note == null or active_note.note_type != "drag":
		return
	if active_drag_pointer_id != -1 and pointer_id != active_drag_pointer_id:
		return
	active_note.release_drag(lesson_time, pointer_position)
	active_drag_pointer_id = -1

func _handle_hold_release(pointer_id: int) -> void:
	if active_note == null or active_note.note_type != "hold":
		return
	if active_hold_pointer_id != -1 and pointer_id != active_hold_pointer_id:
		return
	active_note.release_hold(lesson_time)
	active_hold_pointer_id = -1

func _show_step(step: int) -> void:
	_clear_active_note()
	current_step = step
	GameState.tutorial_step = step
	lesson_locked = false
	feedback_label.text = ""
	pause_demo_button.visible = false
	action_button.visible = true
	$TutorialHUD.visible = false
	match step:
		0:
			title_label.text = "Benvingut a Song it"
			step_label.text = "Tutorial inicial"
			instruction_label.text = "Aprèn a jugar en menys d'un minut."
			secondary_instruction_label.text = "Practicaràs cada tipus de nota sense perdre vides."
			action_button.text = "Començar"
		1:
			_setup_interactive_lesson("Pas 1 de 6", "Toca el cercle quan encaixi amb l'anell blanc.", "Un sol toc.", "tap")
		2:
			_setup_interactive_lesson("Pas 2 de 6", "Mantén premut fins que la barra s'ompli.", "No deixis anar massa aviat.", "hold")
		3:
			_setup_interactive_lesson("Pas 3 de 6", "Toca dues vegades ràpid.", "Els dos punts indiquen doble toc.", "double")
		4:
			_setup_interactive_lesson("Pas 4 de 6", "Arrossega fins al cercle final.", "No deixis anar el dit.", "drag")
		5:
			title_label.text = "Combo, vides i precisió"
			step_label.text = "Pas 5 de 6"
			instruction_label.text = "Encadena encerts per augmentar el combo."
			secondary_instruction_label.text = "Els Miss redueixen les vides. Perfect dona més punts que Good."
			$TutorialHUD.visible = true
			combo_label.text = "Combo: 12"
			lives_label.text = "Vides: 3"
			feedback_label.text = "Perfect  +100    Good  +60    Miss"
			action_button.text = "Següent"
		6:
			title_label.text = "Pausa"
			step_label.text = "Pas 6 de 6"
			instruction_label.text = "Pots pausar amb el botó de pausa, Esc o Enrere."
			secondary_instruction_label.text = "El ritme s'atura fins que decideixis continuar."
			pause_demo_button.visible = true
			action_button.text = "Entès"
		7:
			title_label.text = "Ja estàs preparat."
			step_label.text = "Tutorial complet"
			instruction_label.text = "La teva música. El teu ritme. Zero distraccions."
			secondary_instruction_label.text = "Tria una cançó i comença a jugar."
			action_button.text = "Anar a Inici"

func _setup_interactive_lesson(step_text: String, instruction: String, secondary: String, note_type: String) -> void:
	title_label.text = "Aprèn les notes"
	step_label.text = step_text
	instruction_label.text = instruction
	secondary_instruction_label.text = secondary
	action_button.visible = false
	$TutorialHUD.visible = true
	combo_label.text = "Combo: 0"
	lives_label.text = "Vides: 3"
	_spawn_lesson_note_after_delay(note_type, current_step)

func _spawn_lesson_note_after_delay(note_type: String, expected_step: int) -> void:
	await get_tree().create_timer(0.55).timeout
	if current_step != expected_step or not is_inside_tree():
		return
	_spawn_lesson_note(note_type)

func _spawn_lesson_note(note_type: String) -> void:
	_clear_active_note()
	lesson_time = 0.0
	active_hold_pointer_id = -1
	active_drag_pointer_id = -1
	active_note = RHYTHM_NOTE_SCENE.instantiate() as RhythmNote
	var note_position: Vector2 = tutorial_play_area.size * 0.5
	var drag_end_position: Vector2 = note_position + Vector2(250.0, -90.0)
	active_note.setup(
		NOTE_APPROACH_TIME,
		note_position,
		NOTE_APPROACH_TIME,
		NOTE_COLOR,
		note_type,
		HOLD_DURATION if note_type == "hold" else 0.0,
		drag_end_position if note_type == "drag" else Vector2.ZERO,
		DRAG_DURATION if note_type == "drag" else 0.0
	)
	if note_type == "drag":
		active_note.drag_tolerance = 110.0
	active_note.note_hit.connect(_on_note_hit)
	active_note.note_missed.connect(_on_note_missed)
	notes_container.add_child(active_note)

func _on_note_hit(result: String, _score_value: int, note: Node) -> void:
	if note != active_note:
		return
	active_note = null
	active_hold_pointer_id = -1
	active_drag_pointer_id = -1
	if result == "Perfect" or result == "Good":
		lesson_locked = true
		feedback_label.text = result
		combo_label.text = "Combo: 1"
		_advance_after_success(current_step)
		return
	_retry_current_lesson()

func _on_note_missed(note: Node) -> void:
	if note != active_note:
		return
	active_note = null
	active_hold_pointer_id = -1
	active_drag_pointer_id = -1
	_retry_current_lesson()

func _retry_current_lesson() -> void:
	lesson_locked = true
	match current_step:
		1:
			feedback_label.text = "Prova-ho una altra vegada"
		2:
			feedback_label.text = "Mantén-la una mica més"
		3:
			feedback_label.text = "Falta un segon toc"
		4:
			feedback_label.text = "No deixis anar el dit"
	await get_tree().create_timer(0.8).timeout
	if not is_inside_tree() or current_step < 1 or current_step > 4:
		return
	lesson_locked = false
	var note_types: Array[String] = ["", "tap", "hold", "double", "drag"]
	_spawn_lesson_note(note_types[current_step])

func _advance_after_success(completed_step: int) -> void:
	await get_tree().create_timer(0.7).timeout
	if is_inside_tree() and current_step == completed_step:
		_show_step(completed_step + 1)

func _clear_active_note() -> void:
	if active_note != null and is_instance_valid(active_note):
		if active_note.note_type == "drag":
			active_note.cancel_drag()
		active_note.queue_free()
	active_note = null
	active_hold_pointer_id = -1
	active_drag_pointer_id = -1

func _on_action_pressed() -> void:
	match current_step:
		0:
			_show_step(1)
		5:
			_show_step(6)
		6:
			_show_step(7)
		7:
			_complete_and_leave()
		4:
			_show_step(5)

func _on_skip_pressed() -> void:
	skip_confirmation_dialog.popup_centered(Vector2i(760, 360))

func _show_exit_confirmation() -> void:
	if not skip_confirmation_dialog.visible and not exit_confirmation_dialog.visible:
		exit_confirmation_dialog.popup_centered(Vector2i(760, 360))

func _complete_and_leave() -> void:
	if SaveManager.profile == null:
		SaveManager.load_profile()
	if SaveManager.profile != null:
		SaveManager.profile.mark_tutorial_completed()
		SaveManager.save_profile()
	GameState.is_tutorial_mode = false
	GameState.tutorial_step = 0
	home_requested.emit()

func _exit_without_completing() -> void:
	GameState.is_tutorial_mode = false
	GameState.tutorial_step = 0
	home_requested.emit()
