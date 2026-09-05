class_name TrackMatcher
extends RefCounted

static func normalize_text(value: String) -> String:
	var normalized := value.strip_edges().to_lower()
	while normalized.contains("  "):
		normalized = normalized.replace("  ", " ")
	return normalized

static func approximate_key(track: OnlineTrack) -> String:
	return "%s|%s|%d" % [normalize_text(track.title), normalize_text(track.get_display_artist()), int(round(track.duration_seconds / 2.0))]
