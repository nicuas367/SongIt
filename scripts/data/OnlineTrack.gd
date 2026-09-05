class_name OnlineTrack
extends RefCounted

var id: String = ""
var title: String = ""
var artist: String = ""
var artists: Array[String] = []
var album: String = ""
var duration_seconds: float = 0.0
var cover_url: String = ""
var external_url: String = ""
var isrc: String = ""
var source: String = ""
var source_id: String = ""
var release_date: String = ""
var explicit: bool = false
var metadata_score: float = 0.0
var provider_score: float = 0.0
var local_relevance_score: float = 0.0
var popularity_hint: float = 0.0
var source_ids: Dictionary = {}
var country: String = ""
var genre: String = ""
var collection_external_url: String = ""
var channel: String = ""
var view_count: int = 0
var search_position: int = 0
var official: bool = false
var topic: bool = false
var raw_metadata: Dictionary = {}
var alternative_matches: Array[Dictionary] = []

func to_dictionary() -> Dictionary:
	return {
		"id": id, "title": title, "artist": artist, "artists": artists.duplicate(),
		"album": album, "duration_seconds": duration_seconds, "cover_url": cover_url,
		"external_url": external_url, "isrc": isrc, "source": source,
		"source_id": source_id, "release_date": release_date, "explicit": explicit,
		"metadata_score": metadata_score, "provider_score": provider_score,
		"local_relevance_score": local_relevance_score, "popularity_hint": popularity_hint,
		"source_ids": source_ids.duplicate(true), "country": country, "genre": genre,
		"collection_external_url": collection_external_url, "channel": channel,
		"view_count": view_count, "search_position": search_position,
		"official": official, "topic": topic, "raw_metadata": raw_metadata.duplicate(true)
	}

static func from_dictionary(data: Dictionary) -> OnlineTrack:
	var track := OnlineTrack.new()
	track.id = str(data.get("id", ""))
	track.title = str(data.get("title", ""))
	track.artist = str(data.get("artist", ""))
	for value: Variant in data.get("artists", []):
		track.artists.append(str(value))
	track.album = str(data.get("album", ""))
	track.duration_seconds = float(data.get("duration_seconds", 0.0))
	track.cover_url = str(data.get("cover_url", ""))
	track.external_url = str(data.get("external_url", ""))
	track.isrc = str(data.get("isrc", ""))
	track.source = str(data.get("source", ""))
	track.source_id = str(data.get("source_id", ""))
	track.release_date = str(data.get("release_date", ""))
	track.explicit = bool(data.get("explicit", false))
	track.metadata_score = float(data.get("metadata_score", 0.0))
	track.provider_score = float(data.get("provider_score", 0.0))
	track.local_relevance_score = float(data.get("local_relevance_score", 0.0))
	track.popularity_hint = float(data.get("popularity_hint", 0.0))
	track.source_ids = (data.get("source_ids", {}) as Dictionary).duplicate(true)
	track.country = str(data.get("country", ""))
	track.genre = str(data.get("genre", ""))
	track.collection_external_url = str(data.get("collection_external_url", ""))
	track.channel = str(data.get("channel", ""))
	track.view_count = int(data.get("view_count", 0))
	track.search_position = int(data.get("search_position", 0))
	track.official = bool(data.get("official", false))
	track.topic = bool(data.get("topic", false))
	track.raw_metadata = (data.get("raw_metadata", {}) as Dictionary).duplicate(true)
	if track.source_ids.is_empty() and not track.source.is_empty() and not track.source_id.is_empty():
		track.source_ids[track.source] = track.source_id
	return track

func get_display_artist() -> String:
	if not artist.strip_edges().is_empty():
		return artist.strip_edges()
	return ", ".join(artists)

func is_valid() -> bool:
	return not title.strip_edges().is_empty() and not get_display_artist().is_empty() and (not id.is_empty() or not source_id.is_empty())
