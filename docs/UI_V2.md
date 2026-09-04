# Song it UI v2 (Prototype 17A)

## Scope

`SongItTheme.gd` owns palette, logical font sizes, the shared Theme resource,
rounded styles, focus/pressed/disabled states, cover presentation and short
animations. It reuses Godot's bundled sans-serif, the existing logo and icons.
No external font, new image asset, service or runtime dependency was added.

`CoreScreens.gd` applies presentation to the existing scene instances after
their onready references and action connections are initialized. Screens keep
ownership of their signals and data. The new layouts use containers and one
scroll surface per screen. Original scene files remain usable; no project or
scene was regenerated.

- Home: logo, slogan, primary Jugar, selected song, library/practice and chests.
- Music: single scroll, recent/builtin songs, real file-format information,
  builtin/local badges, rounded covers and unchanged import/selection actions.
- Difficulty: five selection states, including a non-color check indicator,
  followed by an explicit Jugar button. Gameplay difficulty values are unchanged.
- Gameplay: compact HUD, pause, lives, score/combo, discreet song information,
  progress and feedback colors. Note changes only affect drawing colors/opacity.
- Results: rank, three stat cards, record indicator, rewards, existing details
  and replay/home actions. Reward and record calculations are unchanged.

Profile, Settings, Shop and Tutorial screens were not redesigned. Their existing
navigation is preserved. Friends was already disabled in the existing hub and
remains disabled; this prototype does not add an invented Friends destination.

The JPEG cover decoder now selects PNG/JPEG from the extracted image signature,
avoiding the old PNG-error log when a valid JPEG cover is imported.
The existing Test Song action/default now references its actual packaged path,
`res://assets/audio/songs/test_song.ogg`, instead of the stale parent-folder path.
No audio asset was copied or changed.

## Gameplay Boundary

No lanes or columns were added. SongMap, NoteData, analysis v2, position mapping,
timing, hitboxes, input handlers, scoring, locks and difficulty tuning were not
changed. Existing profile fields and save formats remain untouched.

The existing 1080x1920 logical canvas and aspect-preserving stretch mode remain
unchanged. Taller phones and wide Windows windows retain their existing
letterboxing. This deliberately avoids changing gameplay coordinates. Hub and
scroll layouts also account for Android safe-area insets outside that letterbox.

## Verification

```powershell
.\tools\run_music_tests.ps1 -GodotPath "C:\path\Godot_console.exe"
.\tools\run_music_tests.ps1 -Visual -GodotPath "C:\path\Godot_console.exe"
```

Both suites use an isolated profile through a temporary `override.cfg`, refuse
to overwrite an existing override, and restore it in `finally`. Do not launch
the normal game or export while a suite is running.

The visual suite sets window sizes 720x1280, 1080x1920, 1080x2400 and 1280x900,
captures all five screens, checks container separation, label height, touch
targets, real MP3 import and JPEG cover, recent-file errors, selection and
navigation signals. Screenshots in `builds/ui-v2/` capture the rendered content,
not the OS letterbox. These captures are ignored by Git and by Godot exports.

MusicAnalysisTests also covers reset, profile persistence, XP/Songers, chests,
records, pause, note scoring, tutorial, 58 songs and analysis determinism.
PackagedResourcesTest separately checks the exported PCK, all 58 songs, the
five new UI presentations and actual music analysis without altering saves.

Desktop checks are not a physical Android touch/audio test. Install the APK and
review on the target phone, especially cutouts, Bluetooth calibration, long song
titles, held inputs and drag paths. Android uses a standalone debug signature
when no production release keystore is configured.

## Verified Build (2026-09-04)

- Music regression suite: PASS, zero failures.
- Visual suite: PASS, zero failures; screenshots inspected and JPEG import checked.
- Godot headless import: exit 0.
- Exported Windows graphical startup: exit 0.
- Exported PCK resource/UI/analysis tests: PASS, no profile changes.
- Windows ZIP: 428963354 bytes; EXE, PCK and README_PLAY.txt present.
- Android APK: 419395299 bytes; manifest, DEX, ARM64 Godot runtime, new UI code
  and 58 audio resources present. No tests or screenshots packaged.
- APK signatures v2/v3 and 16 KB native-library alignment: verified.
- Android production release key is absent, so this is a debug-signed standalone
  build. No ADB device was connected; physical Android validation is pending.
- No push or GitHub Release update.

## Files

Created: `scripts/ui/SongItTheme.gd`, `scripts/ui/CoreScreens.gd`, their `.uid`
files, `tools/tests/UIVisualTests.gd`, its `.uid`, `UIVisualTests.tscn`,
`builds/.gdignore`, and this document.

Modified: `.gitignore`, `autoload/GameState.gd` (Test Song path only),
`scripts/audio/AudioMetadataExtractor.gd`, `scripts/gameplay/RhythmNote.gd`,
`scripts/screens/MainMenu.gd`, `SongLibrary.gd`, `DifficultySelect.gd`,
`Gameplay.gd`, `Results.gd`, `tools/run_music_tests.ps1` and
`tools/tests/PackagedResourcesTest.gd`.

Reexported local artifacts: `dist/SongIt-windows.zip` and
`dist/SongIt-android.apk`, plus their files under `builds/`.
