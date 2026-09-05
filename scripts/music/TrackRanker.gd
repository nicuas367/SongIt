class_name TrackRanker
extends RefCounted

const MAIN_RESULT_MIN_SCORE := 120.0
const RELATED_RESULT_MIN_SCORE := 45.0
const VERSION_TERMS := {
	"karaoke": -45.0, "live": -28.0, "en vivo": -28.0, "directe": -28.0,
	"cover": -35.0, "slowed": -35.0, "sped up": -35.0, "nightcore": -45.0,
	"reaction": -55.0, "reacciona": -55.0, "1 hour": -55.0, "1 hora": -55.0,
	"instrumental": -28.0, "extended": -25.0, "reverb": -25.0,
	"remix": -18.0, "acoustic": -14.0, "8d": -25.0
}

func rank(query: String, tracks: Array[OnlineTrack]) -> Array[OnlineTrack]:
	var ranked: Array[OnlineTrack] = []
	var intent := _detect_query_intent(query, tracks)
	var earliest_releases := _earliest_release_years(tracks)
	for track: OnlineTrack in tracks:
		var title_key := TrackMatcher.normalize_text(track.title)
		track.local_relevance_score = _score_track(query, track, str(intent.title), str(intent.artist), int(earliest_releases.get(title_key, 0)))
		if track.local_relevance_score >= RELATED_RESULT_MIN_SCORE:
			ranked.append(track)
	ranked.sort_custom(_comes_before)
	return ranked

func score_track(query: String, track: OnlineTrack) -> float:
	var single: Array[OnlineTrack] = [track]
	var intent := _detect_query_intent(query, single)
	return _score_track(query, track, str(intent.title), str(intent.artist), _release_year(track.release_date))

func _score_track(query: String, track: OnlineTrack, intent_title: String, intent_artist: String, earliest_release_year: int) -> float:
	var full_query := TrackMatcher.normalize_text(query)
	var title_query := intent_title if not intent_title.is_empty() else full_query
	var title := TrackMatcher.normalize_text(track.title)
	var artist := TrackMatcher.normalize_text(track.get_display_artist())
	if title_query.is_empty() or title.is_empty():
		return 0.0
	var title_query_tokens := TrackMatcher.tokenize_query(title_query)
	var title_tokens := TrackMatcher.tokenize_query(title)
	var artist_tokens := TrackMatcher.tokenize_query(artist)
	var full_tokens := TrackMatcher.tokenize_query(full_query)
	var title_matches := _matching_count(title_query_tokens, title_tokens)
	var title_coverage := float(title_matches) / float(maxi(1, title_query_tokens.size()))
	var score := 0.0

	if title == title_query:
		score += 140.0
	elif (" " + title + " ").contains(" " + title_query + " "):
		score += 110.0
	if title_matches == title_query_tokens.size():
		score += 70.0
		if TrackMatcher.tokens_in_order(title_query_tokens, title_tokens):
			score += 40.0
	elif title_matches > 0:
		score += 35.0 * title_coverage
	var missing := title_query_tokens.size() - title_matches
	if missing > 0:
		score -= 45.0 * float(missing)
	if title_coverage < 0.4:
		score -= 70.0

	var joint_tokens := title_tokens.duplicate()
	for token: String in artist_tokens:
		if not joint_tokens.has(token):
			joint_tokens.append(token)
	if _matching_count(full_tokens, joint_tokens) == full_tokens.size():
		score += 30.0

	var artist_query := TrackMatcher.normalize_text(intent_artist)
	if not artist_query.is_empty():
		var artist_similarity := TrackMatcher.token_similarity(artist_query, artist)
		if artist == artist_query:
			score += 80.0
		elif artist.contains(artist_query) or artist_query.contains(artist):
			score += 55.0
		elif artist_similarity >= 0.5:
			score += 20.0
		else:
			score -= 65.0
	elif full_query == artist:
		score += 20.0

	score += _version_adjustment(full_query, title + " " + TrackMatcher.normalize_text(track.album) + " " + TrackMatcher.normalize_text(track.channel))
	if track.official:
		score += 16.0
	if track.topic:
		score += 8.0
	if track.search_position > 0:
		score += maxf(0.0, 20.0 - float(track.search_position - 1) * 2.5)
	if track.duration_seconds > 0.0:
		score += 5.0
	if not track.isrc.is_empty():
		score += 7.0
	if not track.cover_url.is_empty():
		score += 3.0
	if not track.album.is_empty():
		score += 2.0
	var release_year := _release_year(track.release_date)
	if release_year > 0 and earliest_release_year > 0 and release_year <= earliest_release_year + 1:
		score += 18.0
	if track.source_ids.size() > 1:
		score += 12.0
	score += clampf(track.provider_score, 0.0, 12.0)
	score += clampf(track.popularity_hint, 0.0, 18.0)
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
		if haystack.has(token):
			count += 1
	return count

func _earliest_release_years(tracks: Array[OnlineTrack]) -> Dictionary:
	var result: Dictionary = {}
	for track: OnlineTrack in tracks:
		var year := _release_year(track.release_date)
		var key := TrackMatcher.normalize_text(track.title)
		if year > 0 and (not result.has(key) or year < int(result[key])):
			result[key] = year
	return result

func _release_year(value: String) -> int:
	if value.length() < 4:
		return 0
	var prefix := value.left(4)
	return prefix.to_int() if prefix.is_valid_int() else 0

func _version_adjustment(query: String, candidate: String) -> float:
	var adjustment := 0.0
	for term: String in VERSION_TERMS:
		if candidate.contains(term) and not query.contains(term):
			adjustment += float(VERSION_TERMS[term])
	return adjustment

func _comes_before(left: OnlineTrack, right: OnlineTrack) -> bool:
	if not is_equal_approx(left.local_relevance_score, right.local_relevance_score):
		return left.local_relevance_score > right.local_relevance_score
	if left.view_count != right.view_count:
		return left.view_count > right.view_count
	if not is_equal_approx(left.provider_score, right.provider_score):
		return left.provider_score > right.provider_score
	return left.title.naturalnocasecmp_to(right.title) < 0
