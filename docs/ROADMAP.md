# Song it Roadmap

## Online Music

- [x] Smart discovery v4
- [x] YouTube / YouTube Music discovery provider
- [x] Plugin Manager and capability contracts
- [x] TrackMatcher, TrackMerger, and provider-neutral ranking
- [x] `ResolvedAudio` expiry/header model
- [x] Audio candidate match cache contract
- [x] Real YouTube audio resolution using packaged Godot HTTP/TLS on Windows and Android
- [x] Audio-only selection, quality presets, source-match cache v2, stale recovery
- [ ] Android physical stream-resolution validation
- [ ] Validate JioSaavn as an optional fallback
- [ ] Temporary bounded LRU audio cache
- [ ] Decode resolved audio into a Music Analysis v2-compatible format
- [ ] Analyze online audio
- [ ] Online DifficultySelect and gameplay
- [ ] Android physical playback validation
- [ ] Windows standalone playback validation
- [ ] Remove the 58 bundled songs only after every item above and fallback recovery pass

## Spotify

- [x] Metadata and authentication plugin boundaries prepared
- [ ] Authentication
- [ ] Liked songs
- [ ] Recent tracks
- [ ] Top tracks
- [ ] Random tracks
- [ ] Discoveries
- [ ] Playlists, if API policy and UX remain viable

## Optimization

- [ ] Startup time
- [ ] Memory profile and object allocations
- [ ] Cache cleanup and size limits
- [ ] HTTP concurrency and backpressure
- [ ] Lazy cover loading
- [ ] Audio decoding cost
- [ ] Music Analysis v2 speed
- [ ] SongMap generation time
- [ ] Android APK size
- [ ] Scene loading and UI responsiveness

## Polish

- [x] Icon audit
- [x] Replace legacy icons with a coherent rounded Song it set
- [x] Create navigation, system, music, profile and results icon families
- [x] Final visual identity pass
- [x] Final logo pass
- [x] Logo final: add outer circle
- [ ] Physical Android launcher crop review
- [ ] Final accessibility and brand cleanup after device review

## Builtin Removal Gate

The 58 songs stay in the repository and exports until search, audio resolution, temporary caching, analysis, gameplay, Android, Windows, and provider fallback behavior are all verified. Removal requires an explicit later prototype and migration of the song manifest and export checks.
