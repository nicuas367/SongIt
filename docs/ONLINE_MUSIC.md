# Online Music Architecture

Prototype 18A.1 provides multi-provider metadata discovery only. It does not resolve, download, analyze, or play commercial audio.

## Architecture

`OnlineMusicService` coordinates two independent search roles over the shared HTTPS-only `HttpService`:

- `ITunesSearchProvider` implements `CatalogSearchProvider` and supplies human-oriented catalog search, artwork, store links, duration, release, genre, country, and explicitness metadata.
- `MusicBrainzMetadataProvider` remains the structured metadata source for MBIDs, ISRCs, artist credits, releases, duration, and Cover Art Archive references.

Both searches run concurrently. `TrackMerger` combines likely recordings, then `TrackRanker` computes the final provider-neutral order. `OnlineTrack` preserves the compatibility `source` and `source_id` fields while `source_ids` carries every known provider identifier.

`ResolvedAudio` and `AudioSourceProvider` remain separate skeletons. Search results are metadata and cannot be mistaken for playable audio.

## Search Flow

1. Music waits 500 ms after typing or accepts Enter.
2. The service normalizes the query and checks its 15-minute memory cache.
3. iTunes and MusicBrainz search in parallel with independent 8-second and 10-second service deadlines.
4. A partial provider failure still returns results from the provider that completed successfully.
5. `TrackMerger` matches by ISRC first, then normalized title, artist similarity, and an eight-second duration tolerance.
6. `TrackRanker` orders merged results and removes candidates below the related-result threshold.
7. The UI shows strong matches under `Resultats` and medium matches under `Resultats relacionats`. Provider names and technical scores stay out of release UI.
8. Selecting a result stores metadata in `GameState` and opens detail. It does not navigate to Difficulty or replace the current playable song.

The cache key includes normalized query plus `SEARCH_ALGORITHM_VERSION`, currently `2`, so ranking changes invalidate old entries.

## Ranking

Title relevance is dominant: exact title, contiguous phrase, complete token coverage, and token order receive the largest boosts. For queries such as `Believer Imagine Dragons`, the ranker detects a likely title prefix and artist suffix and strongly rewards the matching artist. Provider ordering is only a small hint.

Small bonuses cover duration, ISRC, artwork, album, MBID, and multi-provider agreement. Catalog repetition can contribute a capped popularity hint; it is not presented as global listening popularity.

Unless explicitly requested in the query, karaoke, live, cover, slowed, sped-up, nightcore, remix, instrumental, acoustic, reverb, 8D, and generic version labels are penalized. Main and related thresholds are centralized in `TrackRanker`.

In debug builds, the service logs the top ten titles, artists, local scores, and merged source IDs. These details are not shown in normal UI.

## Provider Rules

iTunes uses the public HTTPS [Search API](https://developer.apple.com/library/archive/documentation/AudioVideo/Conceptual/iTuneSearchAPI/Searching.html) with `media=music`, `entity=song`, a bounded result count, and storefront `ES`. It never uses or downloads preview audio for gameplay.

MusicBrainz requests identify Song it and are spaced by at least 1.1 seconds, following the official [API rate-limit policy](https://musicbrainz.org/doc/MusicBrainz_API/Rate_Limiting). Search uses the official JSON [recording search API](https://musicbrainz.org/doc/MusicBrainz_API/Search).

## Covers

Covers use HTTPS iTunes artwork URLs or official [Cover Art Archive](https://musicbrainz.org/doc/Cover_Art_Archive/API) endpoints. Cards request artwork lazily, with at most three active downloads. Valid JPEG/PNG data is resized to at most 512 pixels and stored under `user://online_cover_cache/`. A failed image keeps the existing code-rendered placeholder.

## Errors And Safety

`HttpService` centralizes TLS-enabled HTTPS requests, timeouts, response-size limits, one metadata retry, JSON validation, cancellation, and user-safe errors. No API key, subprocess, cleartext request, editor-only API, or provider audio is used.

## Roadmap

- Spotify: a future `SpotifyMetadataProvider` can enrich linked-account liked songs, recents, top tracks, discovery, and other personal sources without changing merger or ranker contracts.
- 18B: implement `YouTubeAudioSourceProvider`, use `TrackMatcher` to compare source candidates, and return `ResolvedAudio` with confidence.
- 18C: add lawful temporary audio caching, analysis v2, and the existing gameplay flow after a source has been reliably resolved.
