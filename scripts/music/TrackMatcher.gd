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
