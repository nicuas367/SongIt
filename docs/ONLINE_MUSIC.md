# Online Music Architecture

Prototype 18A adds metadata discovery only. It does not resolve, download, analyze, or play commercial audio.

## Architecture

`OnlineMusicService` owns the active `MetadataProvider`, shared `HttpService`, short-lived search cache, result state, and `CoverCache`. The first provider is `MusicBrainzMetadataProvider`; future providers can implement the same request-and-signal interface without changing the Music screen.

`OnlineTrack` is the provider-neutral metadata model. It carries title, artists, album, duration, cover URL, ISRC, provider IDs, and external URL. `ResolvedAudio` remains separate so metadata is never mistaken for playable audio.

## Search Flow

1. Music waits 500 ms after typing or accepts Enter.
2. The service normalizes the query and checks its 15-minute memory cache.
3. MusicBrainz searches recordings asynchronously over HTTPS.
4. The provider maps, scores, deduplicates, and orders `OnlineTrack` results.
5. The UI discards responses that do not match the current normalized query.
6. Selecting a result stores it in `GameState` and opens metadata detail. It does not navigate to Difficulty.

MusicBrainz requests identify Song it and are spaced by at least 1.1 seconds, following the official [API rate-limit policy](https://musicbrainz.org/doc/MusicBrainz_API/Rate_Limiting). Search uses the official JSON [recording search API](https://musicbrainz.org/doc/MusicBrainz_API/Search).

## Covers

Covers use HTTPS `front-250` endpoints from the official [Cover Art Archive API](https://musicbrainz.org/doc/Cover_Art_Archive/API). Cards request artwork only when needed, with at most three active cover requests. Valid JPEG/PNG data is resized to at most 512 pixels and stored under `user://online_cover_cache/`. Failures keep the existing code-rendered placeholder.

## Errors And Safety

`HttpService` centralizes HTTPS-only requests, timeouts, response-size limits, one retry for metadata, JSON validation, and user-safe error categories. TLS verification remains enabled and no credentials or tokens are sent.

## Roadmap

- 18B: implement an `AudioSourceProvider`, use `TrackMatcher` to compare provider candidates, and return `ResolvedAudio` with confidence.
- 18C: add temporary audio caching, analysis v2, and the existing gameplay flow after a source has been legally and reliably resolved.
- Spotify: a future `SpotifyMetadataProvider` can implement the metadata interface for linked-account library and discovery features. It is intentionally absent from 18A.
