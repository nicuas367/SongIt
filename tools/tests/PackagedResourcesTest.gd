extends SceneTree

# Use Godot --main-pack <exported.pck> --script <absolute path to this script>.
# Release templates disable path overrides; test their ordinary launch separately.
func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/audio/songs/songs_manifest.json"))
	if not manifest is Array or manifest.size() != 58:
		push_error("Export manifest is incomplete")
		quit(1)
		return
	for song: Dictionary in manifest:
		var stream: AudioStream = load(str(song.path)) as AudioStream
		if stream == null or stream.get_length() <= 0.0:
			push_error("Exported song missing: " + str(song.path))
			quit(1)
			return
	for path: String in ["res://scenes/screens/Tutorial.tscn", "res://scripts/gameplay/RhythmNote.gd", "res://scripts/data/OnlineTrack.gd", "res://scripts/music/OnlineMusicService.gd", "res://scripts/music/plugins/SongPluginManager.gd", "res://scripts/music/providers/YouTubeMusicMetadataPlugin.gd", "res://scripts/music/providers/YouTubeAudioSourcePlugin.gd", "res://scripts/music/providers/ITunesSearchProvider.gd", "res://scripts/music/TrackMerger.gd", "res://scripts/music/TrackRanker.gd", "res://assets/brand/song_it_mark.svg", "res://assets/icons/navigation/home.svg", "res://assets/icons/system/settings.svg"]:
		if load(path) == null:
			push_error("Exported resource missing: " + path)
			quit(1)
			return
	var saves: Node = root.get_node("SaveManager")
	var profile_before: String = JSON.stringify(saves.profile.to_dictionary())
	for screen_name: String in ["MainMenu", "SongLibrary", "DifficultySelect", "Gameplay", "Results"]:
		var screen: Control = load("res://scenes/screens/" + screen_name + ".tscn").instantiate()
		if screen_name == "Results":
			screen.rewards_applied = true
		root.add_child(screen)
		screen.set_process(false)
		await process_frame
		if screen_name != "Gameplay" and not screen.has_node("ContentScroll"):
			push_error("Exported UI v2 missing: " + screen_name)
			quit(1)
			return
		screen.queue_free()
		await process_frame
	if JSON.stringify(saves.profile.to_dictionary()) != profile_before:
		push_error("Packaged UI smoke test changed profile")
		quit(1)
		return
	print("PACKAGED_UI_TEST: PASS; five redesigned screens load without saving")
	var stream: AudioStream = load(str(manifest[0].path)) as AudioStream
	var job = load("res://scripts/audio/MusicAnalysisJob.gd").new()
	job.begin(stream, stream.get_length(), str(manifest[0].path), false)
	while not job.step():
		await process_frame
	if job.result == null:
		push_error("Exported runtime could not decode builtin MP3")
		quit(1)
		return
	var map = load("res://scripts/data/SongMap.gd").create_musical_map(job.result, stream.get_length(), "Normal", str(manifest[0].path), str(manifest[0].title))
	if map.is_empty():
		push_error("Exported runtime could not generate the music map")
		quit(1)
		return
	print("PACKAGED_RESOURCES_TEST: PASS; 58 songs, tutorial, notes, icon, runtime decoding and musical map")
	quit(0)
