# Local Music Analysis (Prototype 16A)

Gameplay uses `SongMap.create_musical_map` (generator version 2). A separate
`MusicAnalysisJob` decodes MP3, WAV and OGG with Godot's runtime playback API,
without sending audio to the speakers or running external processes.

- RMS windows: 75 ms at a fixed 22,050 Hz analysis rate; five-window smoothing.
- Detects relative peaks, sustained quiet ranges, four-second energy sections,
  rising energy and recurrent accent intervals for approximate BPM/confidence.
- Accents outrank grid candidates. Snapping never moves an accent over 80 ms.
- Density follows difficulty and musical sections. Special-note candidates are
  ranked by sustain, short accents or energy rises, with balanced quota upgrades.
  Input locks and spatial safety take priority over exact percentages.
- Path, title, difficulty, duration and generator version seed the map. Cache
  serialization preserves float precision so cached and fresh maps match.

## Cache and Bounds

`user://analysis_cache/<hash>.json` contains analysis only, never full PCM or
audio copies. Builtin resources use compressed-content hashes; external songs
use their path, size and modification time. Both include analysis version 1.
Complete data reset removes this directory, not builtin songs.

Decoding yields after roughly 6 ms of work per frame, and releases its buffers.
Analysis is limited to 30-minute songs and cached JSON to 8 MB on read. Longer,
unsupported or failed decoding uses the existing deterministic fallback.
Corrupt caches are ignored and regenerated. Low-confidence/no-accent analysis
uses fallback timing while retaining known silence and energy information.
The existing Gameplay screen shows its analysis status before audio starts.

## Regression Tests

Close running editor/game sessions before running:

```powershell
.\tools\run_music_tests.ps1 -GodotPath "C:\path\to\Godot_console.exe"
```

The runner temporarily sets `override.cfg` to use `SongItAnalysisTests`, refuses
to replace an existing override, and removes it in `finally`. Test reset calls
are additionally guarded in GDScript. Do not export while tests are running.
Tests are excluded from both export presets.

The headless suite checks synthetic calm/intense/silent/transition fixtures,
real builtin and user-path decoding, 58 manifest resources, deterministic maps,
cache corruption/invalidation/reset, all input locks, note scoring, tutorial,
pause, results, records, profile persistence and existing screen loading.
These are not a substitute for listening/playtesting or testing a physical
Android device. Test normal and Bluetooth audio with the existing calibration.

## Verification on 2026-09-04

- Godot 4.7 headless import/check: exit 0.
- MusicAnalysisTests: PASS, zero failures, with isolated saves.
- Real builtin MP3 (180 seconds): decoded in approximately 0.57 seconds on this
  Windows machine; Normal 151 notes, Expert 205. The test OGG also decoded, and
  builtin/user-path energy samples matched. Device performance will vary.
- Normal real-song counts: 107 Tap, 18 Hold, 14 Double, 12 Drag.
- Expert real-song counts: 99 Tap, 41 Hold, 36 Double, 29 Drag. Approximate quotas
  are reduced when musical context and safety leave insufficient candidates.
- Windows EXE ordinary headless launch: exit 0. `PackagedResourcesTest.gd`, run
  using Godot's `--main-pack` option, separately loaded all 58 packed songs and
  verified tutorial, notes, icon, real MP3 analysis and map generation. The
  release EXE disables path overrides, so it cannot run that external script.
- Windows ZIP: 428944511 bytes; includes EXE, PCK and README_PLAY.txt.
- Android APK: 419374493 bytes; standalone ARM64 runtime, 58 imported audio
  resources, tutorial and new analysis scripts present; test files absent.
- APK signature v2/v3 and 16 KB native-library alignment verified. This is a
  debug-signed standalone APK, not production release signing: no release
  keystore is configured. No ADB device was connected, so physical Android
  installation, audio latency and playtesting remain unverified.

Nothing was pushed and no GitHub Release was updated.
