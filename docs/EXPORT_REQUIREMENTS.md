# Export Requirements

Godot was found here:

```text
C:\Users\nilpa\Downloads\Godot_v4.7-stable_win64.exe\Godot_v4.7-stable_win64_console.exe
```

## Current blockers

Windows export failed because Godot export templates are missing:

```text
C:/Users/nilpa/AppData/Roaming/Godot/export_templates/4.7.stable/windows_debug_x86_64.exe
C:/Users/nilpa/AppData/Roaming/Godot/export_templates/4.7.stable/windows_release_x86_64.exe
```

Android export failed because Godot export templates are missing:

```text
C:/Users/nilpa/AppData/Roaming/Godot/export_templates/4.7.stable/android_debug.apk
C:/Users/nilpa/AppData/Roaming/Godot/export_templates/4.7.stable/android_release.apk
```

Android also needs a valid Java SDK path configured in Godot Editor Settings.

No Android SDK, JDK, or `adb` executable was detected from the command line.

## How to finish exports

1. Open Godot 4.7.
2. Install export templates for Godot 4.7 from the editor.
3. For Android, install/configure:
   - Java JDK
   - Android SDK
   - Android build tools
4. In Godot Editor Settings, set Android SDK/JDK paths.
5. Run:

```powershell
tools/export_all_builds.ps1 -GodotPath "C:\Users\nilpa\Downloads\Godot_v4.7-stable_win64.exe\Godot_v4.7-stable_win64_console.exe"
```

Expected outputs:

```text
dist/SongIt-windows.zip
dist/SongIt-android.apk
```
