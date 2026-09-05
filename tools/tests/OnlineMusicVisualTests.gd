extends Node

var failures: int = 0
var screen: Control
var track: OnlineTrack

func _ready() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("ONLINE VISUAL TEST: " + message)

func settle() -> void:
	for frame: int in range(6): await get_tree().process_frame
	await get_tree().create_timer(0.25).timeout

func run() -> void:
	if not OS.get_user_data_dir().ends_with("SongItAnalysisTests"):
		get_tree().quit(2)
		return
	DirAccess.make_dir_recursive_absolute("res://builds/online-music-review")
	SaveManager.profile = PlayerProfile.create_default_profile()
	OnlineMusicService.set_network_enabled(false)
	track = OnlineTrack.new()
	track.id = "7c7d90a5-97e0-4fae-a1f4-4d0bb6d18676"
	track.source_id = track.id
	track.source = "musicbrainz"
	track.title = "Blinding Lights"
	track.artist = "The Weeknd"
	track.artists = ["The Weeknd"]
	track.album = "After Hours"
	track.duration_seconds = 200.0
	track.isrc = "USUG11904206"
	screen = load("res://scenes/screens/SongLibrary.tscn").instantiate()
	add_child(screen)
	await settle()
	check(screen.builtin_songs_container.get_child_count() == 58, "Builtin count")
	screen.search_bar.text = "Blinding Lights"
	screen._on_search_text_changed("Blinding Lights")
	screen.search_debounce_timer.stop()
	await get_tree().create_timer(0.12).timeout
	capture("Music-Search.png")
	var results: Array[OnlineTrack] = [track]
	for index: int in range(1, 5):
		var other := OnlineTrack.from_dictionary(track.to_dictionary())
		other.id += str(index)
		other.source_id = other.id
		other.title = ["Save Your Tears", "Starboy", "Die For You", "The Hills"][index - 1]
		results.append(other)
	screen._on_online_search_completed("blinding lights", results)
	await settle()
	capture("Music-Results.png")
	check(screen.online_results_container.get_child_count() == 5, "Result cards")
	var empty_results: Array[OnlineTrack] = []
	screen._on_online_search_completed("blinding lights", empty_results)
	await settle()
	capture("Music-Empty.png")
	screen._on_online_search_completed("blinding lights", results)
	await settle()
	var playable_path_before := GameState.selected_song_path
	screen._on_online_track_pressed(track)
	await settle()
	capture("OnlineTrack-Selected.png")
	check(screen.online_track_detail.visible, "Selected detail")
	check(GameState.selected_song_source == "online" and GameState.selected_song_path == playable_path_before, "Selection is metadata only")
	print("ONLINE_MUSIC_VISUAL_TESTS: ", "PASS" if failures == 0 else "FAIL", " failures=", failures)
	get_tree().quit(0 if failures == 0 else 1)

func capture(file_name: String) -> void:
	var image := get_viewport().get_texture().get_image()
	check(not image.is_empty(), "Blank capture " + file_name)
	check(image.save_png("res://builds/online-music-review/" + file_name) == OK, "Save " + file_name)
	_validate_labels(screen)

func _validate_labels(node: Node) -> void:
	if node is Label and node.is_visible_in_tree():
		check(node.size.y + 1 >= node.get_minimum_size().y, "Clipped label: " + str(node.get_path()))
	for child: Node in node.get_children():
		_validate_labels(child)
