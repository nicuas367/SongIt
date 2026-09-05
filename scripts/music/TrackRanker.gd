class_name TrackRanker
extends RefCounted

const MAIN_RESULT_MIN_SCORE := 60.0
const RELATED_RESULT_MIN_SCORE := 30.0
const VERSION_TERMS := {
	"karaoke": -30.0, "live": -20.0, "en vivo": -20.0, "directe": -20.0,
	"cover": -20.0, "slowed": -20.0, "sped up": -20.0, "nightcore": -25.0,
	"remix": -12.0, "instrumental": -15.0, "acoustic": -10.0,
	"reverb": -15.0, "8d": -20.0, "version": -5.0
}

func rank(query: String, tracks: Array[OnlineTrack]) -> Array[OnlineTrack]:
	var ranked: Array[OnlineTrack] = []
	var intent := _detect_query_intent(query, tracks)
	for track: OnlineTrack in tracks:
		track.local_relevance_score = _score_track(query, track, str(intent.title), str(intent.artist))
		if track.local_relevance_score >= RELATED_RESULT_MIN_SCORE:
			ranked.append(track)
	ranked.sort_custom(_comes_before)
	return ranked

func score_track(query: String, track: OnlineTrack) -> float:
	var single: Array[OnlineTrack] = [track]
	var intent := _detect_query_intent(query, single)
	return _score_track(query, track, str(intent.title), str(intent.artist))

func _score_track(query: String, track: OnlineTrack, intent_title: String, intent_artist: String) -> float:
	var full_query := TrackMatcher.normalize_text(query)
	var normalized_query := intent_title if not intent_title.is_empty() else full_query
	var normalized_title := TrackMatcher.normalize_text(track.title)
	var normalized_artist := TrackMatcher.normalize_text(track.get_display_artist())
	if normalized_query.is_empty() or normalized_title.is_empty():
		return 0.0
	var query_tokens := TrackMatcher.tokenize_query(normalized_query)
	var full_query_tokens := TrackMatcher.tokenize_query(full_query)
	var title_tokens := TrackMatcher.tokenize_query(normalized_title)
	var artist_tokens := TrackMatcher.tokenize_query(normalized_artist)
	var score := 0.0
	if normalized_title == normalized_query:
		score += 100.0
	elif normalized_title.begins_with(normalized_query + " "):
		score += 70.0
	elif (" " + normalized_title + " ").contains(" " + normalized_query + " "):
		score += 60.0
	var title_matches := _matching_count(query_tokens, title_tokens)
	if title_matches == query_tokens.size():
		score += 45.0
		if TrackMatcher.tokens_in_order(query_tokens, title_tokens): score += 25.0
	elif title_matches > 0:
		score += 30.0 * float(title_matches) / float(query_tokens.size())
	for token: String in full_query_tokens:
		if token.length() >= 3 and not title_tokens.has(token) and not artist_tokens.has(token):
			score -= 25.0
	var joint_tokens := title_tokens.duplicate()
	for token: String in artist_tokens:
		if not joint_tokens.has(token): joint_tokens.append(token)
	if _matching_count(full_query_tokens, joint_tokens) == full_query_tokens.size():
		score += 35.0
	var artist_query := TrackMatcher.tokenize_query(intent_artist) if not intent_artist.is_empty() else _artist_intent_tokens(full_query_tokens, title_tokens)
	if not artist_query.is_empty():
		var artist_phrase := " ".join(artist_query)
		if normalized_artist == artist_phrase: score += 50.0
		elif normalized_artist.contains(artist_phrase): score += 30.0
		else:
			var artist_similarity := TrackMatcher.token_similarity(artist_phrase, normalized_artist)
			score += 25.0 * artist_similarity
			if not intent_artist.is_empty() and artist_similarity < 0.5: score -= 55.0
	elif normalized_query == normalized_artist:
		score += 35.0
	else:
		score += minf(12.0, 12.0 * TrackMatcher.token_similarity(normalized_query, normalized_artist))
	if TrackMatcher.token_similarity(normalized_query, normalized_title) < 0.25:
		score -= 40.0
	score += _version_adjustment(full_query, normalized_title + " " + TrackMatcher.normalize_text(track.album))
	if track.duration_seconds > 0.0: score += 4.0
	if not track.isrc.is_empty(): score += 8.0
	if not track.cover_url.is_empty(): score += 3.0
	if not track.album.is_empty(): score += 2.0
	if track.source_ids.has("musicbrainz"): score += 4.0
	if track.source_ids.size() > 1:
		score += 14.0
	elif track.source == "itunes" or track.source_ids.has("itunes"):
		score += 10.0
	score += clampf(track.provider_score, 0.0, 20.0)
	score += clampf(track.popularity_hint, 0.0, 10.0)
	return score

func _detect_query_intent(query: String, tracks: Array[OnlineTrack]) -> Dictionary:
	var tokens := TrackMatcher.tokenize_query(query)
	var best := {"title": "", "artist": "", "score": 0.0}
	if tokens.size() < 2:
		return best
	for split: int in range(1, tokens.size()):
		var title_phrase := " ".join(tokens.slice(0, split))
		var artist_phrase := " ".join(tokens.slice(split))
		for track: OnlineTrack in tracks:
			var title_similarity := TrackMatcher.token_similarity(title_phrase, track.title)
			var artist_similarity := TrackMatcher.token_similarity(artist_phrase, track.get_display_artist())
			var combined := title_similarity * 0.55 + artist_similarity * 0.45
			if title_similarity >= 0.75 and artist_similarity >= 0.55 and combined > float(best.score):
				best = {"title": title_phrase, "artist": artist_phrase, "score": combined}
	return best

func is_main_result(track: OnlineTrack) -> bool:
	return track.local_relevance_score >= MAIN_RESULT_MIN_SCORE

func _matching_count(needles: Array[String], haystack: Array[String]) -> int:
	var count := 0
	for token: String in needles:
		if haystack.has(token): count += 1
	return count

func _artist_intent_tokens(query_tokens: Array[String], title_tokens: Array[String]) -> Array[String]:
	var result: Array[String] = []
	for token: String in query_tokens:
		if not title_tokens.has(token): result.append(token)
	return result

func _version_adjustment(query: String, candidate: String) -> float:
	var adjustment := 0.0
	for term: String in VERSION_TERMS:
		if candidate.contains(term) and not query.contains(term):
			adjustment += float(VERSION_TERMS[term])
	return adjustment

func _comes_before(left: OnlineTrack, right: OnlineTrack) -> bool:
	if not is_equal_approx(left.local_relevance_score, right.local_relevance_score):
		return left.local_relevance_score > right.local_relevance_score
	if not is_equal_approx(left.provider_score, right.provider_score):
		return left.provider_score > right.provider_score
	return left.title.naturalnocasecmp_to(right.title) < 0
