# Spotube-Inspired Provider Architecture

Research snapshot: 2026-09-05. Song it adopts the separation of metadata, audio-source, authentication, and scrobbling capabilities from Spotube 5.x. It does not copy Spotube's Flutter UI, execute Hetu plugins, or load third-party code at runtime.

## Verified Spotube Concepts

Spotube describes itself as a bring-your-own-metadata platform and ships separate default MusicBrainz/ListenBrainz and YouTube Audio plugins. Plugin manifests declare abilities such as `metadata`, `audio-source`, `authentication`, and `scrobbling`. Its sourced-track flow searches candidates, stores the selected candidate identity, resolves a fresh stream manifest, and can swap to sibling candidates. Spotube 5.1 added a default audio-source setting and uses NewPipeExtractor on Android and desktop, with YouTubeExplode and yt-dlp as platform-dependent engines.

Primary references:

- [Spotube repository](https://github.com/KRTirtho/spotube)
- [Spotube 5.x changelog](https://github.com/KRTirtho/spotube/blob/master/CHANGELOG.md)
- [Official YouTube Audio plugin](https://github.com/KRTirtho/spotube-plugin-youtube-audio)
- [Official MusicBrainz and ListenBrainz plugin](https://github.com/KRTirtho/spotube-plugin-musicbrainz-listenbrainz)
- [Official JioSaavn Audio plugin](https://github.com/KRTirtho/spotube-plugin-jiosaavn-audio)
- [Official DAB Music plugin](https://github.com/KRTirtho/spotube-plugin-dab-music)

## Provider Review

Classification: A = useful now, B = revisit after stable discovery, C = do not use as a default.

| Provider/plugin | Ability | What Spotube uses it for | Useful for Song it? | When | Implementation approach | Risks | Fallback |
| --- | --- | --- | --- | --- | --- | --- | --- |
| MusicBrainz + ListenBrainz | Metadata, auth, scrobbling | Recording identity, catalog metadata, public listening data, account features | A for MusicBrainz; B for ListenBrainz | MusicBrainz now, ListenBrainz after playback | Keep official MusicBrainz recording API; add optional ListenBrainz hints later | Rate limits and incomplete niche catalog; recommendation plugin issues have existed | iTunes and YouTube discovery |
| YouTube / YouTube Music discovery | Metadata/discovery | Community metadata plugins use the undocumented InnerTube API | A | Now | Internal Godot plugin queries YouTube Music songs plus YouTube videos and keeps video IDs | Undocumented response schema can change; no official public search API without credentials | iTunes and MusicBrainz continue independently |
| iTunes Search | Metadata/search | Not a current bundled Spotube plugin; useful public catalog source | A | Now | Existing Apple iTunes Search API provider | Storefront differences and catalog gaps | YouTube and MusicBrainz |
| YouTube Audio | Audio source | Official plugin searches matches and asks Spotube's YouTube engine for stream manifests | B | 18B | Godot plugin and Android/Desktop resolver boundary already exist; prefer a known YouTube ID | Extractor breakage, expiring URLs, login/geo restrictions, platform-native work | JioSaavn only after validation; retry alternate YouTube candidates |
| Spotify metadata | Metadata, auth | Community plugin provides library and personalized Spotify metadata | B | Post-online | Disabled typed skeleton; OAuth/account work stays separate from audio | Authentication/API policy changes; must never assume full audio access | Public discovery remains usable without Spotify |
| Apple Music community plugin | Metadata, auth | Community catalog and personal library through Apple Music endpoints | B | Post-online investigation | Prefer official Apple APIs and explicit user auth, not scraped shared tokens | Developer/media-user tokens and storefront auth; community maintenance risk | iTunes public search |
| JioSaavn Audio | Audio source | Official plugin searches JioSaavn and returns stream qualities | B | After YouTube resolver | Disabled plugin slot and fallback order are prepared | Unofficial endpoint, geo-locking, smaller catalog, past wrong-match/playback failures | YouTube Audio |
| DAB Music | Audio source, auth | Official plugin offers high-resolution streams after login | C as default | Optional advanced provider only | Do not enable until endpoint ownership, account flow, and reliability are acceptable | Login dependency, changing base URL, open playback/login issues | YouTube/JioSaavn |
| Deezer community metadata | Metadata, auth | Community listing exists | C | Re-evaluate from a maintained upstream | No implementation now | Reviewed fork contains Spotify-oriented internals and cookie auth, so its identity and maintenance are not trustworthy enough | MusicBrainz/iTunes/YouTube |
| Tidal community audio | Audio source | A community plugin targets public hifi-api instances and ISRC matching | C as default | Research only | Require a maintained, lawful, stable API and direct testing first | Third-party instances, availability, account/licensing and stream provenance | YouTube/JioSaavn |
| FLAC Downloader community audio | Audio source | Community plugin exposes FLAC/MP3 through a third-party service | C | Do not integrate now | None | Unknown service provenance and availability | Supported providers only |

The reviewed YouTube Music community repository advertises InnerTube metadata but its checked-in Hetu search methods currently return empty placeholder arrays. Song it therefore uses its own tested response walker rather than treating that plugin as a working dependency.

## Song it Plugin System

`SongPluginManager` registers typed internal plugins and owns:

- ability lookup;
- enable/disable state;
- one default per ability;
- deterministic fallback order;
- semantic version inventory;
- `HEALTHY`, `DEGRADED`, and `UNAVAILABLE` state;
- last provider error and consecutive failure tracking.

The current metadata order is YouTube, iTunes, MusicBrainz. All enabled metadata providers run independently, so a failed provider does not block successful results from the others. The audio order is YouTube Audio then JioSaavn; YouTube has real resolution in 18B, while JioSaavn remains disabled pending validation.

## Godot Adaptation

Song it uses compiled, internal GDScript providers. This avoids remote code execution, plugin ABI/version installation problems, and a Hetu runtime. The UI only receives `OnlineTrack` objects and never calls a provider directly.

The flow is:

`query -> metadata plugins -> TrackMerger -> TrackRanker -> OnlineTrack`

The future playable flow is:

`OnlineTrack -> default audio plugin -> candidate cache -> TrackMatcher -> fresh ResolvedAudio -> temporary audio cache -> Music Analysis v2 -> SongMap -> DifficultySelect -> Gameplay`

Metadata source IDs and audio candidates are independent. A YouTube-only result is valid. A stream URL is not an identity and must not be persisted beyond its expiry.

## Failure Strategy

- Provider requests have independent timeouts and cancellation tokens.
- Stale search generations cannot publish over a newer query.
- One provider failure degrades its health and search continues.
- Three consecutive failures mark a provider unavailable; a success restores health.
- Candidate IDs may be cached; final stream URLs may not be permanently cached.
- Failed cached candidates are invalidated before searching alternatives.
- Expected audio errors include `NO_MATCH`, `NETWORK`, `RATE_LIMITED`, `LOGIN_REQUIRED`, `GEO_BLOCKED`, `UNAVAILABLE`, `NO_AUDIO_STREAM`, and `PROVIDER_DOWN`.

## Deliberate Differences From Spotube

- No downloadable third-party plugins or runtime script execution in this phase.
- No Spotify account dependency.
- No direct online playback yet; discovery results cannot enter gameplay.
- No subprocess-based desktop resolver is silently assumed.
- Music Analysis v2 and rhythm gameplay remain Song it-owned stages after lawful temporary audio acquisition.

## 18B Backend Decision

Spotube's current engine boundary and audio plugin separate matches from fresh stream manifests. Its [changelog](https://github.com/KRTirtho/spotube/blob/master/CHANGELOG.md) documents NewPipe on desktop and mobile, plus fallback changes. The [official audio plugin](https://github.com/KRTirtho/spotube-plugin-youtube-audio) remains the conceptual reference. Song it keeps candidate ranking, quality presets, alternative matches and fresh manifests, while using Godot's packaged asynchronous HTTPS runtime on both platforms.

The 18B implementation was validated against public player manifests and actual partial audio responses. A consistent Android client context/User-Agent is required for these requests. No Flutter, Java, NewPipe, yt-dlp or external process is bundled. This is a deliberately narrower direct-stream backend: cipher-only manifests are unsupported, and endpoint changes require maintenance. Authentication, bot, region and age restrictions become explicit errors and are never worked around. Another candidate or enabled provider may be tried.

Source-match cache version 2 persists only a metadata allowlist. A dead cached ID is invalidated and discovery is repeated. Stream URLs and request headers remain transient. A successful provider resets health; failures degrade it, and repeated failures mark it unavailable while allowing a later explicit retry. AAC/M4A and Opus/WebM streams are selected only from audio-only manifests and verified with a bounded range request before success is shown.
