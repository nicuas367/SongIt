class_name TrackMatcher
extends RefCounted

static func normalize_text(value: String) -> String:
	var normalized := value.strip_edges().to_lower()
	var accents := {
		"à": "a", "á": "a", "â": "a", "ä": "a", "ã": "a", "å": "a",
		"è": "e", "é": "e", "ê": "e", "ë": "e",
		"ì": "i", "í": "i", "î": "i", "ï": "i",
		"ò": "o", "ó": "o", "ô": "o", "ö": "o", "õ": "o",
		"ù": "u", "ú": "u", "û": "u", "ü": "u",
		"ç": "c", "ñ": "n", "ý": "y", "ÿ": "y", "æ": "ae", "œ": "oe"
	}
	for accented: String in accents:
		normalized = normalized.replace(accented, str(accents[accented]))
	var clean := ""
	var allowed := "abcdefghijklmnopqrstuvwxyz0123456789"
	for character: String in normalized:
		clean += character if allowed.contains(character) else " "
	return " ".join(clean.split(" ", false))

static func tokenize_query(value: String) -> Array[String]:
	var tokens: Array[String] = []
	for token: String in normalize_text(value).split(" ", false):
		if not tokens.has(token):
			tokens.append(token)
	return tokens

static func token_similarity(left: String, right: String) -> float:
	var left_tokens := tokenize_query(left)
	var right_tokens := tokenize_query(right)
	if left_tokens.is_empty() or right_tokens.is_empty():
		return 0.0
	var shared := 0
	for token: String in left_tokens:
		if right_tokens.has(token):
			shared += 1
	return float(shared) / float(maxi(left_tokens.size(), right_tokens.size()))

static func tokens_in_order(needles: Array[String], haystack: Array[String]) -> bool:
	var position := 0
	for needle: String in needles:
		var found := false
		while position < haystack.size():
			if haystack[position] == needle:
				found = true
				position += 1
				break
			position += 1
		if not found:
			return false
	return not needles.is_empty()

static func approximate_key(track: OnlineTrack) -> String:
	return "%s|%s|%d" % [normalize_text(track.title), normalize_text(track.get_display_artist()), int(round(track.duration_seconds / 2.0))]

static func score_audio_match(track: OnlineTrack, candidate: Dictionary) -> float:
	var title := normalize_text(str(candidate.get("title", "")))
	var artist := normalize_text(str(candidate.get("artist", "")))
	var wanted_title := normalize_text(track.title)
	var wanted_artist := normalize_text(track.get_display_artist())
	var score := 0.0
	if title.is_empty() or wanted_title.is_empty() or artist.is_empty() or wanted_artist.is_empty():
		return -INF
	if title == wanted_title: score += 120.0
	elif token_similarity(title, wanted_title) >= 0.7: score += 80.0
	else: score -= 100.0
	if artist == wanted_artist: score += 80.0
	elif token_similarity(artist, wanted_artist) >= 0.5: score += 50.0
	else: score -= 60.0
	var duration := float(candidate.get("duration_seconds", 0.0))
	if duration > 0.0 and track.duration_seconds > 0.0:
		var difference := absf(duration - track.duration_seconds)
		if difference <= 2.0: score += 35.0
		elif difference <= 5.0: score += 25.0
		elif difference <= 10.0: score += 10.0
		else: score -= minf(80.0, difference)
	if bool(candidate.get("official", false)): score += 25.0
	if bool(candidate.get("topic", false)): score += 25.0
	var raw := " " + normalize_text(str(candidate.get("raw_title", title))) + " "
	if raw.contains("official audio"): score += 20.0
	var video_id := str(track.source_ids.get("youtube", ""))
	if not video_id.is_empty() and candidate.get("provider", "youtube") in ["youtube", "youtube_audio"] and video_id == str(candidate.get("source_id", "")):
		score += 35.0
	var code := str(candidate.get("isrc", "")).strip_edges().to_upper()
	if not track.isrc.strip_edges().is_empty() and not code.is_empty():
		if track.isrc.strip_edges().to_upper() != code:
			return -INF
		score += 50.0
	var penalties := {"live": 40, "karaoke": 60, "cover": 55, "slowed": 45, "sped up": 45, "nightcore": 55,
		"reaction": 100, "1 hour": 100, "instrumental": 35, "extended": 30, "reverb": 30}
	for word: String in penalties:
		if raw.contains(" " + word + " ") and not (" " + wanted_title + " ").contains(" " + word + " "):
			score -= float(penalties[word])
	return score

# Rank discovery candidates separately from permission to play the recording.
static func ranked_recordings(track: OnlineTrack, candidates: Array) -> Array[Dictionary]:
	var ranked: Array[Dictionary] = []
	if track == null or not is_finite(track.duration_seconds) or track.duration_seconds <= 0:
		return ranked
	for candidate: Dictionary in candidates:
		var duration := float(candidate.get("duration_seconds", 0))
		if not is_finite(duration) or duration <= 0 or absf(duration - track.duration_seconds) > 2:
			continue
		var score := score_audio_match(track, candidate)
		if score < 200:
			continue
		var item := candidate.duplicate()
		item.match_score = score
		ranked.append(item)
	ranked.sort_custom(func(a, b): return a.match_score > b.match_score)
	return ranked
