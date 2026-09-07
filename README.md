# Song it

## Play Song it

### Windows

Download:
dist/SongIt-windows.zip

1. Download the zip
2. Extract it
3. Run SongIt.exe
4. Godot is not required

### Android

Download:
dist/SongIt-android.apk

1. Download the APK
2. Install it on Android
3. Open Song it
4. Godot is not required

### Godot project

For developers:
1. Clone the repo
2. Open project.godot with Godot 4.x

## Features

- Vertical rhythm gameplay built in Godot 4.
- Tap, Hold, Double, and Drag notes with difficulty-aware musical patterns.
- Music Analysis v2 for beat, accent, section, and energy-aware note generation.
- Local MP3/WAV/OGG import.
- Built-in song detection from `res://assets/audio/songs/`.
- Recent songs list with cover placeholders.
- Smart Search v4 with a provider-based online music architecture.
- YouTube and YouTube Music discovery with experimental online audio resolution.
- Difficulty select, pause, results, records, XP, Songers, profile, settings, shop placeholder, and local friends/challenges.
- Rhythm calibration with audio offset.

## Controls

- Click or tap notes when they reach the timing ring.
- Hold notes must be kept pressed until complete.
- Double notes need two quick taps.
- Escape or the pause button pauses gameplay.

## Add Songs

For songs included in the project/export, place audio files here:

```text
assets/audio/songs/
```

Supported formats:
- `.mp3`
- `.wav`
- `.ogg`

Manual import from the Music screen is still available for local files.

## Project Status

This is a current prototype for Windows and Android. Local songs and imports are playable; online discovery and audio resolution are experimental, and the full online playable-song pipeline is still in development. Builds may show unsigned-app or unknown-source warnings.

## Legal Music Note

Only include or distribute music you own, created yourself, or have permission to use. Do not publish copyrighted songs unless you have the rights to distribute them.

## Build Locally

Export scripts are in `tools/`:

```powershell
tools/export_all_builds.ps1
tools/export_windows_build.ps1
tools/export_android_build.ps1
```

The scripts create:

```text
builds/windows/SongIt.exe
builds/android/SongIt.apk
dist/SongIt-windows.zip
dist/SongIt-android.apk
```


