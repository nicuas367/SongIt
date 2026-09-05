extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	print("AUDIO_RESOLUTION_LIVE: started")
	await process_frame
	var service: Node = root.get_node("OnlineMusicService")
	var plugin: YouTubeAudioSourcePlugin = service.plugin_manager.get_plugin("youtube_audio")
	plugin.match_cache.persistent = false
	var failures := 0
	var cases := [
		["Hola Soy Pro", "Peereira7, Agustin51", "w9GwwXX5FJs"],
		["Blinding Lights", "The Weeknd", "4NRXx6U8ABQ"],
		["Believer", "Imagine Dragons", "7wtfhZwyrcc"],
		["bad guy", "Billie Eilish", "DyDfgMOUjCI"],
		["Shape of You", "Ed Sheeran", "JGwWNGJdvx8"]]
	for item: Array in cases:
		print("LIVE resolving ", item[0])
		var track := OnlineTrack.new()
		track.title = item[0]
		track.artist = item[1]
		track.source_ids.youtube = item[2]
		var audio: ResolvedAudio = await service.audio_resolution.resolve_audio(track)
		if audio == null:
			failures += 1
			print("LIVE FAIL ", track.title, " error=", service.audio_resolution.last_error, " attempted=", plugin.attempted_ids)
		else:
			var valid := audio.stream_url.begins_with("https://") and audio.bitrate > 0 and not audio.codec.is_empty() and not audio.is_expired()
			if not valid: failures += 1
			print("LIVE ", track.title, " valid=", valid, " id=", audio.source_id, " container=", audio.container,
				" codec=", audio.codec, " bitrate=", audio.bitrate, " sample_rate=", audio.sample_rate, " confidence=", audio.confidence)
	print("AUDIO_RESOLUTION_LIVE: ", "PASS" if failures == 0 else "FAIL", " failures=", failures)
	quit(0 if failures == 0 else 1)
