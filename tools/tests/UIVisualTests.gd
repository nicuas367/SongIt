extends Node

var failures: int = 0
var events: Array[String] = []

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("UI TEST: " + message)

func _ready() -> void:
	call_deferred("run")

func settle() -> void:
	for frame: int in range(8):
		await get_tree().process_frame
	await get_tree().create_timer(0.4).timeout

func run() -> void:
	if not OS.get_user_data_dir().ends_with("SongItAnalysisTests"):
		push_error("UI tests require isolated saves")
		get_tree().quit(2)
		return
	var manifest: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/audio/songs/songs_manifest.json"))
	DirAccess.make_dir_recursive_absolute("res://builds/ui-v2")
	DirAccess.make_dir_recursive_absolute("res://builds/visual-review")
	SaveManager.profile = PlayerProfile.create_default_profile()
	SaveManager.profile.add_recent_song(str(manifest[0].title), str(manifest[0].path))
	SaveManager.profile.add_recent_song("Test Song", "res://assets/audio/songs/test_song.ogg")
	for resolution: Vector2i in [Vector2i(720, 1280), Vector2i(1080, 1920), Vector2i(1080, 2400), Vector2i(1280, 900)]:
		get_window().size = resolution
		await settle()
		print("WINDOW ", get_window().size, " CONTENT ", get_viewport().get_visible_rect().size)
		for screen_name: String in ["MainMenu", "SongLibrary", "DifficultySelect", "Gameplay", "Results", "Profile", "Settings", "Shop", "Tutorial"]:
			GameState.song_title = str(manifest[0].title)
			GameState.selected_song_path = str(manifest[0].path)
			GameState.difficulty = "Normal"
			GameState.score = 42800
			GameState.max_combo = 84
			GameState.accuracy = 97.4
			GameState.perfect_count = 100
			GameState.good_count = 6
			GameState.miss_count = 1
			var screen: Control = load("res://scenes/screens/" + screen_name + ".tscn").instantiate()
			add_child(screen)
			if screen_name == "Gameplay":
				screen.set_process(false)
				screen.is_preparing = false
				screen.feedback_label.text = "Perfect"
				screen.feedback_label.modulate = SongItTheme.PERFECT
				screen.score = 42800
				screen.combo = 42
				screen._update_ui()
				var area: Vector2 = get_viewport().get_visible_rect().size
				var points: Array[Vector2] = [Vector2(0.26, 0.30), Vector2(0.68, 0.40), Vector2(0.35, 0.65), Vector2(0.65, 0.78)]
				var types: Array[String] = ["tap", "hold", "double", "drag"]
				for index: int in range(4):
					var note: RhythmNote = load("res://scenes/gameplay/RhythmNote.tscn").instantiate()
					var position: Vector2 = points[index] * area
					note.setup(1.0, position, 1.0, SongItTheme.PURPLE, types[index], 0.8, position + Vector2(-220, -80), 0.8)
					screen.notes_layer.add_child(note)
					note.update_note(0.9)
			await settle()
			validate_labels(screen)
			validate_layout(screen)
			var shot = get_viewport().get_texture().get_image()
			check(not shot.is_empty(), "Blank capture")
			shot.save_png("res://builds/ui-v2/%s-%sx%s.png" % [screen_name, resolution.x, resolution.y])
			if resolution == Vector2i(1080, 1920):
				var review_names: Dictionary = {
					"MainMenu": "Main-Branding.png",
					"SongLibrary": "Music-Icons.png",
					"DifficultySelect": "Difficulty-Polish.png",
					"Gameplay": "Gameplay-HUD-Polish.png",
					"Results": "Results-Polish.png",
					"Profile": "Profile-Polish.png",
					"Settings": "Settings-Polish.png"
				}
				if review_names.has(screen_name):
					shot.save_png("res://builds/visual-review/" + str(review_names[screen_name]))
			if screen_name == "SongLibrary":
				if resolution == Vector2i(1080, 1920):
					screen._show_online_state("Buscant música online…")
					await settle()
					get_viewport().get_texture().get_image().save_png("res://builds/visual-review/Search-Online.png")
					screen._show_library_content()
				check(screen.builtin_songs_container.get_child_count() == 58, "Builtin count")
				check(screen.recent_songs_container.get_child_count() == 2, "Recent count")
				screen.get_node("ContentScroll").scroll_vertical = 100000
				await settle()
				get_viewport().get_texture().get_image().save_png("res://builds/ui-v2/LibraryEnd-%sx%s.png" % [resolution.x, resolution.y])
				screen.song_selected.connect(func(): events.append("song"))
				screen.builtin_songs_container.get_child(0).pressed.emit()
				check(events.has("song"), "Song selection")
				screen._on_import_song_pressed()
				await settle()
				check(screen.file_dialog.visible, "FileDialog")
				screen.file_dialog.hide()
				events.clear()
				var local_path: String = ProjectSettings.globalize_path(str(manifest[0].path))
				screen.file_dialog.file_selected.emit(local_path)
				check(GameState.selected_song_path == local_path and events.has("song"), "Manual import selection")
				check(str(SaveManager.profile.recent_songs[0].path) == local_path, "Imported song saved in recents")
				var imported_cover: String = str(SaveManager.profile.recent_songs[0].cover_path)
				check(not imported_cover.is_empty() and FileAccess.file_exists(imported_cover), "Imported JPEG cover")
				screen.get_node("ContentScroll").scroll_vertical = 0
				await settle()
				get_viewport().get_texture().get_image().save_png("res://builds/ui-v2/ImportedCover-%sx%s.png" % [resolution.x, resolution.y])
				events.clear()
				screen._on_recent_song_pressed({"path": "user://missing-ui-test.mp3", "title": "Missing"})
				check(events.is_empty() and screen.info_label.text == "No s'ha trobat aquest fitxer", "Missing recent file handling")
				SaveManager.profile.recent_songs.remove_at(0)
			if screen_name in ["MainMenu", "SongLibrary"]:
				for pair: Array in [["shop_requested", "shop_nav_button"], ["profile_requested", "profile_nav_button"], ["settings_requested", "settings_button"]]:
					events.clear()
					screen.connect(pair[0], func(): events.append("navigation"))
					screen.get(pair[1]).pressed.emit()
					check(events.has("navigation"), str(pair[0]))
				check(screen.friends_nav_button.disabled, "Existing Friends availability changed")
			if screen_name == "DifficultySelect":
				screen.difficulty_selected.connect(func(): events.append("difficulty"))
				for difficulty: String in ["Practice", "Fàcil", "Normal", "Difícil", "Expert"]:
					events.clear()
					screen._select_difficulty(difficulty)
					check(events.is_empty(), "Difficulty must wait for Jugar")
					screen._on_play_pressed()
					check(GameState.difficulty == difficulty and events.has("difficulty"), "Difficulty action")
			if screen_name == "MainMenu":
				events.clear()
				screen.start_game_requested.connect(func(): events.append("play"))
				screen.play_button.pressed.emit()
				check(events.has("play"), "Jugar")
			if screen_name == "Gameplay":
				screen._pause_game()
				check(screen.is_paused, "Pause")
				screen._resume_game()
			screen.queue_free()
			await settle()
	print("UI_VISUAL_TESTS: ", "PASS" if failures == 0 else "FAIL", " failures=", failures)
	get_tree().quit(0 if failures == 0 else 1)

func validate_labels(node: Node) -> void:
	if node is Label and node.is_visible_in_tree():
		check(node.size.y + 1 >= node.get_minimum_size().y, "Clipped label: " + str(node.get_path()))
	for child: Node in node.get_children():
		validate_labels(child)

func validate_layout(node: Node) -> void:
	if node is BoxContainer and node.is_visible_in_tree():
		var last: Control = null
		for child: Node in node.get_children():
			if child is Control and child.visible:
				if last != null:
					var separated: bool = child.position.y >= last.position.y + last.size.y - 1 if node is VBoxContainer else child.position.x >= last.position.x + last.size.x - 1
					check(separated, "Container overlap: " + str(child.get_path()))
				last = child
	if node is Button and node.is_visible_in_tree() and node.get_parent() is BoxContainer:
		check(node.size.x >= 72 and node.size.y >= 72, "Small touch target: " + str(node.get_path()))
	for child: Node in node.get_children():
		validate_layout(child)
