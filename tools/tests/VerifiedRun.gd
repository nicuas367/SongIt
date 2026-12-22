extends Node

const Catalog = preload("res://scripts/music/VerifiedCatalog.gd")
var game
var id: String
var last_report := -1
var paused_once := false

func _ready() -> void:
	get_tree().create_timer(480).timeout.connect(func(): get_tree().quit(9))
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not Catalog.TRACKS.has(args[0]):
		get_tree().quit(1)
		return
	id = args[0]
	var library = load("res://scenes/screens/SongLibrary.tscn").instantiate()
	add_child(library)
	library._filter_catalog(Catalog.TRACKS[id][0])
	if library.catalog.get_child_count() != 2 or Catalog.decode(id, PackedByteArray([1])) != null:
		get_tree().quit(2)
		return
	if args.has("--detail"):
		var metadata := OnlineTrack.new()
		metadata.id = "qa-detail"
		metadata.title = Catalog.TRACKS[id][0]
		metadata.artist = "Kevin MacLeod"
		metadata.duration_seconds = Catalog.TRACKS[id][2]
		library._on_online_track_pressed(metadata)
		library.online_track_detail.prepare_button.pressed.emit()
		while is_instance_valid(library.download):
			await get_tree().process_frame
	else:
		await library._select_verified(id)
	if GameState.selected_song_path != "isrc://" + id:
		print(library.credit.text)
		get_tree().quit(3)
		return
	library.queue_free()
	var difficulty = load("res://scenes/screens/DifficultySelect.tscn").instantiate()
	add_child(difficulty)
	difficulty.normal_button.pressed.emit()
	difficulty._on_play_pressed()
	difficulty.queue_free()
	game = load("res://scenes/screens/Gameplay.tscn").instantiate()
	game.results_requested.connect(_results)
	game.main_menu_requested.connect(func(): get_tree().quit(4))
	add_child(game)

func _process(_delta: float) -> void:
	if game == null or not game.is_playing:
		return
	var t: float = game.song_time
	if t > 5 and not paused_once and not game._has_active_action():
		paused_once = true
		game._pause_game()
		await get_tree().create_timer(0.5).timeout
		if not game.audio_player.stream_paused or game.song_time != t:
			get_tree().quit(6)
			return
		game._resume_game()
		print("Pause/resume OK")
		return
	if int(t / 30) > last_report:
		last_report = int(t / 30)
		print(id, " time ", t, " score ", game.score)
	for n in game.active_notes.duplicate():
		if n.is_dragging:
			var progress := clampf((t - n.drag_start_time) / n.drag_duration, 0, 1)
			game._update_active_drag(n.global_position.lerp(n._get_drag_end_global_position(), progress), 0)
		elif t >= n.target_time and not n.was_judged and n != game.active_hold_note:
			var event := InputEventScreenTouch.new()
			event.pressed = true
			event.position = n.global_position
			game._input(event)

func _results() -> void:
	print(id, " end ", game.song_time, " hits ", GameState.perfect_count + GameState.good_count, " misses ", GameState.miss_count)
	if OS.get_name() == "Android" and ProjectSettings.get_setting("application/run/main_scene") == "res://scenes/VerifiedRun.tscn":
		var screen = load("res://scenes/screens/Results.tscn").instantiate()
		game.hide()
		game.get_node("UI").hide()
		add_child(screen)
		var key := SaveManager.profile.get_song_record_key(GameState.selected_song_path, GameState.difficulty)
		print("QA record ", key, " saved=", SaveManager.profile.song_records.has(key))
		await get_tree().create_timer(15).timeout
	get_tree().quit(0 if GameState.song_completed and paused_once and GameState.selected_song_path == "isrc://" + id and game.song_time >= game.song_length - 1 and GameState.score > 0 else 5)
