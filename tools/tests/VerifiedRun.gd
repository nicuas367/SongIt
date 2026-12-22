extends Node

const Catalog = preload("res://scripts/music/VerifiedCatalog.gd")
var game
var id: String
var last_report := -1

func _ready() -> void:
	get_tree().create_timer(260).timeout.connect(func(): get_tree().quit(9))
	id = OS.get_cmdline_user_args()[0]
	var library = load("res://scenes/screens/SongLibrary.tscn").instantiate()
	add_child(library)
	library._filter_catalog(Catalog.TRACKS[id][0])
	if library.catalog.get_child_count() != 2 or Catalog.decode(id, PackedByteArray([1])) != null:
		get_tree().quit(2)
		return
	await library._select_verified(id)
	if GameState.selected_song_path != "isrc://" + id:
		print(library.credit.text)
		get_tree().quit(3)
		return
	library.queue_free()
	GameState.difficulty = "Normal"
	game = load("res://scenes/screens/Gameplay.tscn").instantiate()
	game.results_requested.connect(_results)
	game.main_menu_requested.connect(func(): get_tree().quit(4))
	add_child(game)

func _process(_delta: float) -> void:
	if game == null or not game.is_playing:
		return
	var t: float = game.song_time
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
	get_tree().quit(0 if game.song_time >= game.song_length - 1 and GameState.score > 0 else 5)
