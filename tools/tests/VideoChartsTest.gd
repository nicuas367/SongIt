extends SceneTree

const Clock = preload("res://scripts/music/EmbeddedClock.gd")
const Charts = preload("res://scripts/music/VideoCharts.gd")

func _initialize() -> void:
	var seen := {}
	var runs := 0
	for chart in [Charts.WORLD, Charts.SPAIN]:
		var positions := {}
		for video: String in chart:
			if positions.has(video) or video.length() != 11 or not Charts.TRACKS.has(video):
				quit(1)
				return
			positions[video] = true
			if seen.has(video):
				continue
			seen[video] = true
			var path := Clock.PREFIX + video
			var track := Clock.recording(path)
			if track.title.is_empty() or track.artist.is_empty() or track.bpm < 30 or track.bpm > 250:
				quit(2)
				return
			for difficulty in ["Practice", "Fàcil", "Normal", "Difícil", "Expert"]:
				var notes := Clock.make_map(difficulty, path)
				if notes.is_empty():
					quit(3)
					return
				var last := 0.0
				for note in notes:
					if note.time <= last or note.time >= track.seconds or note.time < 2.99:
						push_error("Invalid timing for " + video)
						quit(4)
						return
					last = note.time
				runs += 1
		if positions.size() != 50:
			quit(5)
			return
	print("CHART_MAPS unique=", seen.size(), " maps=", runs)
	quit(0 if seen.size() == 97 and seen.size() == Charts.TRACKS.size() else 6)
