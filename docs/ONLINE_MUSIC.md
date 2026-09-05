# Online Music Architecture

Prototype 18B adds real online audio resolution and bounded reachability probes. Full-song caching, analysis and online gameplay are deferred to 18C.

## Discovery Flow

`OnlineMusicService` owns `SongPluginManager`, shared HTTPS transport, cover cache, merger, and ranker. The default metadata plugins are:

1. `YouTubeMusicMetadataPlugin`, which combines YouTube Music song renderers with general YouTube video discovery;
2. `ITunesSearchProvider`, for public catalog metadata and artwork;
3. `MusicBrainzMetadataProvider`, for recording IDs, ISRC, releases, credits, and duration.

Every enabled provider runs independently. Results are merged by ISRC or compatible title, artist, and duration. Distinct IDs from the same provider are never merged. `TrackRanker` then applies provider-neutral Smart Search v4 scoring. Provider health is updated after every request.

The UI receives only `OnlineTrack` values. It neither knows provider order nor displays provider names and technical scores. Selecting an online result still opens metadata detail and cannot replace a playable local song.

## Smart Search V4

The memory-cache key starts with `SEARCH_ALGORITHM_VERSION = 4`. Entries expire after 15 minutes.

Ranking priorities are title exactness, artist intent, version correctness, provider search relevance, bounded popularity, duration, and metadata quality. Exact title receives 140 points, a contiguous title 110, complete tokens 70, and correct token order 40. Missing title tokens and weak overlap are strongly penalized. Explicit artist intent receives up to 80 points.

YouTube views are parsed only when the provider returns them and are log-normalized into a capped bonus. They are never shown as cross-provider global popularity and cannot compensate for a different title. Search position, official video/audio, verified artist, and Topic/catalog hints are bounded boosts. Unrequested live, cover, karaoke, slowed, sped-up, nightcore, reaction, one-hour, instrumental, extended, reverb, remix, acoustic, and 8D versions are penalized.

Debug builds log title, artist, YouTube video ID, channel, returned view count, provider position, final score, and all source IDs. Normal UI omits this diagnostic data.

## YouTube Discovery

YouTube Music has no public anonymous search API intended for this use. The provider currently uses its undocumented InnerTube JSON response and a defensive recursive renderer parser. It searches both the Music songs shelf and general YouTube because legitimate YouTube-only tracks such as `Hola Soy Pro` are absent from the Music catalog.

This is intentionally isolated behind `SongMetadataPlugin`. Schema changes can degrade YouTube without breaking iTunes, MusicBrainz, local imports, bundled songs, or gameplay. The implementation requires no user cookie, API key, subprocess, or remote executable code.

The provider preserves:

- title and artist/channel;
- duration and thumbnail;
- video ID under `source_ids["youtube"]`;
- search position;
- returned view count and derived bounded popularity;
- official/Topic signals;
- minimal raw diagnostic metadata.

## Public Provider Rules

iTunes uses Apple's public [Search API](https://developer.apple.com/library/archive/documentation/AudioVideo/Conceptual/iTuneSearchAPI/Searching.html) with a bounded result count and ES storefront. Preview audio is not used for gameplay.

MusicBrainz uses the official [recording search API](https://musicbrainz.org/doc/MusicBrainz_API/Search), identifies Song it, and spaces requests according to the [rate-limit policy](https://musicbrainz.org/doc/MusicBrainz_API/Rate_Limiting). ListenBrainz is documented for later public popularity/recommendation and opt-in scrobbling work; it is not a required dependency.

## Audio Resolution Boundary

`YouTubeAudioSourcePlugin` resolves real audio in 18B. If an `OnlineTrack` already has a YouTube ID, that candidate is first. `AudioMatchCache` stores only track identity, provider, candidate data, score, and update time.

`ResolvedAudio` models provider, source ID, stream URL, container, codec, bitrate, duration, confidence, expiry, and required headers. Final stream URLs are temporary and must never be permanently cached. A failed cached candidate is invalidated before alternatives are searched.

Android and desktop have separate resolver classes sharing the packaged Godot HTTP/TLS implementation introduced in 18B. No additional executable, JDK, native bridge, or global PATH is needed by players.

The future playable flow remains:

`ResolvedAudio -> bounded temporary audio cache -> compatible decode -> Music Analysis v2 -> SongMap -> DifficultySelect -> Gameplay`

## Covers And Safety

Covers remain lazy HTTPS downloads with at most three active requests and a 512-pixel disk cache under `user://online_cover_cache/`. Failed images keep the code-rendered fallback.

`HttpService` centralizes HTTPS GET/POST, timeouts, response-size limits, retries, JSON validation, cancellation, and safe errors. Search-generation tokens prevent stale results from overwriting newer queries. No provider failure is allowed to crash the game.

## 18B Real Audio Resolution

`AudioResolutionService` walks enabled audio plugins in manager order and reports health. YouTube resolves the discovery ID first, then a cached candidate, then ranked searches (ISRC, title/artist, official audio, topic), with a maximum of five distinct candidate attempts. A failed cached match is removed before fresh searches. JioSaavn remains disabled.

The resolver uses asynchronous HTTPS player/search requests with a consistent public Android client context and User-Agent. It accepts direct audio-only adaptive streams; cipher-only manifests return `NO_AUDIO_STREAM`. It does not automate login, cookies, CAPTCHA, or rotate identities after access restrictions. This internal endpoint can change and is less comprehensive than a maintained extractor; future replacement stays behind `YouTubeResolver`.

An audio candidate is successful only after a bounded 1 KiB range GET returns media bytes with an audio or binary content type. Each HTTP request has a 15-second timeout and response limit. LOW, MEDIUM, HIGH target 80, 128, 192 kbps respectively, choosing the closest available audio-only rendition. AAC/M4A and Opus/WebM remain distinct, with sample rate, bitrate and expiry retained. Formats still need decoding decisions in 18C.

`user://audio_source_match_cache/` contains version-2 JSON matches whitelisted through `AudioSourceMatch`: identity, provider, candidate metadata, score and verification timestamps. It never contains stream URLs or headers. Each preparation obtains fresh streams; transient `ResolvedAudio` stays in memory and expires. Logs contain format/bitrate/expiry only.

The detail dialog now offers Prepare, progress, retry and Continue. Continue stops at "Preparada per analitzar" and never emits the gameplay selection signal. Closing or selecting another track invalidates pending UI results.

Validation: `tools/tests/AudioResolutionTests.gd` covers fallback, cache sanitization, quality, scoring, errors and recovery. `AudioResolutionLiveTests.gd` requires five real manifests and reachable streams, including `w9GwwXX5FJs`; fixtures are not counted as live success. Android physical testing remains pending without an attached device.

The packaged executable supports `SongIt.exe --headless -- --verify-audio-resolution`. This runs the same five-track live probe through the packaged plugin service, prints no URLs, writes no audio cache, and exits with a nonzero status on failure. The extracted Windows ZIP passed all five on 2026-09-05: AAC (`mp4a.40.2`) in M4A, 44.1 kHz, approximately 130 kbps. Hola Soy Pro resolved the original ID first at 130656 bps with match confidence 0.904. Android includes the same resolver scripts and Godot ARM64 runtime; installation/device execution remains pending.
