extends SceneTree

const Catalog = preload("res://scripts/music/VerifiedCatalog.gd")

# Offline audit. Candidate ISRCs are not rights evidence or gameplay results.
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		quit(2)
		return
	var file := FileAccess.open(args[0], FileAccess.READ)
	if not file:
		quit(2)
		return
	var expected := PackedStringArray(["data", "llista", "playlist", "posicio", "id", "titol", "artista", "ms"])
	if file.get_csv_line().slice(0, 8) != expected:
		quit(3)
		return
	var lists := {}
	var identities := {}
	var candidates := 0
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.size() == 1 and row[0].is_empty():
			continue
		if row.size() < 8 or not row[7].is_valid_int():
			quit(4)
			return
		var rank := row[3].to_int()
		var chart := row[1]
		if not lists.has(chart):
			lists[chart] = {}
		if rank < 1 or rank > 50 or lists[chart].has(rank) or row[4] in lists[chart].values():
			quit(5)
			return
		lists[chart][rank] = row[4]
		identities[row[4]] = true
		var track := OnlineTrack.new()
		track.id = row[4]
		track.title = row[5]
		track.artist = row[6]
		track.duration_seconds = row[7].to_float() / 1000.0
		var id := Catalog.match_recording(track)
		if not id.is_empty():
			print("Review required ", chart, " #", rank, " ", id)
			candidates += 1
	for chart: String in lists:
		print(chart, " rows=", lists[chart].size())
		if lists[chart].size() != 50:
			quit(6)
			return
	print("Unique IDs=", identities.size(), " candidate rows=", candidates)
	quit(0 if lists.size() == 2 else 7)
