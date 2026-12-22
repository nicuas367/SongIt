class_name TrackMerger
extends RefCounted

const DURATION_TOLERANCE_SECONDS := 8.0
const TITLE_SIMILARITY_THRESHOLD := 0.82
const ARTIST_SIMILARITY_THRESHOLD := 0.58

func merge(catalog_tracks: Array[OnlineTrack], metadata_tracks: Array[OnlineTrack]) -> Array[OnlineTrack]:
	return merge_many([catalog_tracks, metadata_tracks])

func merge_many(groups: Array) -> Array[OnlineTrack]:
	var merged: Array[OnlineTrack] = []
	for group: Variant in groups:
		if not group is Array:
			continue
		for value: Variant in group:
			if not value is OnlineTrack:
				continue
			var candidate := OnlineTrack.from_dictionary(value.to_dictionary())
			_ensure_source_id(candidate)
			var matching_index := _find_match(merged, candidate)
			if matching_index < 0:
				merged.append(candidate)
			else:
				merged[matching_index] = _combine(merged[matching_index], candidate)
	return _dedupe_final(merged)

func tracks_match(left: OnlineTrack, right: OnlineTrack) -> bool:
	for provider_id: Variant in left.source_ids:
		if right.source_ids.has(provider_id) and str(left.source_ids[provider_id]) != str(right.source_ids[provider_id]):
			return false
	if not left.isrc.is_empty() and not right.isrc.is_empty():
		return left.isrc.to_upper() == right.isrc.to_upper()
	var left_title := TrackMatcher.normalize_text(left.title)
	var right_title := TrackMatcher.normalize_text(right.title)
	if left_title.is_empty() or right_title.is_empty():
		return false
	var title_similarity := TrackMatcher.token_similarity(left_title, right_title)
	var artist_similarity := TrackMatcher.token_similarity(left.get_display_artist(), right.get_display_artist())
	var duration_ok := left.duration_seconds <= 0.0 or right.duration_seconds <= 0.0 \
		or absf(left.duration_seconds - right.duration_seconds) <= DURATION_TOLERANCE_SECONDS
	if not duration_ok:
		return false
	if left_title == right_title:
		return artist_similarity >= 0.42
	return title_similarity >= TITLE_SIMILARITY_THRESHOLD and artist_similarity >= ARTIST_SIMILARITY_THRESHOLD

func _find_match(tracks: Array[OnlineTrack], candidate: OnlineTrack) -> int:
	for index: int in range(tracks.size()):
		if tracks_match(tracks[index], candidate):
			return index
	return -1

func _combine(left: OnlineTrack, right: OnlineTrack) -> OnlineTrack:
	var result := OnlineTrack.from_dictionary(left.to_dictionary())
	_ensure_source_id(result)
	_ensure_source_id(right)
	for provider_id: Variant in right.source_ids:
		result.source_ids[str(provider_id)] = str(right.source_ids[provider_id])
	if result.title.is_empty() or right.title.length() < result.title.length(): result.title = right.title
	if result.artist.is_empty(): result.artist = right.artist
	if result.artists.is_empty(): result.artists = right.artists.duplicate()
	if result.album.is_empty() and not right.album.is_empty(): result.album = right.album
	if result.duration_seconds <= 0.0: result.duration_seconds = right.duration_seconds
	if _cover_quality(right.cover_url) > _cover_quality(result.cover_url): result.cover_url = right.cover_url
	if result.external_url.is_empty(): result.external_url = right.external_url
	if result.collection_external_url.is_empty(): result.collection_external_url = right.collection_external_url
	if result.isrc.is_empty(): result.isrc = right.isrc
	if result.release_date.is_empty(): result.release_date = right.release_date
	if result.country.is_empty(): result.country = right.country
	if result.genre.is_empty(): result.genre = right.genre
	if result.channel.is_empty(): result.channel = right.channel
	result.view_count = maxi(result.view_count, right.view_count)
	if result.search_position <= 0 or (right.search_position > 0 and right.search_position < result.search_position): result.search_position = right.search_position
	result.official = result.official or right.official
	result.topic = result.topic or right.topic
	for metadata_key: Variant in right.raw_metadata:
		if not result.raw_metadata.has(metadata_key): result.raw_metadata[metadata_key] = right.raw_metadata[metadata_key]
	result.explicit = result.explicit or right.explicit
	result.provider_score = maxf(result.provider_score, right.provider_score)
	result.popularity_hint = maxf(result.popularity_hint, right.popularity_hint)
	result.metadata_score = maxf(result.metadata_score, right.metadata_score)
	if result.source != "itunes" and right.source == "itunes":
		result.source = right.source
		result.source_id = right.source_id
	return result

func _ensure_source_id(track: OnlineTrack) -> void:
	if not track.source.is_empty() and not track.source_id.is_empty():
		track.source_ids[track.source] = track.source_id

func _cover_quality(url: String) -> int:
	if url.is_empty(): return 0
	if url.contains("600x600"): return 3
	if url.contains("250") or url.contains("300x300"): return 2
	return 1

func _dedupe_final(tracks: Array[OnlineTrack]) -> Array[OnlineTrack]:
	var deduped: Array[OnlineTrack] = []
	for track: OnlineTrack in tracks:
		var index := _find_match(deduped, track)
		if index < 0:
			deduped.append(track)
		else:
			deduped[index] = _combine(deduped[index], track)
	return deduped
